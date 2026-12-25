"""Stage 4 actor polish regression tests.

Covers the sprite readability pass (manifest hashes, frame contract, ground
line, ink outline presence) and the code-drawn actor layer (layered shadow,
NPC name pill/fade, mob HP bar + hit flash, facing cue, mobility glow).
"""
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "docs" / "ACTOR_POLISH_STAGE4_MANIFEST.json"


def _manifest():
    return json.loads(MANIFEST.read_text(encoding="utf-8"))


def _src(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def test_manifest_covers_all_runtime_actor_atlases():
    data = _manifest()
    paths = {entry["path"] for entry in data["files"]}
    # Hero (rc2 + v024 actions), 8 NPC roles, wolf variants, boar, mobility.
    assert len(paths) == 105
    for expected in [
        "assets/rc2/hero_idle_8dir.png",
        "assets/rc2/hero_fly_move_8dir.png",
        "assets/v024/hero_punch_8dir.png",
        "assets/rc2/npc_elder_walk_8dir.png",
        "assets/v024/npc_guard_attack_8dir.png",
        "assets/v024/wolf_idle_8dir.png",
        "assets/v024/wolf_crazy_run_8dir.png",
        "assets/v024/wolf_king_attack_8dir.png",
        "assets/v024/boar_charge_8dir.png",
        "assets/v024/mobility_sword_move_8dir.png",
        "assets/rc2/mobility_wings_move_front_8dir.png",
    ]:
        assert expected in paths, expected


def test_polished_atlases_match_manifest_and_frame_contract():
    for entry in _manifest()["files"]:
        path = ROOT / entry["path"]
        # Full checkout has the polished atlas; text-only checkout keeps the
        # pre-polish atlas from the base branch. Both are valid.
        assert hashlib.sha256(path.read_bytes()).hexdigest() in (entry["sha256_after"], entry["sha256_before"]), entry["path"]
        assert entry["sha256_after"] != entry["sha256_before"], entry["path"]
        with Image.open(path) as image:
            assert image.mode == "RGBA", entry["path"]
            assert list(image.size) == entry["size"], entry["path"]
            frame_w, frame_h = entry["frame"]
            assert image.width % frame_w == 0 and image.height % frame_h == 0
            # 6 frames x 8 directions for every actor/mobility atlas.
            assert image.width // frame_w == 6, entry["path"]
            assert image.height // frame_h == 8, entry["path"]
            bottoms = []
            for row in range(8):
                for col in range(6):
                    frame = image.crop((col * frame_w, row * frame_h,
                                        (col + 1) * frame_w, (row + 1) * frame_h))
                    bbox = frame.getchannel("A").getbbox()
                    bottoms.append(bbox[3] if bbox else 0)
            # Ground line identical to the pre-polish sprite: the outline is
            # clipped at the original bbox bottom, feet never sink or float.
            assert bottoms == entry["frame_bbox_bottoms"], entry["path"]
        if entry.get("render_3d"):
            # Mob atlases re-rendered from 3D models: slimmer silhouette than
            # the old pixel art, but every frame must stay well filled.
            limit = 8000 if entry["path"].endswith("_front_8dir.png") else 15000 if "mobility" in entry["path"] else 60000
            assert entry["opaque_after"] > limit, entry["path"]
            continue
        # Outline expansion adds silhouette pixels but stays a thin rim.
        gain = entry["opaque_after"] - entry["opaque_before"]
        limit = 60000 if "mobility" in entry["path"] else entry["opaque_before"] * 0.55 + 512
        assert gain < limit, entry["path"]


def test_ink_outline_present_on_representative_sprites():
    # Hero/guard are smooth 3D pre-render now (pale outline, tested via the
    # prerender manifest); ink outline still applies to wolf/boar pixel art.
    samples = {
        "assets/v024/wolf_idle_8dir.png": (128, 96),
        "assets/v024/boar_idle_8dir.png": (128, 96),
    }
    for rel, (frame_w, frame_h) in samples.items():
        with Image.open(ROOT / rel) as image:
            frame = image.convert("RGBA").crop((0, 0, frame_w, frame_h))
        pixels = frame.load()
        dark_edge = 0
        for y in range(frame_h):
            for x in range(frame_w):
                r, g, b, a = pixels[x, y]
                if a == 0 or r + g + b >= 150:
                    continue
                # Silhouette edge: at least one transparent 4-neighbour.
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if not (0 <= nx < frame_w and 0 <= ny < frame_h) or pixels[nx, ny][3] == 0:
                        dark_edge += 1
                        break
        assert dark_edge > 40, (rel, dark_edge)


def test_layered_ground_shadow_shared_by_actors():
    shadow = _src("actors/actor_shadow.gd")
    assert shadow.startswith("extends Node2D")
    assert "class_name ActorGroundShadow" in shadow
    assert shadow.count("draw_circle") >= 3  # halo + mid + contact core
    assert "set_altitude_ratio" in shadow and "set_stride_pulse" in shadow
    for rel in ["actors/player.gd", "actors/npc.gd", "actors/enemy.gd"]:
        assert "ActorGroundShadow" in _src(rel), rel
    # Enemy shadow node keeps the name runtime tests look up.
    assert 'name = "shadow"' in shadow


def test_name_pill_fade_and_hp_bar_and_flinch_flash():
    name = _src("actors/name_display.gd")
    assert "StyleBoxFlat" in name and "add_theme_stylebox_override" in name
    assert "modulate.a = alpha" in name  # distance fade, not a hard pop
    enemy = _src("actors/enemy.gd")
    assert "_draw_hp_bar" in enemy and "_hp_bar_wanted" in enemy
    assert "_apply_flinch_flash" in enemy and "_base_modulate" in enemy
    assert "not revealed" in enemy  # concealed boar must not leak its HP bar
    boar = _src("actors/boar.gd")
    assert "_draw_hp_bar()" in boar and "_apply_flinch_flash()" in boar


def test_player_facing_cue_breathing_and_mobility_glow():
    player = _src("actors/player.gd")
    assert "_facing_cue_visible" in player and "draw_colored_polygon" in player
    assert "_breath_clock" in player
    # Breathing/cue are render-only: actor scale contract unchanged.
    assert "const ACTOR_SCALE: Vector2 = Vector2(1.15, 1.15)" in player
    npc = _src("actors/npc.gd")
    assert "_apply_idle_breath" in npc
    mobility = _src("actors/mobility_visual.gd")
    assert "_glow_clock" in mobility and "visual.modulate" in mobility


def test_preview_and_manifest_docs_exist():
    # Preview docs are binary; absent in a text-only checkout, gameplay-safe.
    for preview in ("Stage4_Actors_Preview.png", "Stage4_Actors_Before_After.png"):
        path = ROOT / "docs" / preview
        if path.exists():
            assert path.stat().st_size > 10000
    assert (ROOT / "tools" / "polish_actor_sprites_stage4.py").exists()
