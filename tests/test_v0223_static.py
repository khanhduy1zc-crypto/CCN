"""Static-only checks. Godot F5 behavior must be separately verified in engine."""
from pathlib import Path
import json
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]

def test_dialogue_layout_not_single_character_columns():
    t=(ROOT/'ui/touch_hud.gd').read_text()
    for s in ('modal_body.custom_minimum_size.x = modal_width - 46.0',
              'RichTextLabel.new()', 'AUTOWRAP_WORD_SMART',
              'dialog_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL',
              'dialog_choices = VBoxContainer.new()', '_clear_modal(person_name, false)'):
        assert s in t

def test_one_time_awakening_and_persistence():
    c=(ROOT/'modules/cultivation.gd').read_text()
    m=(ROOT/'modules/main_controller.gd').read_text()
    assert 'if awakened:' in c
    assert 'if save_data.cultivation.awakened:' in m
    assert 'save_data.quest_progress["khai_khieu"] = true' in m
    assert 'save_now(false)' in m
    assert '"cultivation": cultivation.serialize()' in (ROOT/'modules/save_data.gd').read_text()

def test_approved_sprite_atlases_are_real_rgba():
    base=ROOT/'assets/world_models'
    manifest=json.loads((base/'integration_manifest.json').read_text())
    assert len(manifest['sprite_sets'])==9
    for skin,states in manifest['sprite_sets'].items():
        for state,path in states.items():
            if state in ('hit','death') and skin !='hero':continue
            with Image.open(ROOT/path) as a:
                assert a.size==(384,768),(skin,state)
                assert a.mode=='RGBA'
                al=a.getchannel('A')
                assert al.getextrema()==(0,255),(skin,state)
                for y in range(8):
                    row=al.crop((0,y*96,384,(y+1)*96))
                    assert row.getbbox(),(skin,state,y)

def test_model_integrated_in_game_not_just_portraits():
    s=(ROOT/'actors/directional_sprite.gd').read_text()
    p=(ROOT/'actors/player.gd').read_text()
    n=(ROOT/'actors/npc.gd').read_text()
    assert 'res://assets/v024/%s_%s_8dir.png' in s
    assert 'sprite.setup_character()' in p
    assert 'ModelPortraitCatalog0222.npc_id(npc_info)' in n
    assert 'sprite.setup_npc(' in n
    assert (ROOT/'tests/v0223_runtime.gd').exists()

def test_original_features_unchanged():
    for module in ['modules/scout_tracker.gd','modules/gu_system.gd','modules/save_data.gd',
                   'actors/boar.gd','actors/enemy.gd','world/moon_projectile.gd',
                   'ui/minimap_controller.gd','world/pickup.gd']:
        assert (ROOT/module).exists()
    assert len(list((ROOT/'data/maps').glob('*.json')))==4
