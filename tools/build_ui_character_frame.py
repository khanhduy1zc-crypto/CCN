"""Generate ornate xianxia HUD frame assets (smooth pre-rendered look, no pixel art).

Outputs (assets/ui/):
  character_frame.png  1568x736 (392x184 @4x) frame with transparent portrait window
  hero_portrait_hud.png enhanced face crop of the approved hero portrait
  bar_track.png / bar_fill_hp.png / bar_fill_essence.png  gradient meters
  panel_frame.png      512x512 nine-patch ornate panel (sub-panel/minimap/hotbar)
  minimap_frame.png    824x580 (206x145 @4x) frame with transparent centre
Design coords (392x184): portrait window x16 y16 w104 h152; text column x136.
"""
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
import math, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui")
os.makedirs(OUT, exist_ok=True)
S = 4  # supersample

GOLD_D = (122, 90, 38); GOLD = (201, 162, 82); GOLD_L = (246, 220, 150)
JADE_D = (10, 52, 48); JADE = (32, 122, 104); JADE_L = (110, 231, 195)
INK = (6, 20, 24)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vgrad(w, h, top, bottom):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=lerp(top, bottom, y / max(h - 1, 1)))
    return img


def rounded_mask(w, h, r):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], r, fill=255)
    return m


def metal_border(d, box, r, width):
    """Layered gold/jade bevel border."""
    x0, y0, x1, y1 = box
    layers = [(GOLD_D, width), (GOLD_L, width * 0.55), (GOLD, width * 0.38),
              (JADE_D, width * 0.22), (JADE_L, max(2, width * 0.07))]
    inset = 0
    for color, wdt in layers:
        d.rounded_rectangle([x0 + inset, y0 + inset, x1 - inset, y1 - inset],
                            max(r - inset, 2), outline=color, width=max(int(wdt), 1))
        inset += wdt * 0.62
    return inset


def cloud_scroll(d, cx, cy, r, flip_x=1, flip_y=1, color=GOLD):
    """Stylised cloud (van may) spiral ornament."""
    for k, rr in enumerate((r, r * 0.66, r * 0.38)):
        bbox = [cx - rr, cy - rr, cx + rr, cy + rr]
        start = 200 if flip_x > 0 else -20
        d.arc(bbox, start, start + 300, fill=lerp(color, GOLD_L, k * 0.3),
              width=max(int(r * 0.16), 2))
    ex = cx + flip_x * r * 1.55
    d.line([(cx + flip_x * r * 0.7, cy + flip_y * r * 0.55), (ex, cy + flip_y * r * 0.55)],
           fill=color, width=max(int(r * 0.16), 2))
    d.ellipse([ex - r * 0.16, cy + flip_y * r * 0.55 - r * 0.16,
               ex + r * 0.16, cy + flip_y * r * 0.55 + r * 0.16], fill=GOLD_L)


def crescent(img, cx, cy, r, color=(250, 238, 190)):
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([cx - r * 1.9, cy - r * 1.9, cx + r * 1.9, cy + r * 1.9],
               fill=(190, 240, 210, 70))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(r * 0.7)))
    d = ImageDraw.Draw(img)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color + (255,))
    d.ellipse([cx - r * 0.25, cy - r * 1.08, cx + r * 1.55, cy + r * 0.72],
              fill=(0, 0, 0, 0))


def crescent_cut(base_rgba, cx, cy, r):
    """Crescent via mask subtraction so it works over any background."""
    mask = Image.new("L", base_rgba.size, 0)
    md = ImageDraw.Draw(mask)
    md.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    md.ellipse([cx - r * 0.2, cy - r * 1.1, cx + r * 1.6, cy + r * 0.7], fill=0)
    glow = Image.new("RGBA", base_rgba.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([cx - r * 2, cy - r * 2, cx + r * 2, cy + r * 2],
                                 fill=(170, 235, 205, 80))
    base_rgba.alpha_composite(glow.filter(ImageFilter.GaussianBlur(r * 0.8)))
    moon = Image.new("RGBA", base_rgba.size, (252, 240, 196, 255))
    base_rgba.paste(moon, (0, 0), mask)


def bamboo_silhouette(img, x, y, h, alpha=46):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for i, dx in enumerate((0, 26 * S // 2, 52 * S // 2)):
        bx = x + dx
        seg = h // 5
        for j in range(5):
            top = y + j * seg
            d.rounded_rectangle([bx, top + 3, bx + 7 * S // 2, top + seg - 3],
                                6, fill=(90, 190, 150, alpha))
        for j in range(7):
            ly = y + int(h * (0.08 + j * 0.11))
            side = 1 if j % 2 == 0 else -1
            d.line([(bx + 4, ly), (bx + 4 + side * 34, ly - 20)],
                   fill=(110, 210, 165, alpha + 14), width=5)
    img.alpha_composite(layer)


def gem(d, cx, cy, r, color=JADE_L):
    d.polygon([(cx, cy - r), (cx + r * 0.72, cy), (cx, cy + r), (cx - r * 0.72, cy)],
              fill=color, outline=GOLD_L, width=2)
    d.polygon([(cx, cy - r * 0.55), (cx + r * 0.34, cy), (cx, cy + r * 0.55),
               (cx - r * 0.34, cy)], fill=(225, 255, 244))


def character_frame():
    W, H = 392 * S, 184 * S
    img = vgrad(W, H, (16, 52, 54), (5, 18, 22)).convert("RGBA")
    # radial moonlight wash from top-right
    wash = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    wd = ImageDraw.Draw(wash)
    for r in range(560, 0, -40):
        wd.ellipse([W - 240 - r, -r // 2, W - 240 + r, r], fill=(120, 220, 190, 7))
    img.alpha_composite(wash.filter(ImageFilter.GaussianBlur(30)))
    bamboo_silhouette(img, W - 150, 26, H - 60, 40)
    # faint gu-scale pattern bottom
    pat = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pat)
    for row in range(3):
        for col in range(16):
            cx = 560 + col * 62 + (31 if row % 2 else 0)
            cy = H - 66 + row * 26
            pd.arc([cx - 30, cy - 30, cx + 30, cy + 30], 15, 165,
                   fill=(140, 220, 190, 26), width=3)
    img.alpha_composite(pat)
    d = ImageDraw.Draw(img)
    # portrait window: punch transparent hole, then trim
    px, py, pw, ph = 16 * S, 16 * S, 104 * S, 152 * S
    hole = Image.new("L", (W, H), 0)
    ImageDraw.Draw(hole).rounded_rectangle([px, py, px + pw, py + ph], 10 * S, fill=255)
    alpha = img.split()[3]
    img.putalpha(Image.composite(Image.new("L", (W, H), 0), alpha, hole))
    d = ImageDraw.Draw(img)
    metal_border(d, [px - 5 * S, py - 5 * S, px + pw + 5 * S, py + ph + 5 * S], 13 * S, 5 * S)
    # divider under name block
    dy = 64 * S
    for i, col in enumerate((GOLD, JADE_L, GOLD)):
        d.line([(136 * S, dy + i * 3), (W - 30 * S, dy + i * 3)], fill=col, width=2)
    gem(d, 136 * S, dy + 3, 7 * S)
    gem(d, W - 30 * S, dy + 3, 7 * S)
    crescent_cut(img, W - 44 * S, 34 * S, 15 * S)
    d = ImageDraw.Draw(img)
    metal_border(d, [2 * S, 2 * S, W - 2 * S, H - 2 * S], 14 * S, 6 * S)
    cloud_scroll(d, 30 * S, 26 * S, 11 * S, 1, 1)
    cloud_scroll(d, W - 24 * S, H - 20 * S, 8 * S, -1, -1)
    cloud_scroll(d, 30 * S, H - 26 * S, 9 * S, 1, -1, JADE)
    for cx, cy in ((W // 2, 8 * S), (W // 2, H - 8 * S)):
        gem(d, cx, cy, 6 * S)
    img.putalpha(Image.composite(img.split()[3], Image.new("L", (W, H), 0),
                                 rounded_mask(W, H, 14 * S)))
    # re-punch portrait hole after outer mask composite kept it; ensure hole clear
    alpha = img.split()[3]
    img.putalpha(Image.composite(Image.new("L", (W, H), 0), alpha, hole))
    img.save(os.path.join(OUT, "character_frame.png"))


def hero_portrait():
    src = Image.open(os.path.join(
        ROOT, "assets/approved_models/portraits/01_Phuong_Nguyen_portrait.png")).convert("RGB")
    # face crop: head/shoulders, exclude palette swatches at bottom
    crop = src.crop((18, 8, 152, 196)).resize((416, 608), Image.LANCZOS)
    crop = ImageEnhance.Brightness(crop).enhance(1.22)
    crop = ImageEnhance.Color(crop).enhance(1.12)
    crop = ImageEnhance.Contrast(crop).enhance(1.05)
    img = crop.convert("RGBA")
    # moon glow behind head + vignette
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([90, 20, 400, 330], fill=(150, 235, 205, 66))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(46)))
    vig = Image.new("L", img.size, 0)
    vd = ImageDraw.Draw(vig)
    for i in range(60):
        vd.rounded_rectangle([i, i, img.width - i, img.height - i], 40, outline=90)
    dark = Image.new("RGBA", img.size, (2, 10, 12, 255))
    img = Image.composite(dark, img, vig.filter(ImageFilter.GaussianBlur(18)))
    img.save(os.path.join(OUT, "hero_portrait_hud.png"))


def bar(name, top, mid, bottom, glow):
    W, H = 512, 64
    img = vgrad(W, H, top, bottom).convert("RGBA")
    d = ImageDraw.Draw(img)
    d.rectangle([0, H // 2, W, H], fill=mid + (120,))
    # gloss
    gloss = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(gloss).rounded_rectangle([6, 5, W - 6, H // 2], 12,
                                            fill=(255, 255, 255, 110))
    img.alpha_composite(gloss.filter(ImageFilter.GaussianBlur(4)))
    d = ImageDraw.Draw(img)
    for x in range(64, W, 64):  # segment ticks
        d.line([(x, 8), (x, H - 8)], fill=(0, 0, 0, 38), width=3)
        d.line([(x + 3, 8), (x + 3, H - 8)], fill=(255, 255, 255, 46), width=2)
    d.rounded_rectangle([1, 1, W - 2, H - 2], 14, outline=glow, width=3)
    img.putalpha(rounded_mask(W, H, 14))
    img.save(os.path.join(OUT, name))


def bar_track():
    W, H = 512, 64
    img = vgrad(W, H, (24, 34, 36), (8, 14, 16)).convert("RGBA")
    d = ImageDraw.Draw(img)
    for x in range(64, W, 64):
        d.line([(x, 8), (x, H - 8)], fill=(255, 255, 255, 22), width=2)
    metal_border(d, [2, 2, W - 3, H - 3], 14, 7)
    img.putalpha(rounded_mask(W, H, 14))
    img.save(os.path.join(OUT, "bar_track.png"))


def panel_frame():
    W = H = 512
    img = vgrad(W, H, (15, 48, 50), (6, 19, 23)).convert("RGBA")
    bamboo_silhouette(img, W - 120, 30, H - 70, 30)
    d = ImageDraw.Draw(img)
    metal_border(d, [4, 4, W - 5, H - 5], 36, 16)
    cloud_scroll(d, 52, 46, 26, 1, 1)
    cloud_scroll(d, W - 52, 46, 26, -1, 1)
    cloud_scroll(d, 52, H - 46, 26, 1, -1)
    cloud_scroll(d, W - 52, H - 46, 26, -1, -1)
    gem(d, W // 2, 16, 13)
    gem(d, W // 2, H - 16, 13)
    img.putalpha(rounded_mask(W, H, 36))
    img.save(os.path.join(OUT, "panel_frame.png"))


def minimap_frame():
    W, H = 206 * S, 145 * S
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, W - 1, H - 1], 12 * S, fill=(7, 24, 27, 235))
    hole = Image.new("L", (W, H), 0)
    inset = 11 * S
    ImageDraw.Draw(hole).rounded_rectangle(
        [inset, inset, W - inset, H - inset], 6 * S, fill=255)
    img.putalpha(Image.composite(Image.new("L", (W, H), 0), img.split()[3], hole))
    d = ImageDraw.Draw(img)
    metal_border(d, [2 * S, 2 * S, W - 2 * S, H - 2 * S], 12 * S, 6 * S)
    metal_border(d, [inset - 3 * S, inset - 3 * S, W - inset + 3 * S, H - inset + 3 * S],
                 8 * S, 3 * S)
    cloud_scroll(d, 26 * S, 22 * S, 9 * S, 1, 1)
    cloud_scroll(d, W - 26 * S, H - 22 * S, 9 * S, -1, -1)
    crescent_cut(img, W - 30 * S, 24 * S, 10 * S)
    alpha = img.split()[3]
    img.putalpha(Image.composite(Image.new("L", (W, H), 0), alpha, hole))
    img.save(os.path.join(OUT, "minimap_frame.png"))


def panel_frame_wide():
    W, H = 1024, 256
    img = vgrad(W, H, (15, 48, 50), (6, 19, 23)).convert("RGBA")
    bamboo_silhouette(img, W - 150, 16, H - 36, 26)
    d = ImageDraw.Draw(img)
    metal_border(d, [4, 4, W - 5, H - 5], 30, 13)
    cloud_scroll(d, 44, 40, 19, 1, 1)
    cloud_scroll(d, W - 44, H - 40, 19, -1, -1)
    gem(d, W // 2, 13, 10)
    gem(d, W // 2, H - 13, 10)
    img.putalpha(rounded_mask(W, H, 30))
    img.save(os.path.join(OUT, "panel_frame_wide.png"))


def subpanel_frame():
    W, H = 392 * S, 64 * S
    img = vgrad(W, H, (15, 48, 50), (6, 19, 23)).convert("RGBA")
    bamboo_silhouette(img, W - 130, 10, H - 24, 30)
    d = ImageDraw.Draw(img)
    metal_border(d, [2 * S, 2 * S, W - 2 * S, H - 2 * S], 12 * S, 5 * S)
    cloud_scroll(d, 26 * S, 20 * S, 8 * S, 1, 1)
    cloud_scroll(d, W - 26 * S, H - 20 * S, 8 * S, -1, -1)
    gem(d, W // 2, 7 * S, 5 * S)
    img.putalpha(rounded_mask(W, H, 12 * S))
    img.save(os.path.join(OUT, "subpanel_frame.png"))


if __name__ == "__main__":
    character_frame(); hero_portrait(); bar_track()
    bar("bar_fill_hp.png", (255, 150, 130), (205, 62, 58), (120, 22, 30), (255, 190, 160))
    bar("bar_fill_essence.png", (170, 255, 226), (44, 196, 158), (10, 96, 92), (190, 255, 235))
    panel_frame(); panel_frame_wide(); subpanel_frame(); minimap_frame()
    print("wrote", sorted(os.listdir(OUT)))
