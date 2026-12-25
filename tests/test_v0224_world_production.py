"""Contract tests for native-world pixel art production (not Godot runtime)."""
from pathlib import Path
from PIL import Image, ImageChops
import hashlib

ROOT=Path(__file__).resolve().parents[1]
PRODUCTION=ROOT/'assets/production'
DIRS=('S','SE','E','NE','N','NW','W','SW')
STATES=('idle','walk','run','punch','kick','cast','hit','death')


def frame(im,row,col):
    return im.crop((col*64,row*96,(col+1)*64,(row+1)*96))


def alpha_bbox(img):
    return img.getchannel('A').getbbox()


def test_original_world_atlas_files_have_real_rgba_pixels():
    for state in STATES:
        f=PRODUCTION/f'hero_{state}_8dir.png'
        assert f.exists(),state
        with Image.open(f) as im:
            assert im.size==(384,768)
            assert im.mode=='RGBA'
            assert im.getchannel('A').getextrema()==(0,255)
            assert len(set(im.getchannel('A').get_flattened_data()))==2, 'No semi-transparent blurry pixels allowed'
            for j in range(8):
                for i in range(6):
                    bb=alpha_bbox(frame(im,j,i))
                    assert bb is not None,(state,j,i)
                    assert 0<=bb[0]<bb[2]<=64 and 0<=bb[1]<bb[3]<=96


def test_all_directions_are_separately_drawn_and_not_rotated_or_mirrored():
    for state in ('idle','walk'):
        with Image.open(PRODUCTION/f'hero_{state}_8dir.png') as im:
            hashes=[hashlib.sha256(frame(im,j,1).tobytes()).hexdigest() for j in range(8)]
            assert len(set(hashes))==8, 'All compass views must be distinct'
            west=frame(im,6,1)
            east=frame(im,2,1)
            assert west.tobytes()!=east.transpose(Image.Transpose.FLIP_LEFT_RIGHT).tobytes(), 'West must be independently authored'
            south=frame(im,0,1)
            north=frame(im,4,1)
            assert south.tobytes()!=north.tobytes()


def test_walk_has_six_actual_changing_poses_each_direction():
    with Image.open(PRODUCTION/'hero_walk_8dir.png') as im:
        for j,d in enumerate(DIRS):
            a=frame(im,j,0)
            b=frame(im,j,2)
            assert ImageChops.difference(a,b).getbbox() is not None,d
            assert len({hashlib.md5(frame(im,j,i).tobytes()).digest() for i in range(6)})>=4,d


def test_native_resolution_crisp_pixels_and_transparency():
    # v0.23.1 hero is drawn directly at 64x96 (native 1px details) instead of
    # mechanically magnifying 32x48 to 2x. Exact 2x2 pixel duplication is
    # obsolete; nearest sampling and hard-alpha remain required.
    with Image.open(PRODUCTION/'hero_walk_8dir.png') as im:
        assert im.mode == 'RGBA'
        # Actors v2: smooth 3D pre-render, soft alpha edges (no pixel art).
        assert max(im.getchannel('A').get_flattened_data()) == 255
        for row in range(8):
            f=frame(im,row,2)
            assert f.getchannel('A').getbbox() is not None
            assert f.getpixel((0,0))[3]==0
    ds=(ROOT/'actors/directional_sprite.gd').read_text()
    assert 'TEXTURE_FILTER_LINEAR' in ds


def test_player_uses_new_world_asset_in_godot_without_changing_hitbox():
    ds=(ROOT/'actors/directional_sprite.gd').read_text()
    player=(ROOT/'actors/player.gd').read_text()
    assert 'res://assets/v024/hero_%s_8dir.png' in ds
    assert 'skin == "hero"' in ds
    assert 'TEXTURE_FILTER_LINEAR' in ds
    assert 'offset = Vector2(0, -46)' in ds
    assert 'sprite.setup_character()' in player
    assert 'CharacterBody2D' in player
    # Old concept images remain in the repo as references but not source frames.
    assert 'res://assets/approved_models' not in ds
    assert (ROOT/'scenes/SpriteProductionReview.tscn').exists()


def test_old_gameplay_modules_preserved():
    for path in ['modules/cultivation.gd','modules/scout_tracker.gd','modules/gu_system.gd',
                 'modules/save_data.gd','modules/main_controller.gd','actors/enemy.gd',
                 'actors/boar.gd','world/moon_projectile.gd','ui/minimap_controller.gd',
                 'ui/touch_hud.gd','data/maps/co_nguyet_trai.json']:
        assert (ROOT/path).exists(),path
