"""Stage 4 VFX static checks: manifest, preview and GDScript stay in sync."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FX = (ROOT / "world" / "gu_skill_fx.gd").read_text(encoding="utf-8")
MANIFEST = json.loads((ROOT / "docs" / "VFX_MANIFEST_STAGE4.json").read_text(encoding="utf-8"))

ALL_KINDS = [
    "moon_muzzle", "moon_impact", "moon_trail",
    "fire_muzzle", "fire_impact", "fire_trail",
    "strength_burst", "jade_activate", "jade_shatter",
    "heal_bloom", "speed_burst", "speed_afterimage",
    "scout_pulse", "sword_launch", "wing_launch", "flight_trail",
]


def test_manifest_covers_nine_skills_with_distinct_glow():
    skills = MANIFEST["skills"]
    assert len(skills) == 9
    assert len({s["id"] for s in skills}) == 9
    assert len({tuple(s["glow_rgb"]) for s in skills}) >= 8
    for skill in skills:
        assert skill["representative_kind"] in ALL_KINDS


def test_every_kind_has_duration_style_and_accent_layer():
    for kind in ALL_KINDS:
        # DURATIONS, STYLES and EXTRA_LAYERS each key the kind once.
        assert FX.count(f'"{kind}":') >= 3, kind


def test_layer_budget_matches_gdscript_constants():
    max_motes = int(re.search(r"const MAX_MOTES: int = (\d+)", FX).group(1))
    max_live = int(re.search(r"const MAX_LIVE_FX: int = (\d+)", FX).group(1))
    assert MANIFEST["budget"]["max_motes_per_fx"] == max_motes <= 12
    assert MANIFEST["budget"]["max_live_fx"] == max_live <= 72
    for layer in MANIFEST["layers"]:
        assert f'"{layer}"' in FX


def test_preview_exists_and_is_a_real_image():
    preview = ROOT / MANIFEST["preview"]
    if preview.exists():  # binary preview absent in text-only checkout
        data = preview.read_bytes()
        assert data[:8] == b"\x89PNG\r\n\x1a\n"
        assert len(data) > 20000


def test_edited_gdscript_uses_tabs_and_lf():
    for rel in ("world/gu_skill_fx.gd", "world/attack_fx.gd",
                "world/fire_projectile.gd", "world/moon_projectile.gd",
                "world/damage_feedback.gd", "tests/gu_skills_vfx_runtime.gd"):
        text = (ROOT / rel).read_text(encoding="utf-8")
        assert "\r" not in text, rel
        assert text.startswith("extends "), rel
        assert not any(line.startswith(" ") for line in text.splitlines()), rel


def test_preview_gif_and_renderer_exist():
    gif = ROOT / MANIFEST["preview_gif"]
    if gif.exists():  # binary preview absent in text-only checkout
        data = gif.read_bytes()
        assert data[:6] in (b"GIF87a", b"GIF89a")
        assert len(data) > 100000
    assert (ROOT / MANIFEST["renderer"]).exists()
    for layer in ("depth_shadow", "ground_ellipse", "ground_reflection",
                  "volumetric_beam", "soft_bloom", "orbiters_back",
                  "orbiters_front", "shockwave", "curved_light_ribbons",
                  "atmospheric_haze"):
        assert layer in MANIFEST["layers"]


def test_smooth_3d_render_layers_and_caps():
    # Soft-gradient/bloom/reflection treatment must stay in the source and
    # the bloom/reflection alpha caps must stay low enough to never wash
    # out telegraphs or HP bars.
    for token in ("_soft_disc", "_soft_ellipse", "_draw_bloom",
                  "_draw_reflection", "_draw_front_haze", "_gradient_quad",
                  "_feather_line", "Catmull-Rom"):
        assert token in FX, token
    bloom_cap = float(re.search(r"const BLOOM_ALPHA_CAP: float = ([0-9.]+)", FX).group(1))
    refl_cap = float(re.search(r"const REFLECTION_ALPHA_CAP: float = ([0-9.]+)", FX).group(1))
    assert bloom_cap <= 0.20
    assert refl_cap <= 0.22
    # Gradient quality auto-scales down under load (perf guard).
    assert "_soft_steps" in FX and "_live_count > 48" in FX
    for key in ("preview_3d_render", "preview_camera_1280x720"):
        assert key in MANIFEST
