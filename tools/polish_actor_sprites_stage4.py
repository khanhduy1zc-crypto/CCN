#!/usr/bin/env python3
"""Stage 4 actor sprite polish for Co Trung (CCN).

Applies a deterministic, original-art-only readability pass to the actor
atlases that are actually loaded at runtime (hero, NPC roles, wolf variants,
boar, sword/wings mobility layers):

* gentle per-category colour grade (saturation / contrast / brightness),
* pale rim light on upward-facing silhouette edges (separates dark hair and
  fur from dark ground),
* slight shading on downward-facing edges (grounds the figure),
* a 1px dark ink outline expanded from the silhouette, clipped so it never
  extends below the original frame bounding box (feet stay grounded and the
  64x96 / 128x96 frame contract is unchanged).

The pass is frame-local: it never bleeds into neighbouring atlas frames and
never changes atlas size, frame size, direction order or animation timing.

Usage:
    python3 tools/polish_actor_sprites_stage4.py sheet --out /tmp/before.png
    python3 tools/polish_actor_sprites_stage4.py apply
    python3 tools/polish_actor_sprites_stage4.py sheet --out docs/Stage4_Actors_Preview.png --ui-mock
    python3 tools/polish_actor_sprites_stage4.py compare --before /tmp/before.png \
        --after docs/Stage4_Actors_Preview.png --out docs/Stage4_Actors_Before_After.png

`apply` records before/after SHA-256 in docs/ACTOR_POLISH_STAGE4_MANIFEST.json
and refuses to re-polish a file whose hash already matches the manifest, so
the grade cannot stack. To redo the pass with different parameters, first
restore the atlases from git, then run `apply` again.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "docs" / "ACTOR_POLISH_STAGE4_MANIFEST.json"
DIRECTIONS = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
NPC_ROLES = ["elder", "villager", "female", "smith", "waiter", "guard", "merchant", "cultivator"]

# category -> (saturation, contrast, brightness, rim amount, ink RGB)
CATEGORIES = {
    "hero": (1.18, 1.09, 1.07, 0.26, (14, 18, 30)),
    "npc": (1.20, 1.08, 1.06, 0.24, (22, 18, 14)),
    "wolf": (1.10, 1.13, 1.05, 0.24, (12, 14, 18)),
    "boar": (1.24, 1.10, 1.05, 0.22, (24, 14, 10)),
    "mobility": (1.15, 1.08, 1.05, 0.24, (16, 20, 28)),
}
RIM_COLOUR = (205, 220, 225)
BOTTOM_SHADE = 0.20


def targets() -> list[tuple[str, str, int, int]]:
    """(relative path, category, frame width, frame height) for loaded atlases."""
    out: list[tuple[str, str, int, int]] = []
    for state in ["idle", "walk", "run", "fly_idle", "fly_move"]:
        out.append((f"assets/rc2/hero_{state}_8dir.png", "hero", 64, 96))
    for state in ["punch", "kick", "cast", "hit", "death", "ride_idle", "ride_move"]:
        out.append((f"assets/v024/hero_{state}_8dir.png", "hero", 64, 96))
    for role in NPC_ROLES:
        for state in ["idle", "walk"]:
            out.append((f"assets/rc2/npc_{role}_{state}_8dir.png", "npc", 64, 96))
        for state in ["run", "attack", "cast", "hit", "death"]:
            out.append((f"assets/v024/npc_{role}_{state}_8dir.png", "npc", 64, 96))
    for skin, category in [("wolf", "wolf"), ("wolf_crazy", "wolf"), ("wolf_king", "wolf"), ("boar", "boar")]:
        states = ["idle", "walk", "run", "attack", "hit", "death"]
        if skin == "boar":
            states.insert(3, "charge")
        for state in states:
            out.append((f"assets/v024/{skin}_{state}_8dir.png", category, 128, 96))
    for state in ["idle", "move", "activate", "end"]:
        out.append((f"assets/v024/mobility_sword_{state}_8dir.png", "mobility", 128, 128))
        for layer in ["back", "front"]:
            out.append((f"assets/rc2/mobility_wings_{state}_{layer}_8dir.png", "mobility", 128, 128))
    return out


def polish_frame(frame: Image.Image, category: str) -> Image.Image:
    sat, con, bri, rim_amount, ink = CATEGORIES[category]
    alpha = frame.getchannel("A")
    bbox = alpha.getbbox()
    if bbox is None:
        return frame.copy()
    # Pointwise grade (fixed pivot, no per-frame statistics): identical
    # pixels grade identically in every frame, so shared upper bodies in
    # NPC walk cycles stay byte-identical across the stride.
    arr = np.array(frame.convert("RGB")).astype(np.float32)
    grey = (arr[..., 0] * 0.299 + arr[..., 1] * 0.587 + arr[..., 2] * 0.114)[..., None]
    arr = grey + (arr - grey) * sat
    arr = (arr - 128.0) * con + 128.0
    arr = arr * bri
    solid = np.array(alpha) > 0
    above = np.zeros_like(solid)
    above[1:, :] = solid[:-1, :]
    below = np.zeros_like(solid)
    below[:-1, :] = solid[1:, :]
    top_edge = solid & ~above
    bottom_edge = solid & ~below
    for channel in range(3):
        arr[..., channel] = np.where(
            top_edge,
            arr[..., channel] * (1.0 - rim_amount) + RIM_COLOUR[channel] * rim_amount,
            arr[..., channel],
        )
        arr[..., channel] = np.where(
            bottom_edge, arr[..., channel] * (1.0 - BOTTOM_SHADE), arr[..., channel]
        )
    body = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    body.putalpha(alpha)
    # 1px ink outline: dilate the silhouette, but never below the original
    # bounding-box bottom so feet/paws keep their exact ground line.
    dilated = np.array(alpha.filter(ImageFilter.MaxFilter(3)))
    dilated[bbox[3]:, :] = 0
    outline = Image.new("RGBA", frame.size, ink + (255,))
    outline.putalpha(Image.fromarray(dilated))
    result = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    result.alpha_composite(outline)
    result.alpha_composite(body)
    # Keep fully transparent pixels clean (RGB 0) for stable hashes/diffs.
    pixels = np.array(result)
    pixels[pixels[..., 3] == 0, :3] = 0
    return Image.fromarray(pixels, "RGBA")


def polish_atlas(image: Image.Image, category: str, frame_w: int, frame_h: int) -> Image.Image:
    result = Image.new("RGBA", image.size, (0, 0, 0, 0))
    for row in range(image.height // frame_h):
        for col in range(image.width // frame_w):
            box = (col * frame_w, row * frame_h, (col + 1) * frame_w, (row + 1) * frame_h)
            result.paste(polish_frame(image.crop(box), category), box[:2])
    return result


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def frame_stats(image: Image.Image, frame_w: int, frame_h: int) -> dict:
    bottoms = []
    opaque = 0
    for row in range(image.height // frame_h):
        for col in range(image.width // frame_w):
            frame = image.crop((col * frame_w, row * frame_h, (col + 1) * frame_w, (row + 1) * frame_h))
            bbox = frame.getchannel("A").getbbox()
            bottoms.append(bbox[3] if bbox else 0)
            opaque += int((np.array(frame.getchannel("A")) > 0).sum())
    return {"frame_bbox_bottoms": bottoms, "opaque_pixels": opaque}


def cmd_apply(_args: argparse.Namespace) -> int:
    previous = {}
    if MANIFEST.exists():
        previous = {e["path"]: e for e in json.loads(MANIFEST.read_text(encoding="utf-8"))["files"]}
    entries = []
    changed = skipped = 0
    for rel, category, frame_w, frame_h in targets():
        path = ROOT / rel
        if not path.exists():
            raise SystemExit(f"missing atlas: {rel}")
        before_hash = sha256(path)
        old = previous.get(rel)
        if old and old["sha256_after"] == before_hash:
            entries.append(old)
            skipped += 1
            continue
        with Image.open(path) as opened:
            image = opened.convert("RGBA")
        stats_before = frame_stats(image, frame_w, frame_h)
        polished = polish_atlas(image, category, frame_w, frame_h)
        stats_after = frame_stats(polished, frame_w, frame_h)
        if stats_after["frame_bbox_bottoms"] != stats_before["frame_bbox_bottoms"]:
            raise SystemExit(f"ground line changed for {rel}; refusing to write")
        polished.save(path, optimize=True)
        entries.append(
            {
                "path": rel,
                "category": category,
                "size": list(image.size),
                "frame": [frame_w, frame_h],
                "sha256_before": before_hash,
                "sha256_after": sha256(path),
                "opaque_before": stats_before["opaque_pixels"],
                "opaque_after": stats_after["opaque_pixels"],
                "frame_bbox_bottoms": stats_after["frame_bbox_bottoms"],
            }
        )
        changed += 1
    manifest = {
        "stage": "stage4-actors",
        "tool": "tools/polish_actor_sprites_stage4.py",
        "notes": (
            "Readability pass only: colour grade, top rim light, bottom-edge shading, "
            "1px ink outline clipped at the original frame bbox bottom. Atlas size, "
            "frame size, direction order (S SE E NE N NW W SW) and timing unchanged. "
            "All source art is the project's original sprite work."
        ),
        "categories": {
            name: {
                "saturation": cfg[0],
                "contrast": cfg[1],
                "brightness": cfg[2],
                "rim_amount": cfg[3],
                "ink_rgb": list(cfg[4]),
            }
            for name, cfg in CATEGORIES.items()
        },
        "files": entries,
    }
    MANIFEST.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"polished {changed} atlases, skipped {skipped} already-polished; manifest: {MANIFEST.relative_to(ROOT)}")
    return 0


SHEET_ROWS = [
    ("hero idle", "assets/rc2/hero_idle_8dir.png", 64, 96),
    ("hero walk", "assets/rc2/hero_walk_8dir.png", 64, 96),
    ("hero punch", "assets/v024/hero_punch_8dir.png", 64, 96),
    ("npc elder", "assets/rc2/npc_elder_idle_8dir.png", 64, 96),
    ("npc guard", "assets/rc2/npc_guard_walk_8dir.png", 64, 96),
    ("npc merchant", "assets/rc2/npc_merchant_walk_8dir.png", 64, 96),
    ("npc female", "assets/rc2/npc_female_walk_8dir.png", 64, 96),
    ("npc smith", "assets/rc2/npc_smith_idle_8dir.png", 64, 96),
    ("npc cultivator", "assets/rc2/npc_cultivator_idle_8dir.png", 64, 96),
    ("wolf idle", "assets/v024/wolf_idle_8dir.png", 128, 96),
    ("wolf run", "assets/v024/wolf_run_8dir.png", 128, 96),
    ("wolf king", "assets/v024/wolf_king_idle_8dir.png", 128, 96),
    ("boar idle", "assets/v024/boar_idle_8dir.png", 128, 96),
    ("boar charge", "assets/v024/boar_charge_8dir.png", 128, 96),
]


def _font(size: int) -> ImageFont.ImageFont:
    for candidate in [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
    ]:
        if Path(candidate).exists():
            return ImageFont.truetype(candidate, size)
    return ImageFont.load_default()


def _ground_shadow(canvas: Image.Image, cx: int, cy: int, rx: int, ry: int) -> None:
    # Small local layer only: a full-canvas composite per cell is very slow.
    pad_x, pad_y = int(rx * 1.18) + 2, int(ry * 1.18) + 2
    layer = Image.new("RGBA", (pad_x * 2, pad_y * 2), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for scale, alpha in [(1.18, 26), (1.0, 46), (0.72, 56)]:
        draw.ellipse(
            [pad_x - rx * scale, pad_y - ry * scale, pad_x + rx * scale, pad_y + ry * scale],
            fill=(5, 10, 8, alpha),
        )
    canvas.alpha_composite(layer, (cx - pad_x, cy - pad_y))


def _ui_mock(width: int) -> Image.Image:
    """Approximation of the code-drawn shadow / name pill / HP bar / facing cue."""
    height = 230
    strip = Image.new("RGBA", (width, height), (74, 108, 54, 255))
    draw = ImageDraw.Draw(strip)
    draw.rectangle([0, height - 46, width, height], fill=(52, 66, 44, 255))
    draw.text((16, 10), "Code-drawn layer (mock): layered ground shadow, facing cue, NPC name pill, mob HP bar",
              fill=(255, 250, 220), font=_font(17))
    ground = height - 34
    samples = [
        ("hero + facing cue", "assets/rc2/hero_idle_8dir.png", 64, 0),
        ("npc + name pill", "assets/rc2/npc_elder_idle_8dir.png", 64, 1),
        ("wolf + HP bar", "assets/v024/wolf_idle_8dir.png", 128, 2),
        ("boar + HP bar", "assets/v024/boar_idle_8dir.png", 128, 3),
    ]
    cell = width // len(samples)
    for index, (label, rel, frame_w, kind) in enumerate(samples):
        cx = cell * index + cell // 2
        with Image.open(ROOT / rel) as opened:
            frame = opened.convert("RGBA").crop((0, 0, frame_w, 96))
        scale = 1.55
        sprite = frame.resize((int(frame_w * scale), int(96 * scale)), Image.NEAREST)
        _ground_shadow(strip, cx, ground, int(frame_w * 0.34), 11)
        draw = ImageDraw.Draw(strip)
        if kind == 0:  # facing chevron toward lower-right
            tip = (cx + 42, ground + 14)
            draw.polygon([tip, (cx + 22, ground + 4), (cx + 28, ground + 20)], fill=(170, 235, 220, 190))
        strip.alpha_composite(sprite, (cx - sprite.width // 2, ground - int(92 * scale)))
        draw = ImageDraw.Draw(strip)
        top = ground - int(96 * scale)
        if kind == 1:
            text = "Trưởng lão"
            text_w = int(draw.textlength(text, font=_font(16))) + 22
            draw.rounded_rectangle([cx - text_w // 2, top - 6, cx + text_w // 2, top + 20],
                                   radius=12, fill=(10, 22, 20, 178), outline=(120, 200, 180, 160), width=1)
            draw.text((cx, top + 7), text, fill=(227, 245, 231), font=_font(16), anchor="mm")
        if kind in (2, 3):
            name = "Dã lang  13/20" if kind == 2 else "Lợn rừng  40/58"
            draw.text((cx, top - 12), name, fill=(255, 240, 220), font=_font(15), anchor="mm",
                      stroke_width=3, stroke_fill=(20, 10, 8))
            bar_w = 76 if kind == 3 else 52
            ratio = 0.65 if kind == 2 else 0.69
            draw.rounded_rectangle([cx - bar_w // 2, top + 2, cx + bar_w // 2, top + 9],
                                   radius=3, fill=(12, 14, 12, 170), outline=(0, 0, 0, 200))
            draw.rounded_rectangle([cx - bar_w // 2 + 1, top + 3, cx - bar_w // 2 + 1 + int((bar_w - 2) * ratio), top + 8],
                                   radius=2, fill=(232, 176, 60, 255))
        draw.text((cx, height - 20), label, fill=(255, 250, 220), font=_font(15), anchor="mm")
    return strip


def cmd_sheet(args: argparse.Namespace) -> int:
    label_w, cell_w, cell_h, header = 150, 150, 108, 34
    width = label_w + cell_w * 8
    height = header + cell_h * len(SHEET_ROWS)
    sheet = Image.new("RGBA", (width, height), (86, 124, 62, 255))
    draw = ImageDraw.Draw(sheet)
    for col, name in enumerate(DIRECTIONS):
        draw.text((label_w + col * cell_w + cell_w // 2, header // 2), name,
                  fill=(255, 255, 255), font=_font(18), anchor="mm")
    for row, (label, rel, frame_w, frame_h) in enumerate(SHEET_ROWS):
        y = header + row * cell_h
        if row % 2:
            draw.rectangle([0, y, width, y + cell_h], fill=(78, 114, 56, 255))
        draw.text((12, y + cell_h // 2), label, fill=(255, 250, 200), font=_font(17), anchor="lm")
        with Image.open(ROOT / rel) as opened:
            atlas = opened.convert("RGBA")
        for col in range(8):
            frame = atlas.crop((0, col * frame_h, frame_w, (col + 1) * frame_h))
            scale = min((cell_w - 10) / frame_w, (cell_h - 10) / frame_h)
            sprite = frame.resize((int(frame_w * scale), int(frame_h * scale)), Image.NEAREST)
            x = label_w + col * cell_w + (cell_w - sprite.width) // 2
            _ground_shadow(sheet, x + sprite.width // 2, y + cell_h - 12, int(sprite.width * 0.30), 7)
            sheet.alpha_composite(sprite, (x, y + (cell_h - sprite.height) // 2))
            draw = ImageDraw.Draw(sheet)
    if args.ui_mock:
        strip = _ui_mock(width)
        combined = Image.new("RGBA", (width, height + strip.height), (86, 124, 62, 255))
        combined.alpha_composite(sheet, (0, 0))
        combined.alpha_composite(strip, (0, height))
        sheet = combined
    out = Path(args.out)
    if not out.is_absolute():
        out = ROOT / out
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(out, optimize=True)
    print(f"sheet: {out} {sheet.size}")
    return 0


def cmd_compare(args: argparse.Namespace) -> int:
    before = Image.open(args.before).convert("RGB")
    after = Image.open(args.after).convert("RGB")
    width = max(before.width, after.width)
    band = 44
    combined = Image.new("RGB", (width, band * 2 + before.height + after.height), (30, 34, 30))
    draw = ImageDraw.Draw(combined)
    draw.text((16, band // 2), "BEFORE — stage 3 actor sprites (8 directions, frame 0)",
              fill=(255, 240, 200), font=_font(22), anchor="lm")
    combined.paste(before, (0, band))
    y = band + before.height
    draw = ImageDraw.Draw(combined)
    draw.text((16, y + band // 2), "AFTER — stage 4 polish: grade + rim light + ink outline (same atlas/frame contract)",
              fill=(200, 255, 220), font=_font(22), anchor="lm")
    combined.paste(after, (0, y + band))
    out = Path(args.out)
    if not out.is_absolute():
        out = ROOT / out
    out.parent.mkdir(parents=True, exist_ok=True)
    combined.save(out, optimize=True)
    print(f"compare: {out} {combined.size}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    sheet = sub.add_parser("sheet")
    sheet.add_argument("--out", required=True)
    sheet.add_argument("--ui-mock", action="store_true")
    sheet.set_defaults(func=cmd_sheet)
    apply_parser = sub.add_parser("apply")
    apply_parser.set_defaults(func=cmd_apply)
    compare = sub.add_parser("compare")
    compare.add_argument("--before", required=True)
    compare.add_argument("--after", required=True)
    compare.add_argument("--out", required=True)
    compare.set_defaults(func=cmd_compare)
    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
