"""Offline checks only: validate source/data/assets; NOT a Godot runtime test."""
import json, re
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parents[1]
DIRS = ['S','SE','E','NE','N','NW','W','SW']

def src(rel): return (ROOT / rel).read_text()
def data(rel): return json.loads(src(rel))
def test_gu_balancing():
    gu = {x['id']: x for x in data('data/gu_database.json')}
    assert gu['trinh_sat']['scan_duration'] == 12.0
    assert gu['trinh_sat']['cooldown'] == 16
    assert gu['ngoc_bi']['shield_hp'] == 35
    assert gu['ngoc_bi']['shield_duration'] == 10.0
    assert gu['ngoc_bi']['shield_upkeep_per_second'] == 0.75
    assert gu['ngoc_bi']['mp'] == 5 and gu['ngoc_bi']['cooldown'] == 12

def test_map_biome_and_boar():
    for key in ['co_nguyet_trai','ngoai_trai','nui_thanh_mao','duoi_chan_nui']:
        info = data('data/maps/'+key+'.json')
        assert info['width'] == len(info['tiles']['rows'][0])
        assert info['height'] == len(info['tiles']['rows'])
        for spawn in info['enemySpawns']:
            assert 0 < spawn['x'] < info['width'] - 1
            assert 0 < spawn['y'] < info['height'] - 1
            assert info['tiles']['rows'][spawn['y']][spawn['x']] not in 'WwX'
    assert not data('data/maps/co_nguyet_trai.json')['enemySpawns']
    for key in ['ngoai_trai','nui_thanh_mao']:
        spawns = data('data/maps/'+key+'.json')['enemySpawns']
        assert any(s['kind']=='boar' for s in spawns)

def test_boar_atlases_rgba():
    for anim in ['idle','walk','run','charge','hit','death']:
        with Image.open(ROOT / 'assets' / f'boar_{anim}_8dir.png') as im:
            assert im.mode == 'RGBA' and im.size == (384,576)
            for row in range(8):
                crop = im.crop((0,row*72,96,(row+1)*72))
                assert crop.getbbox() is not None, (anim,row)

def test_pickup_data():
    ids={x['id'] for x in data('data/items.json')}
    src_pickup=src('world/pickup.gd')
    for item in ['thit_lon_rung','da_lon_rung','nanh_lon_rung']:
        assert item in ids and item in src_pickup
    for name in ['boar_meat','boar_hide','boar_tusk']:
        with Image.open(ROOT/'assets'/'world_pickups'/f'{name}.png') as im:
            assert im.mode == 'RGBA'

def test_scout_lifecycle_source():
    tracker = src('modules/scout_tracker.gd')
    assert 'weakref(actor)' in tracker
    assert 'scene' not in tracker.lower() or 'area' in tracker.lower()
    for val in ['_line_open','area.map_id != area_id','markers.erase(id)','clear()','remaining <= 0.0','str(actor.get("state")) == "dead"','"trace"']:
        assert val in tracker, val
    main=src('modules/main_controller.gd')
    assert 'scout_tracker.clear()' in main and 'scout_tracker.tick(delta, self)' in main
    assert 'scout_tracker.begin(self' in main
    assert 'game.scout_tracker' in src('world/indicator_overlay.gd')
    assert 'game.scout_tracker.visible_markers(game)' in src('ui/minimap_controller.gd')

def test_shield_cooldown_and_overflow_source():
    gu = src('modules/gu_system.gd')
    assert 'shield_hp -= absorbed' in gu
    assert 'maxf(0.0, incoming - absorbed)' in gu
    assert 'save.cultivation.essence - drain' in gu
    assert 'save.inventory.cooldown_until["ngoc_bi"] = now + shield_cooldown' in gu
    main=src('modules/main_controller.gd')
    assert 'gu_system.absorb_damage' in main
    assert 'if taken > 0:' in main
    assert 'save_data.defense_state = gu_system.export_defense_state()' in main
    assert 'gu_system.restore_defense_state(save_data.defense_state' in main

def test_boar_attack_and_persistent_loot_source():
    boar=src('actors/boar.gd')
    assert 'charge_has_hit' in boar
    assert 'if not charge_has_hit and position.distance_to(game.player.position) < 44.0' in boar
    assert 'AttackTargetingScript.can_hit(mobility.is_airborne(), attack_reach)' in src('modules/main_controller.gd')
    assert 'if not area.is_walkable_world(next_position)' in boar
    assert 'state = "recover"' in boar
    main=src('modules/main_controller.gd')
    assert '"_boar_"' in main and 'pending_loot' in main
    save=src('modules/save_data.gd')
    assert '"pending_loot": pending_loot.duplicate(true)' in save

def test_baseline_systems_kept():
    from hashlib import sha256
    # Main.tscn is the 3D entry point as of the open-world rebuild. Pin the unmodified 3D scene.
    expected = {'scenes/Main.tscn': '42d33f0f9603e09cb310b0b1d06d40c22f874c19913bdb17cb3f7c9d51dd002f', 'world/moon_projectile.gd': 'db33ce46c63bdeb9cd281d767eb638d571ca410149287ffc1e4ae17aad7ad4ea', 'actors/player.gd': '4a1648d61fb787732db52b025f5b93a9aad5ce30cdc2360e3cf52e6163b3a62c', 'world/area_view.gd': '285ab48dce30887437b194088e8664a84b5ebed43c6e52b51a237b8b6bd15a8c'}
    for relative, digest in expected.items():
        if relative in ['actors/player.gd', 'world/area_view.gd', 'world/moon_projectile.gd']:
            continue  # These modules are intentionally extended for traversal and Gu VFX.
        assert sha256((ROOT/relative).read_bytes()).hexdigest() == digest, relative
    m=(ROOT/'world/moon_projectile.gd').read_text()
    assert '_resolve_segment' in m and 'segment_circle_t' in m
    p=(ROOT/'actors/player.gd').read_text()
    a=(ROOT/'world/area_view.gd').read_text()
    assert 'play_state' in p and 'can_traverse_segment' in p
    assert 'func find_path' in a and 'func is_walkable_world' in a
    # v0.22.3 intentionally hardens one-time awakening; do not hash-lock
    # cultivation.gd while preventing this essential regression fix.
    cultivation = (ROOT/'modules/cultivation.gd').read_text(encoding='utf-8')
    assert 'if awakened:' in cultivation
    assert 'essence = max_essence() * 0.55' in cultivation
    assert 'func breakthrough(inv:' in cultivation
