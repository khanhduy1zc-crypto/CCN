"""Static/contract tests. DO NOT claim these execute Godot runtime, animation or mouse input."""
from pathlib import Path
import json
import math

ROOT=Path(__file__).resolve().parents[1]

def src(relative):
    return (ROOT/relative).read_text(encoding='utf-8')


def test_direction_contract_all_eight_compass_vectors():
    directions=[
        (0,1,'S'),(1,1,'SE'),(1,0,'E'),(1,-1,'NE'),
        (0,-1,'N'),(-1,-1,'NW'),(-1,0,'W'),(-1,1,'SW')]
    angle_order=['E','SE','S','SW','W','NW','N','NE']
    for x,y,wanted in directions:
        angle=math.degrees(math.atan2(y,x))
        sector=math.floor((angle+22.5)/45)%8
        assert angle_order[sector]==wanted
    gd=src('actors/direction_resolver.gd')
    assert 'ANGLE_ORDER' in gd and 'wrapi(' in gd and 'value.angle()' in gd
    sprite=src('actors/directional_sprite.gd')
    assert 'DirectionResolver0212.resolve' in sprite
    assert 'setup_character' in sprite and 'setup_npc' in sprite and 'setup_wolf' in sprite


def test_move_and_aim_are_separate():
    p=src('actors/player.gd')
    assert all(s in p for s in ['move_facing','aim_facing','aim_lock','face_aim','move_input','running'])
    assert 'move_facing = input_dir.normalized()' in p
    assert 'facing = aim_facing' in p
    assert 'facing = move_facing' in p
    assert 'move_action = "run"' in p
    assert '"run"' in src('actors/directional_sprite.gd')


def test_mouse_aim_is_world_space_projectile_sweep():
    main=src('modules/main_controller.gd')
    aim=src('modules/skill_aiming.gd')
    projectile=src('world/moon_projectile.gd')
    assert 'get_global_mouse_position()' in main
    assert 'player.face_aim(flight)' in main
    assert 'SkillAiming0212.from_target(' in main
    assert 'delta.normalized()' in aim
    assert 'test_point' in projectile and 'area.is_walkable_world(test_point)' in projectile
    assert 'enemy.take_hit(damage)' in projectile


def test_labels_from_json_are_attached_to_npcs_and_buildings():
    npc=src('actors/npc.gd')
    main=src('modules/main_controller.gd')
    label=src('actors/name_display.gd')
    assert 'name_display.configure(npc_info, game)' in npc
    assert 'sign.configure(building_data, self, true)' in main
    assert 'data.get("name", data.get("label"' in label
    for file in (ROOT/'data/maps').glob('*.json'):
        mapdata=json.loads(file.read_text(encoding='utf8'))
        for x in mapdata['objects']['npcs']:
            assert x['name'], (file,x)
        for x in mapdata['objects']['buildings']:
            if x.get('interact'):
                assert x.get('label'), (file,x)


def test_minimap_has_data_and_live_player_markers():
    mapcode=src('ui/minimap_controller.gd')
    hud=src('ui/touch_hud.gd')
    for key in ('world.tile_char(', 'world_tile(game.player.position)', 'objects.get("buildings"',
                'game.active_npcs', 'ImageTexture.create_from_image', 'queue_redraw()'):
        assert key in mapcode,key
    assert 'minimap = MiniMapController0212.new()' in hud
    assert 'minimap.setup(game)' in hud


def test_hud_retains_gameplay_and_new_visual_layers():
    hud=src('ui/touch_hud.gd')
    for identifier in ('show_inventory','show_aperture','show_dialog','set_mode','_on_skill_pressed','boss_label',
                       'hp_bar','essence_bar','bottom_panel','header_panel','zone_panel','minimap'):
        assert identifier in hud
    main=src('modules/main_controller.gd')
    for identifier in ('save_now','_check_area_exit','use_gu','apply_dialog_choice','try_breakthrough',
                       'damage_player','get_active_boss'):
        assert identifier in main


def test_four_json_maps_and_save_format_unchanged():
    assert len(list((ROOT/'data/maps').glob('*.json')))==4
    save=src('modules/save_data.gd')
    assert 'user://co_trung_v021.json' in save
    assert '"save_version": 21' in save
    assert 'area_positions' in save and 'loadout' in src('modules/inventory.gd')
