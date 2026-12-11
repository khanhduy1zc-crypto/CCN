"""Stage 1 Sprite Overhaul for Co Trung (CCN).

Idempotently backs up original sheets to assets/backup_pre_rework/ and generates
pixel-clean, nearest-neighbor overhauls for:
1. Mob Gait & Physical Weight (128x96 x 6 cols x 8 rows):
   - assets/v024/wolf_{walk,run}_8dir.png
   - assets/v024/wolf_crazy_{walk,run}_8dir.png
   - assets/v024/wolf_king_{walk,run}_8dir.png
   - assets/v024/boar_{walk,run,charge}_8dir.png
2. Hero Flight & Back-Anchored Wings:
   - assets/rc2/hero_fly_{idle,move}_8dir.png (64x96 x 6 x 8)
   - assets/rc2/mobility_wings_{idle,move,activate,end}_back_8dir.png (128x128 x 6 x 8)
3. Hero & NPC Moonlit Rim-Contrast Polish (preserving all RC2/v024 invariants):
   - assets/rc2/hero_{idle,walk,run,fly_idle,fly_move}_8dir.png
   - assets/rc2/npc_<role>_{idle,walk}_8dir.png (8 roles)
4. Contact sheet preview:
   - docs/Stage1_Sprite_Overhaul_Preview.png
"""

from __future__ import annotations

import math
import shutil
import sys
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT / "tools") not in sys.path:
    sys.path.insert(0, str(ROOT / "tools"))

import fix_rc2_animations as rc2_fix  # noqa: E402

RC2_DIR = ROOT / "assets" / "rc2"
V024_DIR = ROOT / "assets" / "v024"
BACKUP_DIR = ROOT / "assets" / "backup_pre_rework"
DOCS_DIR = ROOT / "docs"

DIRS = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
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
COLS, ROWS = 6, 8

WOLF_VARIANTS = ["wolf", "wolf_crazy", "wolf_king"]
BOAR_STATES = ["walk", "run", "charge"]
WING_STATES = ["idle", "move", "activate", "end"]


def ensure_stage1_backups() -> None:
    """Copy untouched Stage 1 target sheets into assets/backup_pre_rework/ once."""
    rc2_fix.ensure_backups()
    (BACKUP_DIR / "v024").mkdir(parents=True, exist_ok=True)
    (BACKUP_DIR / "rc2").mkdir(parents=True, exist_ok=True)

    targets: list[tuple[Path, Path]] = []
    for variant in WOLF_VARIANTS:
        for state in ("walk", "run"):
            fname = f"{variant}_{state}_8dir.png"
            targets.append((V024_DIR / fname, BACKUP_DIR / "v024" / fname))
    for state in BOAR_STATES:
        fname = f"boar_{state}_8dir.png"
        targets.append((V024_DIR / fname, BACKUP_DIR / "v024" / fname))

    for state in ("idle", "move"):
        fname = f"hero_fly_{state}_8dir.png"
        targets.append((RC2_DIR / fname, BACKUP_DIR / "rc2" / fname))
    for state in WING_STATES:
        fname = f"mobility_wings_{state}_back_8dir.png"
        targets.append((RC2_DIR / fname, BACKUP_DIR / "rc2" / fname))

    for src, dst in targets:
        if not dst.exists() and src.exists():
            shutil.copy2(src, dst)


def load_source(rel_path: str) -> Image.Image:
    """Read sprite sheet from backup_pre_rework when available."""
    bkp = BACKUP_DIR / rel_path
    path = bkp if bkp.exists() else (ROOT / "assets" / rel_path)
    with Image.open(path) as im:
        return im.convert("RGBA")


def crop_frame(sheet: Image.Image, row: int, col: int, fw: int, fh: int) -> Image.Image:
    return sheet.crop((col * fw, row * fh, (col + 1) * fw, (row + 1) * fh))


def paste_frame(sheet: Image.Image, row: int, col: int, frame: Image.Image, fw: int, fh: int) -> None:
    sheet.paste(frame, (col * fw, row * fh))


def shift_box(
    img: Image.Image,
    y0: int,
    y1: int,
    dx: int,
    dy: int,
    x0: int = 0,
    x1: int | None = None,
) -> Image.Image:
    """Shift opaque pixels inside [x0, x1) x [y0, y1) by integer (dx, dy)."""
    w, h = img.size
    if x1 is None:
        x1 = w
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    src = img.load()
    dst = out.load()
    y_start = max(0, y0)
    y_end = min(h, y1)
    x_start = max(0, x0)
    x_end = min(w, x1)
    for y in range(y_start, y_end):
        ny = y + dy
        if not (0 <= ny < h):
            continue
        for x in range(x_start, x_end):
            px = src[x, y]
            if px[3] > 0:
                nx = x + dx
                if 0 <= nx < w:
                    dst[nx, ny] = px
    return out


def comp_over(base: Image.Image, top: Image.Image) -> Image.Image:
    """Hard-alpha pixel composite matching native pixel grid."""
    w, h = base.size
    out = base.copy()
    bp = out.load()
    tp = top.load()
    for y in range(h):
        for x in range(w):
            px = tp[x, y]
            if px[3] >= 128:
                bp[x, y] = (px[0], px[1], px[2], 255)
    return out


def clamp_grounded(frame: Image.Image, target_bottom_y: int = 92) -> Image.Image:
    """Ensure lowest opaque pixel does not exceed target_bottom_y, or snap if needed."""
    w, h = frame.size
    bb = frame.getchannel("A").getbbox()
    if not bb:
        return frame
    cur_bot = bb[3] - 1
    if cur_bot > target_bottom_y:
        return shift_box(frame, 0, h, 0, target_bottom_y - cur_bot)
    return frame


def snap_grounded(frame: Image.Image, target_bottom_y: int = 92) -> Image.Image:
    """Ensure lowest opaque pixel sits exactly at target_bottom_y (bbox[3]==target+1)."""
    w, h = frame.size
    bb = frame.getchannel("A").getbbox()
    if not bb:
        return frame
    cur_bot = bb[3] - 1
    if cur_bot == target_bottom_y:
        return frame
    return shift_box(frame, 0, h, 0, target_bottom_y - cur_bot)


def clean_specks(frame: Image.Image, min_size: int = 4, y_start: int = 0) -> Image.Image:
    """Remove tiny isolated floating pixel islands."""
    from collections import deque

    w, h = frame.size
    out = frame.copy()
    px = out.load()
    visited: set[tuple[int, int]] = set()
    for y in range(y_start, h):
        for x in range(w):
            if px[x, y][3] > 0 and (x, y) not in visited:
                q = deque([(x, y)])
                visited.add((x, y))
                comp = []
                touches_above = False
                while q:
                    cx, cy = q.popleft()
                    comp.append((cx, cy))
                    for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                        nx, ny = cx + ddx, cy + ddy
                        if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in visited and px[nx, ny][3] > 0:
                            visited.add((nx, ny))
                            if ny < y_start:
                                touches_above = True
                            else:
                                q.append((nx, ny))
                if not touches_above and len(comp) < min_size:
                    for cx, cy in comp:
                        px[cx, cy] = (0, 0, 0, 0)
    return out


# ---------------------------------------------------------------------------
# Crisp Pixel-Art Rim-Contrast Polish
# ---------------------------------------------------------------------------

def _is_skin_tone(r: int, g: int, b: int) -> bool:
    return r > 125 and r > g + 16 and r > b + 24 and g > b + 4


def _luma(c: tuple[int, int, int, int]) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def apply_rim_polish(
    frame: Image.Image,
    rim_tint: tuple[int, int, int],
    strength: float = 0.28,
    max_y: int = 76,
    luma_cap: float = 118.0,
    protect_skin: bool = True,
) -> Image.Image:
    """Add subtle palette-matched top/shoulder rim contrast just inside dark outline."""
    w, h = frame.size
    out = frame.copy()
    src = frame.load()
    dst = out.load()

    def is_opaque(x: int, y: int) -> bool:
        return 0 <= x < w and 0 <= y < h and src[x, y][3] >= 128

    for y in range(1, min(h - 1, max_y)):
        for x in range(1, w - 1):
            c = src[x, y]
            if c[3] < 128:
                continue
            lum = _luma(c)
            if lum < 24 or lum > luma_cap:
                continue
            if protect_skin and _is_skin_tone(c[0], c[1], c[2]):
                continue

            # Highlight interior top-lit pixel right below a dark outline pixel
            # whose neighbor above is transparent (or directly exposed top rim).
            above_outline_top = (
                is_opaque(x, y - 1)
                and _luma(src[x, y - 1]) < 48
                and not is_opaque(x, y - 2)
                and lum >= 28
            )
            exposed_top_shoulder = (
                not is_opaque(x, y - 1)
                and is_opaque(x, y + 1)
                and lum >= 32
            )
            side_outline_rim = (
                y < max_y - 12
                and (
                    (is_opaque(x - 1, y) and _luma(src[x - 1, y]) < 42 and not is_opaque(x - 2, y) and not is_opaque(x - 1, y - 1))
                    or (is_opaque(x + 1, y) and _luma(src[x + 1, y]) < 42 and not is_opaque(x + 2, y) and not is_opaque(x + 1, y - 1))
                )
            )
            if above_outline_top or exposed_top_shoulder or side_outline_rim:
                # Blend subtly toward rim_tint, preserving crisp pixel palette
                t = strength if above_outline_top else strength * 0.72
                nr = min(255, int(round(c[0] + (rim_tint[0] - c[0]) * t)))
                ng = min(255, int(round(c[1] + (rim_tint[1] - c[1]) * t)))
                nb = min(255, int(round(c[2] + (rim_tint[2] - c[2]) * t)))
                dst[x, y] = (max(c[0], nr), max(c[1], ng), max(c[2], nb), 255)
    return out


# ---------------------------------------------------------------------------
# 1. Mob Gait & Physical Weight (Wolves + Boar, 128x96)
# ---------------------------------------------------------------------------

def _mob_rim_tint(kind: str) -> tuple[int, int, int]:
    if kind == "wolf":
        return (176, 192, 212)
    if kind == "wolf_crazy":
        return (214, 152, 134)
    if kind == "wolf_king":
        return (188, 196, 232)
    return (196, 154, 122)  # boar


def _bridge_horizontal_seam(frame: Image.Image, seam_x: int, y_min: int, y_max: int) -> Image.Image:
    """Bridge 1-3px horizontal gaps around seam_x after stretching fore/hind quarters."""
    w, h = frame.size
    out = frame.copy()
    px = out.load()
    for y in range(max(0, y_min), min(h, y_max)):
        for x in range(max(2, seam_x - 3), min(w - 2, seam_x + 4)):
            if px[x, y][3] == 0:
                left = next((px[lx, y] for lx in range(x - 1, max(-1, x - 4), -1) if px[lx, y][3] >= 128), None)
                right = next((px[rx, y] for rx in range(x + 1, min(w, x + 4)) if px[rx, y][3] >= 128), None)
                if left is not None and right is not None:
                    px[x, y] = left if (x - seam_x) <= 0 else right
    return out


def _draw_paw_clear_gap(px, x0: int, x1: int, y_top: int, y_bot: int) -> None:
    for y in range(y_top, y_bot):
        for x in range(x0, x1):
            if 0 <= x < 128 and 0 <= y < 96:
                px[x, y] = (0, 0, 0, 0)


def _animate_front_back_limbs(
    base: Image.Image,
    row: int,
    col: int,
    is_boar: bool,
    is_fast: bool,
    is_charge: bool = False,
) -> Image.Image:
    """Re-author crisp alternating L/R paw lift & torso heave for S (0) and N (4)."""
    w, h = base.size  # 128 x 96
    cx = 64

    # Torso heave across 6 phases
    if is_charge:
        bob = [0, -2, -3, -1, -2, 0][col]
        # Keep boar_charge S tusks unclipped above y=91!
        l_lift = [0, -4, -5, -1, 0, -2][col]
        r_lift = [-2, 0, -1, -4, -5, 0][col]
        l_dx = [-1, -2, -1, 0, 1, 0][col]
        r_dx = [1, 0, 0, 2, 1, -1][col]
    elif is_fast:
        bob = [0, -2, -3, 0, -2, -3][col]
        l_lift = [0, -4, -5, -1, 0, -2][col]
        r_lift = [-1, 0, -2, -4, -5, 0][col]
        l_dx = [-1, -1, 0, 1, 0, -1][col]
        r_dx = [1, 0, -1, 1, 1, 0][col]
    else:
        bob = [0, -1, -2, 0, -1, -2][col]
        l_lift = [0, -3, -4, -1, 0, -1][col]
        r_lift = [-1, 0, -1, -3, -4, 0][col]
        l_dx = [0, -1, 0, 0, 1, 0][col]
        r_dx = [0, 1, 0, 0, -1, 0][col]

    # Split y-threshold: in boar_charge S, tusks dip to ~80 so only lift lower legs/hooves!
    if is_boar and row == 0:
        leg_y = 77 if not is_charge else 78
        split_l_max = 58
        split_r_min = 70
    elif is_boar and row == 4:
        leg_y = 70
        split_l_max = 62
        split_r_min = 66
    elif not is_boar and row == 0:
        leg_y = 70
        split_l_max = 64
        split_r_min = 64
    else:  # wolf row 4 (N)
        leg_y = 68
        split_l_max = 64
        split_r_min = 64

    # Upper body + ears bounce + shoulder sway
    sway_x = [0, -1, 0, 0, 1, 0][col] if is_fast else 0
    upper = shift_box(base, 0, leg_y + 2, sway_x, bob)
    # Subtle ear tip bounce (y=4..22)
    ear_dy = [0, -1, 1, 0, -1, 1][col]
    if ear_dy != 0:
        ears = shift_box(upper, 4, 20, 0, ear_dy)
        upx = upper.load()
        for y in range(4, 18):
            for x in range(30, 98):
                upx[x, y] = (0, 0, 0, 0)
        upper = comp_over(upper, ears)

    # Lower limbs (left & right independently lifted + slightly tucked when lifted)
    left_leg = shift_box(base, leg_y, 94, l_dx, l_lift, 0, split_l_max)
    right_leg = shift_box(base, leg_y, 94, r_dx, r_lift, split_r_min, w)

    # For boar S (row 0), preserve central snout/tusks in x=52..76 cleanly
    center_snout = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    if is_boar and row == 0:
        snout_dy = min(bob, 0)
        center_snout = shift_box(base, leg_y - 2, 91, sway_x, snout_dy, 50, 78)

    # Compose in clean depth order: lifted/back leg -> upper body -> planted leg -> snout
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    if l_lift < r_lift:
        out = comp_over(out, left_leg)
        out = comp_over(out, right_leg)
    else:
        out = comp_over(out, right_leg)
        out = comp_over(out, left_leg)

    # Re-attach upper knees so no gap forms between torso (shifted by bob) and planted leg
    knee_bridge_l = shift_box(base, leg_y - 4, leg_y + 3, l_dx, (bob + l_lift) // 2, 0, split_l_max)
    knee_bridge_r = shift_box(base, leg_y - 4, leg_y + 3, r_dx, (bob + r_lift) // 2, split_r_min, w)
    out = comp_over(out, knee_bridge_l)
    out = comp_over(out, knee_bridge_r)
    out = comp_over(out, upper)
    if is_boar and row == 0:
        out = comp_over(out, center_snout)

    # Wolf tail wag in N (row 4) and S (row 0)
    if not is_boar:
        tail_dx = [-2, -1, 1, 2, 1, -1][col] if is_fast else [-1, 0, 1, 1, 0, -1][col]
        if row == 4:
            tail = shift_box(base, 42, 82, tail_dx, bob, 54, 74)
            out = comp_over(out, tail)
        elif row == 0:
            # Left/side tail tuft peeking outside x<52 or x>76
            tail_l = shift_box(base, 44, 72, tail_dx, bob, 32, 52)
            tail_r = shift_box(base, 44, 72, tail_dx, bob, 76, 96)
            out = comp_over(out, tail_l)
            out = comp_over(out, tail_r)

    # Trim lowest row on lifted paw if needed so lifted paw has crisp ground clearance
    # while planted paw stays grounded at y=92 (or 91 in fast mid-bound)
    if not (is_fast and col in (2, 5)):
        out = clamp_grounded(out, 92)
    else:
        out = clamp_grounded(out, 91)
    return clean_specks(out, min_size=4, y_start=60)


def _animate_side_diag_gallop(
    walk_frames: list[Image.Image],
    row: int,
    col: int,
    is_boar: bool,
    is_run: bool,
    is_charge: bool = False,
) -> Image.Image:
    """Build crisp walk/run/charge frames for side & diagonal rows (1,2,3,5,6,7)."""
    w, h = 128, 96
    dx_dir, _ = DIR_VEC[row]
    base = walk_frames[col]

    if not is_run and not is_charge:
        # Walk: keep authored stride leg poses, add crisp 1-2px torso/head heave & ear bounce
        bob = [0, -1, -1, 0, -1, -1][col]
        if bob == 0:
            return clamp_grounded(base, 92)
        lower = shift_box(base, 64, 94, 0, 0)
        upper = shift_box(base, 0, 68, 0, bob)
        out = comp_over(lower, upper)
        return clamp_grounded(out, 92)

    # Bounding gallop (run) or heavy shoulder lunge (charge)
    # Use authored stride frames that best match reach / drive / gather / push
    if is_charge:
        # Start from clean col 0 lowered-head pose for head/shoulders, blend leg rhythm
        ref_legs = walk_frames[col]
        head_src = walk_frames[0]  # clean unclipped lowered charge stance
        lunge_x = [0, 2, 3, 1, 3, 2][col] * dx_dir
        heave_y = [0, -1, -2, 0, -2, -1][col]
        leg_dy = [0, -1, -3, 0, -2, -1][col]

        # Legs from stride rhythm shifted with body
        legs = shift_box(ref_legs, 62, 94, lunge_x // 2, leg_dy)
        # Cut upper body cleanly above y=66 (and keep front lowered head/tusks in front half down to y=82)
        if dx_dir > 0:
            torso_hi = shift_box(head_src, 0, 66, lunge_x, heave_y, 0, 82)
            head_front = shift_box(head_src, 0, 84, lunge_x, heave_y, 80, w)
        else:
            torso_hi = shift_box(head_src, 0, 66, lunge_x, heave_y, 46, w)
            head_front = shift_box(head_src, 0, 84, lunge_x, heave_y, 0, 48)
        out = comp_over(legs, torso_hi)
        out = comp_over(out, head_front)
        out = clamp_grounded(out, 92)
        return clean_specks(out, min_size=4, y_start=56)

    # Run: true 6-phase bounding gallop!
    # Phase 0: Reach (stretched low)
    # Phase 1: Fore-drive (front planted, hind tucked forward)
    # Phase 2: Mid-air gather (airborne dy=-3, limbs tucked)
    # Phase 3: Hind push-off (hind planted, fore reaching)
    # Phase 4: Airborne full stretch (dy=-3, stretched)
    # Phase 5: Landing descent (dy=-1)
    cx = 64
    front_is_right = dx_dir > 0
    bob_seq = [0, 0, -3, -1, -3, -1]
    fore_dx_seq = [2, 1, -1, 3, 3, 1]
    hind_dx_seq = [-2, 3, 2, -2, -3, 0]
    fore_dy_seq = [0, 0, -3, -2, -3, 0]
    hind_dy_seq = [0, -3, -3, 0, -3, -2]

    bob = bob_seq[col]
    fdx = fore_dx_seq[col] * dx_dir
    hdx = hind_dx_seq[col] * dx_dir
    fdy = fore_dy_seq[col]
    hdy = hind_dy_seq[col]

    # Split fore vs hind halves around mid-body cx
    if front_is_right:
        fore_upper = shift_box(base, 0, 66, fdx // 2, bob, cx - 6, w)
        hind_upper = shift_box(base, 0, 66, hdx // 2, bob, 0, cx + 6)
        fore_legs = shift_box(base, 64, 94, fdx, fdy, cx - 4, w)
        hind_legs = shift_box(base, 64, 94, hdx, hdy, 0, cx + 4)
    else:
        fore_upper = shift_box(base, 0, 66, fdx // 2, bob, 0, cx + 6)
        hind_upper = shift_box(base, 0, 66, hdx // 2, bob, cx - 6, w)
        fore_legs = shift_box(base, 64, 94, fdx, fdy, 0, cx + 4)
        hind_legs = shift_box(base, 64, 94, hdx, hdy, cx - 4, w)

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out = comp_over(out, hind_legs)
    out = comp_over(out, fore_legs)
    out = comp_over(out, hind_upper)
    out = comp_over(out, fore_upper)
    # Bridge torso/ribcage ONLY (y=24..58), never across the gap between legs!
    out = _bridge_horizontal_seam(out, cx, 24, 58)

    # Boar/wolf run grounded on strike frames, airborne (-2/-3) on gather/bound frames
    if col in (2, 4):
        out = clamp_grounded(out, 90)
    else:
        out = clamp_grounded(out, 92)
    return clean_specks(out, min_size=4, y_start=56)


def _add_charge_dust_and_streaks(
    frame: Image.Image, row: int, col: int
) -> Image.Image:
    """Add crisp pixel dirt clods, dust puffs, and speed streaks for boar_charge."""
    w, h = frame.size
    out = frame.copy()
    px = out.load()
    dx_dir, dy_dir = DIR_VEC[row]

    dust_hi = (212, 194, 158, 255)
    dust_mid = (162, 142, 112, 255)
    dust_dark = (108, 92, 72, 255)
    wind_hi = (232, 224, 206, 255)
    wind_mid = (174, 166, 150, 255)

    def put_if_empty(x: int, y: int, c: tuple[int, int, int, int]) -> None:
        if 1 <= x < w - 1 and 1 <= y < h - 1 and px[x, y][3] == 0:
            px[x, y] = c

    # 1. Grounded dust puffs behind hooves (y=83..92)
    bb = frame.getchannel("A").getbbox()
    trail_x = -dx_dir if dx_dir != 0 else (1 if col % 2 == 0 else -1)
    if bb and dx_dir != 0:
        rear_edge = bb[0] if dx_dir > 0 else bb[2] - 1
        base_cx = max(8, min(w - 9, rear_edge - dx_dir * (3 + (col % 3) * 3)))
    else:
        base_cx = 64 + trail_x * (24 + (col % 3) * 4)
    base_cy = 89 - (col % 2) * 2
    puff_offsets = [
        (0, 0, dust_mid), (1, 0, dust_hi), (-1, 0, dust_mid),
        (0, -1, dust_hi), (1, -1, dust_hi), (-1, 1, dust_dark),
        (2, 1, dust_dark), (0, 1, dust_dark), (2, 0, dust_mid),
    ]
    for ox, oy, c in puff_offsets:
        put_if_empty(base_cx + ox, base_cy + oy, c)
    # Secondary smaller dirt clod trailing further back
    clod_x = base_cx + trail_x * 6
    clod_y = 90 - ((col + 1) % 2)
    for ox, oy, c in [(0, 0, dust_mid), (1, 0, dust_dark), (0, -1, dust_hi)]:
        put_if_empty(clod_x + ox, clod_y + oy, c)

    # 2. Crisp wind/speed streaks flanking charging body (solid connected pixel strokes)
    if bb:
        if dx_dir != 0:
            edge_x = bb[0] if dx_dir > 0 else bb[2] - 1
            for s_idx, y_off in enumerate((38, 48, 58)):
                yy = y_off + ((col + s_idx) % 3) - 1
                length = 6 + ((col + s_idx) % 4)
                for step in range(2, 2 + length):
                    xx = edge_x - dx_dir * step
                    c = wind_hi if step < 5 else wind_mid
                    put_if_empty(xx, yy, c)
        else:
            # S (0) or N (4): crisp connected vertical wind-rush streaks flanking shoulders
            for side in (-1, 1):
                sx = (bb[0] - 3) if side < 0 else (bb[2] + 2)
                y_base = 38 + (col * 4) % 12
                for step in range(6):
                    c = wind_hi if step < 3 else wind_mid
                    put_if_empty(sx, y_base + step, c)
                # Shorter outer streak
                sx2 = sx + side * 3
                y_base2 = 46 + ((col + 2) * 3) % 10
                for step in range(4):
                    put_if_empty(sx2, y_base2 + step, wind_mid)

    return out


def upgrade_wolves_and_boar() -> None:
    """Re-author all wolf*, boar* walk, run, and charge sheets."""
    # Wolves: wolf, wolf_crazy, wolf_king
    for variant in WOLF_VARIANTS:
        walk_src = load_source(f"v024/{variant}_walk_8dir.png")
        rim = _mob_rim_tint(variant)

        walk_out = Image.new("RGBA", (128 * COLS, 96 * ROWS), (0, 0, 0, 0))
        run_out = Image.new("RGBA", (128 * COLS, 96 * ROWS), (0, 0, 0, 0))

        for row in range(ROWS):
            walk_frames = [crop_frame(walk_src, row, c, 128, 96) for c in range(COLS)]
            for col in range(COLS):
                if row in (0, 4):
                    wf = _animate_front_back_limbs(walk_frames[0], row, col, is_boar=False, is_fast=False)
                    rf = _animate_front_back_limbs(walk_frames[0], row, col, is_boar=False, is_fast=True)
                else:
                    wf = _animate_side_diag_gallop(walk_frames, row, col, is_boar=False, is_run=False)
                    rf = _animate_side_diag_gallop(walk_frames, row, col, is_boar=False, is_run=True)

                wf = apply_rim_polish(wf, rim, strength=0.30, max_y=84, luma_cap=115.0, protect_skin=False)
                rf = apply_rim_polish(rf, rim, strength=0.34, max_y=84, luma_cap=120.0, protect_skin=False)
                paste_frame(walk_out, row, col, wf, 128, 96)
                paste_frame(run_out, row, col, rf, 128, 96)

        walk_out.save(V024_DIR / f"{variant}_walk_8dir.png", compress_level=6)
        run_out.save(V024_DIR / f"{variant}_run_8dir.png", compress_level=6)

    # Boar: walk, run, charge
    boar_walk_src = load_source("v024/boar_walk_8dir.png")
    boar_charge_src = load_source("v024/boar_charge_8dir.png")
    boar_rim = _mob_rim_tint("boar")

    b_walk_out = Image.new("RGBA", (128 * COLS, 96 * ROWS), (0, 0, 0, 0))
    b_run_out = Image.new("RGBA", (128 * COLS, 96 * ROWS), (0, 0, 0, 0))
    b_charge_out = Image.new("RGBA", (128 * COLS, 96 * ROWS), (0, 0, 0, 0))

    for row in range(ROWS):
        walk_frames = [crop_frame(boar_walk_src, row, c, 128, 96) for c in range(COLS)]
        charge_col0 = crop_frame(boar_charge_src, row, 0, 128, 96)
        # Synthesize clean unclipped charge leg variations by combining charge upper + walk leg stride
        charge_frames = []
        for c in range(COLS):
            if row in (0, 4):
                charge_frames.append(charge_col0)
            else:
                legs_c = shift_box(walk_frames[c], 70, 94, 0, 0)
                upper_c = shift_box(charge_col0, 0, 74, 0, 0)
                charge_frames.append(comp_over(legs_c, upper_c))

        for col in range(COLS):
            if row in (0, 4):
                wf = _animate_front_back_limbs(walk_frames[0], row, col, is_boar=True, is_fast=False)
                rf = _animate_front_back_limbs(walk_frames[0], row, col, is_boar=True, is_fast=True)
                cf = _animate_front_back_limbs(charge_col0, row, col, is_boar=True, is_fast=True, is_charge=True)
            else:
                wf = _animate_side_diag_gallop(walk_frames, row, col, is_boar=True, is_run=False)
                rf = _animate_side_diag_gallop(walk_frames, row, col, is_boar=True, is_run=True)
                cf = _animate_side_diag_gallop(charge_frames, row, col, is_boar=True, is_run=True, is_charge=True)

            wf = apply_rim_polish(wf, boar_rim, strength=0.34, max_y=84, luma_cap=110.0, protect_skin=False)
            rf = apply_rim_polish(rf, boar_rim, strength=0.36, max_y=84, luma_cap=114.0, protect_skin=False)
            cf = apply_rim_polish(cf, (226, 178, 134), strength=0.38, max_y=84, luma_cap=122.0, protect_skin=False)
            cf = _add_charge_dust_and_streaks(cf, row, col)

            paste_frame(b_walk_out, row, col, wf, 128, 96)
            paste_frame(b_run_out, row, col, rf, 128, 96)
            paste_frame(b_charge_out, row, col, cf, 128, 96)

    b_walk_out.save(V024_DIR / "boar_walk_8dir.png", compress_level=6)
    b_run_out.save(V024_DIR / "boar_run_8dir.png", compress_level=6)
    b_charge_out.save(V024_DIR / "boar_charge_8dir.png", compress_level=6)


# ---------------------------------------------------------------------------
# 2. Hero Flight (hero_fly_idle, hero_fly_move) & Back-Anchored Wings
# ---------------------------------------------------------------------------

def _apply_wind_flutter(
    frame: Image.Image,
    row: int,
    col: int,
    amp: float,
    is_move: bool,
) -> Image.Image:
    """Animate cloak hem, belt sash, and long ponytail in a clean 6-frame wind wave."""
    w, h = frame.size  # 64 x 96
    dx_dir, dy_dir = DIR_VEC[row]
    phase = (2.0 * math.pi * col) / COLS

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    src = frame.load()
    dst = out.load()

    # Copy upper torso/head/arms cleanly first (y=0..63), then wave lower cloak & hair
    for y in range(64):
        for x in range(w):
            if src[x, y][3] >= 128:
                dst[x, y] = src[x, y]

    # 1. Cloak hem & belt sash ripple (y=64..93)
    for y in range(64, 94):
        t = (y - 64) / 28.0
        wave = math.sin(phase - t * 2.2) * amp * (0.45 + 0.55 * t)
        for x in range(w):
            c = src[x, y]
            if c[3] < 128:
                continue
            # Outward flare in S/N, backward sweep in side/diagonal
            if dx_dir == 0:
                side_sign = -1 if x < 31 else (1 if x > 32 else 0)
                shift_x = int(round(wave * (0.7 if side_sign == 0 else side_sign * 0.85)))
            else:
                trail_bias = -dx_dir * (1.2 if is_move else 0.5) * t
                shift_x = int(round(trail_bias + wave * 0.75))
            nx = max(1, min(w - 2, x + shift_x))
            ny = y
            # Subtle upward hem lift on trailing wind peaks when flying fast
            if is_move and y >= 78:
                lift = int(round((1.0 + math.sin(phase - t * 2.0)) * 0.9 * t))
                ny = max(64, y - lift)
            dst[nx, ny] = c

    # Fill any 1px horizontal pinholes inside cloak hem caused by flare
    dpx = out.load()
    for y in range(66, 91):
        for x in range(2, w - 2):
            if dpx[x, y][3] == 0 and dpx[x - 1, y][3] >= 128 and dpx[x + 1, y][3] >= 128:
                dpx[x, y] = dpx[x - 1, y]

    # 2. Trailing hair ponytail wave (y=12..46 on back side)
    if dx_dir != 0:
        hair_trail = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        hpx = hair_trail.load()
        for y in range(12, 46):
            # Only affect back-side pixels (opposite facing) where hair locks sit
            back_xs = [x for x in range(w) if dpx[x, y][3] >= 128]
            if not back_xs:
                continue
            mid = (back_xs[0] + back_xs[-1]) // 2
            wave_h = math.sin(phase - (y - 12) * 0.18)
            ext = int(round((1.5 if is_move else 0.7) + wave_h * (1.3 if is_move else 0.8)))
            edge_x = back_xs[0] if dx_dir > 0 else back_xs[-1]
            c_edge = dpx[edge_x, y]
            # Only extend dark hair pixels (low luma), never skin/background
            if _luma(c_edge) < 55:
                for step in range(1, max(0, ext) + 1):
                    nx = edge_x - dx_dir * step
                    ny = max(4, min(h - 4, y + int(round(wave_h * 0.6))))
                    if 1 <= nx < w - 1 and dpx[nx, ny][3] == 0:
                        hpx[nx, ny] = c_edge
        out = comp_over(out, hair_trail)
    else:
        # S/N: subtle hair lock sway on outer hair edges y=16..42
        sway_h = int(round(math.sin(phase) * (1.4 if is_move else 0.9)))
        if sway_h != 0:
            for y in range(16, 42):
                xs = [x for x in range(w) if dpx[x, y][3] >= 128]
                if len(xs) > 6:
                    for ex in (xs[0], xs[-1]):
                        if _luma(dpx[ex, y]) < 52:
                            nx = ex + sway_h
                            if 1 <= nx < w - 1 and dpx[nx, y][3] == 0:
                                dpx[nx, y] = dpx[ex, y]

    return clean_specks(out, min_size=5, y_start=12)


def upgrade_hero_flight() -> None:
    """Re-author hero_fly_idle_8dir.png and hero_fly_move_8dir.png."""
    src_idle = load_source("rc2/hero_idle_8dir.png")
    fly_idle_out = Image.new("RGBA", (64 * COLS, 96 * ROWS), (0, 0, 0, 0))
    fly_move_out = Image.new("RGBA", (64 * COLS, 96 * ROWS), (0, 0, 0, 0))

    idle_bob = [0, -1, -1, 0, 0, 0]
    move_bob = [0, -1, -2, -1, 0, -1]
    hero_rim = (146, 178, 224)

    for row in range(ROWS):
        base = crop_frame(src_idle, row, 0, 64, 96)
        dx_dir, _ = DIR_VEC[row]

        for col in range(COLS):
            # --- fly_idle ---
            fi = _apply_wind_flutter(base, row, col, amp=1.3, is_move=False)
            if idle_bob[col] != 0:
                fi = shift_box(fi, 0, 96, 0, idle_bob[col])
            fi = clamp_grounded(fi, 92)
            fi = apply_rim_polish(fi, hero_rim, strength=0.34, max_y=72, luma_cap=105.0, protect_skin=True)
            paste_frame(fly_idle_out, row, col, fi, 64, 96)

            # --- fly_move: aerodynamic forward lean + trailing cloak/sash/hair ---
            if dx_dir != 0:
                tilted = Image.new("RGBA", (64, 96), (0, 0, 0, 0))
                lower = shift_box(base, 66, 94, -2 * dx_dir, -2)
                mid = shift_box(base, 36, 70, 1 * dx_dir, 0)
                head = shift_box(base, 0, 40, 2 * dx_dir, 1)
                tilted = comp_over(tilted, lower)
                tilted = comp_over(tilted, mid)
                tilted = comp_over(tilted, head)
            else:
                tilted = Image.new("RGBA", (64, 96), (0, 0, 0, 0))
                lower = shift_box(base, 66, 94, 0, -2)
                upper = shift_box(base, 0, 70, 0, 1 if row == 0 else -1)
                tilted = comp_over(tilted, lower)
                tilted = comp_over(tilted, upper)

            fm = _apply_wind_flutter(tilted, row, col, amp=2.2, is_move=True)
            if move_bob[col] != 0:
                fm = shift_box(fm, 0, 96, 0, move_bob[col])
            fm = clamp_grounded(fm, 91)
            fm = apply_rim_polish(fm, hero_rim, strength=0.38, max_y=72, luma_cap=110.0, protect_skin=True)
            paste_frame(fly_move_out, row, col, fm, 64, 96)

    fly_idle_out.save(RC2_DIR / "hero_fly_idle_8dir.png", compress_level=6)
    fly_move_out.save(RC2_DIR / "hero_fly_move_8dir.png", compress_level=6)


def _scale_and_flap_wing_half(
    half_img: Image.Image,
    root_x: int,
    root_y: int,
    span_scale: float,
    tip_lift: float,
    max_span: float,
) -> Image.Image:
    """Nearest-neighbor horizontal span scale + parabolic wingbeat arc anchored at (root_x, root_y)."""
    w, h = half_img.size  # 128 x 128
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    src = half_img.load()
    dst = out.load()

    # Collect opaque pixels
    pts = [(x, y, src[x, y]) for y in range(h) for x in range(w) if src[x, y][3] >= 128]
    if not pts:
        return out

    # Map each destination (nx, ny) by inverse sampling along X around root_x so zero gaps occur
    xs_only = [p[0] for p in pts]
    min_x, max_x = min(xs_only), max(xs_only)
    scaled_min = int(round(root_x + (min_x - root_x) * span_scale))
    scaled_max = int(round(root_x + (max_x - root_x) * span_scale))

    for nx in range(max(1, scaled_min - 1), min(w - 1, scaled_max + 2)):
        sx = int(round(root_x + (nx - root_x) / max(0.25, span_scale)))
        if not (0 <= sx < w):
            continue
        dist = abs(nx - root_x)
        t = min(1.3, dist / max(12.0, max_span))
        dy_arc = int(round(tip_lift * (t ** 1.18)))
        for y in range(h):
            c = src[sx, y]
            if c[3] >= 128:
                # Keep root pinned near y=root_y; tips sweep by dy_arc
                ny = y + dy_arc
                if 1 <= ny < h - 1:
                    dst[nx, ny] = c
    return out


def _clean_side_wing_base(wing: Image.Image, row: int) -> Image.Image:
    """Re-center E (row 2) & W (row 6) shoulder roots to match WING_BACK_OFFSETS without chest poke."""
    out = wing.copy()
    px = out.load()
    # In mobility_visual.gd:
    # E has WING_BACK_OFFSETS=(-6,-48) -> PNG x=70 aligns to hero center x=0 (hero front chest ~x=84).
    # W has WING_BACK_OFFSETS=(+6,-48) -> PNG x=58 aligns to hero center x=0 (hero front hip ~x=44).
    if row == 2:  # E: shift wing -9px left so shoulder root sits cleanly near x=70 (matching -6 offset)
        for y in range(128):
            for x in range(91, 128):
                px[x, y] = (0, 0, 0, 0)
        out = shift_box(out, 0, 128, -9, 0)
        opx = out.load()
        for y in range(128):
            for x in range(82, 128):
                opx[x, y] = (0, 0, 0, 0)
    elif row == 6:  # W: shift wing +9px right so shoulder root sits cleanly near x=58 (matching +6 offset)
        for y in range(128):
            for x in range(0, 38):
                px[x, y] = (0, 0, 0, 0)
        out = shift_box(out, 0, 128, 9, 0)
        opx = out.load()
        for y in range(128):
            for x in range(0, 47):
                opx[x, y] = (0, 0, 0, 0)
    return out


def upgrade_wings() -> None:
    """Re-author mobility_wings_{idle,move,activate,end}_back_8dir.png with crisp flap arcs."""
    idle_src = load_source("rc2/mobility_wings_idle_back_8dir.png")

    # Flap profiles: (span_scale, tip_lift_px)
    profiles = {
        "idle": [
            (1.00, 0.0),
            (0.95, -7.0),
            (0.91, -13.0),
            (1.04, -4.0),
            (1.02, 5.0),
            (0.98, 1.0),
        ],
        "move": [
            (1.03, -2.0),
            (0.92, -11.0),
            (0.87, -17.0),
            (1.07, -5.0),
            (1.05, 7.0),
            (0.98, 2.0),
        ],
        "activate": [
            (0.50, 9.0),
            (0.68, 3.0),
            (0.88, -8.0),
            (1.06, -13.0),
            (1.02, -4.0),
            (1.00, 0.0),
        ],
        "end": [
            (1.02, -2.0),
            (0.94, -7.0),
            (0.82, 0.0),
            (0.68, 5.0),
            (0.54, 9.0),
            (0.42, 11.0),
        ],
    }

    for state, seq in profiles.items():
        out_sheet = Image.new("RGBA", (128 * COLS, 128 * ROWS), (0, 0, 0, 0))
        for row in range(ROWS):
            base = _clean_side_wing_base(crop_frame(idle_src, row, 0, 128, 128), row)
            for col in range(COLS):
                span, lift = seq[col]
                if row in (0, 4):
                    # Two symmetric wings meeting cleanly around x=64, y=54
                    left_half = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
                    right_half = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
                    left_half.paste(base.crop((0, 0, 64, 128)), (0, 0))
                    right_half.paste(base.crop((64, 0, 128, 128)), (64, 0))
                    l_flapped = _scale_and_flap_wing_half(left_half, root_x=60, root_y=54, span_scale=span, tip_lift=lift, max_span=36.0)
                    r_flapped = _scale_and_flap_wing_half(right_half, root_x=68, root_y=54, span_scale=span, tip_lift=lift, max_span=36.0)
                    fr = comp_over(l_flapped, r_flapped)
                elif row == 2:
                    # E: unified single wing anchored at shoulder spine x=70 (matches WING_BACK_OFFSETS["E"]=-6)
                    fr = _scale_and_flap_wing_half(base, root_x=70, root_y=54, span_scale=span, tip_lift=lift, max_span=48.0)
                elif row == 6:
                    # W: unified single wing anchored at shoulder spine x=58 (matches WING_BACK_OFFSETS["W"]=+6)
                    fr = _scale_and_flap_wing_half(base, root_x=58, root_y=54, span_scale=span, tip_lift=lift, max_span=48.0)
                else:
                    # Diagonals SE (1), NE (3), NW (5), SW (7): root at (64, 54)
                    # Scale both sides together around x=64 without splitting!
                    fr = _scale_and_flap_wing_half(base, root_x=64, root_y=54, span_scale=span, tip_lift=lift, max_span=38.0)

                fr = apply_rim_polish(fr, (242, 236, 224), strength=0.22, max_y=110, luma_cap=180.0, protect_skin=False)
                paste_frame(out_sheet, row, col, fr, 128, 128)

        out_sheet.save(RC2_DIR / f"mobility_wings_{state}_back_8dir.png", compress_level=6)


# ---------------------------------------------------------------------------
# 3. Hero & NPC Rim-Contrast Polish (preserving all RC2 invariants)
# ---------------------------------------------------------------------------

def polish_hero_and_npcs() -> None:
    """Apply crisp moonlit rim polish to hero ground/idle and all 8 NPC idle/walk sheets."""
    hero_rim = (146, 178, 224)

    # Hero idle (from backup), walk & run (freshly generated by fix_rc2_animations)
    for state in ("idle", "walk", "run"):
        if state == "idle":
            src = load_source(f"rc2/hero_{state}_8dir.png")
        else:
            with Image.open(RC2_DIR / f"hero_{state}_8dir.png") as im:
                src = im.convert("RGBA")
        out = Image.new("RGBA", (64 * COLS, 96 * ROWS), (0, 0, 0, 0))
        for row in range(ROWS):
            for col in range(COLS):
                fr = crop_frame(src, row, col, 64, 96)
                fr = apply_rim_polish(fr, hero_rim, strength=0.34, max_y=72, luma_cap=105.0, protect_skin=True)
                if state in ("walk", "run"):
                    fr = rc2_fix.enforce_ground(fr, 92)
                paste_frame(out, row, col, fr, 64, 96)
        out.save(RC2_DIR / f"hero_{state}_8dir.png", compress_level=6)

    # NPCs: polish idle from backup, and apply matching polish to walk while
    # guaranteeing y=0..64 is 100% byte-identical across all 6 frames of walk!
    npc_rim_map = {
        "elder": (198, 206, 222),
        "villager": (214, 198, 172),
        "female": (204, 214, 232),
        "smith": (216, 194, 168),
        "waiter": (210, 204, 192),
        "guard": (176, 200, 230),
        "merchant": (218, 204, 174),
        "cultivator": (166, 198, 232),
    }

    for role in rc2_fix.NPC_ROLES:
        rim = npc_rim_map.get(role, (206, 210, 220))
        idle_src = load_source(f"rc2/npc_{role}_idle_8dir.png")
        with Image.open(RC2_DIR / f"npc_{role}_walk_8dir.png") as im:
            walk_live = im.convert("RGBA")

        idle_out = Image.new("RGBA", (64 * COLS, 96 * ROWS), (0, 0, 0, 0))
        walk_out = Image.new("RGBA", (64 * COLS, 96 * ROWS), (0, 0, 0, 0))

        for row in range(ROWS):
            # Reference upper body from idle col 0 so idle & walk match cleanly
            ref_top64 = apply_rim_polish(
                crop_frame(idle_src, row, 0, 64, 96),
                rim,
                strength=0.30,
                max_y=64,
                luma_cap=115.0,
                protect_skin=True,
            ).crop((0, 0, 64, 64))

            for col in range(COLS):
                ifr = crop_frame(idle_src, row, col, 64, 96)
                ifr = apply_rim_polish(ifr, rim, strength=0.30, max_y=74, luma_cap=115.0, protect_skin=True)
                paste_frame(idle_out, row, col, ifr, 64, 96)

                wfr = crop_frame(walk_live, row, col, 64, 96)
                wfr = apply_rim_polish(wfr, rim, strength=0.30, max_y=76, luma_cap=115.0, protect_skin=True)
                # Enforce test_eight_direction_npc_stride_has_independent_foot_animation:
                # y=0..64 MUST be 100% byte-identical across all 6 frames!
                wfr.paste(ref_top64, (0, 0))
                paste_frame(walk_out, row, col, wfr, 64, 96)

        idle_out.save(RC2_DIR / f"npc_{role}_idle_8dir.png", compress_level=6)
        walk_out.save(RC2_DIR / f"npc_{role}_walk_8dir.png", compress_level=6)


# ---------------------------------------------------------------------------
# 4. Stage 1 Visual Contact Sheet (docs/Stage1_Sprite_Overhaul_Preview.png)
# ---------------------------------------------------------------------------

def build_stage1_preview() -> None:
    """Render docs/Stage1_Sprite_Overhaul_Preview.png for visual QA."""
    DOCS_DIR.mkdir(parents=True, exist_ok=True)
    WING_OFFSETS = {
        0: (0, -48),
        2: (-6, -48),
        4: (0, -50),
    }

    hero_walk = Image.open(RC2_DIR / "hero_walk_8dir.png").convert("RGBA")
    hero_run = Image.open(RC2_DIR / "hero_run_8dir.png").convert("RGBA")
    hero_fly_move = Image.open(RC2_DIR / "hero_fly_move_8dir.png").convert("RGBA")
    wings_move_back = Image.open(RC2_DIR / "mobility_wings_move_back_8dir.png").convert("RGBA")
    wings_move_front = Image.open(RC2_DIR / "mobility_wings_move_front_8dir.png").convert("RGBA")
    hero_punch = Image.open(V024_DIR / "hero_punch_8dir.png").convert("RGBA")
    hero_kick = Image.open(V024_DIR / "hero_kick_8dir.png").convert("RGBA")
    villager_walk = Image.open(RC2_DIR / "npc_villager_walk_8dir.png").convert("RGBA")
    wolf_run = Image.open(V024_DIR / "wolf_run_8dir.png").convert("RGBA")
    boar_run = Image.open(V024_DIR / "boar_run_8dir.png").convert("RGBA")
    boar_charge = Image.open(V024_DIR / "boar_charge_8dir.png").convert("RGBA")

    def make_fly_comp_frames(row: int) -> list[Image.Image]:
        ox, oy = WING_OFFSETS[row]
        frames: list[Image.Image] = []
        for c in range(COLS):
            cell = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
            b = crop_frame(wings_move_back, row, c, 128, 128)
            h = crop_frame(hero_fly_move, row, c, 64, 96)
            f = crop_frame(wings_move_front, row, c, 128, 128)
            # Origin at (64, 114) inside 128x128 preview cell
            cell.alpha_composite(b, (ox, 114 - 64 + oy))
            cell.alpha_composite(h, (64 - 32, 114 - 94))
            cell.alpha_composite(f, (ox, 114 - 64 + oy))
            frames.append(cell)
        return frames

    # Build uniform row specs: (label, list_of_6_frames, target_display_wh)
    entries: list[tuple[str, list[Image.Image], tuple[int, int]]] = [
        ("Hero Walk [S]", [crop_frame(hero_walk, 0, c, 64, 96) for c in range(COLS)], (96, 144)),
        ("Hero Run [E]", [crop_frame(hero_run, 2, c, 64, 96) for c in range(COLS)], (96, 144)),
        ("Hero Fly+Wings [S]", make_fly_comp_frames(0), (144, 144)),
        ("Hero Fly+Wings [E]", make_fly_comp_frames(2), (144, 144)),
        ("Hero Fly+Wings [N]", make_fly_comp_frames(4), (144, 144)),
        ("Hero Punch [E]", [crop_frame(hero_punch, 2, c, 64, 96) for c in range(COLS)], (96, 144)),
        ("Hero Kick [E]", [crop_frame(hero_kick, 2, c, 64, 96) for c in range(COLS)], (96, 144)),
        ("NPC Villager Walk [S]", [crop_frame(villager_walk, 0, c, 64, 96) for c in range(COLS)], (96, 144)),
        ("Wolf Run [S]", [crop_frame(wolf_run, 0, c, 128, 96) for c in range(COLS)], (192, 144)),
        ("Wolf Run [E]", [crop_frame(wolf_run, 2, c, 128, 96) for c in range(COLS)], (192, 144)),
        ("Wolf Run [N]", [crop_frame(wolf_run, 4, c, 128, 96) for c in range(COLS)], (192, 144)),
        ("Boar Run [S]", [crop_frame(boar_run, 0, c, 128, 96) for c in range(COLS)], (192, 144)),
        ("Boar Run [E]", [crop_frame(boar_run, 2, c, 128, 96) for c in range(COLS)], (192, 144)),
        ("Boar Run [N]", [crop_frame(boar_run, 4, c, 128, 96) for c in range(COLS)], (192, 144)),
        ("Boar Charge [S]", [crop_frame(boar_charge, 0, c, 128, 96) for c in range(COLS)], (192, 144)),
        ("Boar Charge [E]", [crop_frame(boar_charge, 2, c, 128, 96) for c in range(COLS)], (192, 144)),
        ("Boar Charge [N]", [crop_frame(boar_charge, 4, c, 128, 96) for c in range(COLS)], (192, 144)),
        ("Wings Move Back [S]", [crop_frame(wings_move_back, 0, c, 128, 128) for c in range(COLS)], (144, 144)),
        ("Wings Move Back [E]", [crop_frame(wings_move_back, 2, c, 128, 128) for c in range(COLS)], (144, 144)),
        ("Wings Move Back [N]", [crop_frame(wings_move_back, 4, c, 128, 128) for c in range(COLS)], (144, 144)),
    ]

    label_w = 196
    cell_w = 196
    cell_h = 152
    pad = 8
    header_h = 40
    total_w = label_w + COLS * (cell_w + pad) + pad
    total_h = header_h + len(entries) * (cell_h + pad) + pad

    canvas = Image.new("RGBA", (total_w, total_h), (24, 30, 26, 255))
    draw = ImageDraw.Draw(canvas)
    draw.text((16, 12), "Stage 1 Sprite Overhaul Preview", fill=(232, 240, 224, 255))
    for c in range(COLS):
        draw.text((label_w + c * (cell_w + pad) + cell_w // 2 - 10, 12), f"F{c}", fill=(210, 224, 210, 255))

    y = header_h
    for label, frames, (tw, th) in entries:
        draw.rectangle([6, y, total_w - 6, y + cell_h - 1], fill=(32, 40, 34, 255), outline=(54, 68, 58, 255))
        draw.text((14, y + cell_h // 2 - 6), label, fill=(234, 242, 232, 255))
        for c, fr in enumerate(frames):
            x_cell = label_w + c * (cell_w + pad)
            draw.rectangle(
                [x_cell, y + 3, x_cell + cell_w - 1, y + cell_h - 4],
                fill=(42, 52, 44, 255),
                outline=(68, 84, 72, 255),
            )
            # Crisp integer-nearest upscale centered in cell
            scale = min(cell_w // fr.width, (cell_h - 8) // fr.height)
            scale = max(1, scale)
            sw, sh = fr.width * scale, fr.height * scale
            scaled = fr.resize((sw, sh), Image.Resampling.NEAREST)
            # If 128x96 at 1x is 128x96, use 1.5x nearest? Wait: keep crisp integer or exact target (tw,th)
            if fr.width == 64 and fr.height == 96:
                # 64x96 -> 96x144 (1.5x nearest) or 1x; wait 128x192 too tall, 1.5x nearest is crisp or 1x
                scaled = fr.resize((tw, th), Image.Resampling.NEAREST)
            elif fr.width == 128 and fr.height == 96:
                scaled = fr.resize((tw, th), Image.Resampling.NEAREST)
            else:
                scaled = fr.resize((tw, th), Image.Resampling.NEAREST)
            px_x = x_cell + (cell_w - scaled.width) // 2
            px_y = y + (cell_h - scaled.height) // 2
            canvas.alpha_composite(scaled, (px_x, px_y))
        y += cell_h + pad

    canvas.save(DOCS_DIR / "Stage1_Sprite_Overhaul_Preview.png", compress_level=6)


def main() -> None:
    ensure_stage1_backups()
    # Run base RC2 walk/run/attack/NPC rework from backup_pre_rework/ first
    rc2_fix.main()
    # Run Stage 1 overhaul
    upgrade_wolves_and_boar()
    upgrade_hero_flight()
    upgrade_wings()
    polish_hero_and_npcs()
    build_stage1_preview()
    print("Stage 1 Sprite Overhaul complete.")
    print(f"Preview saved to {DOCS_DIR / 'Stage1_Sprite_Overhaul_Preview.png'}")


if __name__ == "__main__":
    main()
