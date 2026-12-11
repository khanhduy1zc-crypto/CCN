import json,re
from pathlib import Path
from PIL import Image, ImageChops
ROOT=Path(__file__).resolve().parents[1]
ART=ROOT/'assets'/'production'
DIRS=['S','SE','E','NE','N','NW','W','SW']
PEOPLE=['elder','villager','female','smith','waiter','merchant','guard','cultivator']
BEASTS=['wolf','wolf_crazy','wolf_king','boar']

def unique_rows(im,fw,fh):
    views=[]
    for row in range(8):
        crop=im.crop((fw,row*fh,2*fw,(row+1)*fh))
        views.append(crop.tobytes())
    return len(set(views))

def test_people_real_8_directions_all_seven_actions():
    for role in PEOPLE:
        for action in ['idle','walk','run','attack','cast','hit','death']:
            p=ART/f'npc_{role}_{action}_8dir.png'
            assert p.exists(),p
            with Image.open(p) as im:
                assert im.size==(384,768) and im.mode=='RGBA'
                assert unique_rows(im,64,96)==8,(role,action)
                assert im.getchannel('A').getextrema()==(0,255)

def test_beasts_actions_eight_view():
    for kind in BEASTS:
        for action in ['idle','walk','run','attack','charge','hit','death']:
            p=ART/f'{kind}_{action}_8dir.png'
            assert p.exists(),p
            with Image.open(p) as im:
                assert im.mode=='RGBA' and im.size==(768,768)
                assert unique_rows(im,128,96)==8,(kind,action)
                assert im.getchannel('A').getextrema()==(0,255)

def test_mobility_visuals_and_ride_poses():
    for mode in ['sword','wings']:
        for action in ['idle','move','activate','end']:
            with Image.open(ART/f'mobility_{mode}_{action}_8dir.png') as im:
                assert im.size==(384,768) and im.mode=='RGBA'
                assert unique_rows(im,64,96)==8
    for action in ['ride_idle','ride_move']:
        with Image.open(ART/f'hero_{action}_8dir.png') as im:
            assert im.size==(384,768) and unique_rows(im,64,96)==8

def test_world_pickup_not_inventory_icon():
    for kind in ['herb','ore','material','fang','hide','meat','wood','boar_meat','boar_hide','boar_tusk']:
        p=ROOT/'assets/world_pickups'/f'{kind}.png'
        with Image.open(p) as im:
            assert im.size==(48,48) and im.mode=='RGBA'
            assert im.getchannel('A').getextrema()==(0,255)

def test_all_world_maps_have_explicit_flags_safe_village():
    maps=list((ROOT/'data/maps').glob('*.json'))
    assert len(maps)==4
    for f in maps:
        d=json.loads(f.read_text(encoding='utf8'))
        assert 'traversal' in d
        assert d['traversal']['terrain_flags']['X']=='solid'
        assert d['traversal']['terrain_flags']['W']=='shallow_water'
        if f.stem=='co_nguyet_trai':
            assert not d['traversal']['allow_aerial']
        else:
            assert d['traversal']['allow_aerial']
    field=json.loads((ROOT/'data/maps/ngoai_trai.json').read_text(encoding='utf8'))
    assert len(field['objects']['traversal_obstacles'])>=2

def test_gu_config_and_unlock():
    gu=json.loads((ROOT/'data/gu_database.json').read_text(encoding='utf8'))
    idx={v['id']:v for v in gu}
    assert {'kiem_don','canh_duc'}<=idx.keys()
    a,b=idx['kiem_don'],idx['canh_duc']
    assert a['implemented'] and b['implemented']
    assert a['effect_key']=='sword_flight' and b['effect_key']=='wing_flight'
    assert 'flight_duration' not in a and 'flight_duration' not in b
    assert a['mp']>b['mp'] and b['flight_upkeep']>0 and a['flight_upkeep']>0
    assert a['cooldown']>0 and b['cooldown']>0
    assert a['required_rank']<=3 and b['required_rank']<=3
    assert 'buy_kiem_don' in (ROOT/'modules/main_controller.gd').read_text()

def test_controllers_and_save_linked():
    movement=(ROOT/'actors/player.gd').read_text()
    world=(ROOT/'world/area_view.gd').read_text()
    save=(ROOT/'modules/save_data.gd').read_text()
    main=(ROOT/'modules/main_controller.gd').read_text()
    assert 'mobility.launch' in main and 'mobility.update' in main
    assert 'can_traverse_segment' in movement and 'can_traverse_segment' in world
    assert 'allows_aerial' in world and 'traversal_obstacles' in world
    assert 'mobility_state' in save and 'cooldowns_remaining' in save
    assert 'mobility.serialize()' in main
    assert 'func restore' in (ROOT/'modules/mobility_controller.gd').read_text()

def test_gameplay_modules_retained():
    for s in ['modules/cultivation.gd','modules/scout_tracker.gd','modules/save_data.gd',
              'world/moon_projectile.gd','world/indicator_overlay.gd','ui/minimap_controller.gd',
              'actors/boar.gd','ui/touch_hud.gd']:
        assert (ROOT/s).is_file()
    assert (ROOT/'data/maps/co_nguyet_trai.json').is_file()

def test_no_missing_referenced_atlas():
    for role in PEOPLE:
        assert (ART/f'npc_{role}_idle_8dir.png').exists()
    for kind in BEASTS:
        assert (ART/f'{kind}_attack_8dir.png').exists()

def test_sprite_frame_changes_walk():
    for role in PEOPLE:
        im=Image.open(ART/f'npc_{role}_walk_8dir.png')
        assert ImageChops.difference(im.crop((0,0,64,96)),im.crop((64,0,128,96))).getbbox() is not None
    for kind in BEASTS:
        im=Image.open(ART/f'{kind}_walk_8dir.png')
        assert ImageChops.difference(im.crop((0,0,128,96)),im.crop((128,0,256,96))).getbbox() is not None
