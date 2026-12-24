#!/usr/bin/env python3
"""Generate ornate jade/gold 9-slice UI frame textures (smooth, supersampled).

Art direction: deep-jade lacquer panel, double gold bevel border, crescent-moon
corner ornaments with jade gems -- matches the isometric 3D-render look, no
pixel art. Output PNGs are used as StyleBoxTexture in ui/touch_hud.gd.
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "ui"
SS = 4  # supersample factor


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def gradient(size, top, bottom):
    w, h = size
    img = Image.new("RGBA", size)
    px = img.load()
    for y in range(h):
        c = lerp(top, bottom, y / max(1, h - 1))
        for x in range(w):
            px[x, y] = c + (255,)
    return img


def add_noise(img, amount=7, seed=7):
    rng = random.Random(seed)
    noise = Image.new("L", (img.width // 8, img.height // 8))
    noise.putdata([rng.randint(128 - amount, 128 + amount)
                   for _ in range(noise.width * noise.height)])
    noise = noise.resize(img.size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(2))
    base = img.convert("RGB")
    tinted = Image.merge("RGB", [ch.point(lambda v, n=noise: v) for ch in base.split()])
    # soft multiply-ish blend
    gray = noise.convert("RGB")
    blended = Image.blend(base, Image.blend(base, gray, 0.5), 0.10)
    out = blended.convert("RGBA")
    out.putalpha(img.split()[3])
    return out


def rounded_mask(size, radius):
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius, fill=255)
    return mask


def crescent(img, cx, cy, r, color, flip=1):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color)
    cut = Image.new("L", img.size, 0)
    cd = ImageDraw.Draw(cut)
    off = int(r * 0.55) * flip
    cd.ellipse([cx - r + off, cy - r * 0.92, cx + r + off, cy + r * 0.92], fill=255)
    alpha = layer.split()[3]
    from PIL import ImageChops
    layer.putalpha(ImageChops.subtract(alpha, cut))
    img.alpha_composite(layer)


def frame(size, top, bottom, border, inner, radius=14, corners=True, seed=7):
    w, h = size[0] * SS, size[1] * SS
    img = gradient((w, h), top, bottom)
    img = add_noise(img, 8, seed)
    d = ImageDraw.Draw(img, "RGBA")
    r = radius * SS
    # outer gold bevel: bright top-left, dark bottom-right
    for i in range(3 * SS):
        t = i / (3 * SS)
        d.rounded_rectangle([i, i, w - 1 - i, h - 1 - i], r,
                            outline=lerp((246, 220, 160), border, t) + (255,), width=1)
    inset = 5 * SS
    d.rounded_rectangle([inset, inset, w - 1 - inset, h - 1 - inset], r - inset // 2,
                        outline=(20, 34, 30, 255), width=2 * SS)
    inset2 = 8 * SS
    d.rounded_rectangle([inset2, inset2, w - 1 - inset2, h - 1 - inset2],
                        max(2, r - inset2 // 2), outline=inner + (235,), width=max(1, SS))
    # top gloss
    gloss = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(gloss)
    gd.rounded_rectangle([inset2, inset2, w - 1 - inset2, h // 3],
                         max(2, r - inset2 // 2), fill=(255, 255, 240, 13))
    gloss = gloss.filter(ImageFilter.GaussianBlur(12 * SS))
    img.alpha_composite(gloss)
    d = ImageDraw.Draw(img, "RGBA")
    if corners:
        cr = 9 * SS
        for cx, cy, flip in [(16 * SS, 16 * SS, 1), (w - 16 * SS, 16 * SS, -1),
                             (16 * SS, h - 16 * SS, 1), (w - 16 * SS, h - 16 * SS, -1)]:
            crescent(img, cx, cy, cr, (240, 214, 150, 255), flip)
            d = ImageDraw.Draw(img, "RGBA")
            gr = 3 * SS
            d.ellipse([cx - gr, cy - gr, cx + gr, cy + gr], fill=(96, 224, 190, 255))
            d.ellipse([cx - gr // 2, cy - gr // 2, cx, cy], fill=(220, 255, 244, 255))
    mask = rounded_mask((w, h), r)
    img.putalpha(mask)
    return img.resize(size, Image.LANCZOS)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    gold = (176, 146, 84)
    hair = (216, 190, 128)
    specs = {
        "frame_panel.png": frame((256, 256), (24, 62, 58), (8, 30, 32), gold, hair, 16),
        "frame_modal.png": frame((320, 320), (20, 56, 54), (6, 26, 30), gold, hair, 18, seed=11),
        "button_normal.png": frame((160, 64), (30, 78, 70), (12, 42, 42), gold, hair, 12, corners=False, seed=3),
        "button_hover.png": frame((160, 64), (48, 116, 98), (18, 64, 58), (220, 192, 120), (245, 226, 170), 12, corners=False, seed=3),
        "button_pressed.png": frame((160, 64), (16, 52, 50), (26, 84, 66), gold, (150, 240, 205), 12, corners=False, seed=3),
        "slot_frame.png": frame((96, 96), (26, 66, 60), (8, 32, 34), gold, hair, 12, corners=False, seed=5),
        "toast_frame.png": frame((320, 80), (26, 66, 60), (8, 32, 34), gold, hair, 20, seed=9),
    }
    for name, img in specs.items():
        img.save(OUT / name)
        print("wrote", OUT / name, img.size)


if __name__ == "__main__":
    main()
