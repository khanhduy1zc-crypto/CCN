"""Paint visual-only environment props for the old-base (stage-3) maps.

Style target: the existing assets/environment_v025 cutouts (painterly,
detailed, NEAREST-filtered in game).  Sprites are painted at 3x with
gradient shading + speckle texture, then downscaled so edges stay soft
like the neighbouring farmhouse/tree art.  Ground contact sits ~6px above
the canvas bottom because _add_sprite anchors at -height/2 + 12.

Run: python3 tools/build_old_env_props.py
"""
from pathlib import Path
import math
import random

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "environment_v025"
SS = 3  # supersample factor


def C(hexstr, a=255):
    h = hexstr.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(c1, c2, t):
    return tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3)) + (255,)


class Canvas:
    def __init__(self, w, h, seed):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
        self.dr = ImageDraw.Draw(self.im, "RGBA")
        self.rng = random.Random(seed)

    def p(self, pts):
        return [(x * SS, y * SS) for x, y in pts]

    def poly(self, pts, fill, outline=None, ow=1.6):
        self.dr.polygon(self.p(pts), fill=fill)
        if outline:
            self.dr.line(self.p(pts + [pts[0]]), fill=outline, width=int(ow * SS), joint="curve")

    def grad_poly(self, pts, top, bottom, outline=None, ow=1.6):
        """Polygon filled with a vertical gradient (top -> bottom colour)."""
        mask = Image.new("L", self.im.size, 0)
        ImageDraw.Draw(mask).polygon(self.p(pts), fill=255)
        ys = [y for _, y in pts]
        y0, y1 = min(ys) * SS, max(ys) * SS
        grad = Image.new("RGBA", self.im.size)
        gd = ImageDraw.Draw(grad)
        for yy in range(int(y0), int(y1) + 1):
            t = 0 if y1 == y0 else (yy - y0) / (y1 - y0)
            gd.line([(0, yy), (self.im.width, yy)], fill=mix(top, bottom, t))
        self.im.paste(grad, (0, 0), mask)
        self.dr = ImageDraw.Draw(self.im, "RGBA")
        if outline:
            self.dr.line(self.p(pts + [pts[0]]), fill=outline, width=int(ow * SS), joint="curve")

    def ellipse(self, box, fill, outline=None, ow=1.4):
        b = [v * SS for v in box]
        self.dr.ellipse(b, fill=fill, outline=outline, width=int(ow * SS) if outline else 1)

    def line(self, pts, fill, w=1.6):
        self.dr.line(self.p(pts), fill=fill, width=max(1, int(w * SS)), joint="curve")

    def rect(self, box, fill, outline=None, ow=1.4):
        b = [v * SS for v in box]
        self.dr.rectangle(b, fill=fill, outline=outline, width=int(ow * SS) if outline else 1)

    def speckle(self, box, colors, n, rmin=0.5, rmax=1.4):
        x0, y0, x1, y1 = box
        for _ in range(n):
            x = self.rng.uniform(x0, x1)
            y = self.rng.uniform(y0, y1)
            r = self.rng.uniform(rmin, rmax)
            col = self.rng.choice(colors)
            self.dr.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=col)

    def grass_tufts(self, cx, cy, spread=26, n=14, dark="#2e4d2a", light="#5d8a44"):
        for _ in range(n):
            x = cx + self.rng.uniform(-spread, spread)
            y = cy + self.rng.uniform(-3, 3)
            hgt = self.rng.uniform(5, 11)
            lean = self.rng.uniform(-3.5, 3.5)
            col = C(light) if self.rng.random() < 0.5 else C(dark)
            self.line([(x, y), (x + lean, y - hgt)], col, 1.3)

    def save(self, name):
        im = self.im.resize((self.w, self.h), Image.LANCZOS)
        # Trim fully transparent border rows/cols would shift the anchor;
        # keep canvas size so _add_sprite ground offset stays predictable.
        im.save(OUT / f"{name}.png")
        print("wrote", name, im.size)


STONE_HI, STONE, STONE_LO, STONE_DK = C("#b7b2a4"), C("#8f8b7e"), C("#66635a"), C("#3c3a34")
MOSS, MOSS_DK = C("#5d7a3c"), C("#3d5527")
WOOD_HI, WOOD, WOOD_LO, WOOD_DK = C("#a67c52"), C("#7d5a38"), C("#573d24"), C("#37260f")


def stone_stele():
    """Bia da son trai: engraved stele on stepped plinth, moss at base."""
    cv = Canvas(88, 122, 11)
    cx = 44
    # stepped plinth (iso slabs)
    cv.grad_poly([(cx - 30, 108), (cx, 96), (cx + 30, 108), (cx, 118)], STONE, STONE_LO, STONE_DK, 1.6)
    cv.grad_poly([(cx - 24, 100), (cx, 90), (cx + 24, 100), (cx, 109)], STONE_HI, STONE, STONE_DK, 1.5)
    # stele body with rounded top
    body = [(cx - 17, 96), (cx - 17, 34)]
    for i in range(9):
        a = math.pi - i * math.pi / 8
        body.append((cx + 17 * math.cos(a), 34 - 15 * math.sin(a)))
    body.append((cx + 17, 96))
    cv.grad_poly(body, C("#a8a294"), C("#77736a"), STONE_DK, 2.0)
    # side shade + top light
    cv.poly([(cx + 8, 24), (cx + 17, 34), (cx + 17, 96), (cx + 8, 96)], C("#5d5a52", 110))
    cv.line([(cx - 15, 40), (cx - 15, 92)], C("#c9c4b4", 160), 2.2)
    # carved border + glyph columns (abstract carved strokes, dark inset)
    cv.rect([cx - 12, 30, cx + 12, 90], None, C("#4c4a43"), 1.4)
    rng = cv.rng
    for col_x in (cx - 6, cx + 4):
        y = 36
        while y < 84:
            for _ in range(rng.randint(2, 4)):
                x0 = col_x + rng.uniform(-3, 1)
                if rng.random() < 0.55:
                    cv.line([(x0, y), (x0 + rng.uniform(3, 6), y)], C("#45423b"), 1.7)
                else:
                    cv.line([(x0 + 2, y - 2), (x0 + 2, y + 3)], C("#45423b"), 1.7)
                y += rng.uniform(2.5, 4)
            y += 3.5
    # cracks + weathering + moss
    cv.line([(cx + 13, 46), (cx + 9, 58), (cx + 12, 70)], C("#4a4841"), 1.2)
    cv.speckle([cx - 16, 24, cx + 16, 94], [C("#98948a", 150), C("#6e6a60", 150)], 130, 0.4, 1.1)
    cv.speckle([cx - 26, 96, cx + 26, 112], [MOSS, MOSS_DK], 60, 0.6, 1.8)
    cv.grass_tufts(cx, 114, 30, 16)
    cv.save("stone_stele")


def stone_lantern():
    """Den da: stacked stone lantern with warm lit window."""
    cv = Canvas(68, 102, 22)
    cx = 34
    cv.grad_poly([(cx - 17, 92), (cx, 84), (cx + 17, 92), (cx, 99)], STONE, STONE_LO, STONE_DK, 1.5)
    cv.grad_poly([(cx - 6, 88), (cx + 6, 88), (cx + 5, 62), (cx - 5, 62)], STONE_HI, STONE_LO, STONE_DK, 1.5)
    cv.grad_poly([(cx - 13, 62), (cx, 56), (cx + 13, 62), (cx, 68)], STONE_HI, STONE, STONE_DK, 1.5)
    # fire box with glowing window
    cv.grad_poly([(cx - 11, 56), (cx + 11, 56), (cx + 11, 36), (cx - 11, 36)], C("#9a968a"), C("#6d6a61"), STONE_DK, 1.7)
    cv.rect([cx - 6, 41, cx + 6, 52], C("#ffd98a"), C("#4c3a1e"), 1.4)
    cv.line([(cx, 41), (cx, 52)], C("#8a5f24"), 1.4)
    cv.line([(cx - 6, 46), (cx + 6, 46)], C("#8a5f24"), 1.2)
    cv.ellipse([cx - 3, 43, cx + 3, 50], C("#fff3c4"))
    # roof: wide iso cap with upturned corners + jewel knob
    cv.grad_poly([(cx - 22, 38), (cx, 23), (cx + 22, 38), (cx + 15, 40), (cx, 30), (cx - 15, 40)],
                 C("#7e7a6f"), C("#4e4c45"), STONE_DK, 1.7)
    for dx in (-14, -7, 0, 7, 14):
        cv.line([(cx + dx * 0.35, 26), (cx + dx, 37)], C("#3f3d37", 170), 1.4)
    cv.line([(cx - 22, 38), (cx - 25, 32)], STONE_DK, 2.4)
    cv.line([(cx + 22, 38), (cx + 25, 32)], STONE_DK, 2.4)
    cv.ellipse([cx - 4, 14, cx + 4, 24], STONE_HI, STONE_DK, 1.4)
    cv.speckle([cx - 20, 26, cx + 20, 40], [MOSS, C("#8f8b7e", 160)], 40, 0.5, 1.4)
    cv.speckle([cx - 12, 60, cx + 12, 94], [MOSS_DK, C("#7a766b", 150)], 45, 0.4, 1.2)
    cv.grass_tufts(cx, 97, 20, 12)
    cv.save("stone_lantern")


def gu_jars():
    """Chum co: earthen Gu jars, cloth-sealed lids, one tipped over."""
    cv = Canvas(100, 76, 33)

    def jar(cx, base, w, h, body_hi, body_lo):
        pts = []
        for i in range(13):
            t = i / 12
            ang = math.pi * (1 - t)
            pts.append((cx + (w / 2) * math.cos(ang), base - h * 0.52 - (h * 0.48) * math.sin(ang) * 0.55))
        # build silhouette: neck -> shoulder -> belly -> foot
        sil = [(cx - w * 0.20, base - h), (cx + w * 0.20, base - h),
               (cx + w * 0.30, base - h * 0.86), (cx + w * 0.50, base - h * 0.55),
               (cx + w * 0.44, base - h * 0.18), (cx + w * 0.30, base),
               (cx - w * 0.30, base), (cx - w * 0.44, base - h * 0.18),
               (cx - w * 0.50, base - h * 0.55), (cx - w * 0.30, base - h * 0.86)]
        cv.grad_poly(sil, body_hi, body_lo, C("#2e2013"), 1.7)
        cv.line([(cx - w * 0.30, base - h * 0.80), (cx - w * 0.38, base - h * 0.35)], C("#e8c9a0", 120), 2.4)
        # rope band + cloth lid
        cv.line([(cx - w * 0.24, base - h * 0.90), (cx + w * 0.24, base - h * 0.90)], C("#8a6a3c"), 2.2)
        cv.ellipse([cx - w * 0.26, base - h - 5, cx + w * 0.26, base - h + 4], C("#9c3d34"), C("#5c2019"), 1.4)
        cv.line([(cx - w * 0.26, base - h), (cx + w * 0.26, base - h)], C("#c96a5a"), 1.4)
        cv.speckle([cx - w * 0.4, base - h * 0.8, cx + w * 0.4, base - 3],
                   [C("#000000", 45), C("#ffe0b8", 55)], 26, 0.4, 0.9)

    jar(34, 70, 46, 52, C("#9a6a44"), C("#5f3d22"))
    jar(68, 72, 38, 42, C("#8a7a52"), C("#54482c"))
    jar(86, 70, 26, 28, C("#7d5a3a"), C("#4c3319"))
    cv.grass_tufts(50, 73, 42, 12)
    cv.save("gu_jars")


def fallen_bamboo():
    """Tre nga: fallen bamboo culms with leaf sprays (Suoi Thanh Truc)."""
    cv = Canvas(144, 70, 44)
    rng = cv.rng

    def culm(x0, y0, x1, y1, thick, hi, lo):
        dx, dy = x1 - x0, y1 - y0
        ln = math.hypot(dx, dy)
        nx, ny = -dy / ln * thick / 2, dx / ln * thick / 2
        cv.grad_poly([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)],
                     hi, lo, C("#24351c"), 1.4)
        # node rings
        for t in (0.22, 0.45, 0.68, 0.88):
            px, py = x0 + dx * t, y0 + dy * t
            cv.line([(px + nx, py + ny), (px - nx, py - ny)], C("#d8e6b0", 200), 1.8)
        cv.line([(x0 + nx * 0.4, y0 + ny * 0.4), (x1 + nx * 0.4, y1 + ny * 0.4)], C("#cfe3a2", 130), 1.6)

    def leaves(cx, cy, n=16, spread=20):
        for _ in range(n):
            a = rng.uniform(-2.6, -0.4)
            ln = rng.uniform(11, 22)
            ex, ey = cx + math.cos(a) * ln, cy + math.sin(a) * ln * 0.7
            col = C("#6fa04c") if rng.random() < 0.5 else C("#47703a")
            cv.line([(cx, cy), (ex, ey)], col, 2.3)
            cv.line([(ex, ey), (ex + rng.uniform(-4, 4), ey + rng.uniform(2, 6))], col, 1.3)

    culm(8, 56, 128, 34, 9, C("#6d9448"), C("#3d5a2a"))
    culm(18, 64, 136, 48, 7, C("#7aa653"), C("#47632f"))
    culm(30, 48, 108, 24, 6, C("#739c4c"), C("#415e2c"))
    # cut ends
    cv.ellipse([2, 50, 14, 62], C("#e3d9ae"), C("#5c6e35"), 1.4)
    cv.ellipse([5, 53, 11, 59], C("#b9ac7c"))
    leaves(118, 32, 30, 22)
    leaves(96, 26, 24, 18)
    leaves(52, 40, 18, 16)
    leaves(128, 46, 16, 14)
    leaves(30, 50, 12, 12)
    cv.grass_tufts(72, 66, 58, 18)
    cv.save("fallen_bamboo")


def stream_rocks():
    """Da suoi: wet mossy boulders for stream banks."""
    cv = Canvas(108, 62, 55)

    def rock(cx, base, w, h, hi, lo):
        pts = [(cx - w / 2, base), (cx - w * 0.42, base - h * 0.55), (cx - w * 0.18, base - h),
               (cx + w * 0.16, base - h * 0.94), (cx + w * 0.44, base - h * 0.5), (cx + w / 2, base)]
        cv.grad_poly(pts, hi, lo, C("#2c2f2c"), 1.7)
        cv.line([(cx - w * 0.18, base - h + 2), (cx - w * 0.05, base - h * 0.45), (cx + w * 0.1, base - 4)],
                C("#3a3d3a", 160), 1.4)
        cv.speckle([cx - w * 0.4, base - h, cx + w * 0.4, base - 2],
                   [C("#cfd4cc", 130), C("#43463f", 140)], 70, 0.4, 1.1)
        cv.speckle([cx - w * 0.35, base - h, cx + w * 0.3, base - h * 0.45],
                   [MOSS, C("#7d9a4e")], 42, 0.6, 1.7)

    rock(36, 56, 58, 40, C("#a9ada4"), C("#5f645c"))
    rock(74, 58, 48, 30, C("#9aa094"), C("#565b52"))
    rock(94, 58, 28, 18, C("#b2b6ac"), C("#6a6f66"))
    rock(14, 58, 24, 15, C("#a2a69c"), C("#5f645c"))
    cv.grass_tufts(54, 59, 48, 16)
    cv.save("stream_rocks")


def market_stall():
    """Sap cho: cloth-roof market stall with goods (Cho Nho duoi chan nui)."""
    cv = Canvas(160, 134, 66)
    rng = cv.rng
    # posts
    for x, top in ((26, 52), (134, 52), (44, 40), (116, 40)):
        cv.rect([x - 3, top, x + 3, 122], WOOD, WOOD_DK, 1.3)
    # counter box (iso front + top)
    cv.grad_poly([(30, 92), (130, 92), (130, 122), (30, 122)], WOOD, WOOD_LO, WOOD_DK, 1.7)
    cv.grad_poly([(22, 92), (46, 78), (138, 78), (130, 92)], WOOD_HI, WOOD, WOOD_DK, 1.6)
    for x in range(42, 126, 14):
        cv.line([(x, 94), (x, 120)], C("#4a3319", 170), 1.5)
    cv.line([(30, 106), (130, 106)], C("#4a3319", 150), 1.5)
    # goods: herb bundles, jars, ore chunks, cloth bolts on counter
    for gx in (44, 60, 76):
        cv.ellipse([gx - 8, 66, gx + 8, 80], C("#5d8a44"), C("#2e4d2a"), 1.3)
        cv.speckle([gx - 7, 67, gx + 7, 79], [C("#8fbf66"), C("#3d662f")], 26, 0.5, 1.2)
    for gx, col in ((94, "#9a6a44"), (108, "#7d5a3a")):
        cv.ellipse([gx - 7, 62, gx + 7, 80], C(col), C("#2e2013"), 1.3)
        cv.ellipse([gx - 5, 60, gx + 5, 66], C("#9c3d34"), C("#5c2019"), 1.1)
    for gx in (120, 128):
        cv.poly([(gx - 5, 80), (gx, 70), (gx + 6, 80)], C("#8b93a0"), C("#3c4048"), 1.2)
    # hanging lanterns under roof edge
    for gx in (38, 80, 122):
        cv.line([(gx, 46), (gx, 54)], WOOD_DK, 1.4)
        cv.ellipse([gx - 6, 54, gx + 6, 68], C("#c94f3d"), C("#6e2418"), 1.3)
        cv.line([(gx - 6, 61), (gx + 6, 61)], C("#e8a13c"), 1.5)
    # cloth roof: sloped awning with stripes + scalloped edge
    roof = [(14, 52), (52, 18), (124, 18), (146, 52)]
    cv.grad_poly(roof, C("#b8a888"), C("#8a7a5c"), C("#4c3f28"), 1.9)
    for i in range(7):
        t0, t1 = i / 7, (i + 0.5) / 7
        top0 = (52 + (124 - 52) * t0, 18)
        top1 = (52 + (124 - 52) * t1, 18)
        bot0 = (14 + (146 - 14) * t0, 52)
        bot1 = (14 + (146 - 14) * t1, 52)
        if i % 2 == 0:
            cv.poly([top0, top1, bot1, bot0], C("#a03d31", 215))
    cv.line([(52, 18), (124, 18)], C("#5c4a2e"), 3.0)
    for i in range(11):
        x = 16 + i * 12.8
        cv.ellipse([x, 48, x + 12, 58], C("#9c4a3a") if i % 2 else C("#a8946e"), C("#4c3f28"), 1.1)
    cv.speckle([20, 22, 140, 50], [C("#000000", 45), C("#ffffff", 50)], 90, 0.4, 1.0)
    cv.grass_tufts(80, 128, 62, 10)
    cv.save("market_stall")


def market_crates():
    """Thung cho: stacked crates, barrel and grain sacks."""
    cv = Canvas(108, 80, 77)

    def crate(x, y, w, h):
        cv.grad_poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], WOOD_HI, WOOD_LO, WOOD_DK, 1.6)
        cv.grad_poly([(x, y), (x + 8, y - 7), (x + w + 8, y - 7), (x + w, y)], C("#c49a68"), WOOD, WOOD_DK, 1.4)
        cv.poly([(x + w, y), (x + w + 8, y - 7), (x + w + 8, y + h - 7), (x + w, y + h)], C("#6b4c2a"), WOOD_DK, 1.4)
        cv.line([(x, y), (x + w, y + h)], C("#4a3319", 160), 1.6)
        cv.line([(x + w, y), (x, y + h)], C("#4a3319", 160), 1.6)
        cv.speckle([x + 2, y + 2, x + w - 2, y + h - 2], [C("#000000", 50), C("#ffe0b8", 60)], 36, 0.4, 0.9)

    crate(10, 38, 40, 34)
    crate(20, 12, 34, 28)
    # barrel
    bx, by = 76, 74
    sil = [(bx - 13, by - 38), (bx + 13, by - 38), (bx + 16, by - 20), (bx + 13, by),
           (bx - 13, by), (bx - 16, by - 20)]
    cv.grad_poly(sil, C("#96683e"), C("#5f3f20"), WOOD_DK, 1.6)
    cv.ellipse([bx - 13, by - 43, bx + 13, by - 33], C("#b98a58"), WOOD_DK, 1.4)
    for yy in (by - 30, by - 12):
        cv.line([(bx - 15, yy), (bx + 15, yy)], C("#3a3a3e"), 2.4)
    for xx in (-8, 0, 8):
        cv.line([(bx + xx, by - 36), (bx + xx * 1.15, by - 2)], C("#4a3319", 140), 1.3)
    # grain sack leaning on crates
    cv.ellipse([52, 44, 80, 76], C("#b3a078"), C("#5c4c2e"), 1.5)
    cv.poly([(60, 46), (66, 36), (72, 46)], C("#9c8a5e"), C("#5c4c2e"), 1.3)
    cv.line([(58, 56), (74, 56)], C("#8a764e"), 1.6)
    cv.speckle([54, 46, 78, 74], [C("#8a764e", 150), C("#d8c8a0", 150)], 40, 0.4, 1.0)
    cv.grass_tufts(54, 77, 48, 12)
    cv.save("market_crates")


def beast_bones():
    """Xuong thu: ribcage and horned skull of a fallen beast."""
    cv = Canvas(120, 70, 88)
    BONE, BONE_LO, BONE_DK = C("#e6ddc4"), C("#b8ac8c"), C("#6e6350")
    # spine
    cv.line([(14, 52), (86, 44)], BONE_LO, 5.0)
    cv.line([(14, 50), (86, 42)], BONE, 2.4)
    # ribs arching up from spine
    for i, x in enumerate(range(24, 84, 9)):
        hgt = 30 - abs(i - 3) * 3.2
        pts = []
        p0, p1, p2 = (x - 4, 52 - hgt * 0.30), (x + 1, 50 - hgt), (x + 11, 57)
        for j in range(13):
            t = j / 12
            pts.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
                        (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]))
        cv.line(pts, BONE_LO, 4.2)
        cv.line([(px - 0.8, py - 0.8) for px, py in pts], BONE, 1.9)
    # skull with horns at right end
    sx, sy = 98, 46
    cv.ellipse([sx - 13, sy - 12, sx + 13, sy + 12], BONE, BONE_DK, 1.6)
    cv.poly([(sx + 6, sy - 2), (sx + 20, sy + 3), (sx + 7, sy + 10)], BONE_LO, BONE_DK, 1.4)
    cv.ellipse([sx - 6, sy - 5, sx + 2, sy + 4], C("#3a3428"))
    cv.ellipse([sx + 5, sy - 4, sx + 10, sy + 2], C("#4a4234"))
    for sgn in (-1, 1):
        pts = [(sx + sgn * 9, sy - 10), (sx + sgn * 20, sy - 20), (sx + sgn * 24, sy - 30)]
        cv.line(pts, BONE_LO, 4.6)
        cv.line(pts, C("#d8cdb0"), 2.0)
    for tx in range(4):
        cv.line([(sx + 9 + tx * 3, sy + 8), (sx + 9 + tx * 3, sy + 13)], BONE, 1.8)
    # scattered loose bones
    cv.line([(8, 62), (26, 58)], BONE_LO, 4.0)
    cv.ellipse([4, 57, 12, 65], BONE, BONE_DK, 1.2)
    cv.ellipse([23, 54, 31, 62], BONE, BONE_DK, 1.2)
    cv.speckle([10, 20, 112, 62], [C("#8a7c5c", 120)], 40, 0.4, 1.0)
    cv.grass_tufts(56, 66, 52, 16, dark="#3a4a30", light="#67784c")
    cv.save("beast_bones")


if __name__ == "__main__":
    stone_stele()
    stone_lantern()
    gu_jars()
    fallen_bamboo()
    stream_rocks()
    market_stall()
    market_crates()
    beast_bones()
