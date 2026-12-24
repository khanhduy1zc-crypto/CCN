#!/usr/bin/env python3
"""Assemble Godot 3D pre-rendered frames into atlas contract + previews.

Frames come from tools/prerender_actors_3d.gd (Xvfb + OpenGL; the headless
dummy driver never draws).  Sample scope for art-direction approval:
hero idle/walk/run/cast, elder + guard idle/walk, sword/wings idle/move.
Other states/roles keep their current sprites until the user approves.
"""
from __future__ import annotations

import json
import shutil
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FRAMES = ROOT / ".scratch3d" / "frames"
OLD = ROOT / ".scratch3d" / "old_atlases"
DIRS = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]

# (frame prefix, atlas path, frame w, frame h, target bbox height)
JOBS = [
    ("hero_idle", "assets/rc2/hero_idle_8dir.png", 64, 96, 90),
    ("hero_walk", "assets/rc2/hero_walk_8dir.png", 64, 96, 90),
    ("hero_run", "assets/rc2/hero_run_8dir.png", 64, 96, 90),
    ("hero_cast", "assets/v024/hero_cast_8dir.png", 64, 96, 90),
    ("elder_idle", "assets/rc2/npc_elder_idle_8dir.png", 64, 96, 90),
    ("elder_walk", "assets/rc2/npc_elder_walk_8dir.png", 64, 96, 90),
    ("guard_idle", "assets/rc2/npc_guard_idle_8dir.png", 64, 96, 90),
    ("guard_walk", "assets/rc2/npc_guard_walk_8dir.png", 64, 96, 90),
    ("sword_idle", "assets/v024/mobility_sword_idle_8dir.png", 128, 128, 0),
    ("sword_move", "assets/v024/mobility_sword_move_8dir.png", 128, 128, 0),
    ("wings_back_idle", "assets/rc2/mobility_wings_idle_back_8dir.png", 128, 128, 0),
    ("wings_back_move", "assets/rc2/mobility_wings_move_back_8dir.png", 128, 128, 0),
    ("wings_front_idle", "assets/rc2/mobility_wings_idle_front_8dir.png", 128, 128, 0),
    ("wings_front_move", "assets/rc2/mobility_wings_move_front_8dir.png", 128, 128, 0),
]


def fit(render: Image.Image, frame_w: int, frame_h: int,
        target_h: int, old_bbox) -> Image.Image:
    """Crop to alpha, smooth-resize, place feet/bottom like the old frame."""
    bbox = render.getchannel("A").getbbox()
    if bbox is None:
        return Image.new("RGBA", (frame_w, frame_h), (0, 0, 0, 0))
    crop = render.crop(bbox)
    if target_h:
        scale = target_h / crop.height
        bottom = 92
        cx = frame_w / 2
    else:
        # Mobility: match the old frame's bbox size (x1.12) and centre.
        ow = max(8, old_bbox[2] - old_bbox[0])
        oh = max(8, old_bbox[3] - old_bbox[1])
        scale = min(ow * 1.12 / crop.width, oh * 1.12 / crop.height)
        bottom = old_bbox[3]
        cx = (old_bbox[0] + old_bbox[2]) / 2
    size = (max(1, round(crop.width * scale)), max(1, round(crop.height * scale)))
    sprite = crop.resize(size, Image.LANCZOS)
    out = Image.new("RGBA", (frame_w, frame_h), (0, 0, 0, 0))
    out.alpha_composite(sprite, (round(cx - size[0] / 2), bottom - size[1]))
    if target_h:
        # Pale moonlight outline so the silhouette reads at 1280x720.
        import numpy as np
        alpha = np.array(out.getchannel("A"))
        dilated = np.array(out.getchannel("A").filter(ImageFilter.MaxFilter(3)))
        ring = np.where((dilated > 0) & (alpha == 0), 165, 0).astype("uint8")
        outline = Image.new("RGBA", (frame_w, frame_h), (190, 245, 225, 255))
        outline.putalpha(Image.fromarray(ring))
        outlined = Image.new("RGBA", (frame_w, frame_h), (0, 0, 0, 0))
        outlined.alpha_composite(outline)
        outlined.alpha_composite(out)
        out = outlined
    return out


def assemble() -> None:
    OLD.mkdir(parents=True, exist_ok=True)
    manifest = []
    for prefix, rel, frame_w, frame_h, target_h in JOBS:
        atlas_path = ROOT / rel
        old_copy = OLD / Path(rel).name
        if not old_copy.exists():
            shutil.copy2(atlas_path, old_copy)
        with Image.open(old_copy) as opened:
            old_atlas = opened.convert("RGBA")
        atlas = Image.new("RGBA", (frame_w * 6, frame_h * 8), (0, 0, 0, 0))
        for row, direction in enumerate(DIRS):
            for frame in range(6):
                render_path = FRAMES / f"{prefix}_{direction}_{frame}.png"
                with Image.open(render_path) as opened:
                    render = opened.convert("RGBA")
                old_frame = old_atlas.crop((frame * frame_w, row * frame_h,
                                            (frame + 1) * frame_w, (row + 1) * frame_h))
                old_bbox = old_frame.getchannel("A").getbbox() or (0, 0, frame_w, frame_h)
                fitted = fit(render, frame_w, frame_h, target_h, old_bbox)
                atlas.alpha_composite(fitted, (frame * frame_w, row * frame_h))
        atlas.save(atlas_path, optimize=True)
        manifest.append({"prefix": prefix, "atlas": rel, "frame": [frame_w, frame_h]})
        print("assembled", rel)
    (ROOT / "docs" / "PRERENDER_3D_SAMPLE_MANIFEST.json").write_text(
        json.dumps({"stage": "stage4-3d-prerender-sample",
                    "pipeline": "Godot 4.7 Xvfb/OpenGL SubViewport, orthographic "
                                "isometric camera, low-poly primitives, "
                                "StandardMaterial3D, soft shadows, MSAA 4x",
                    "notes": "Sample for art-direction approval: hero, elder, "
                             "guard, sword, wings. Atlas/frame contract, "
                             "8 directions and ground line unchanged.",
                    "files": manifest}, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8")


def _font(size: int):
    for candidate in ["/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
                      "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf"]:
        if Path(candidate).exists():
            return ImageFont.truetype(candidate, size)
    return ImageFont.load_default()


def _frame(rel: str, frame_w: int, frame_h: int, direction: int, frame: int = 0):
    with Image.open(ROOT / rel) as opened:
        return opened.convert("RGBA").crop(
            (frame * frame_w, direction * frame_h,
             (frame + 1) * frame_w, (direction + 1) * frame_h))


def _shadow(canvas, cx, cy, rx, ry):
    layer = Image.new("RGBA", (int(rx * 2.4), int(ry * 2.4)), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for scale, alpha in [(1.15, 30), (1.0, 52), (0.7, 62)]:
        draw.ellipse([layer.width / 2 - rx * scale, layer.height / 2 - ry * scale,
                      layer.width / 2 + rx * scale, layer.height / 2 + ry * scale],
                     fill=(5, 12, 8, alpha))
    canvas.alpha_composite(layer, (int(cx - layer.width / 2), int(cy - layer.height / 2)))


ROWS = [
    ("hero idle 3D", "assets/rc2/hero_idle_8dir.png", 64, 96),
    ("hero walk 3D", "assets/rc2/hero_walk_8dir.png", 64, 96),
    ("hero cast 3D", "assets/v024/hero_cast_8dir.png", 64, 96),
    ("elder 3D", "assets/rc2/npc_elder_idle_8dir.png", 64, 96),
    ("guard 3D", "assets/rc2/npc_guard_idle_8dir.png", 64, 96),
    ("sword 3D", "assets/v024/mobility_sword_idle_8dir.png", 128, 128),
    ("wings 3D", "assets/rc2/mobility_wings_idle_back_8dir.png", 128, 128),
]


def sheet() -> None:
    label_w, cell_w, cell_h, header = 170, 160, 170, 38
    width, height = label_w + cell_w * 8, header + cell_h * len(ROWS)
    img = Image.new("RGBA", (width, height), (86, 124, 62, 255))
    draw = ImageDraw.Draw(img)
    for col, name in enumerate(DIRS):
        draw.text((label_w + col * cell_w + cell_w // 2, header // 2), name,
                  fill=(255, 255, 255), font=_font(20), anchor="mm")
    for row, (label, rel, frame_w, frame_h) in enumerate(ROWS):
        y = header + row * cell_h
        if row % 2:
            draw.rectangle([0, y, width, y + cell_h], fill=(78, 114, 56, 255))
        draw.text((12, y + cell_h // 2), label, fill=(255, 250, 200),
                  font=_font(19), anchor="lm")
        for col in range(8):
            frame = _frame(rel, frame_w, frame_h, col, 2)
            scale = min((cell_w - 10) / frame_w, (cell_h - 10) / frame_h)
            sprite = frame.resize((int(frame_w * scale), int(frame_h * scale)),
                                  Image.LANCZOS)
            x = label_w + col * cell_w + (cell_w - sprite.width) // 2
            _shadow(img, x + sprite.width // 2, y + cell_h - 16,
                    int(sprite.width * 0.30), 9)
            img.alpha_composite(sprite, (x, y + (cell_h - sprite.height) // 2))
            draw = ImageDraw.Draw(img)
    out = ROOT / "docs" / "Stage4_Actors_3D_Preview.png"
    img.convert("RGB").save(out, optimize=True)
    print("sheet", out, img.size)


def compare() -> None:
    pairs = [
        ("hero", "hero_idle_8dir.png", "assets/rc2/hero_idle_8dir.png"),
        ("elder", "npc_elder_idle_8dir.png", "assets/rc2/npc_elder_idle_8dir.png"),
        ("guard", "npc_guard_idle_8dir.png", "assets/rc2/npc_guard_idle_8dir.png"),
    ]
    width, height = 1280, 560
    img = Image.new("RGBA", (width, height), (84, 120, 60, 255))
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, 0, width, 44], fill=(10, 18, 16, 235))
    draw.text((14, 22), "Old pixel sprite  vs  new smooth 3D pre-render (same atlas contract)",
              fill=(235, 250, 240), font=_font(20), anchor="lm")
    for i, (label, old_name, rel) in enumerate(pairs):
        cx = 220 + i * 420
        with Image.open(OLD / old_name) as opened:
            old = opened.convert("RGBA").crop((0, 0, 64, 96))
        new = _frame(rel, 64, 96, 0, 0)
        for sprite, ox, tag in [(old, -105, "old pixel"), (new, 105, "3D render")]:
            big = sprite.resize((192, 288), Image.NEAREST if tag == "old pixel" else Image.LANCZOS)
            _shadow(img, cx + ox, 470, 58, 14)
            img.alpha_composite(big, (cx + ox - 96, 470 - 276))
            draw = ImageDraw.Draw(img)
            draw.text((cx + ox, 500), f"{label} {tag}", fill=(255, 248, 220),
                      font=_font(18), anchor="mm", stroke_width=3,
                      stroke_fill=(12, 18, 12))
    out = ROOT / "docs" / "Stage4_Actors_3D_Compare.png"
    img.convert("RGB").save(out, optimize=True)
    print("compare", out, img.size)


def scene() -> None:
    chunk_dir = ROOT / "assets/environment_v025/chunks/dam_nguyet_quang"
    canvas = Image.new("RGBA", (1280, 720), (52, 92, 44, 255))
    for gy in range(3):
        for gx in range(3):
            ox, oy = gx * 12, gy * 12
            chunk = chunk_dir / f"{ox}_{oy}.png"
            if chunk.exists():
                px = (ox - (oy + 11)) * 42 - 42 + 620
                py = (ox + oy) * 24 - 24 - 180
                with Image.open(chunk) as opened:
                    tile = opened.convert("RGBA").resize((1008, 576), Image.NEAREST)
                canvas.alpha_composite(tile, (px, py))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, 1280, 42], fill=(10, 18, 16, 225))
    draw.text((14, 21), "1280x720 camera scale — smooth 3D pre-render actors x1.15 "
                        "(right: x3 inset)", fill=(235, 250, 240),
              font=_font(19), anchor="lm")
    cast = [
        ("hero", "assets/rc2/hero_idle_8dir.png", 0),
        ("elder", "assets/rc2/npc_elder_idle_8dir.png", 0),
        ("guard", "assets/rc2/npc_guard_idle_8dir.png", 0),
        ("hero cast", "assets/v024/hero_cast_8dir.png", 0),
    ]
    for i, (label, rel, direction) in enumerate(cast):
        cx, ground = 130 + i * 210, 300
        frame = _frame(rel, 64, 96, direction, 2)
        sprite = frame.resize((int(64 * 1.15), int(96 * 1.15)), Image.LANCZOS)
        _shadow(canvas, cx, ground, 26, 9)
        canvas.alpha_composite(sprite, (cx - sprite.width // 2, ground - int(92 * 1.15)))
        draw = ImageDraw.Draw(canvas)
        draw.text((cx, ground + 16), label, fill=(255, 248, 220), font=_font(16),
                  anchor="mm", stroke_width=3, stroke_fill=(12, 18, 12))
    # Hero on sword and with wings at camera scale.
    for cx, ground, label, rig_rel, hero_rel, direction in [
            (220, 560, "hero sword", "assets/v024/mobility_sword_idle_8dir.png",
             "assets/rc2/hero_idle_8dir.png", 2),
            (560, 560, "hero wings", "assets/rc2/mobility_wings_idle_back_8dir.png",
             "assets/rc2/hero_idle_8dir.png", 4)]:
        rig = _frame(rig_rel, 128, 128, direction, 2)
        rig_sprite = rig.resize((int(128 * 1.15), int(128 * 1.15)), Image.LANCZOS)
        canvas.alpha_composite(rig_sprite, (cx - rig_sprite.width // 2,
                                            ground - int(118 * 1.15)))
        hero = _frame(hero_rel, 64, 96, direction, 2)
        sprite = hero.resize((int(64 * 1.15), int(96 * 1.15)), Image.LANCZOS)
        _shadow(canvas, cx, ground + 30, 30, 9)
        canvas.alpha_composite(sprite, (cx - sprite.width // 2, ground - int(92 * 1.15)))
        if "wings" in label:
            front = _frame("assets/rc2/mobility_wings_idle_front_8dir.png", 128, 128, direction, 2)
            front_sprite = front.resize((int(128 * 1.15), int(128 * 1.15)), Image.LANCZOS)
            canvas.alpha_composite(front_sprite, (cx - front_sprite.width // 2,
                                                  ground - int(118 * 1.15)))
        draw = ImageDraw.Draw(canvas)
        draw.text((cx, ground + 52), label, fill=(255, 248, 220), font=_font(16),
                  anchor="mm", stroke_width=3, stroke_fill=(12, 18, 12))
    draw.rounded_rectangle([905, 60, 1265, 700], radius=14,
                           fill=(16, 28, 24, 235), outline=(150, 220, 200, 255), width=2)
    draw.text((1085, 88), "x3 inset (detail only)", fill=(235, 250, 240),
              font=_font(18), anchor="mm")
    for label, rel, cx, ground in [
            ("hero", "assets/rc2/hero_idle_8dir.png", 1085, 430),
            ("guard", "assets/rc2/npc_guard_idle_8dir.png", 1085, 680)]:
        frame = _frame(rel, 64, 96, 0, 2)
        sprite = frame.resize((int(64 * 2.6), int(96 * 2.6)), Image.LANCZOS)
        canvas.alpha_composite(sprite, (cx - sprite.width // 2, ground - int(92 * 2.6)))
        draw = ImageDraw.Draw(canvas)
        draw.text((cx, ground + 14), label, fill=(255, 248, 220), font=_font(16),
                  anchor="mm")
    out = ROOT / "docs" / "Stage4_Actors_3D_InMap.png"
    canvas.convert("RGB").save(out, optimize=True)
    print("scene", out, canvas.size)
    # 2x crop taken from the actual 1280x720 scene (not the inset).
    crop = canvas.crop((40, 120, 880, 680)).resize((1680, 1120), Image.LANCZOS)
    crop_out = ROOT / "docs" / "Stage4_Actors_3D_InMap_Crop2x.png"
    crop.convert("RGB").save(crop_out, optimize=True)
    print("crop2x", crop_out, crop.size)


if __name__ == "__main__":
    assemble()
    sheet()
    compare()
    scene()
