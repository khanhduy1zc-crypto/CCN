"""Static and data integrity checks for the 3D Open-World rebuild of Cổ Trùng (CCN)."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def test_main_scene_uses_3d_controller():
    project_cfg = (ROOT / "project.godot").read_text(encoding="utf-8")
    assert 'run/main_scene="res://scenes/Main.tscn"' in project_cfg
    main_tscn = (ROOT / "scenes" / "Main.tscn").read_text(encoding="utf-8")
    assert "res://modules/main_3d.gd" in main_tscn
    assert "Camera3D" in main_tscn


def test_required_3d_modules_exist():
    required = [
        "world3d/open_world_3d.gd",
        "world3d/hoa_tuu_cavern_3d.gd",
        "world3d/gu_vfx_3d.gd",
        "world3d/projectile_3d.gd",
        "world3d/pickup_3d.gd",
        "world3d/damage_popup_3d.gd",
        "world3d/scout_tracker_3d.gd",
        "actors3d/rig_builder_3d.gd",
        "actors3d/player_3d.gd",
        "actors3d/npc_3d.gd",
        "actors3d/enemy_3d.gd",
        "actors3d/boar_3d.gd",
        "ui/world_map_overlay.gd",
        "modules/main_3d.gd",
        "modules/story_quests.gd",
    ]
    for rel in required:
        assert (ROOT / rel).is_file(), f"Missing 3D module: {rel}"


def test_chapter6_cavern_and_models_wired():
    cavern = (ROOT / "world3d" / "hoa_tuu_cavern_3d.gd").read_text(encoding="utf-8")
    assert "boss_hoa_tuu_khoi_loi" in cavern
    assert "exit_cavern" in cavern
    assert "inheritance_altar" in cavern
    rig = (ROOT / "actors3d" / "rig_builder_3d.gd").read_text(encoding="utf-8")
    assert "prop_role" in rig
    main_src = (ROOT / "modules" / "main_3d.gd").read_text(encoding="utf-8")
    for action in ["enter_hoa_tuu", "exit_hoa_tuu", "claim_hoa_tuu"]:
        assert action in main_src, f"Missing Chapter 6 action in main_3d.gd: {action}"


def test_wings_parented_to_torso_in_3d_rig():
    rig = (ROOT / "actors3d" / "rig_builder_3d.gd").read_text(encoding="utf-8")
    assert "torso.add_child(wing_mount)" in rig
    assert "wing_mount" in rig and "wing_l" in rig and "wing_r" in rig


def test_open_world_buildings_have_static_colliders():
    world_src = (ROOT / "world3d" / "open_world_3d.gd").read_text(encoding="utf-8")
    assert "StaticBody3D" in world_src
    assert "_add_box_collider" in world_src
    for boss_id in ["boss_thiet_bi_tru_vuong", "boss_cuong_lang_vuong", "boss_bach_thu_vuong"]:
        assert boss_id in world_src, f"Missing map boss in OpenWorld3D: {boss_id}"


def test_gu_database_and_items_valid():
    gu_list = json.loads((ROOT / "data" / "gu_database.json").read_text(encoding="utf-8"))
    by_id = {entry["id"]: entry for entry in gu_list}
    for req_gu in [
        "nguyet_quang", "cuong_luc", "trinh_sat", "ngoc_bi",
        "thao_moc", "anh_bo", "kiem_don", "canh_duc", "hoa_tien",
        "hoi_nguyen", "tuu_trung",
    ]:
        assert req_gu in by_id and by_id[req_gu]["implemented"] is True
    assert by_id["hoi_nguyen"]["effect_key"] == "restore_essence"
    assert by_id["tuu_trung"]["effect_key"] == "passive_essence_regen"
    items = json.loads((ROOT / "data" / "items.json").read_text(encoding="utf-8"))
    item_ids = {entry["id"] for entry in items}
    for req_item in ["nguyen_thach", "linh_thao", "co_lieu", "thit_lon_rung", "da_lon_rung", "nanh_lon_rung"]:
        assert req_item in item_ids
