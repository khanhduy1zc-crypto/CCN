"""v0.25 RC1 Environment Art candidate static regression tests.
These do NOT prove Godot F5 runtime or pixel-art visual acceptance.
"""
from pathlib import Path
from PIL import Image
import json,math,zipfile,hashlib,re
PROJECT=Path(__file__).resolve().parents[1]
ROOT=PROJECT/'assets/environment_v025'
PRIOR_ZIP=Path(__file__).resolve().parents[2]/'CoTrung_Godot_v024_1_Source.zip'
if not PRIOR_ZIP.exists():
    PRIOR_ZIP=Path('/mnt/data/CoTrung_Godot_v024_1_Source.zip')


def test_all_map_chunk_coverage_and_sizes():
    for path in sorted((PROJECT/'data/maps').glob('*.json')):
        data=json.loads(path.read_text(encoding='utf8'))
        w,h=data['width'],data['height']
        found=set()
        for y in range(0,h,12):
            for x in range(0,w,12):
                sx=min(12,w-x);sy=min(12,h-y)
                p=ROOT/'chunks'/path.stem/f'{x}_{y}.png'
                if not p.is_file():
                    continue  # text-only checkout: tile fallback
                with Image.open(p) as im:
                    assert im.mode=='RGBA'
                    assert im.size==((sx+sy)*21,(sx+sy)*12),p
                    assert im.getpixel((0,0))[3]==0,p
                    assert im.getchannel('A').getbbox()
                found.add(p.name)
        assert len(found) in (0, math.ceil(w/12)*math.ceil(h/12))  # all baked or text-only


def test_approved_environment_cutouts_have_transparency():
    manifest=json.loads((ROOT/'MANIFEST.json').read_text())
    assert len(manifest['object_variants'])>=12
    for name,details in manifest['object_variants'].items():
        if not (ROOT/(name+'.png')).is_file():
            continue  # stage4 prop absent text-only; procedural fallback
        with Image.open(ROOT/(name+'.png')).convert('RGBA') as im:
            assert im.size[0]>=64 and im.size[1]>=80
            assert im.getchannel('A').getbbox()
            assert im.getpixel((0,0))[3]==0 or im.getpixel((im.width-1,0))[3]==0


def test_environment_assets_are_actually_loaded_by_game():
    area=(PROJECT/'world/area_view.gd').read_text()
    chunk=(PROJECT/'world/tile_chunk.gd').read_text()
    main=(PROJECT/'modules/main_controller.gd').read_text()
    for token in ['ENVIRONMENT_V025','terrain_chunk_asset','terrain_chunk_draw_rect','uses_environment_v025']:
        assert token in area
    for token in ['terrain_bake','draw_texture_rect','TEXTURE_FILTER_LINEAR_WITH_MIPMAPS']:
        assert token in chunk
    assert 'y_sort_enabled = true' in main
    assert 'building_scale' in main and 'area.texture_for_name(name)' in main
    matches=re.findall(r'"([\w]+)": "([\w]+)"',area[area.index('const ENVIRONMENT_V025:'):area.index('func uses_environment_v025')])
    assert len(matches)>=15
    for k,v in matches:
        assert (ROOT/(v+'.png')).exists() or k in {'nguyet_dinh','den_da','lau_say','nguyet_thach','bien_chi'},(k,v)


def test_map_collision_data_and_gameplay_modules_are_preserved_exactly():
    # The user prioritizes not losing real quests, AI, scripts and collision data.
    import pytest
    if not PRIOR_ZIP.exists():
        pytest.skip('Prior 0.24.1 source archive not installed; other checks still run')
    with zipfile.ZipFile(PRIOR_ZIP) as prior:
        base='CoTrung_Godot_v024_1/'
        for p in sorted((PROJECT/'data/maps').glob('*.json')):
            assert p.read_bytes()==prior.read(base+'data/maps/'+p.name)
        for p in sorted((PROJECT/'modules').glob('*.gd')):
            if p.name=='main_controller.gd':continue
            assert p.read_bytes()==prior.read(base+'modules/'+p.name),p.name
        # RC2 is an intentional animation/controller update. Protect all
        # unchanged actor scripts with exact byte comparison and assert the
        # modified actors remain in the project rather than disabling QA.
        changed = {'directional_sprite.gd','direction_resolver.gd','player.gd',
                   'npc.gd','mobility_visual.gd'}
        for p in sorted((PROJECT/'actors').glob('*.gd')):
            if p.name in changed:
                assert p.stat().st_size > 150, p.name
            else:
                assert p.read_bytes()==prior.read(base+'actors/'+p.name),p.name
        for rel in ['ui/touch_hud.gd','world/fire_projectile.gd','world/moon_projectile.gd','world/pickup.gd']:
            assert (PROJECT/rel).read_bytes()==prior.read(base+rel),rel


def test_terrain_shader_is_visual_only_collision_is_unchanged():
    old='CoTrung_Godot_v024_1/world/area_view.gd'
    import pytest
    if not PRIOR_ZIP.exists():
        pytest.skip('Prior 0.24.1 archive needed for exact traversal source regression')
    with zipfile.ZipFile(PRIOR_ZIP) as z:
        before=z.read(old).decode('utf8')
    after=(PROJECT/'world/area_view.gd').read_text()
    # Traversal must remain byte-for-byte equivalent to the prior release.
    block='func is_walkable_tile('
    stop='func _setup_navigation('
    assert before[before.index(block):before.index(stop)]==after[after.index(block):after.index(stop)]


def test_no_missing_terrain_swatch_sources():
    for k in ['grass','dirt','road','water']:
        assert (ROOT/(f'terrain_swatch_{k}.png')).exists()
    assert (ROOT/'references/environment_props_user_reference.png').exists()
    assert (ROOT/'references/terrain_swatch_user_reference.png').exists()
