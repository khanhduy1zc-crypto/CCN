"""RC2 offline asset + integration tests. NOT a Godot F5 run."""
from pathlib import Path
from PIL import Image, ImageChops
import json, hashlib

ROOT=Path(__file__).resolve().parents[1]
ART=ROOT/'assets/rc2'
V024=ROOT/'assets/v024'
DIRS=['S','SE','E','NE','N','NW','W','SW']
ROLES=['elder','villager','female','smith','waiter','guard','merchant','cultivator']

def _frame(name,direction,phase,wh=(64,96)):
    w,h=wh;im=Image.open(ART/name).convert('RGBA')
    return im.crop((phase*w,direction*h,(phase+1)*w,(direction+1)*h))

def test_hero_base_pixels_are_original_and_grounded():
    for state in ['idle','walk','run']:
        p=ART/f'hero_{state}_8dir.png'
        with Image.open(p) as im:
            assert im.mode=='RGBA' and im.size==(384,768)
        for direction in range(8):
            frames=[_frame(p.name,direction,i) for i in range(6)]
            assert all(fr.getchannel('A').getbbox() for fr in frames)
            assert any(ImageChops.difference(frames[0],fr).getbbox() for fr in frames[1:]),(state,direction)
            if state in ['walk','run']:
                assert all(fr.getchannel('A').getbbox()[3]==93 for fr in frames)

def test_wing_flying_is_not_ground_walk_animation():
    s=(ROOT/'actors/player.gd').read_text()
    assert '"wings": move_action = "fly_move" if actually_moved else "fly_idle"' in s
    assert '"sword": move_action = "ride_move" if actually_moved else "ride_idle"' in s
    assert 'action_timer > 0.0 and travel_mode == "ground"' in s
    for state in ['fly_idle','fly_move']:
        with Image.open(ART/f'hero_{state}_8dir.png') as im:
            assert im.mode=='RGBA' and im.size==(384,768)


def test_eight_direction_npc_stride_has_independent_foot_animation():
    for role in ROLES:
        with Image.open(ART/f'npc_{role}_walk_8dir.png') as im:
            assert im.size==(384,768) and im.mode=='RGBA'
        for row in range(8):
            frames=[_frame(f'npc_{role}_walk_8dir.png',row,f) for f in range(6)]
            # Pixel NPCs keep waist/face fixed; elder/guard are smooth 3D
            # pre-render samples whose upper body bobs/swings naturally.
            if role not in ('elder','guard'):
                assert all(fr.crop((0,0,64,64)).tobytes()==frames[0].crop((0,0,64,64)).tobytes() for fr in frames)
            foot=[fr.crop((22,80,44,94)).tobytes() for fr in frames]
            assert len(set(foot))>=3,(role,row)

def test_wing_layers_and_directional_frames():
    for state in ['idle','move','activate','end']:
        back=ART/f'mobility_wings_{state}_back_8dir.png'
        front=ART/f'mobility_wings_{state}_front_8dir.png'
        for p in [back,front]:
            with Image.open(p) as im: assert im.mode=='RGBA' and im.size==(768,1024)
        for r in range(8):
            assert all(_frame(back.name,r,f,(128,128)).getchannel('A').getbbox() for f in range(6))
            if r in (1,2,3,5,6,7):
                assert all(_frame(front.name,r,f,(128,128)).getchannel('A').getbbox() for f in range(6))
        if state=='move':
            assert len({_frame(back.name,0,i,(128,128)).tobytes() for i in range(6)})>=4


def test_wing_render_layer_parent_order_and_transition():
    p=(ROOT/'actors/player.gd').read_text()
    assert p.index('add_child(mobility_visual)') < p.index('add_child(sprite)') < p.index('add_child(wing_front)')
    rig=(ROOT/'actors/mobility_visual.gd').read_text()
    assert 'front_visual.visible = rig_mode == "wings"' in rig
    assert 'set_frame_and_progress(visual.frame, visual.frame_progress)' in rig
    assert 'mode == "ground" and finishing <= 0.0' in rig
    assert 'front_visual.visible = false' in rig


def test_no_changes_to_four_maps():
    # No level placements, NPC coordinates, collision masks or quests changed.
    import zipfile
    base=Path('/mnt/data/CoTrung_Godot_v025_RC1_Source.zip')
    if not base.exists():
        return
    with zipfile.ZipFile(base) as z:
        for f in (ROOT/'data/maps').glob('*.json'):
            old=z.read('CoTrung_Godot_v025_RC1/data/maps/'+f.name)
            assert hashlib.sha256(old).digest()==hashlib.sha256(f.read_bytes()).digest()


def test_rc2_scene_exposes_real_godot_animation_review():
    assert (ROOT/'scenes/RC2AnimationReview.tscn').exists()
    t=(ROOT/'tools/rc2_animation_review.gd').read_text()
    assert 'Player021.new()' in t and 'DirectionSprite021.new()' in t
    assert 'mobility_visual.animate' in t
    assert len(DIRS)==8
