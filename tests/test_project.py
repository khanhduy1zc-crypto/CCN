"""Static/data audit ONLY. This suite does NOT execute Godot or verify native gameplay."""
from pathlib import Path
import json,re
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]
MAPS=ROOT/'data'/'maps'
GDS=list(ROOT.rglob('*.gd'))


def test_five_maps():
    expected={'co_nguyet_trai','ngoai_trai','nui_thanh_mao','duoi_chan_nui','dam_nguyet_quang'}
    actual={x.stem for x in MAPS.glob('*.json')}
    assert actual==expected
    for area_id in expected:
        data=json.loads((MAPS/f'{area_id}.json').read_text(encoding='utf8'))
        assert data['id']==area_id
        assert len(data['tiles']['rows'])==data['height']
        assert all(len(row)==data['width'] for row in data['tiles']['rows'])
        assert len(data['tiles']['legend'])>=8
        assert data['width']>40 and data['height']>40
        for point in data['spawns'].values():
            x,y=point
            assert 0<=x<data['width'] and 0<=y<data['height']
        for edge,portal in data['exits'].items():
            assert portal['to'] in expected
            dst=json.loads((MAPS/(portal['to']+'.json')).read_text(encoding='utf8'))
            assert 'from_'+portal['entry'] in dst['spawns'],(area_id,edge)
        for enemy in data['enemySpawns']:
            assert enemy['kind'] in ('wolf','boss','boar','crazy_wolf')  # v0.22.1 introduced wild boars
            assert int(enemy['hp'])>0
    safe=json.loads((MAPS/'co_nguyet_trai.json').read_text(encoding='utf8'))
    assert not safe['enemySpawns']
    mountain=json.loads((MAPS/'nui_thanh_mao.json').read_text(encoding='utf8'))
    assert sum(1 for m in mountain['enemySpawns'] if m['kind']=='boss' and m['hp']==200)==1


def test_pngs():
    pngs=list((ROOT/'assets').glob('*.png'))
    assert len(pngs)>=65, len(pngs)
    for png in pngs:
        with Image.open(png) as im:
            im.verify()
    for file in ['hero_idle_8dir.png','hero_walk_8dir.png','hero_punch_8dir.png','hero_kick_8dir.png','hero_cast_8dir.png','wolf_8dir.png']:
        with Image.open(ROOT/'assets'/file) as im:
            assert im.size==(384,768)


def test_gu_data():
    catalog=json.loads((ROOT/'data'/'gu_database.json').read_text(encoding='utf8'))
    originals=json.loads((ROOT/'data'/'gu_v020.json').read_text(encoding='utf8'))
    assert {v['id'] for v in originals}.issubset({v['id'] for v in catalog})
    assert {'kiem_don','canh_duc'}.issubset({v['id'] for v in catalog})
    required={'id','name','rank','kind','description','icon','mp','cooldown','effect_key','implemented'}
    assert all(required<=set(v) for v in catalog)
    assert sum(x['implemented'] for x in catalog)>=5
    for entry in catalog:
        assert (ROOT/entry['icon'].removeprefix('res://')).exists()
        if not entry['implemented']:
            assert entry['effect_key']=='not_implemented'
        assert entry['rank']<=3 or not entry['implemented']
    ids={x['id'] for x in catalog if x['implemented']}
    assert {'nguyet_quang','trinh_sat','anh_bo','ngoc_bi'}<=ids


def test_script_links():
    scripts={p.relative_to(ROOT).as_posix():p.read_text(encoding='utf8') for p in GDS}
    assert len(scripts)>=12
    resources=(ROOT/'scenes'/'Main.tscn').read_text(encoding='utf8')+'\n'+"\n".join(scripts.values())
    for res in re.findall(r'res://([\w\-./]+\.(?:gd|png|tscn|json))',resources):
        assert (ROOT/res).exists(),res
    for filename in ['modules/inventory.gd','modules/cultivation.gd','modules/save_data.gd','modules/gu_system.gd','modules/main_controller.gd','actors/player.gd','actors/npc.gd','actors/enemy.gd','world/area_view.gd','ui/touch_hud.gd']:
        assert filename in scripts
    assert 'save_game' in scripts['modules/save_data.gd']
    assert 'load_game' in scripts['modules/save_data.gd']
    assert 'start_absorption' in scripts['modules/cultivation.gd']
    assert 'breakthrough' in scripts['modules/cultivation.gd']
    assert 'get_id_path' in scripts['world/area_view.gd']
    assert 'AStarGrid2D' in scripts['world/area_view.gd']


def test_area_scenes_and_map_access():
    import collections
    for path in MAPS.glob('*.json'):
        data=json.loads(path.read_text(encoding='utf8'))
        scene=ROOT/'scenes'/'areas'/(path.stem+'.tscn')
        assert scene.exists()
        assert f'initial_area_id = "{path.stem}"' in scene.read_text(encoding='utf8')
        w,h=data['width'],data['height']
        rows=data['tiles']['rows']
        buildings=data['objects']['buildings']
        decorations=data['objects']['decorations']
        def walkable(x,y):
            if not (0<=x<w and 0<=y<h) or rows[y][x] in 'WwX':return False
            if any((x-v['x'])**2+(y-v['y'])**2<2.3 for v in buildings):return False
            if any((x-v['x'])**2+(y-v['y'])**2<.65 for v in decorations):return False
            return True
        start=tuple(data['spawns']['start'])
        assert walkable(*start)
        seen={start};todo=collections.deque([start])
        while todo:
            x,y=todo.popleft()
            for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)]:
                cell=x+dx,y+dy
                if cell not in seen and walkable(*cell):
                    seen.add(cell);todo.append(cell)
        assert len(seen)>0.65*w*h,(path,len(seen))
        for exit_id in data['exits']:
            reached = any((x<=1 if exit_id=='west' else x>=w-2 if exit_id=='east' else y<=1 if exit_id=='north' else y>=h-2) for x,y in seen)
            assert reached,(path,exit_id)
        for npc in data['objects']['npcs']:
            x,y=npc['x'],npc['y']
            assert any((xx-x)**2+(yy-y)**2<=16 for xx,yy in seen),(path,npc['name'])


def test_scene_and_save_schema():
    project=(ROOT/'project.godot').read_text(encoding='utf8')
    scene=(ROOT/'scenes'/'Main.tscn').read_text(encoding='utf8')
    assert 'run/main_scene="res://scenes/Main.tscn"' in project
    assert '[node name="Camera" type="Camera2D"' in scene
    assert '[node name="ActorsAndObjects" type="Node2D"' in scene
    data=(ROOT/'modules'/'save_data.gd').read_text(encoding='utf8')
    for field in ['"area_positions"','"hp"','"inventory"','"cultivation"','"quest_progress"','"collected"','"defeated"','"control_mode"']:
        assert field in data


def test_assets_not_final_art():
    doc=(ROOT/'docs'/'STATUS_V021.md').read_text(encoding='utf8')
    assert 'PLACEHOLDER' in doc and 'CHƯA KIỂM THỬ GODOT' in doc

if __name__=='__main__':
    import pytest
    raise SystemExit(pytest.main([__file__,'-q']))
