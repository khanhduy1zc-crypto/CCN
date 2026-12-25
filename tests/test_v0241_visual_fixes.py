"""v0.24.1 structural art regressions. Run: python -m pytest tests/test_v0241_visual_fixes.py -q"""
from pathlib import Path
from PIL import Image,ImageChops
import json
ROOT=Path(__file__).resolve().parents[1]
NPC=ROOT/'assets/v024'
TERRAIN=ROOT/'assets/terrain_v0241'

def test_npc_body_not_cut_away():
    for role in ['elder','villager','female','smith','waiter','guard','merchant','cultivator']:
        with Image.open(NPC/f'npc_{role}_walk_8dir.png').convert('RGBA') as im:
            assert im.size==(384,768)
            for row in range(8):
                tile=im.crop((0,row*96,64,(row+1)*96)).getchannel('A')
                box=tile.getbbox()
                assert box is not None and box[1]<26 and box[3]>80,(role,row,box)

def test_npc_unavailable_ne_identified_not_misreported_as_authored():
    sheet=json.loads((ROOT/'docs/SPRITE_MANIFEST_V024.json').read_text())
    assert sheet['npc_master_pose_rows']==7
    assert 'temporarily' in sheet['npc_missing_direction']
    # Actors v2 renders a true NE row; it must differ from E and N.
    assert ImageChops.difference(Image.open(NPC/'npc_elder_idle_8dir.png').crop((0,2*96,64,3*96)),Image.open(NPC/'npc_elder_idle_8dir.png').crop((0,3*96,64,4*96))).getbbox() is not None

def test_terrain_no_black_checkerboard_edges():
    assert len(list(TERRAIN.glob('*.png')))==72
    for p in TERRAIN.glob('*.png'):
        with Image.open(p).convert('RGBA') as im:
            assert im.size==(84,48)
            assert im.getpixel((42,24))[3]==255
            assert im.getpixel((0,0))[3]==0
            # no near-black border painted as grid
            for pos in [(10,24),(74,24),(42,3),(42,44)]:
                pixel=im.getpixel(pos)
                if pixel[3]: assert min(pixel[:3])>22,(p,pos,pixel)

def test_terrain_map_collision_data_unchanged():
    area=(ROOT/'world/area_view.gd').read_text()
    assert 'terrain_kind(cell)' in area
    assert 'can_traverse_segment' in area and 'terrain_fill_color' in area
    assert 'terrain_v0241' in area

def test_sword_wings_have_directional_anchors():
    content=(ROOT/'actors/mobility_visual.gd').read_text()
    assert 'SWORD_FOOT_OFFSETS' in content and 'WING_BACK_OFFSETS' in content
    assert 'var offsets: Dictionary = SWORD_FOOT_OFFSETS if rig_mode == "sword" else WING_BACK_OFFSETS' in content
    assert 'visual.offset = pos' in content
    assert 'front_visual.offset = pos' in content
    assert 'show_behind_parent = true' in content
    assert 'sprite.offset = Vector2(0, -42) if travel_mode == "sword"' in (ROOT/'actors/player.gd').read_text()
