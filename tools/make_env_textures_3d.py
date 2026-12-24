#!/usr/bin/env python3
"""Procedural surface textures for the 3D-rendered environment props.

Round 1 props were clean low-poly and read as rough next to the detailed
farmhouse (tiled roof, wood grain, stone, moss). Round 2 added surface
detail but it only read when zoomed in; at the real 1280x720 camera the
user saw no difference. Round 3 therefore uses BIGGER features and much
stronger light/dark contrast (large tiles with near-black grooves and
bright ridge highlights, bold wood/stone contrast) so detail survives
downscaling to game size. Palette sampled from
assets/environment_v025/farmhouse.png (grey-blue tiles, warm brown
timber, beige-grey stone).

Output: .scratch/tex/<name>.png (regenerable, not committed).
Pipeline: this script -> tools/render_env_props_3d.gd (xvfb) ->
tools/compose_env_props_3d.py
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / ".scratch" / "tex"
S = 512


def speckle(img, rng, count, colors, rmax=2):
    d = ImageDraw.Draw(img, "RGBA")
    for _ in range(count):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(0.6, rmax)
        d.ellipse([x - r, y - r, x + r, y + r],
                  fill=rng.choice(colors) + (rng.randint(40, 130),))
    return img


def roof_tiles():
    """Curved grey-blue tiles in offset rows, like the farmhouse roof."""
    rng = random.Random(11)
    img = Image.new("RGB", (S, S), (30, 38, 46))
    d = ImageDraw.Draw(img)
    # Round 3: tiles ~60% larger, grooves near-black, ridge highlight
    # near-white so rows read at 1x game size, not just zoomed.
    row_h, tile_w = 68, 58
    for row in range(-1, S // row_h + 2):
        y0 = row * row_h
        offset = (row % 2) * tile_w // 2
        for col in range(-1, S // tile_w + 2):
            x0 = col * tile_w + offset
            tone = rng.randint(-16, 20)
            base = (92 + tone, 108 + tone, 122 + tone)
            # Tile body with strong cylindrical shading.
            for i in range(tile_w):
                t = i / tile_w
                shade = 0.34 + 1.05 * math.sin(math.pi * t) ** 1.6
                c = tuple(max(0, min(255, int(v * shade))) for v in base)
                d.line([(x0 + i, y0), (x0 + i, y0 + row_h)], fill=c)
            # Deep groove between tiles + bright centre ridge.
            d.line([(x0 + 1, y0), (x0 + 1, y0 + row_h)],
                   fill=(16, 22, 28), width=5)
            d.line([(x0 + tile_w // 2, y0 + 4),
                    (x0 + tile_w // 2, y0 + row_h - 10)],
                   fill=(196, 214, 228), width=5)
            # Thick dark shadow band under the row above + lit lip.
            d.rectangle([x0, y0, x0 + tile_w, y0 + 9], fill=(18, 24, 32))
            d.arc([x0 + 2, y0 + row_h - 26, x0 + tile_w - 2,
                   y0 + row_h + 12], 0, 180, fill=(22, 30, 38), width=6)
            d.arc([x0 + 5, y0 + row_h - 22, x0 + tile_w - 5,
                   y0 + row_h + 8], 0, 180, fill=(172, 192, 206), width=3)
    speckle(img, rng, 1800, [(24, 32, 40), (170, 188, 202)], 2.2)
    # Moss creeping between tiles, bigger patches.
    speckle(img, rng, 320, [(70, 112, 58), (104, 142, 74)], 4.5)
    return img.filter(ImageFilter.GaussianBlur(0.35))


def wood(base=(122, 84, 52), dark=(84, 56, 32), light=(168, 124, 80),
         seed=23, planks=4):
    rng = random.Random(seed)
    img = Image.new("RGB", (S, S), base)
    d = ImageDraw.Draw(img)
    pw = S // planks
    for p in range(planks):
        x0 = p * pw
        tone = rng.randint(-12, 12)
        d.rectangle([x0, 0, x0 + pw, S],
                    fill=tuple(max(0, v + tone) for v in base))
        # Long grain streaks.
        for _ in range(46):
            gx = x0 + rng.uniform(4, pw - 4)
            amp = rng.uniform(1.5, 5)
            phase = rng.uniform(0, 6.28)
            col = dark if rng.random() < 0.65 else light
            pts = [(gx + amp * math.sin(phase + y / rng.uniform(40, 90)), y)
                   for y in range(0, S, 8)]
            d.line(pts, fill=col, width=rng.choice([2, 2, 3]))
        # Knots.
        for _ in range(rng.randint(1, 3)):
            kx, ky = x0 + rng.uniform(14, pw - 14), rng.uniform(20, S - 20)
            for r in (9, 6, 3):
                d.ellipse([kx - r, ky - r * 1.5, kx + r, ky + r * 1.5],
                          outline=dark, width=2)
        d.line([(x0, 0), (x0, S)], fill=(34, 20, 10), width=6)
        d.line([(x0 + 5, 0), (x0 + 5, S)], fill=light, width=3)
    speckle(img, rng, 1500, [dark, light], 1.5)
    return img.filter(ImageFilter.GaussianBlur(0.3))


def stone(seed=37, moss=0.5):
    """Coursed rubble stone with cracks and moss, farmhouse-base palette."""
    rng = random.Random(seed)
    img = Image.new("RGB", (S, S), (38, 40, 36))
    d = ImageDraw.Draw(img)
    row_h = 86
    for row in range(S // row_h + 1):
        y0 = row * row_h
        x = -rng.randint(0, 60)
        while x < S:
            w = rng.randint(96, 190)
            tone = rng.randint(-18, 20)
            warm = rng.randint(-6, 10)
            fill = (128 + tone + warm, 126 + tone, 114 + tone - warm)
            d.rounded_rectangle([x + 3, y0 + 3, x + w - 3, y0 + row_h - 3],
                                radius=10, fill=fill)
            # Top light / bottom shade per block.
            d.line([(x + 8, y0 + 6), (x + w - 8, y0 + 6)],
                   fill=(222, 220, 202), width=6)
            d.line([(x + 8, y0 + row_h - 7), (x + w - 8, y0 + row_h - 7)],
                   fill=(36, 38, 34), width=8)
            x += w
    # Cracks.
    for _ in range(26):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        pts = [(x, y)]
        for _ in range(rng.randint(3, 7)):
            x += rng.uniform(-26, 26)
            y += rng.uniform(8, 34)
            pts.append((x, y))
        d.line(pts, fill=(30, 32, 28), width=4)
    speckle(img, rng, 3200, [(66, 68, 62), (190, 188, 172), (104, 104, 96)], 2)
    # Moss patches, heavier toward the bottom.
    for _ in range(int(700 * moss)):
        x = rng.uniform(0, S)
        y = S * (rng.random() ** 0.55)
        r = rng.uniform(2, 9)
        col = rng.choice([(84, 116, 64), (104, 138, 76), (64, 96, 56)])
        d.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6],
                  fill=col + (rng.randint(70, 170),))
    return img.filter(ImageFilter.GaussianBlur(0.7))


def flagstone():
    rng = random.Random(41)
    img = Image.new("RGB", (S, S), (66, 70, 64))
    d = ImageDraw.Draw(img)
    cells = 4
    cs = S // cells
    for gy in range(cells):
        for gx in range(cells):
            tone = rng.randint(-16, 18)
            fill = (132 + tone, 130 + tone, 118 + tone)
            inset = rng.randint(4, 10)
            d.rounded_rectangle(
                [gx * cs + inset, gy * cs + inset,
                 (gx + 1) * cs - inset, (gy + 1) * cs - inset],
                radius=16, fill=fill)
            d.line([(gx * cs + inset + 6, gy * cs + inset + 5),
                    ((gx + 1) * cs - inset - 6, gy * cs + inset + 5)],
                   fill=(198, 196, 182), width=3)
    speckle(img, rng, 2800, [(70, 72, 66), (192, 190, 176)], 2)
    speckle(img, rng, 500, [(88, 120, 68), (108, 140, 80)], 3.4)
    return img.filter(ImageFilter.GaussianBlur(0.7))


def lantern_paper():
    """Warm glowing paper with vertical ribs."""
    rng = random.Random(53)
    img = Image.new("RGB", (S, S), (255, 214, 130))
    d = ImageDraw.Draw(img)
    for x in range(S):
        t = (x % 64) / 64
        shade = 0.58 + 0.55 * math.sin(math.pi * t)
        d.line([(x, 0), (x, S)],
               fill=(int(255 * shade), int(200 * shade), int(118 * shade)))
    for y in range(0, S, 128):
        d.line([(0, y), (S, y)], fill=(196, 128, 62), width=3)
    speckle(img, rng, 900, [(255, 226, 160), (214, 150, 78)], 1.6)
    return img.filter(ImageFilter.GaussianBlur(0.8))


def crystal():
    """Diagonal facet bands for moon-crystal shards."""
    rng = random.Random(67)
    img = Image.new("RGB", (S, S), (150, 216, 242))
    d = ImageDraw.Draw(img)
    for i in range(-S, S * 2, 46):
        tone = rng.randint(-30, 34)
        col = (150 + tone, 216 + tone // 2, 242)
        d.polygon([(i, S), (i + 46, S), (i + 46 + S // 2, 0), (i + S // 2, 0)],
                  fill=tuple(max(0, min(255, v)) for v in col))
        d.line([(i, S), (i + S // 2, 0)], fill=(238, 252, 255), width=3)
    speckle(img, rng, 700, [(255, 255, 255), (96, 178, 222)], 1.8)
    return img.filter(ImageFilter.GaussianBlur(0.6))


def mud():
    """Wet pond-edge mud with ripple rings."""
    rng = random.Random(71)
    img = Image.new("RGB", (S, S), (62, 74, 58))
    d = ImageDraw.Draw(img)
    for _ in range(90):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(18, 70)
        col = rng.choice([(74, 88, 64), (52, 66, 54), (88, 96, 70),
                          (58, 84, 84)])
        d.ellipse([x - r, y - r * 0.45, x + r, y + r * 0.45], fill=col)
    for _ in range(26):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        for r in (10, 20, 32):
            d.ellipse([x - r, y - r * 0.4, x + r, y + r * 0.4],
                      outline=(150, 196, 198), width=2)
    speckle(img, rng, 2400, [(40, 52, 44), (120, 140, 104), (140, 180, 180)], 2)
    speckle(img, rng, 500, [(92, 130, 72), (110, 148, 84)], 3)
    return img.filter(ImageFilter.GaussianBlur(1.0))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    textures = {
        "roof_tiles": roof_tiles(),
        "wood": wood(),
        "wood_dark": wood(base=(92, 62, 38), dark=(60, 40, 22),
                          light=(132, 96, 60), seed=29, planks=3),
        "stone": stone(),
        "stone_mossy": stone(seed=43, moss=1.4),
        "flagstone": flagstone(),
        "lantern_paper": lantern_paper(),
        "crystal": crystal(),
        "mud": mud(),
    }
    for name, img in textures.items():
        img.save(OUT / f"{name}.png")
        print(name, img.size)


if __name__ == "__main__":
    main()
