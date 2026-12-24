#!/usr/bin/env python3
"""Composite Godot 3D-rendered mob frames into 128x96-cell atlases.

Input frames come from tools/render_mobs_3d.gd (384x288 transparent PNGs,
3x supersample). Each frame is downscaled smoothly (LANCZOS) into the
existing beast contract: 768x768 atlas, 6 frames x 8 direction rows
(S, SE, E, NE, N, NW, W, SW), paws meeting the ground near y=90 so the
existing sprite offset (0, -42) and y-sort origin stay valid.

Usage:
    python tools/compose_mobs_3d.py [--frames ~/workspace/tmp-mobs3d/frames]
"""
import argparse
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STATES = {
    "wolf": ["idle", "walk", "run", "attack", "hit", "death"],
    "wolf_crazy": ["idle", "walk", "run", "attack", "hit", "death"],
    "wolf_king": ["idle", "walk", "run", "attack", "hit", "death"],
    "boar": ["idle", "walk", "run", "charge", "attack", "hit", "death"],
}
# Per-skin placement: scale relative to the 3x render, vertical shift (px in
# final frame) so paws land on the y=90 ground line.
PLACEMENT = {
    "wolf": (1.04, 13),
    "wolf_crazy": (1.04, 13),
    "wolf_king": (1.1, 12),
    "boar": (1.06, 12),
}
CELL_W, CELL_H = 128, 96
DIRS = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]


def load_frame(frames_dir, skin, state, row, frame):
    path = os.path.join(frames_dir, f"{skin}_{state}_{row}_{frame}.png")
    if not os.path.exists(path):
        sys.exit(f"missing render frame: {path}")
    img = Image.open(path).convert("RGBA")
    scale, dy = PLACEMENT[skin]
    w, h = round(CELL_W * scale), round(CELL_H * scale)
    img = img.resize((w, h), Image.LANCZOS)
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    pos = ((CELL_W - w) // 2, dy - (h - CELL_H))
    # Soft dark rim from the alpha silhouette so detail/silhouette stay
    # readable at native 1280x720 camera scale (not a hard pixel outline).
    alpha = img.getchannel("A")
    rim_alpha = alpha.filter(ImageFilter.MaxFilter(3)).filter(
        ImageFilter.GaussianBlur(0.7))
    rim = Image.new("RGBA", img.size, (16, 14, 20, 0))
    rim.putalpha(rim_alpha.point(lambda a: int(a * 0.72)))
    cell.alpha_composite(rim, pos)
    cell.alpha_composite(img, pos)
    return cell


def build_atlases(frames_dir):
    for skin, states in STATES.items():
        for state in states:
            atlas = Image.new("RGBA", (CELL_W * 6, CELL_H * 8), (0, 0, 0, 0))
            for row in range(8):
                for frame in range(6):
                    cell = load_frame(frames_dir, skin, state, row, frame)
                    atlas.alpha_composite(cell, (frame * CELL_W, row * CELL_H))
            out = os.path.join(ROOT, "assets", "v024", f"{skin}_{state}_8dir.png")
            atlas.save(out)
            print("wrote", os.path.relpath(out, ROOT))


def font(size):
    for candidate in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
                      "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"):
        if os.path.exists(candidate):
            return ImageFont.truetype(candidate, size)
    return ImageFont.load_default()


def shadow(img, cx, cy, rx, ry):
    overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    for i in range(4, 0, -1):
        od.ellipse([cx - rx * i / 4, cy - ry * i / 4,
                    cx + rx * i / 4, cy + ry * i / 4],
                   fill=(0, 0, 0, 22))
    img.alpha_composite(overlay)


def build_preview(frames_dir):
    skins = ["wolf", "wolf_king", "boar"]
    states = ["idle", "run", "attack"]
    cell_w, cell_h, label_w, head_h = 256, 192, 150, 44
    width = label_w + cell_w * 8
    height = head_h + cell_h * len(skins) * len(states)
    img = Image.new("RGBA", (width, height), (52, 74, 46, 255))
    draw = ImageDraw.Draw(img, "RGBA")
    for col, name in enumerate(DIRS):
        draw.text((label_w + col * cell_w + cell_w // 2, 12), name,
                  font=font(26), fill=(240, 244, 220), anchor="ma")
    row_i = 0
    for skin in skins:
        for state in states:
            y = head_h + row_i * cell_h
            if row_i % 2:
                overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
                ImageDraw.Draw(overlay).rectangle(
                    [0, y, width, y + cell_h], fill=(255, 255, 255, 16))
                img.alpha_composite(overlay)
                draw = ImageDraw.Draw(img, "RGBA")
            draw.text((16, y + cell_h // 2), f"{skin}\n{state}", font=font(24),
                      fill=(240, 244, 220), anchor="lm")
            for col in range(8):
                frame = 2 if state != "idle" else 0
                cell = load_frame(frames_dir, skin, state, col, frame)
                big = cell.resize((cell_w, cell_h), Image.LANCZOS)
                x = label_w + col * cell_w
                shadow(img, x + cell_w // 2, y + 180, 74, 15)
                img.alpha_composite(big, (x, y))
            row_i += 1
    out = os.path.join(ROOT, "docs", "Mobs_3DRender_Preview.png")
    img.convert("RGB").save(out)
    print("wrote", os.path.relpath(out, ROOT))


def build_inmap(frames_dir):
    # Real map chunk background at true 1280x720 camera scale; sprites are
    # pasted at native frame size (1x) with the in-game ground origin.
    chunk_dir = os.path.join(ROOT, "assets", "environment_v025", "chunks",
                             "ngoai_trai")
    bg = None
    if os.path.isdir(chunk_dir):
        chunks = sorted(f for f in os.listdir(chunk_dir) if f.endswith(".png"))
        if chunks:
            bg = Image.open(os.path.join(chunk_dir, chunks[len(chunks) // 2]))
            bg = bg.convert("RGBA")
    img = Image.new("RGBA", (1280, 720), (74, 104, 58, 255))
    if bg is not None:
        # Tile the real terrain chunk so the whole camera frame is map.
        step_y = bg.height // 2
        for ty in range(-1, 720 // step_y + 2):
            offset = (bg.width // 2) if ty % 2 else 0
            for tx in range(-1, 1280 // bg.width + 2):
                img.alpha_composite(
                    bg, (tx * bg.width + offset, ty * step_y))
    draw = ImageDraw.Draw(img, "RGBA")
    draw.rectangle([0, 0, 1280, 40], fill=(0, 0, 0, 170))
    draw.text((16, 9), "1280x720 camera scale - mobs at native 128x96 frame size",
              font=font(22), fill=(240, 244, 220))
    spots = [
        ("wolf", "idle", 2, 250, 300), ("wolf", "run", 7, 470, 250),
        ("wolf_king", "idle", 1, 760, 320), ("wolf_king", "attack", 6, 1010, 260),
        ("boar", "idle", 2, 330, 540), ("boar", "charge", 6, 640, 560),
        ("wolf", "idle", 0, 920, 540), ("boar", "idle", 7, 1120, 520),
    ]
    for skin, state, row, cx, ground_y in spots:
        cell = load_frame(frames_dir, skin, state, row, 2)
        shadow(img, cx, ground_y + 3, 46, 10)
        img.alpha_composite(cell, (cx - CELL_W // 2, ground_y - 90))
        label = f"{skin} {state} {DIRS[row]}"
        draw.text((cx, ground_y + 12), label, font=font(17),
                  fill=(255, 255, 255), anchor="ma",
                  stroke_width=3, stroke_fill=(0, 0, 0, 200))
    out = os.path.join(ROOT, "docs", "Mobs_3DRender_InMap.png")
    img.convert("RGB").save(out)
    print("wrote", os.path.relpath(out, ROOT))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--frames", default=os.path.expanduser(
        "~/workspace/tmp-mobs3d/frames"))
    args = parser.parse_args()
    build_atlases(args.frames)
    build_preview(args.frames)
    build_inmap(args.frames)
    # 2x nearest crop taken from the real 1280x720 in-map image.
    inmap = Image.open(os.path.join(ROOT, "docs", "Mobs_3DRender_InMap.png"))
    top = inmap.crop((100, 170, 740, 330)).resize((1280, 320),
                                                   Image.NEAREST)
    bottom = inmap.crop((560, 420, 1200, 580)).resize((1280, 320),
                                                       Image.NEAREST)
    crop = Image.new("RGB", (1280, 640))
    crop.paste(top, (0, 0))
    crop.paste(bottom, (0, 320))
    crop.save(os.path.join(ROOT, "docs", "Mobs_3DRender_Crop2x.png"))
    print("wrote docs/Mobs_3DRender_Crop2x.png")


if __name__ == "__main__":
    main()
