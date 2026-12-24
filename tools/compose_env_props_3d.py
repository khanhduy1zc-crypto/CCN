#!/usr/bin/env python3
"""Downscale raw 3D renders (tools/render_env_props_3d.gd) into the final
environment prop sprites and build before/after + in-map previews.

Round 3: detail must READ at real 1280x720 camera size (round 2 only
read zoomed). Stronger contrast/sharpen, dark silhouette outline so
props pop off the grass, warm bloom around lanterns/moon orbs.

Canvas sizes match the previous flat props exactly, so collision,
y-sort and map contracts are unchanged. A soft contact shadow is baked
under each prop, matching the farmhouse/bamboo pre-rendered look.
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / ".scratch" / "raw"
OLD = ROOT / ".scratch" / "old"
ASSETS = ROOT / "assets" / "environment_v025"
DOCS = ROOT / "docs"

CANVAS = {
    "nguyet_dinh": (224, 208),
    "den_da": (64, 104),
    "nguyet_thach": (104, 96),
    "bien_chi": (76, 104),
    "lau_say": (92, 112),
}
LABELS = {
    "nguyet_dinh": "Nguyet Dinh",
    "den_da": "Den da",
    "nguyet_thach": "Nguyet thach",
    "bien_chi": "Bien chi",
    "lau_say": "Lau say",
}


def font(size):
    for path in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"):
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def finalize(name):
    w, h = CANVAS[name]
    img = Image.open(RAW / f"{name}.png").convert("RGBA")
    img = img.resize((w, h), Image.LANCZOS)
    alpha = img.getchannel("A")
    # Round-3 finish: bold contrast/saturation + strong controlled
    # sharpen so tile rows, wood and stone read at 1x game size.
    rgb = img.convert("RGB")
    rgb = ImageEnhance.Contrast(rgb).enhance(1.16)
    rgb = ImageEnhance.Color(rgb).enhance(1.16)
    rgb = ImageEnhance.Brightness(rgb).enhance(1.03)
    rgb = rgb.filter(ImageFilter.UnsharpMask(radius=1.1, percent=135,
                                              threshold=1))
    noise = Image.effect_noise((w, h), 6).convert("RGB")
    rgb = ImageChops.overlay(rgb, noise)
    img = rgb.convert("RGBA")
    img.putalpha(alpha)
    # Warm bloom: bright lantern/orb pixels glow into the surroundings.
    warm = Image.new("RGB", (w, h), (0, 0, 0))
    wp = warm.load()
    rp = rgb.load()
    ap = alpha.load()
    for y in range(h):
        for x in range(w):
            if ap[x, y] > 40:
                r, g, b = rp[x, y]
                if r > 215 and g > 120 and r - b > 95:
                    wp[x, y] = (r, int(g * 0.72), int(b * 0.4))
                elif b > 225 and g > 210 and r > 185:
                    wp[x, y] = (int(r * 0.55), int(g * 0.75), b)
    glow = warm.filter(ImageFilter.GaussianBlur(5))
    glow = ImageEnhance.Brightness(glow).enhance(0.95)
    base = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    base.paste(glow, (0, 0))
    base.putalpha(glow.convert("L").point(lambda v: min(150, v)))
    img = Image.alpha_composite(base, img)
    # Dark silhouette outline (dilated alpha) so props pop off grass
    # and read against terrain at camera distance, farmhouse-style.
    dil = alpha.filter(ImageFilter.MaxFilter(3))
    edge = ImageChops.subtract(dil, alpha)
    outline = Image.new("RGBA", (w, h), (14, 22, 18, 255))
    outline.putalpha(edge.point(lambda v: int(v * 0.85)))
    img = Image.alpha_composite(outline, img)
    # Soft elliptical contact shadow under the prop footprint.
    bbox = img.getchannel("A").getbbox()
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(shadow)
    if bbox:
        sw = (bbox[2] - bbox[0]) * 0.92
        cx = (bbox[0] + bbox[2]) / 2
        d.ellipse([cx - sw / 2, h - 16, cx + sw / 2, h - 2],
                  fill=(10, 26, 20, 110))
    shadow = shadow.filter(ImageFilter.GaussianBlur(4))
    out = Image.alpha_composite(shadow, img)
    out.save(ASSETS / f"{name}.png")
    return out


def preview_sheet(new):
    names = list(CANVAS)
    cell_w, cell_h, head = 300, 300, 64
    sheet = Image.new("RGB", (cell_w * len(names), head + cell_h * 2),
                      (24, 38, 34))
    d = ImageDraw.Draw(sheet)
    d.text((18, 14), "Environment props round 3: round-2 (before, detail lost at 1x) vs "
           "round-3 bold detail that reads at 1280x720 camera size",
           fill=(235, 245, 240), font=font(24))
    for i, name in enumerate(names):
        x = i * cell_w
        d.text((x + 16, head + 8), LABELS[name] + "  BEFORE r2",
               fill=(255, 205, 150), font=font(18))
        d.text((x + 16, head + cell_h + 8), LABELS[name] + "  AFTER r3",
               fill=(150, 255, 205), font=font(18))
        for row, img in enumerate(
                [Image.open(OLD / f"{name}.png").convert("RGBA"),
                 new[name]]):
            scale = min((cell_w - 32) / img.width,
                        (cell_h - 48) / img.height)
            big = img.resize((int(img.width * scale),
                              int(img.height * scale)), Image.LANCZOS)
            bg = Image.new("RGBA", big.size, (52, 84, 62, 255))
            bg.alpha_composite(big)
            sheet.paste(bg.convert("RGB"),
                        (x + (cell_w - big.width) // 2,
                         head + row * cell_h + 38))
    # Context row: existing props that already match the 3D look.
    sheet.save(DOCS / "Env_3DRender_Preview.png")


def in_map(new):
    """1280x720 scene at real camera scale over Dam Nguyet Quang chunks."""
    scene = Image.new("RGBA", (1280, 720), (46, 78, 52, 255))
    chunks = ASSETS / "chunks" / "dam_nguyet_quang"
    # Tile a few real terrain chunks as the ground.
    # Chunk placement matches world/area_view.gd chunk_rect():
    # px=(ox-(oy+11))*42-42, py=(ox+oy)*24-24 for 12x12-tile chunks.
    placed = 0
    for oy in range(0, 72, 12):
        for ox in range(0, 84, 12):
            path = chunks / f"{ox}_{oy}.png"
            if not path.exists():
                continue
            px = (ox - (oy + 11)) * 42 - 42 + 760
            py = (ox + oy) * 24 - 24 - 430
            if -1008 < px < 1280 and -576 < py < 720:
                # Baked at half resolution; game expands x2.
                chunk = Image.open(path).convert("RGBA").resize(
                    (1008, 576), Image.LANCZOS)
                scene.alpha_composite(chunk, (px, py))
                placed += 1
    if placed == 0:
        d = ImageDraw.Draw(scene)
        for y in range(0, 720, 48):
            d.line([(0, y), (1280, y)], fill=(60, 96, 64, 255))
    # Props at native game scale (1x), back-to-front.
    layout = [
        ("bamboo_grove", None, (60, 70)),
        ("farmhouse", None, (760, 80)),
        ("nguyet_dinh", new["nguyet_dinh"], (470, 110)),
        ("lau_say", new["lau_say"], (300, 430)),
        ("nguyet_thach", new["nguyet_thach"], (760, 430)),
        ("den_da", new["den_da"], (390, 400)),
        ("den_da", new["den_da"], (700, 380)),
        ("bien_chi", new["bien_chi"], (880, 470)),
    ]
    for name, img, pos in layout:
        if img is None:
            img = Image.open(ASSETS / f"{name}.png").convert("RGBA")
        scene.alpha_composite(img, pos)
    d = ImageDraw.Draw(scene)
    d.rectangle([0, 0, 1280, 34], fill=(10, 20, 18, 220))
    d.text((14, 7), "1280x720 camera scale - round-3 bold-detail props beside farmhouse "
           "in Dam Nguyet Quang terrain (props at native 1x)",
           fill=(235, 245, 240), font=font(17))
    scene.convert("RGB").save(DOCS / "Env_3DRender_InMap.png")
    # Proof crop: Nguyen Dinh region cut from THIS 1280x720 image and
    # enlarged 2x nearest-neighbour (no separate render), so detail
    # readability at real camera pixels can be judged honestly.
    crop = scene.convert("RGB").crop((430, 70, 760, 360))
    crop = crop.resize((crop.width * 2, crop.height * 2), Image.NEAREST)
    bar = Image.new("RGB", (crop.width, 36), (10, 20, 18))
    ImageDraw.Draw(bar).text(
        (12, 8), "Crop 2x (nearest) from the 1280x720 in-map image above - "
        "Nguyet Dinh at real camera pixels", fill=(235, 245, 240),
        font=font(17))
    out = Image.new("RGB", (crop.width, crop.height + 36), (10, 20, 18))
    out.paste(bar, (0, 0))
    out.paste(crop, (0, 36))
    out.save(DOCS / "Env_3DRender_InMap_Crop2x.png")


def main():
    new = {name: finalize(name) for name in CANVAS}
    for name, img in new.items():
        print(name, img.size, "->", ASSETS / f"{name}.png")
    preview_sheet(new)
    in_map(new)
    print("previews written")


if __name__ == "__main__":
    main()
