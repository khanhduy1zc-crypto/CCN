"""Static/source-level regression tests; runtime needs Godot --headless or F5.
These tests are independent of mock game scenes and never touch save files.
"""
from pathlib import Path
import json, re
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]

def source(rel):
    return (ROOT/rel).read_text('utf-8')

def test_fire_projectile_preload_and_indentation():
    fire = source('world/fire_projectile.gd')
    assert 'extends "res://world/moon_projectile.gd"' in fire
    assert 'class_name FireProjectile0231' in fire
    assert 'super.configure(main, start, facing, power)' in fire
    for line in fire.splitlines():
        if line.strip() and line.startswith('\t'):
            assert len(line)-len(line.lstrip('\t')) <= 2, repr(line)
        assert not re.match(r'^ +\S', line), repr(line)
    for match in re.findall(r'preload\("res://([^"]+)"\)', source('modules/main_controller.gd')):
        assert (ROOT/match).is_file(),match

def test_old_systems_preserved():
    for file in ['world/moon_projectile.gd','modules/cultivation.gd',
                 'modules/scout_tracker.gd','ui/minimap_controller.gd',
                 'modules/inventory.gd','modules/save_data.gd',
                 'world/indicator_overlay.gd']:
        assert (ROOT/file).is_file()
    for area in ['co_nguyet_trai','ngoai_trai','nui_thanh_mao','duoi_chan_nui']:
        assert (ROOT/f'data/maps/{area}.json').is_file()

def test_sustained_flight_costs_and_control():
    data={v['id']:v for v in json.loads(source('data/gu_database.json'))}
    sword,wing=data['kiem_don'],data['canh_duc']
    assert sword['implemented'] and wing['implemented']
    assert sword['flight_upkeep']>wing['flight_upkeep']>0
    assert 'flight_duration' not in sword and 'flight_duration' not in wing
    assert sword['mp']>0 and wing['mp']>0
    controller=source('modules/mobility_controller.gd')
    for word in ['func end(', 'func is_airborne()', 'func gu_id()', 'flight_upkeep * maxf(0.0, delta)', 'essence_exhausted','safe_ground']:
        assert word in controller
    assert 'remaining -= delta' not in controller and 'end("expired"' not in controller
    main=source('modules/main_controller.gd')
    assert 'mobility.gu_id() == gu_id' in main
    assert 'mobility.end("manual", area, player.position)' in main
    assert 'mobility.launch' in main

def test_flight_hit_targeting():
    target=source('world/attack_targeting.gd')
    assert 'attack_reach == "both"' in target
    assert 'return attack_reach == "air"' in target
    main=source('modules/main_controller.gd')
    assert 'func damage_player(amount: int, attack_reach: String = "ground")' in main
    assert 'AttackTargetingScript.can_hit(mobility.is_airborne(), attack_reach)' in main
    wolf=source('actors/enemy.gd'); boar=source('actors/boar.gd')
    assert 'game.damage_player(10, "both")' in wolf
    assert 'game.damage_player(CHARGE_DAMAGE)' in boar
    assert 'not game.mobility.active()' not in boar

def test_sprite_rework_native_rgba_and_preserves_direction_rows():
    species_states = {
        'hero':['idle','walk','run','punch','kick','cast','hit','death','ride_idle','ride_move'],
        'wolf':['idle','walk','run','attack','hit','death'],
        'boar':['idle','walk','run','charge','attack','hit','death'],
        'npc_elder':['idle','walk']
    }
    for species,states in species_states.items():
        for state in states:
            image=Image.open(ROOT/'assets/production'/f'{species}_{state}_8dir.png')
            assert image.mode=='RGBA'
            assert image.size == ((384,768) if species.startswith(('hero','npc_')) else (768,768))
            assert image.getpixel((0,0))[3]==0
    assert (ROOT/'tools/art_rework_0232.py').is_file()
    assert (ROOT/'assets/production_v0231_backup/hero_idle_8dir.png').is_file()

def test_project_renderer_nearest():
    src=source('project.godot')
    assert 'textures/default_filters/texture_filter=0' in src
    assert 'run/main_scene="res://scenes/Main.tscn"' in src
