"""Compose before/after + in-game previews for the character-frame redesign.

After-HUD is composited from the same assets/coords touch_hud.gd uses
(392x184 design space). Background/before come from the user's real
screenshot when present, else a plain map-green backdrop.
"""
from PIL import Image, ImageDraw, ImageFont
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI = os.path.join(ROOT, "assets", "ui")
SHOT = os.path.expanduser(
    "~/workspace/user/media_library/image/Screenshot_2026-12-25_025243.png")
SERIF = "/usr/share/fonts/truetype/noto/NotoSerif-Bold.ttf"
SANS = "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf"
SANS_R = "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf"


def font(path, size):
    return ImageFont.truetype(path, size)


def text(d, xy, s, fnt, fill, anchor="la"):
    d.text((xy[0] + 2, xy[1] + 2), s, font=fnt, fill=(0, 0, 0, 200), anchor=anchor)
    d.text(xy, s, font=fnt, fill=fill, anchor=anchor)


def bar(canvas, x, y, w, h, frac, fill_name):
    track = Image.open(os.path.join(UI, "bar_track.png")).resize((w, h), Image.LANCZOS)
    canvas.alpha_composite(track, (x, y))
    fill = Image.open(os.path.join(UI, fill_name)).resize((w, h), Image.LANCZOS)
    fw = max(int(w * frac), 1)
    canvas.alpha_composite(fill.crop((0, 0, fw, h)), (x, y))


def nine_patch(name, w, h, m, my=None):
    my = m if my is None else my
    src = Image.open(os.path.join(UI, name))
    sw, sh = src.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    xs = [(0, m, 0, m), (m, sw - m, m, w - m), (sw - m, sw, w - m, w)]
    ys = [(0, my, 0, my), (my, sh - my, my, h - my), (sh - my, sh, h - my, h)]
    for sx0, sx1, dx0, dx1 in xs:
        for sy0, sy1, dy0, dy1 in ys:
            if dx1 <= dx0 or dy1 <= dy0:
                continue
            part = src.crop((sx0, sy0, sx1, sy1)).resize((dx1 - dx0, dy1 - dy0), Image.LANCZOS)
            out.alpha_composite(part, (dx0, dy0))
    return out


def hud(scale=1):
    """Character frame + quest sub-panel at design coords, scaled."""
    W, H = 420, 280
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    portrait = Image.open(os.path.join(UI, "hero_portrait_hud.png")).resize(
        (104, 152), Image.LANCZOS)
    img.alpha_composite(portrait, (14 + 16, 12 + 16))
    frame = Image.open(os.path.join(UI, "character_frame.png")).resize(
        (392, 184), Image.LANCZOS)
    img.alpha_composite(frame, (14, 12))
    img.alpha_composite(Image.open(os.path.join(UI, "subpanel_frame.png")).resize((392, 64), Image.LANCZOS), (14, 204))
    d = ImageDraw.Draw(img)
    ox, oy = 14, 12
    text(d, (ox + 136, oy + 12), "PHƯƠNG NGUYÊN", font(SERIF, 21), (243, 217, 139))
    text(d, (ox + 136, oy + 42), "Tam chuyển · Sơ giai", font(SANS, 14), (159, 232, 207))
    text(d, (ox + 136, oy + 70), "Máu  100 / 100", font(SANS, 13), (255, 180, 162))
    bar(img, ox + 136, oy + 88, 232, 15, 1.0, "bar_fill_hp.png")
    text(d, (ox + 136, oy + 108), "Chân nguyên  33 / 66", font(SANS, 13), (165, 242, 220))
    bar(img, ox + 136, oy + 126, 232, 15, 0.5, "bar_fill_essence.png")
    text(d, (ox + 136, oy + 148), "Tư chất Bính 44%  ·  87 nguyên thạch",
         font(SANS, 13), (233, 220, 184))
    d = ImageDraw.Draw(img)
    text(d, (40, 214), "Chương 1 · Săn sói quanh sơn trại", font(SANS, 13), (194, 240, 210))
    text(d, (40, 238), "• KIẾM ĐỘN · 2.60 nguyên/giây · BẤM LẠI ĐỂ TẮT",
         font(SANS, 12), (191, 233, 255))
    if scale != 1:
        img = img.resize((W * scale, H * scale), Image.LANCZOS)
    return img


def game_bg():
    if os.path.exists(SHOT):
        shot = Image.open(SHOT).convert("RGBA")
        return shot.crop((3, 91, 1283, 811))  # 1280x720 game area
    return Image.new("RGBA", (1280, 720), (52, 96, 52, 255))


def main():
    bg = game_bg()
    # in-game: new HUD + minimap frame over the real screenshot
    ingame = bg.copy()
    # cover the old flight panel peeking out in the screenshot backdrop
    grass = bg.crop((430, 180, 830, 290)).resize((420, 110), Image.LANCZOS)
    ingame.paste(grass, (0, 168))
    ingame.alpha_composite(hud(), (0, 0))
    mm = Image.open(os.path.join(UI, "minimap_frame.png")).resize((206, 145), Image.LANCZOS)
    ingame.alpha_composite(mm, (1280 - 206 - 14, 14))
    ingame.convert("RGB").save(os.path.join(ROOT, "docs/UI_CharacterFrame_InGame.png"))
    # before/after sheet
    before = bg.crop((8, 6, 428, 262)).resize((840, 512), Image.LANCZOS)
    after_bg = Image.new("RGBA", (840, 560), (40, 84, 46, 255))
    after_bg.alpha_composite(hud(2), (0, 0))
    sheet = Image.new("RGB", (840, 512 + 560 + 64), (10, 22, 24))
    d = ImageDraw.Draw(sheet)
    text(d, (16, 8), "TRƯỚC — khung cũ (screenshot thật)", font(SANS, 20), (240, 230, 200))
    sheet.paste(before.convert("RGB"), (0, 40))
    text(d, (16, 552 + 8), "SAU — khung ngọc/kim loại, portrait lớn, thanh gradient",
         font(SANS, 20), (240, 230, 200))
    sheet.paste(after_bg.convert("RGB"), (0, 592))
    sheet.save(os.path.join(ROOT, "docs/UI_CharacterFrame_Preview.png"))
    print("wrote docs/UI_CharacterFrame_Preview.png docs/UI_CharacterFrame_InGame.png")


if __name__ == "__main__":
    main()
