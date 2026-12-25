"""Stage 4 VFX preview composer + manifest.

The preview is no longer a flat icon redraw: tools/render_vfx_preview_stage4.gd
renders the real effects in the real Dam Nguyet Quang area (terrain, actor,
y-sort) under a virtual display, and this script composes those frames into
docs/VFX_Stage4_Preview.png (contact sheet) and docs/VFX_Stage4_Preview.gif
(animated, shows orbit/depth motion). It also writes
docs/VFX_MANIFEST_STAGE4.json, cross-checked by tests/test_vfx_stage4.py
against world/gu_skill_fx.gd.

Usage:
    xvfb-run -a $GODOT_BIN --path . --resolution 1280x720 \\
        --script res://tools/render_vfx_preview_stage4.gd
    python tools/make_vfx_preview_stage4.py
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FRAMES_DIR = Path("/tmp/vfx_frames")
OUT_PNG = ROOT / "docs" / "VFX_Stage4_Preview.png"
OUT_GIF = ROOT / "docs" / "VFX_Stage4_Preview.gif"
OUT_3D_PNG = ROOT / "docs" / "VFX_3DRender_Preview.png"
OUT_3D_GIF = ROOT / "docs" / "VFX_3DRender_Preview.gif"
OUT_CAMERA = ROOT / "docs" / "VFX_3DRender_Camera1280x720.png"
OUT_JSON = ROOT / "docs" / "VFX_MANIFEST_STAGE4.json"

# id, display name, representative fx kind, glow, accent, motif
SKILLS = [
    ("nguyet_quang", "Nguyệt Quang Cổ", "moon_muzzle", (77, 209, 255), (230, 255, 255), "volumetric_crescent"),
    ("hoa_tien", "Hỏa Tiễn Cổ", "fire_muzzle", (255, 107, 20), (255, 224, 102), "volumetric_flame"),
    ("cuong_luc", "Cường Lực Cổ", "strength_burst", (255, 153, 31), (255, 224, 97), "ground_cracks_pillars"),
    ("ngoc_bi", "Ngọc Bì Cổ", "jade_activate", (66, 242, 168), (214, 255, 235), "extruded_hex_prism"),
    ("thao_moc", "Thảo Mộc Cổ", "heal_bloom", (82, 245, 138), (250, 230, 117), "helix_petals"),
    ("anh_bo", "Ảnh Bộ Cổ", "speed_burst", (102, 189, 255), (189, 143, 255), "wind_ribbons"),
    ("trinh_sat", "Trinh Sát Cổ", "scout_pulse", (71, 247, 148), (209, 255, 224), "perspective_radar"),
    ("kiem_don", "Kiếm Độn Cổ", "sword_launch", (133, 230, 255), (245, 255, 255), "extruded_blade_runes"),
    ("canh_duc", "Cốt Dực Cổ", "wing_launch", (240, 230, 194), (199, 237, 247), "layered_feather_wings"),
]

LAYERS = [
    "glow_halo", "light_pool", "core", "motes", "sparkles", "echo_ring",
    "depth_shadow", "ground_ellipse", "ground_reflection", "volumetric_beam",
    "soft_bloom", "orbiters_back", "orbiters_front", "shockwave",
    "curved_light_ribbons", "atmospheric_haze",
]
MAX_MOTES = 12
MAX_LIVE_FX = 72

CELL_W, CELL_H = 540, 360
LABEL_H = 46
STILL_FRAME = 3
GIF_FRAMES = 8


def font(size, bold=False):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    for base in ("/usr/share/fonts/truetype/dejavu", "/usr/share/fonts"):
        path = Path(base) / name
        if path.exists():
            return ImageFont.truetype(str(path), size)
    return ImageFont.load_default()


def frame_cell(skill_id, frame_i, name, kind):
    path = FRAMES_DIR / f"{skill_id}_{frame_i:02d}.png"
    if not path.exists():
        raise SystemExit(
            f"missing {path}; render first with tools/render_vfx_preview_stage4.gd under xvfb-run"
        )
    im = Image.open(path).convert("RGB")
    w, h = im.size
    # Player sits slightly below screen centre (camera offset in renderer).
    cx, cy = w // 2, h // 2 + 24
    cell = im.crop((cx - CELL_W // 2, cy - CELL_H // 2, cx + CELL_W // 2, cy + CELL_H // 2))
    canvas = Image.new("RGB", (CELL_W, CELL_H + LABEL_H), (14, 22, 24))
    canvas.paste(cell, (0, 0))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, CELL_H, CELL_W, CELL_H + LABEL_H], fill=(14, 22, 24))
    draw.text((16, CELL_H + 6), name, font=font(22, bold=True), fill=(238, 244, 240))
    draw.text((CELL_W - 16, CELL_H + 12), kind, font=font(16), fill=(150, 176, 178), anchor="ra")
    return canvas


def main():
    title_h = 58
    sheet = Image.new("RGB", (CELL_W * 3, title_h + (CELL_H + LABEL_H) * 3), (14, 22, 24))
    draw = ImageDraw.Draw(sheet)
    draw.text(
        (22, 14),
        "Cổ Trùng — VFX 9 kỹ năng Cổ render 3D mượt trong Đầm Nguyệt Quang (render thật từ Godot)",
        font=font(25, bold=True),
        fill=(232, 240, 236),
    )
    for idx, (skill_id, name, kind, _glow, _accent, _motif) in enumerate(SKILLS):
        cell = frame_cell(skill_id, STILL_FRAME, name, kind)
        sheet.paste(cell, ((idx % 3) * CELL_W, title_h + (idx // 3) * (CELL_H + LABEL_H)))
    sheet.save(OUT_PNG, optimize=True)
    sheet.save(OUT_3D_PNG, optimize=True)
    # One untouched full camera frame at the real 1280x720 game resolution,
    # so glow scale/readability can be judged exactly as in play.
    camera_frame = Image.open(FRAMES_DIR / "kiem_don_05.png").convert("RGB")
    assert camera_frame.size == (1280, 720), camera_frame.size
    camera_frame.save(OUT_CAMERA, optimize=True)

    gif_frames = []
    for skill_id, name, kind, _glow, _accent, _motif in SKILLS:
        for frame_i in range(GIF_FRAMES):
            cell = frame_cell(skill_id, frame_i, name, kind)
            gif_frames.append(cell.resize((480, int(480 * (CELL_H + LABEL_H) / CELL_W))).quantize(colors=160, method=Image.Quantize.MEDIANCUT))
    gif_frames[0].save(
        OUT_3D_GIF,
        save_all=True,
        append_images=gif_frames[1:],
        duration=90,
        loop=0,
        optimize=True,
    )
    gif_frames[0].save(
        OUT_GIF,
        save_all=True,
        append_images=gif_frames[1:],
        duration=90,
        loop=0,
        optimize=True,
    )

    manifest = {
        "stage": 4,
        "preview": "docs/VFX_Stage4_Preview.png",
        "preview_gif": "docs/VFX_Stage4_Preview.gif",
        "preview_3d_render": "docs/VFX_3DRender_Preview.png",
        "preview_3d_render_gif": "docs/VFX_3DRender_Preview.gif",
        "preview_camera_1280x720": "docs/VFX_3DRender_Camera1280x720.png",
        "generator": "tools/make_vfx_preview_stage4.py",
        "renderer": "tools/render_vfx_preview_stage4.gd",
        "source": "world/gu_skill_fx.gd",
        "style": "smooth 3d-render look, no pixel/flat geometry: soft multi-step radial "
                 "gradients, capped fake bloom with chromatic fringe, shimmering ground/water "
                 "reflection, Catmull-Rom curved light ribbons, vertex-colour gradient light "
                 "column, front/back orbiters with atmospheric perspective, front haze; "
                 "gradient quality auto-scales down under live-FX load",
        "budget": {"max_motes_per_fx": MAX_MOTES, "max_live_fx": MAX_LIVE_FX,
                   "nodes_per_fx": 1, "trail_kinds_dropped_first": True},
        "layers": LAYERS,
        "skills": [
            {"id": skill_id, "name": name, "representative_kind": kind, "motif": motif,
             "glow_rgb": list(glow), "accent_rgb": list(accent)}
            for skill_id, name, kind, glow, accent, motif in SKILLS
        ],
    }
    OUT_JSON.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {OUT_PNG}, {OUT_3D_PNG}, {OUT_CAMERA}, GIFs and {OUT_JSON}")


if __name__ == "__main__":
    main()
