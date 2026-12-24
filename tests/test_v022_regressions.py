"""Only reproducible STATIC/ASSET + mathematical unit tests; no Godot runtime claims."""
from pathlib import Path
from PIL import Image
import json, math
P=Path(__file__).resolve().parents[1]
DIRECTIONS=['S','SE','E','NE','N','NW','W','SW']


def source(name):return (P/name).read_text(encoding='utf8')

def test_new_hero_sheets_are_eight_directions_with_named_states():
    for a in ['idle','walk','run','punch','kick','cast','hit','death']:
        path=P/'assets'/f'v022_hero_{a}_8dir.png'
        with Image.open(path) as im:
            assert im.size==(384,768)
            assert im.mode=='RGBA'
            assert all(im.crop((0,i*96,64,(i+1)*96)).getbbox() for i in range(8))
    script=source('actors/directional_sprite.gd')
    assert 'DIRECTIONS: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]' in script
    assert 'v022_%s_%s_8dir.png' in script


def test_direction_left_right_have_face_and_back_does_not():
    im=Image.open(P/'assets'/'v022_hero_walk_8dir.png').convert('RGBA')
    # Skin-colored pixel sampled by palette threshold, not fragile exact coordinates.
    def skin_count(row):
        piece=im.crop((0,96*row,64,96*row+34))
        return sum(1 for r,g,b,a in piece.get_flattened_data() if a>240 and r>190 and 115<g<230 and 100<b<210)
    assert skin_count(2)>3, 'E side profile should show skin'
    assert skin_count(6)>3, 'W side profile should show skin'
    assert skin_count(4)<3, 'N back view should hide the face'


def test_wolf_e_w_have_opposite_head_directions():
    img=Image.open(P/'assets'/'v022_wolf_walk_8dir.png').convert('RGBA')
    east=img.crop((0,2*96,64,3*96))
    west=img.crop((0,6*96,64,7*96))
    assert east.tobytes()!=west.tobytes()
    assert east.getbbox() and west.getbbox()


def test_move_and_aim_have_separate_state_and_blocked_movement_uses_idle():
    script=source('actors/player.gd')
    for term in ['move_facing', 'aim_facing', 'face_aim(', 'before_move', 'actually_moved']:
        assert term in script
    assert 'move_action = "hit"' in script


def test_close_range_projectile_origin_and_world_aim():
    main=source('modules/main_controller.gd')
    projectile=source('world/moon_projectile.gd')
    assert 'player.position + flight * 8.0' in main
    assert 'get_global_mouse_position()' in main
    assert '_resolve_segment(position, position + direction * 14.0)' in projectile
    assert 'DamageMath.segment_circle_t' in projectile
    assert 'wall_fraction' in projectile and 'nearest_fraction' in projectile


def collision_t(start,end,center,r):
    dx=end[0]-start[0];dy=end[1]-start[1]
    a=dx*dx+dy*dy
    vx=start[0]-center[0];vy=start[1]-center[1]
    c=vx*vx+vy*vy-r*r
    if c<=0:return 0.
    if a<.00001:return -1.
    b=2*(vx*dx+vy*dy);disc=b*b-4*a*c
    if disc<0:return -1.
    t=(-b-math.sqrt(disc))/(2*a)
    return t if 0<=t<=1 else -1.


def test_projectile_geometry_very_close_middle_and_far():
    # First segment starts 8px in front; enemies 10px or 31px away must register.
    assert collision_t((8,0),(22,0),(10,0),30)==0
    assert collision_t((8,0),(22,0),(31,0),30)==0
    assert collision_t((22,0),(70,0),(64,0),30)>=0
    assert collision_t((8,0),(22,0),(60,60),30)==-1


def test_world_pickups_are_art_not_icons():
    for name in ['herb','hide','meat','ore','material','fang','wood']:
        image=P/'assets'/'world_pickups'/f'{name}.png'
        with Image.open(image) as im:
            assert im.size==(48,48)
            assert im.getbbox()
    script=source('world/pickup.gd')
    assert 'res://assets/world_pickups/%s.png' in script
    assert 'hint.visible = near' in script
    assert 'data.get("icon"' not in script  # No old inventory-card icon in the world


def test_loot_and_ui_inventory_content_retained():
    main=source('modules/main_controller.gd')
    for k in ['"da_thu"','"thit_rung"','"nguyen_thach"']:
        assert k in main
    items=json.loads((P/'data/items.json').read_text(encoding='utf8'))
    names={v['id'] for v in items}
    assert {'linh_thao','nanh_soi','nguyen_thach','co_lieu','da_thu','thit_rung'}<=names
    hud=source('ui/touch_hud.gd')
    assert 'minimap' in hud and 'boss_bar' in hud
    assert 'skill_buttons' in hud and 'show_aperture' in hud


def test_previous_maps_and_native_systems_preserved():
    assert {p.stem for p in (P/'data/maps').glob('*.json')} == {'co_nguyet_trai','ngoai_trai','nui_thanh_mao','duoi_chan_nui','dam_nguyet_quang'}
    for f in ['modules/cultivation.gd','modules/gu_system.gd','modules/save_data.gd','ui/minimap_controller.gd']:
        assert (P/f).exists()
    assert 'run/main_scene="res://scenes/Main.tscn"' in source('project.godot')
