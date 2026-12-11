from pathlib import Path
import json
from PIL import Image, ImageChops

ROOT=Path(__file__).resolve().parents[1]
ART=ROOT/'assets'/'v024'

def source(path):
    return (ROOT/path).read_text(encoding='utf8')

def test_runtime_uses_only_v024_world_actor_atlases():
    directional=source('actors/directional_sprite.gd')
    mobility=source('actors/mobility_visual.gd')
    assert 'res://assets/v024/' in directional
    assert 'res://assets/production/' not in directional
    assert 'res://assets/v024/mobility_' in mobility
    assert 'show_behind_parent = true' in mobility
    assert 'visual.z_index = -1' not in mobility
    player=source('actors/player.gd')
    assert player.index('mobility_visual = MobilityVisual023.new()') < player.index('sprite = DirectionSprite021.new()')

def test_complete_actor_animation_contract():
    hero=['idle','walk','run','punch','kick','cast','hit','death','ride_idle','ride_move']
    npc=['idle','walk','run','attack','cast','hit','death']
    beasts={
      'wolf':['idle','walk','run','attack','hit','death'],
      'wolf_crazy':['idle','walk','run','attack','hit','death'],
      'wolf_king':['idle','walk','run','attack','hit','death'],
      'boar':['idle','walk','run','charge','attack','hit','death']}
    files=[*(ART/f'hero_{s}_8dir.png' for s in hero)]
    for role in ['elder','villager','female','smith','waiter','guard','merchant','cultivator']:
        files.extend(ART/f'npc_{role}_{s}_8dir.png' for s in npc)
    for beast,states in beasts.items():
        files.extend(ART/f'{beast}_{s}_8dir.png' for s in states)
    for f in files:
        assert f.is_file(),f
        with Image.open(f) as im:
            expected=(384,768) if f.name.startswith(('hero_','npc_')) else (768,768)
            assert im.size==expected,(f,im.size)
            assert im.mode=='RGBA' and im.getchannel('A').getbbox()
            for row in range(8):
                assert im.getchannel('A').crop((0,row*96,im.width,(row+1)*96)).getbbox(),(f,row)

def test_direction_rows_and_frames_are_not_one_repeated_placeholder():
    for name,fw in [('hero_walk_8dir.png',64),('wolf_walk_8dir.png',128),('boar_walk_8dir.png',128)]:
        with Image.open(ART/name).convert('RGBA') as im:
            frames=[im.crop((i*fw,row*96,(i+1)*fw,(row+1)*96)) for row in range(8) for i in range(6)]
            hashes={hashlib_sha(x) for x in frames}
            assert len(hashes)>=28,(name,len(hashes))

def hashlib_sha(im):
    import hashlib
    return hashlib.sha256(im.tobytes()).hexdigest()

def test_mobility_visible_large_layer_and_sustained_rules():
    for mode in ['sword','wings']:
        for state in ['idle','move','activate','end']:
            p=ART/f'mobility_{mode}_{state}_8dir.png'
            with Image.open(p) as im:
                assert im.size==(768,1024) and im.getchannel('A').getbbox()
    control=source('modules/mobility_controller.gd')
    assert 'const WING_SPEED: float = 215.0' in control
    assert 'remaining -= delta' not in control
    assert 'end("expired"' not in control
    assert 'flight_upkeep * maxf(0.0, delta)' in control
    data={x['id']:x for x in json.loads(source('data/gu_database.json'))}
    assert all('flight_duration' not in data[x] for x in ['kiem_don','canh_duc'])

def test_ground_monsters_cannot_damage_high_flight():
    target=source('world/attack_targeting.gd')
    main=source('modules/main_controller.gd')
    wolf=source('actors/enemy.gd')
    boar=source('actors/boar.gd')
    assert 'if not AttackTargetingScript.can_hit(mobility.is_airborne(), attack_reach)' in main
    assert 'game.damage_player(7 if is_elite() else 5)' in wolf
    assert 'game.damage_player(CHARGE_DAMAGE)' in boar
    assert 'attack_reach == "both"' in target

def test_world_pickups_are_dedicated_transparent_sprites():
    for name in ['herb','hide','meat','fang','ore','boar_hide','boar_meat','boar_tusk','wood','material']:
        with Image.open(ROOT/'assets/world_pickups'/f'{name}.png') as im:
            assert im.size==(48,48) and im.mode=='RGBA'
            assert im.getchannel('A').getbbox()

def test_manifest_proves_separate_v024_source_pipeline():
    m=json.loads(source('docs/SPRITE_MANIFEST_V024.json'))
    assert m['version']=='0.24'
    assert 'no portrait input' in m['source']
    assert len(m['files'])==99
