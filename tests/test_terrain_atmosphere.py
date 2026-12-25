"""Terrain/atmosphere stage: smooth bake, soft pools, vignette/fog overlay."""
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]


def test_smooth_terrain_bake_tool_and_filter():
    tool = (PROJECT / "tools/bake_terrain_atmosphere.py").read_text()
    for token in ["noise_field", "water_depth", "foam", "grout", "readable_kind"]:
        assert token in tool
    chunk = (PROJECT / "world/tile_chunk.gd").read_text()
    assert "TEXTURE_FILTER_LINEAR_WITH_MIPMAPS" in chunk
    assert "_soft_ellipse" in chunk  # layered light/shade pools, not flat fill


def test_atmosphere_overlay_wired_per_biome():
    overlay = (PROJECT / "world/atmosphere_overlay.gd").read_text()
    assert overlay.startswith("extends CanvasLayer")
    for token in ["vignette_strength", "fog_color", "moon_wash", "MOUSE_FILTER_IGNORE"]:
        assert token in overlay
    main = (PROJECT / "modules/main_controller.gd").read_text()
    assert "AtmosphereOverlay" in main
    assert "_add_soft_ground_shadow" in main
    for map_id in ["co_nguyet_trai", "dam_nguyet_quang", "nui_thanh_mao"]:
        assert map_id in main
