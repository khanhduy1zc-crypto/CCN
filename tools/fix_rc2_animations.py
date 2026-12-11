"""Deterministic pixel-art rework for RC2 & v0.24 8-direction sprite sheets.

Fixes:
1. assets/v024/hero_punch_8dir.png & hero_kick_8dir.png:
   Re-authors all 8 rows x 6 frames into a 6-frame martial arts arc
   (wind-up crouch -> launch -> impact peak -> impact+wind-arc smear -> recoil -> guard recovery).
2. assets/rc2/hero_walk_8dir.png & hero_run_8dir.png:
   Re-authors a 6-phase gait cycle across all 8 rows with parted robe hem,
   clear alternating left/right boot strides grounded at bbox[3]==93,
   vertical torso/head bob, arm/sleeve swing, trailing hair/sash, and
   distinct forward-leaning, wider-striding run cycle.
3. assets/rc2/npc_<role>_walk_8dir.png (8 roles):
   Removes stray floating black streaks/dots in y=76..94 and renders crisp,
   clean alternating left/right boot strides while keeping y=0..64 fixed.

Idempotent: backs up originals once to assets/backup_pre_rework/ and always
reads sources from assets/backup_pre_rework/ when present.
"""

from __future__ import annotations

import shutil
from collections import Counter, deque
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
RC2_DIR = ROOT / "assets" / "rc2"
V024_DIR = ROOT / "assets" / "v024"
BACKUP_DIR = ROOT / "assets" / "backup_pre_rework"
DOCS_DIR = ROOT / "docs"

FW, FH = 64, 96
COLS, ROWS = 6, 8
SHEET_SIZE = (FW * COLS, FH * ROWS)  # 384 x 768

DIRS = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
NPC_ROLES = [
    "elder",
    "villager",
    "female",
    "smith",
    "waiter",
    "guard",
    "merchant",
    "cultivator",
]
ROBED_ROLES = {"elder", "female", "merchant", "cultivator"}

# Facing vector (dx, dy) in screen space for rows S, SE, E, NE, N, NW, W, SW
DIR_VEC = [
    (0, 1),    # 0 S
    (1, 1),    # 1 SE
    (1, 0),    # 2 E
    (1, -1),   # 3 NE
    (0, -1),   # 4 N
    (-1, -1),  # 5 NW
    (-1, 0),   # 6 W
    (-1, 1),   # 7 SW
]

# Attack direction X (+1 = strikes right, -1 = strikes left) matching v024 pose rows
ATTACK_DIR_X = [1, 1, 1, 1, -1, -1, -1, -1]


def ensure_backups() -> None:
    """Copy original sheets into assets/backup_pre_rework/ once before editing."""
    (BACKUP_DIR / "v024").mkdir(parents=True, exist_ok=True)
    (BACKUP_DIR / "rc2").mkdir(parents=True, exist_ok=True)

    targets = [
        (V024_DIR / "hero_punch_8dir.png", BACKUP_DIR / "v024" / "hero_punch_8dir.png"),
        (V024_DIR / "hero_kick_8dir.png", BACKUP_DIR / "v024" / "hero_kick_8dir.png"),
        (RC2_DIR / "hero_idle_8dir.png", BACKUP_DIR / "rc2" / "hero_idle_8dir.png"),
        (RC2_DIR / "hero_walk_8dir.png", BACKUP_DIR / "rc2" / "hero_walk_8dir.png"),
        (RC2_DIR / "hero_run_8dir.png", BACKUP_DIR / "rc2" / "hero_run_8dir.png"),
    ]
    for role in NPC_ROLES:
        targets.append(
            (RC2_DIR / f"npc_{role}_idle_8dir.png", BACKUP_DIR / "rc2" / f"npc_{role}_idle_8dir.png")
        )
        targets.append(
            (RC2_DIR / f"npc_{role}_walk_8dir.png", BACKUP_DIR / "rc2" / f"npc_{role}_walk_8dir.png")
        )

    for src, dst in targets:
        if not dst.exists() and src.exists():
            shutil.copy2(src, dst)


def load_source(rel_path: str) -> Image.Image:
    """Read sprite sheet from backup_pre_rework if present, else live assets."""
    bkp = BACKUP_DIR / rel_path
    path = bkp if bkp.exists() else (ROOT / "assets" / rel_path)
    return Image.open(path).convert("RGBA")


def get_frame(sheet: Image.Image, row: int, col: int) -> Image.Image:
    return sheet.crop((col * FW, row * FH, (col + 1) * FW, (row + 1) * FH))


def put_frame(sheet: Image.Image, row: int, col: int, frame: Image.Image) -> None:
    sheet.paste(frame, (col * FW, row * FH))


def shift_region(
    img: Image.Image,
    y_min: int,
    y_max: int,
    dx: int,
    dy: int,
    x_min: int = 0,
    x_max: int = FW,
) -> Image.Image:
    """Shift opaque pixels within [x_min, x_max) x [y_min, y_max) by (dx, dy) cleanly."""
    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    src = img.load()
    dst = out.load()
    for y in range(y_min, y_max):
        ny = y + dy
        if not (0 <= ny < FH):
            continue
        for x in range(x_min, x_max):
            px = src[x, y]
            if px[3] > 0:
                nx = x + dx
                if 0 <= nx < FW:
                    dst[nx, ny] = px
    return out


def composite_over(base: Image.Image, top: Image.Image) -> Image.Image:
    """Pixel-exact alpha composite (hard binary alpha)."""
    out = base.copy()
    bp = out.load()
    tp = top.load()
    for y in range(FH):
        for x in range(FW):
            px = tp[x, y]
            if px[3] >= 128:
                bp[x, y] = (px[0], px[1], px[2], 255)
    return out


def remove_small_islands(
    frame: Image.Image, min_size: int = 5, y_start: int = 64
) -> Image.Image:
    """Remove isolated stray pixel specks (< min_size) in lower region."""
    out = frame.copy()
    px = out.load()
    visited = set()
    for y in range(y_start, FH):
        for x in range(FW):
            if px[x, y][3] > 0 and (x, y) not in visited:
                q = deque([(x, y)])
                visited.add((x, y))
                comp = []
                touches_upper = False
                while q:
                    cx, cy = q.popleft()
                    comp.append((cx, cy))
                    if cy <= y_start:
                        touches_upper = True
                    for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                        nx, ny = cx + ddx, cy + ddy
                        if 0 <= nx < FW and 0 <= ny < FH and (nx, ny) not in visited and px[nx, ny][3] > 0:
                            visited.add((nx, ny))
                            if ny < y_start:
                                touches_upper = True
                            else:
                                q.append((nx, ny))
                if not touches_upper and len(comp) < min_size:
                    for cx, cy in comp:
                        px[cx, cy] = (0, 0, 0, 0)
    return out


def enforce_ground(frame: Image.Image, target_bottom_y: int = 92) -> Image.Image:
    """Ensure lowest opaque pixel sits at y=target_bottom_y (bbox[3]==target_bottom_y+1)."""
    bbox = frame.getchannel("A").getbbox()
    if not bbox:
        return frame
    cur_bottom = bbox[3] - 1
    if cur_bottom == target_bottom_y:
        return frame
    dy = target_bottom_y - cur_bottom
    if cur_bottom > target_bottom_y:
        # Trim or shift bottom-most pixels safely up so bbox[3] == 93
        out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        out.paste(shift_region(frame, 0, FH, 0, dy))
        return out
    # Extend lowest foot row down by 1-2px if short (keeps top head steady)
    out = frame.copy()
    px = out.load()
    if dy <= 2:
        for step in range(dy):
            src_y = cur_bottom + step
            dst_y = src_y + 1
            if dst_y < FH:
                for x in range(FW):
                    if px[x, src_y][3] > 0 and px[x, dst_y][3] == 0:
                        px[x, dst_y] = px[x, src_y]
    else:
        out = shift_region(frame, 0, FH, 0, dy)
    return out


def find_x_bounds_in_band(frame: Image.Image, y0: int, y1: int) -> tuple[int, int]:
    px = frame.load()
    xs = [x for y in range(y0, y1) for x in range(FW) if px[x, y][3] > 0]
    if not xs:
        return (24, 40)
    return (min(xs), max(xs))


def find_strike_tip(strike: Image.Image, dir_x: int) -> tuple[int, int]:
    """Find the extreme extended fist or foot pixel of a strike pose."""
    px = strike.load()
    bbox = strike.getchannel("A").getbbox()
    if not bbox:
        return (32 + dir_x * 20, 52)
    tip_x = bbox[2] - 1 if dir_x > 0 else bbox[0]
    # Look within 3px of tip_x for the vertical center of the striking extremity
    ys = [
        y
        for x in range(max(0, tip_x - 2), min(FW, tip_x + 3))
        for y in range(bbox[1], min(82, bbox[3]))
        if px[x, y][3] > 0
    ]
    if not ys:
        ys = [y for y in range(bbox[1], bbox[3]) if px[tip_x, y][3] > 0]
    tip_y = sum(ys) // len(ys) if ys else 52
    return (tip_x, tip_y)


# ---------------------------------------------------------------------------
# 1. Hero Punch & Kick 6-frame Martial Arts Arc (assets/v024/)
# ---------------------------------------------------------------------------

def build_coiled_windup(idle: Image.Image, dir_x: int) -> Image.Image:
    """Frame 0: Coiled wind-up / crouch anticipation."""
    # Grounded lower boots/calves (y=80..93) planted slightly wider
    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    legs = shift_region(idle, 80, 94, 0, 0)
    # Waist/hips crouch down +1px and coil back -1*dir_x
    waist = shift_region(idle, 64, 83, -dir_x, 1)
    # Torso & head drop +3px down and coil back -2*dir_x
    upper = shift_region(idle, 0, 67, -2 * dir_x, 3)

    out = composite_over(out, legs)
    out = composite_over(out, waist)
    out = composite_over(out, upper)

    # Pull striking-side shoulder/fist back slightly and flow trailing hair
    px = out.load()
    # Add crisp 1px dark outline under chin/robe overlap if needed; keep clean
    return enforce_ground(out, 92)


def build_launch_frame(
    idle: Image.Image, strike: Image.Image, dir_x: int, is_kick: bool
) -> Image.Image:
    """Frame 1: Fast launch / mid-extension transition between idle and strike."""
    sb = strike.getchannel("A").getbbox()
    assert sb is not None
    # Vertically expand strike by ~1.22x with nearest-neighbor around feet y=91
    # so torso sits halfway between wind-up (y~8) and strike (y~31..47)
    sh = sb[3] - sb[1]
    sw = sb[2] - sb[0]
    crop = strike.crop(sb)
    target_h = min(76, max(sh + 10, int(round(sh * 1.24))))
    # Slightly compress horizontally (retracted limb before full extension)
    target_w = max(24, int(round(sw * 0.86)))
    scaled = crop.resize((target_w, target_h), Image.Resampling.NEAREST)
    # Threshold alpha to crisp 0/255
    spx = scaled.load()
    for y in range(target_h):
        for x in range(target_w):
            r, g, b, a = spx[x, y]
            spx[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)

    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    # Anchor behind strike peak (-3*dir_x) and planted at y=92
    if dir_x > 0:
        paste_x = max(1, sb[0] + (sw - target_w) // 2 - 2)
    else:
        paste_x = min(FW - target_w - 1, sb[0] + (sw - target_w) // 2 + 2)
    paste_y = max(2, 92 - target_h)
    out.paste(scaled, (paste_x, paste_y))

    # Add subtle launch speed dashes behind the chambered limb
    px = out.load()
    tip_x, tip_y = find_strike_tip(out, dir_x)
    dash_col = (148, 178, 210, 255)
    for dy_off in (-4, 3):
        yy = tip_y + dy_off
        if 4 <= yy < FH - 4:
            for step in range(1, 5):
                xx = tip_x - dir_x * (step + 3)
                if 1 <= xx < FW - 1 and px[xx, yy][3] == 0:
                    px[xx, yy] = dash_col
    return enforce_ground(out, 92)


def build_impact_frame(strike: Image.Image, dir_x: int) -> Image.Image:
    """Frame 2: Full impact peak (strike pose shifted +2px toward attack dir)."""
    shifted = shift_region(strike, 0, FH, 2 * dir_x, 0)
    return enforce_ground(shifted, 92)


def build_impact_smear_frame(
    strike: Image.Image, dir_x: int, is_kick: bool
) -> Image.Image:
    """Frame 3: Peak impact + crisp pixel motion smear / wind-arc + trailing hair/sash."""
    # Start from shifted strike (+2*dir_x)
    base = shift_region(strike, 0, FH, 2 * dir_x, 0)
    px = base.load()
    sb = base.getchannel("A").getbbox()
    assert sb is not None

    # Trailing hair/sash snap: extend only contiguous outer tip pixels -1*dir_x
    mid_x = (sb[0] + sb[2]) // 2
    back_range = range(sb[0], mid_x - 6) if dir_x > 0 else range(mid_x + 6, sb[2])
    trail_overlay = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    tpx = trail_overlay.load()
    for y in range(sb[1] + 4, min(72, sb[3])):
        for x in back_range:
            c = px[x, y]
            if c[3] > 0:
                nx = x - dir_x
                # Only extend horizontally if this pixel is an outer trailing tip
                # and has a vertical neighbor so it forms a clean stroke, never speckles
                if (
                    0 <= nx < FW
                    and px[nx, y][3] == 0
                    and px[x, y - 1][3] > 0
                    and px[x, y + 1][3] > 0
                    and y % 2 == 0
                ):
                    tpx[nx, y] = c
    base = composite_over(base, trail_overlay)
    px = base.load()

    # Crisp pixel wind-arc & motion smear around the striking fist/foot
    tip_x, tip_y = find_strike_tip(base, dir_x)
    bright = (232, 244, 255, 255)
    mid_c = (158, 198, 232, 255)
    deep_c = (94, 132, 174, 255)

    def put_smear(x: int, y: int, col: tuple[int, int, int, int]) -> None:
        if 0 <= x < FW and 0 <= y < FH and px[x, y][3] == 0:
            px[x, y] = col

    if is_kick:
        # Sweeping martial kick crescent arc around the extended foot
        arc_pts = [
            (-5, -9, deep_c), (-4, -8, mid_c), (-2, -7, mid_c),
            (0, -6, bright), (1, -5, bright), (2, -3, bright),
            (2, -1, bright), (2, 1, bright), (1, 3, mid_c),
            (0, 5, mid_c), (-2, 6, deep_c), (-4, 7, deep_c),
            # Inner speed highlight
            (1, -2, bright), (1, 0, bright), (1, 2, mid_c),
        ]
        for adx, ady, col in arc_pts:
            put_smear(tip_x + dir_x * adx, tip_y + ady, col)
        # Trailing wind streaks behind ankle/shin
        for row_off, length in [(-4, 7), (0, 9), (4, 6)]:
            for i in range(2, length + 2):
                col = mid_c if i < 5 else deep_c
                put_smear(tip_x - dir_x * i, tip_y + row_off, col)
    else:
        # Explosive horizontal punch shock-crescent + speed lines
        arc_pts = [
            (0, -6, deep_c), (1, -5, mid_c), (2, -3, bright),
            (2, -1, bright), (2, 0, bright), (2, 1, bright),
            (2, 3, bright), (1, 5, mid_c), (0, 6, deep_c),
            (1, -2, mid_c), (1, 2, mid_c),
        ]
        for adx, ady, col in arc_pts:
            put_smear(tip_x + dir_x * adx, tip_y + ady, col)
        # Crisp horizontal speed-smear streaks trailing the fist
        for row_off, length in [(-3, 8), (0, 10), (3, 7)]:
            for i in range(2, length + 2):
                col = bright if i < 4 else (mid_c if i < 7 else deep_c)
                put_smear(tip_x - dir_x * i, tip_y + row_off, col)

    return enforce_ground(base, 92)


def build_recoil_frame(strike: Image.Image, dir_x: int, is_kick: bool) -> Image.Image:
    """Frame 4: Recoil / follow-through (retracting stance between strike and guard)."""
    sb = strike.getchannel("A").getbbox()
    assert sb is not None
    sh = sb[3] - sb[1]
    sw = sb[2] - sb[0]
    crop = strike.crop(sb)
    # Slightly taller & narrower than peak strike as hero snaps back
    target_h = min(74, max(sh + 6, int(round(sh * 1.14))))
    target_w = max(24, int(round(sw * 0.90)))
    scaled = crop.resize((target_w, target_h), Image.Resampling.NEAREST)
    spx = scaled.load()
    for y in range(target_h):
        for x in range(target_w):
            r, g, b, a = spx[x, y]
            spx[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)

    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    if dir_x > 0:
        paste_x = max(1, sb[0] + (sw - target_w) // 2 - 1)
    else:
        paste_x = min(FW - target_w - 1, sb[0] + (sw - target_w) // 2 + 1)
    paste_y = max(2, 92 - target_h)
    out.paste(scaled, (paste_x, paste_y))

    # Subtle fade smear behind retracting limb
    px = out.load()
    tip_x, tip_y = find_strike_tip(out, dir_x)
    faint = (108, 138, 172, 255)
    for dy_off in (-2, 2):
        yy = tip_y + dy_off
        if 4 <= yy < FH - 4:
            for step in (1, 2, 3):
                xx = tip_x + dir_x * step
                if 0 <= xx < FW and px[xx, yy][3] == 0:
                    px[xx, yy] = faint
    return enforce_ground(out, 92)


def build_guard_recovery(idle: Image.Image, dir_x: int) -> Image.Image:
    """Frame 5: Guard recovery pose bridging smoothly back to idle."""
    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    legs = shift_region(idle, 80, 94, 0, 0)
    waist = shift_region(idle, 64, 83, dir_x, 1)
    upper = shift_region(idle, 0, 67, dir_x, 2)
    out = composite_over(out, legs)
    out = composite_over(out, waist)
    out = composite_over(out, upper)

    # Raise a crisp front guard fist attached directly onto the front sleeve/chest
    px = out.load()
    bx0, bx1 = find_x_bounds_in_band(out, 43, 48)
    fist_x = max(2, min(FW - 3, (bx1 - 1) if dir_x > 0 else (bx0 + 1)))
    fist_y = 45
    outline = (26, 28, 36, 255)
    skin_hi = (205, 174, 152, 255)
    cuff = (65, 75, 95, 255)
    for ox, oy, col in [
        (0, 0, skin_hi), (dir_x, 0, skin_hi),
        (0, 1, cuff), (dir_x, 1, cuff),
        (-dir_x, 0, cuff), (0, -1, outline), (dir_x, -1, outline),
    ]:
        xx, yy = fist_x + ox, fist_y + oy
        if 0 <= xx < FW and 0 <= yy < FH:
            px[xx, yy] = col
    return enforce_ground(out, 92)


def rework_hero_attack(name: str, is_kick: bool) -> None:
    src = load_source(f"v024/{name}")
    out = Image.new("RGBA", SHEET_SIZE, (0, 0, 0, 0))
    for row in range(ROWS):
        idle = get_frame(src, row, 0)
        strike = get_frame(src, row, 2)
        dx = ATTACK_DIR_X[row]
        frames = [
            build_coiled_windup(idle, dx),
            build_launch_frame(idle, strike, dx, is_kick),
            build_impact_frame(strike, dx),
            build_impact_smear_frame(strike, dx, is_kick),
            build_recoil_frame(strike, dx, is_kick),
            build_guard_recovery(idle, dx),
        ]
        for col, fr in enumerate(frames):
            put_frame(out, row, col, fr)
    out.save(V024_DIR / name, compress_level=6)


# ---------------------------------------------------------------------------
# 2. Hero Walk & Run 6-phase Gait Cycle (assets/rc2/)
# ---------------------------------------------------------------------------

def extract_hero_palette(frame: Image.Image) -> dict[str, tuple[int, int, int, int]]:
    """Sample hero outline, boot, robe, and highlight shades directly from frame."""
    px = frame.load()
    colors = [
        px[x, y]
        for y in range(60, 93)
        for x in range(FW)
        if px[x, y][3] > 0
    ]
    if not colors:
        return {
            "outline": (16, 18, 24, 255),
            "boot_dark": (28, 33, 44, 255),
            "boot_mid": (43, 51, 68, 255),
            "robe_dark": (35, 38, 47, 255),
            "robe_mid": (54, 63, 82, 255),
            "sash": (132, 152, 174, 255),
        }
    by_luma = sorted(set(colors), key=lambda c: c[0] + c[1] + c[2])
    n = len(by_luma)
    return {
        "outline": by_luma[0],
        "boot_dark": by_luma[max(0, n // 8)],
        "boot_mid": by_luma[max(0, n // 3)],
        "robe_dark": by_luma[max(0, n // 5)],
        "robe_mid": by_luma[max(0, (n * 2) // 5)],
        "sash": by_luma[max(0, n - 2)],
    }


def draw_boot(
    px,
    cx: int,
    bottom_y: int,
    width: int,
    height: int,
    pal: dict[str, tuple[int, int, int, int]],
    is_front: bool,
    dir_x: int = 0,
) -> None:
    """Draw a crisp pixel-art boot grounded at bottom_y with dark outline."""
    top_y = bottom_y - height + 1
    x0 = cx - width // 2
    x1 = x0 + width - 1
    outline = pal["outline"]
    fill = pal["boot_mid"] if is_front else pal["boot_dark"]
    shine = pal.get("robe_mid", pal.get("hem_hi", pal["boot_mid"])) if is_front else pal["boot_dark"]

    for y in range(top_y, bottom_y + 1):
        for x in range(x0, x1 + 1):
            if not (0 <= x < FW and 0 <= y < FH):
                continue
            is_edge = (x == x0 or x == x1 or y == top_y or y == bottom_y)
            if is_edge:
                px[x, y] = outline
            elif y == top_y + 1 and is_front:
                px[x, y] = shine
            else:
                px[x, y] = fill
    # Toe extension in direction of travel for side/diagonal views
    if dir_x != 0 and is_front:
        toe_x = x1 + 1 if dir_x > 0 else x0 - 1
        for y in range(max(top_y + 2, bottom_y - 2), bottom_y + 1):
            if 0 <= toe_x < FW and 0 <= y < FH:
                px[toe_x, y] = outline if y == bottom_y else fill


def part_robe_and_draw_stride(
    frame: Image.Image,
    row: int,
    phase: int,
    is_run: bool,
    pal: dict[str, tuple[int, int, int, int]],
) -> Image.Image:
    """Part lower robe hem (y=75..93) and render clear alternating left/right boots."""
    out = frame.copy()
    px = out.load()
    dx_dir, dy_dir = DIR_VEC[row]

    # Phase gait parameters:
    # 0: L forward/planted, R back/lifted
    # 1: L planted mid-stance, R passing high
    # 2: L pushing off back, R reaching forward
    # 3: R forward/planted, L back/lifted
    # 4: R planted mid-stance, L passing high
    # 5: R pushing off back, L reaching forward
    stride_scale = 2 if is_run else 1

    if row in (0, 4):  # S (0) and N (4): front/back vertical stride
        # Clear merged central blob at y=83..93 inside leg zone x=18..46
        for y in range(83, 95):
            for x in range(18, 46):
                px[x, y] = (0, 0, 0, 0)
        # Part the robe hem cleanly down the center slit (x=28..36, y=75..85)
        slit_shift = [-1, 0, 1, 1, 0, -1][phase]
        slit_cx = 32 + slit_shift
        for y in range(76, 85):
            half_w = 2 + (y - 76) // 3
            for x in range(slit_cx - half_w, slit_cx + half_w + 1):
                if x == slit_cx - half_w or x == slit_cx + half_w:
                    if px[x, y][3] > 0:
                        px[x, y] = pal["outline"]
                else:
                    px[x, y] = (0, 0, 0, 0)

        # Alternating Left (x~24) and Right (x~39) leg/boot positions
        # L_y, R_y: at least one MUST be 92 so bbox[3]==93!
        if is_run:
            l_bot = [92, 92, 87, 86, 85, 90][phase]
            r_bot = [86, 85, 90, 92, 92, 87][phase]
            l_x = [23, 25, 26, 25, 24, 22][phase]
            r_x = [39, 39, 41, 40, 38, 37][phase]
        else:
            l_bot = [92, 92, 89, 88, 87, 91][phase]
            r_bot = [88, 87, 91, 92, 92, 89][phase]
            l_x = [24, 25, 26, 25, 25, 23][phase]
            r_x = [38, 38, 40, 39, 38, 37][phase]

        # Ensure at least one boot bottom hits y=92
        if max(l_bot, r_bot) < 92:
            if l_bot >= r_bot:
                l_bot = 92
            else:
                r_bot = 92

        # Draw trouser leg column connecting from y=78 down to boot top
        for cx, bot, front in [(l_x, l_bot, l_bot >= r_bot), (r_x, r_bot, r_bot >= l_bot)]:
            leg_top = 78
            for y in range(leg_top, bot - 3):
                for x in range(cx - 2, cx + 3):
                    if x in (cx - 2, cx + 2):
                        px[x, y] = pal["outline"]
                    else:
                        px[x, y] = pal["robe_dark"] if front else pal["outline"]
            draw_boot(px, cx, bot, width=6, height=5, pal=pal, is_front=front)

    elif row in (3, 5):  # NE (3) and NW (5): diagonal back-3/4 stride
        # Clear lower hem/feet at y=83..95 inside x=14..50
        for y in range(84, 95):
            for x in range(14, 50):
                px[x, y] = (0, 0, 0, 0)
        # Part hem diagonally so both boots separate cleanly
        hem_cx = 31 + dx_dir * 2
        for y in range(78, 85):
            for x in range(hem_cx - 2, hem_cx + 3):
                if x in (hem_cx - 2, hem_cx + 2):
                    if px[x, y][3] > 0:
                        px[x, y] = pal["outline"]
                else:
                    px[x, y] = (0, 0, 0, 0)

        # Front/leading boot vs trailing boot along diagonal
        spread = [4, 2, -4, -5, -2, 4][phase] * (1 if not is_run else 1)
        if is_run:
            spread = [6, 2, -5, -6, -2, 5][phase]
        cx_base = 31 + dx_dir * 1
        l_cx = cx_base - 4 + spread * dx_dir
        r_cx = cx_base + 4 - spread * dx_dir
        l_bot = [92, 92, 88, 87, 86, 91][phase]
        r_bot = [87, 86, 91, 92, 92, 88][phase]
        if max(l_bot, r_bot) < 92:
            l_bot = 92

        for cx, bot, front in [(l_cx, l_bot, l_bot >= r_bot), (r_cx, r_bot, r_bot >= l_bot)]:
            for y in range(80, bot - 3):
                for x in range(cx - 2, cx + 3):
                    if 0 <= x < FW:
                        px[x, y] = pal["outline"] if x in (cx - 2, cx + 2) else pal["robe_dark"]
            draw_boot(px, cx, bot, width=6, height=5, pal=pal, is_front=front, dir_x=dx_dir)

    else:
        # Rows 1(SE), 2(E), 6(W), 7(SW): base walk already has nice side separation;
        # sharpen stride width & lift for run, and ensure crisp grounded contact
        if is_run:
            # Split left/right lower legs around mid-x and widen stride ±2px
            bx0, bx1 = find_x_bounds_in_band(out, 78, 93)
            mid_x = (bx0 + bx1) // 2
            left_half = shift_region(out, 82, 94, -2, 0, 0, mid_x)
            right_half = shift_region(out, 82, 94, 2, 0, mid_x, FW)
            # Clear y=82..94 and re-composite widened legs + bridge thigh
            for y in range(82, 94):
                for x in range(FW):
                    px[x, y] = (0, 0, 0, 0)
            out = composite_over(out, left_half)
            out = composite_over(out, right_half)
            # Bridge any 1-2px horizontal split at y=81..84 under robe hem
            px = out.load()
            for y in range(81, 84):
                for x in range(max(2, mid_x - 2), min(FW - 2, mid_x + 3)):
                    if px[x, y][3] == 0 and px[x, y - 1][3] > 0:
                        px[x, y] = pal["robe_dark"]

    return enforce_ground(remove_small_islands(out, min_size=6, y_start=72), 92)


def rework_hero_gait(is_run: bool) -> None:
    src_walk = load_source("rc2/hero_walk_8dir.png")
    src_idle = load_source("rc2/hero_idle_8dir.png")
    out = Image.new("RGBA", SHEET_SIZE, (0, 0, 0, 0))

    # Vertical bob on torso/head (y=0..76) while planted foot stays at y=92
    bob_seq = [0, -2, -1, 0, -2, -1] if is_run else [0, -1, -1, 0, -1, -1]
    arm_sway = [-1, 0, 1, 1, 0, -1]

    for row in range(ROWS):
        dx_dir, _ = DIR_VEC[row]
        idle_ref = get_frame(src_idle, row, 0)
        pal = extract_hero_palette(idle_ref)

        for col in range(COLS):
            base = get_frame(src_walk, row, col)
            bob = bob_seq[col]
            lean_x = (2 * dx_dir) if is_run else 0
            mid_lean_x = (1 * dx_dir) if is_run else 0

            # Build upper body with bob + run lean without tearing waist
            worked = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
            lower = shift_region(base, 72, 94, 0, 0)
            mid = shift_region(base, 46, 76, mid_lean_x, bob)
            head = shift_region(base, 0, 50, lean_x, bob)

            worked = composite_over(worked, lower)
            worked = composite_over(worked, mid)
            worked = composite_over(worked, head)

            # Attached trailing ponytail & belt sash sweep for run (no floating dots)
            px = worked.load()
            if is_run and dx_dir != 0:
                hair_col = (20, 22, 28, 255)
                sash_col = pal["sash"]
                # Extend back hair edge cleanly by 1-2px where already opaque
                for hy in range(18, 38):
                    xs_h = [x for x in range(FW) if px[x, hy][3] > 0]
                    if not xs_h:
                        continue
                    edge_x = xs_h[0] if dx_dir > 0 else xs_h[-1]
                    if 2 <= edge_x < FW - 2:
                        ext = 1 + ((col + hy) % 2 if hy % 3 == 0 else 0)
                        for s in range(1, ext + 1):
                            nx = edge_x - dx_dir * s
                            if 0 <= nx < FW and px[nx, hy][3] == 0:
                                px[nx, hy] = hair_col
                # Belt sash flutter attached directly to back hip
                for sy in range(58, 65):
                    xs_s = [x for x in range(FW) if px[x, sy][3] > 0]
                    if not xs_s:
                        continue
                    sash_edge = xs_s[0] if dx_dir > 0 else xs_s[-1]
                    for s in range(1, 2 + (col % 2)):
                        nx = sash_edge - dx_dir * s
                        if 0 <= nx < FW and px[nx, sy][3] == 0:
                            px[nx, sy] = sash_col if sy in (60, 61) else pal["outline"]

            # Subtle sleeve/arm swing accent on S/N views
            if row in (0, 4):
                sway = arm_sway[col] * (2 if is_run else 1)
                if sway != 0:
                    arm_l = shift_region(worked, 38, 64, 0, sway, 8, 22)
                    arm_r = shift_region(worked, 38, 64, 0, -sway, 42, 56)
                    # Clear original outer sleeve zones and composite swung sleeves
                    wpx = worked.load()
                    for y in range(40, 62):
                        for x in list(range(8, 18)) + list(range(46, 56)):
                            wpx[x, y] = (0, 0, 0, 0)
                    worked = composite_over(worked, arm_l)
                    worked = composite_over(worked, arm_r)

            worked = part_robe_and_draw_stride(worked, row, col, is_run, pal)
            put_frame(out, row, col, worked)

    target_name = "hero_run_8dir.png" if is_run else "hero_walk_8dir.png"
    out.save(RC2_DIR / target_name, compress_level=6)


# ---------------------------------------------------------------------------
# 3. NPC 8-direction Walk Stride Cleanup & Rework (assets/rc2/)
# ---------------------------------------------------------------------------

def extract_npc_palette(frame: Image.Image) -> dict[str, tuple[int, int, int, int]]:
    px = frame.load()
    colors = [
        px[x, y]
        for y in range(74, 93)
        for x in range(FW)
        if px[x, y][3] > 0
    ]
    if not colors:
        return {
            "outline": (14, 12, 12, 255),
            "boot_dark": (34, 28, 24, 255),
            "boot_mid": (58, 48, 40, 255),
            "hem_hi": (88, 76, 66, 255),
        }
    by_luma = sorted(set(colors), key=lambda c: c[0] + c[1] + c[2])
    n = len(by_luma)
    return {
        "outline": by_luma[0],
        "boot_dark": by_luma[max(0, n // 5)],
        "boot_mid": by_luma[max(0, (n * 2) // 5)],
        "hem_hi": by_luma[max(0, (n * 3) // 4)],
    }


def find_npc_leg_centers(idle_frame: Image.Image, row: int, is_robed: bool) -> tuple[int, int]:
    """Locate left/back and right/front leg X anchors directly under cuffs/hem."""
    px = idle_frame.load()
    if is_robed:
        # Robed NPCs keep boots tucked under the robe skirt inside x=22..42
        xs_hem = [x for y in range(82, 88) for x in range(FW) if px[x, y][3] > 0]
        mid = (min(xs_hem) + max(xs_hem)) // 2 if xs_hem else 32
        lx = max(23, min(30, mid - 4))
        rx = min(41, max(34, mid + 4))
        return (lx, rx)

    # Trousered NPCs: inspect actual trouser legs at y=77..84 so boots attach seamlessly
    xs_thigh = [x for y in range(77, 84) for x in range(FW) if px[x, y][3] > 0]
    if not xs_thigh:
        return (26, 38)
    x_min, x_max = min(xs_thigh), max(xs_thigh)
    # Find largest gap in y=80..85 to separate left vs right trouser legs
    col_has = [any(px[x, y][3] > 0 for y in range(80, 86)) for x in range(x_min, x_max + 1)]
    gaps = [x_min + i for i, has in enumerate(col_has) if not has]
    if gaps:
        mid = gaps[len(gaps) // 2]
        left_xs = [x for x in xs_thigh if x < mid]
        right_xs = [x for x in xs_thigh if x > mid]
        lx = sum(left_xs) // len(left_xs) if left_xs else 26
        rx = sum(right_xs) // len(right_xs) if right_xs else 38
    else:
        # Side view (E/W): overlapping legs inside trouser silhouette
        mid = (x_min + x_max) // 2
        lx = max(22, mid - 3)
        rx = min(42, mid + 3)
    return (max(20, min(42, lx)), max(22, min(44, rx)))


def build_npc_walk_frame(
    idle_base: Image.Image,
    role: str,
    row: int,
    phase: int,
    pal: dict[str, tuple[int, int, int, int]],
    lx_base: int,
    rx_base: int,
) -> Image.Image:
    """Build one clean NPC walk frame keeping y=0..64 100% identical to idle_base."""
    out = idle_base.copy()
    px = out.load()
    dx_dir, _ = DIR_VEC[row]
    is_robed = role in ROBED_ROLES

    # Gait cycle phases 0..5 (distinct inside (22, 80, 44, 94) with grounded y=92):
    l_bot_seq = [92, 91, 88, 87, 89, 92]
    r_bot_seq = [87, 89, 92, 92, 91, 88]
    if dx_dir != 0:
        l_dx_seq = [2 * dx_dir, 1 * dx_dir, -1 * dx_dir, -2 * dx_dir, 0, 1 * dx_dir]
        r_dx_seq = [-2 * dx_dir, 0, 1 * dx_dir, 2 * dx_dir, 1 * dx_dir, -1 * dx_dir]
    else:
        l_dx_seq = [-1, 0, 1, 0, 0, -1]
        r_dx_seq = [1, 0, -1, 1, 0, 0]

    l_bot = l_bot_seq[phase]
    r_bot = r_bot_seq[phase]
    lx = max(20, min(42, lx_base + l_dx_seq[phase]))
    rx = max(22, min(43, rx_base + r_dx_seq[phase]))

    if is_robed:
        # Keep robe skirt down to y=87, clear shoes below y=88, zero gap to boots!
        for y in range(88, 95):
            for x in range(10, 54):
                px[x, y] = (0, 0, 0, 0)
        for x in range(10, 54):
            if px[x, 87][3] > 0:
                px[x, 87] = pal["outline"]
        # Connect dark ankle/shadow seamlessly from y=85 down to each boot top
        for cx, bot, is_front in [(lx, l_bot, l_bot >= r_bot), (rx, r_bot, r_bot >= l_bot)]:
            for y in range(85, bot - 2):
                for x in range(cx - 2, cx + 3):
                    if 0 <= x < FW:
                        px[x, y] = pal["outline"] if x in (cx - 2, cx + 2) else pal["boot_dark"]
    else:
        # Trousered NPCs: clear y=82..95 cleanly across full character width
        for y in range(82, 95):
            for x in range(10, 54):
                px[x, y] = (0, 0, 0, 0)
        # Connect trouser column smoothly from cuff (y=77..82) to boot top
        for cx, anchor_x, bot, is_front in [
            (lx, lx_base, l_bot, l_bot >= r_bot),
            (rx, rx_base, r_bot, r_bot >= l_bot),
        ]:
            top_y = 77
            for y in range(top_y, bot - 3):
                # Interpolate x gently from trouser cuff anchor_x to boot cx
                t = (y - top_y) / max(1, (bot - 3) - top_y)
                cur_cx = int(round(anchor_x + (cx - anchor_x) * t))
                for x in range(cur_cx - 2, cur_cx + 3):
                    if 0 <= x < FW:
                        px[x, y] = pal["outline"] if x in (cur_cx - 2, cur_cx + 2) else pal["boot_dark"]

    # Draw crisp alternating left & right boots (higher/back boot first)
    boots = sorted(
        [(lx, l_bot, l_bot >= r_bot), (rx, r_bot, r_bot >= l_bot)],
        key=lambda b: b[1],
    )
    for cx, bot, is_front in boots:
        draw_boot(
            px,
            cx,
            bot,
            width=6 if is_front else 5,
            height=5,
            pal=pal,
            is_front=is_front,
            dir_x=dx_dir if row in (1, 2, 3, 5, 6, 7) else 0,
        )

    out = remove_small_islands(out, min_size=8, y_start=72)
    # Guarantee y=0..64 is 100% byte-identical to idle_base
    out.paste(idle_base.crop((0, 0, FW, 64)), (0, 0))
    return enforce_ground(out, 92)


def rework_npc_walk(role: str) -> None:
    idle_sheet = load_source(f"rc2/npc_{role}_idle_8dir.png")
    out = Image.new("RGBA", SHEET_SIZE, (0, 0, 0, 0))
    is_robed = role in ROBED_ROLES
    for row in range(ROWS):
        idle_base = remove_small_islands(get_frame(idle_sheet, row, 0), min_size=8, y_start=72)
        pal = extract_npc_palette(idle_base)
        lx_base, rx_base = find_npc_leg_centers(idle_base, row, is_robed)
        for col in range(COLS):
            fr = build_npc_walk_frame(idle_base, role, row, col, pal, lx_base, rx_base)
            put_frame(out, row, col, fr)
    out.save(RC2_DIR / f"npc_{role}_walk_8dir.png", compress_level=6)


# ---------------------------------------------------------------------------
# 4. Preview Contact Sheet (docs/Animation_Rework_Preview.png)
# ---------------------------------------------------------------------------

def build_preview_sheet() -> None:
    """Render docs/Animation_Rework_Preview.png for S, E, N rows across reworked sheets."""
    DOCS_DIR.mkdir(parents=True, exist_ok=True)
    sections = [
        ("Hero Walk", Image.open(RC2_DIR / "hero_walk_8dir.png").convert("RGBA")),
        ("Hero Run", Image.open(RC2_DIR / "hero_run_8dir.png").convert("RGBA")),
        ("Hero Punch", Image.open(V024_DIR / "hero_punch_8dir.png").convert("RGBA")),
        ("Hero Kick", Image.open(V024_DIR / "hero_kick_8dir.png").convert("RGBA")),
        ("Villager Walk", Image.open(RC2_DIR / "npc_villager_walk_8dir.png").convert("RGBA")),
    ]
    preview_rows = [(0, "S"), (2, "E"), (4, "N")]
    scale = 2
    cell_w, cell_h = FW * scale, FH * scale
    label_w = 190
    header_h = 36
    pad = 8
    total_rows = len(sections) * len(preview_rows)
    w = label_w + COLS * (cell_w + pad) + pad
    h = header_h + total_rows * (cell_h + pad) + pad

    canvas = Image.new("RGBA", (w, h), (24, 28, 36, 255))
    draw = ImageDraw.Draw(canvas)

    for c in range(COLS):
        cx = label_w + c * (cell_w + pad) + cell_w // 2 - 14
        draw.text((cx, 10), f"F{c}", fill=(220, 230, 245, 255))

    y_cursor = header_h
    for title, sheet in sections:
        for r_idx, dir_label in preview_rows:
            draw.rectangle(
                [4, y_cursor, w - 4, y_cursor + cell_h],
                fill=(32, 37, 48, 255),
                outline=(52, 60, 76, 255),
            )
            draw.text(
                (14, y_cursor + cell_h // 2 - 6),
                f"{title} [{dir_label}]",
                fill=(235, 240, 250, 255),
            )
            for c in range(COLS):
                fr = get_frame(sheet, r_idx, c).resize(
                    (cell_w, cell_h), Image.Resampling.NEAREST
                )
                x_pos = label_w + c * (cell_w + pad)
                # Subtle cell frame box
                draw.rectangle(
                    [x_pos, y_cursor, x_pos + cell_w - 1, y_cursor + cell_h - 1],
                    fill=(40, 46, 58, 255),
                    outline=(64, 74, 92, 255),
                )
                canvas.alpha_composite(fr, (x_pos, y_cursor))
            y_cursor += cell_h + pad

    canvas.save(DOCS_DIR / "Animation_Rework_Preview.png", compress_level=6)


def main() -> None:
    ensure_backups()
    rework_hero_attack("hero_punch_8dir.png", is_kick=False)
    rework_hero_attack("hero_kick_8dir.png", is_kick=True)
    rework_hero_gait(is_run=False)
    rework_hero_gait(is_run=True)
    for role in NPC_ROLES:
        rework_npc_walk(role)
    build_preview_sheet()
    print("Reworked 2 v024 hero attack sheets, 2 rc2 hero gait sheets, 8 rc2 NPC walk sheets.")
    print(f"Preview saved to {DOCS_DIR / 'Animation_Rework_Preview.png'}")


if __name__ == "__main__":
    main()
