"""Test static data and syntax shape. Does NOT run Godot."""
from pathlib import Path
from PIL import Image
import json, re
root=Path(__file__).resolve().parents[1]

def test_scout_overlay_indentation():
    lines=(root/'world/indicator_overlay.gd').read_text(encoding='utf8').splitlines()
    for_line=next(i for i,line in enumerate(lines) if 'for marker in game.scout_tracker.visible_markers(game)' in line)
    loop_indent=len(lines[for_line])-len(lines[for_line].lstrip('\t'))
    for j in range(for_line+1,len(lines)):
        line=lines[j]; depth=len(line)-len(line.lstrip('\t'))
        if depth<=loop_indent and line.strip() and not line.strip().startswith('#'):
            assert 'marker[' not in line, (j+1,line)
        if line.lstrip("\t").startswith('if bool(marker["danger"])'):
            assert depth==loop_indent+1
            assert lines[j+1].count('\t')>=loop_indent+2
    assert any('last_danger_direction' in s for s in lines)

def test_all_approved_concept_assets_present():
    data=json.loads((root/'assets/approved_models/manifest.json').read_text(encoding='utf8'))
    assert len(data['models'])==11
    for row in data['models']:
        assert row['status']=='approved_concept_not_animation'
        for label in ['sheet','portrait']:
            path=root/row[label].removeprefix('res://')
            assert path.exists(), path
            with Image.open(path) as im:
                im.verify()

def test_concept_art_used_in_game_and_not_as_fake_animation():
    ui=(root/'ui/touch_hud.gd').read_text(encoding='utf8')
    catalog=(root/'ui/model_portrait_catalog.gd').read_text(encoding='utf8')
    main=(root/'modules/main_controller.gd').read_text(encoding='utf8')
    for expr in ['hero_portrait', 'boss_portrait', 'show_model_gallery', 'ModelPortraitCatalog0222.npc_id', 'ModelPortraitCatalog0222.resource']:
        assert expr in ui
    assert 'hud.show_dialog(name, lines, options, info)' in main
    assert 'approved_concept_not_animation' in (root/'assets/approved_models/manifest.json').read_text(encoding='utf8')
    assert 'setup_character' in (root/'actors/player.gd').read_text(encoding='utf8')
    assert 'ROLE_TO_ID' in catalog

def test_old_features_retained():
    for path in ['modules/scout_tracker.gd','modules/gu_system.gd','modules/save_data.gd',
                 'actors/boar.gd','actors/enemy.gd','world/moon_projectile.gd',
                 'ui/minimap_controller.gd','modules/cultivation.gd']:
        assert (root/path).exists()
    assert len(list((root/'data/maps').glob('*.json')))==4
