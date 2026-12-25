"""Stage 4 terrain/atmosphere re-bake: smooth pre-rendered-3D-look ground.

Replaces the flat half-resolution diamond bake with a continuous colour field
in tile space, supersampled 4x and downscaled with Lanczos, so grass reads as
layered sunlit/shaded ground (macro patches, dry warm spots, micro speckle),
roads as worn flagstones with grout and moss, dirt as trodden earth, water
with depth shading and a foam shore, forest with leaf litter and mountain
with rock strata. Chunk layout, size (half engine pixels, drawn x2) and map
semantics are unchanged: visual only, no collision/gameplay change.

Usage: python tools/bake_terrain_atmosphere.py [map_id ...]
"""
from pathlib import Path
import json
import sys

import numpy as np
from PIL import Image

BASE = Path(__file__).resolve().parents[1]
ENV = BASE / "assets" / "environment_v025"
SS = 1  # half-res field; engine LINEAR upscale keeps it smooth
KINDS = ["grass", "forest", "dirt", "road", "mountain", "water"]


def kind_of(ch):
    if ch in "Gg":
        return "grass"
    if ch in "Ff":
        return "forest"
    if ch in "Dd":
        return "dirt"
    if ch in "Rr":
        return "road"
    if ch in "MmX":
        return "mountain"
    if ch in "Ww":
        return "water"
    return "grass"


def readable_kind(rows, x, y):
    """Same readability rule as the v0.25 bake: isolated dirt/forest -> grass."""
    raw = kind_of(rows[y][x])
    if raw in ("dirt", "forest"):
        h, w = len(rows), len(rows[0])
        adj = []
        for ox, oy in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (1, -1), (-1, 1)]:
            nx, ny = x + ox, y + oy
            if 0 <= ny < h and 0 <= nx < w:
                adj.append(kind_of(rows[ny][nx]))
        same = sum(k in ([raw, "road"] if raw == "dirt" else ["forest"]) for k in adj)
        if same < 2:
            return "grass"
    return raw


def load_swatches():
    tex = {}
    for kind in ("grass", "dirt", "road", "water"):
        tex[kind] = np.asarray(
            Image.open(ENV / f"terrain_swatch_{kind}.png").convert("RGB"), dtype=np.float32
        )
    tex["forest"] = np.clip(tex["grass"] * [0.72, 0.82, 0.74] + [0, 2, 0], 0, 255)
    tex["mountain"] = np.clip(tex["road"] * [0.80, 0.82, 0.88], 0, 255)
    return tex


def hash_noise(ix, iy, seed):
    h = (ix * 374761393 + iy * 668265263 + seed * 974634211) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def value_noise(x, y, scale, seed):
    """Smooth bilinear value noise at the given tile-space scale."""
    gx, gy = x / scale, y / scale
    ix, iy = np.floor(gx).astype(np.int64), np.floor(gy).astype(np.int64)
    fx, fy = gx - ix, gy - iy
    sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = hash_noise(ix, iy, seed)
    b = hash_noise(ix + 1, iy, seed)
    c = hash_noise(ix, iy + 1, seed)
    d = hash_noise(ix + 1, iy + 1, seed)
    return a * (1 - sx) * (1 - sy) + b * sx * (1 - sy) + c * (1 - sx) * sy + d * sx * sy


def noise_field(tx, ty, scale, seed):
    """World-continuous value noise (no seams between chunks)."""
    gx, gy = tx / scale, ty / scale
    ix, iy = np.floor(gx).astype(np.int64), np.floor(gy).astype(np.int64)
    fx, fy = gx - ix, gy - iy
    sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = hash_noise(ix, iy, seed)
    b = hash_noise(ix + 1, iy, seed)
    c = hash_noise(ix, iy + 1, seed)
    d = hash_noise(ix + 1, iy + 1, seed)
    return a * (1 - sx) * (1 - sy) + b * sx * (1 - sy) + c * (1 - sx) * sy + d * sx * sy


def fbm_field(tx, ty, seed):
    return (
        0.55 * noise_field(tx, ty, 9.0, seed)
        + 0.30 * noise_field(tx, ty, 3.7, seed + 17)
        + 0.15 * noise_field(tx, ty, 1.4, seed + 41)
    )


def sample_tex(tex, gx, gy):
    h, w = tex.shape[:2]
    return tex[np.mod(gy, h), np.mod(gx, w)]


def water_depth(kind_idx, water_id):
    """Per-tile distance (in tiles, capped) from the nearest non-water tile."""
    depth = np.where(kind_idx == water_id, 9.0, 0.0)
    for _ in range(6):
        shifted = np.minimum(
            np.minimum(np.roll(depth, 1, 0), np.roll(depth, -1, 0)),
            np.minimum(np.roll(depth, 1, 1), np.roll(depth, -1, 1)),
        )
        depth = np.where(kind_idx == water_id, np.minimum(depth, shifted + 1.0), 0.0)
    return depth


def bake_chunk(kind_idx, depth, tex, seed, x0, y0, sx, sy, map_w, map_h):
    # Half-resolution chunk rectangle, same layout as the v0.25 bake.
    minx = (x0 - (y0 + sy - 1)) * 21 - 21
    miny = (x0 + y0) * 12 - 12
    ww, hh = (sx + sy) * 21, (sx + sy) * 12
    # Supersampled pixel grid -> continuous tile coordinates.
    px = (np.arange(ww * SS, dtype=np.float32) + 0.5) / SS + minx
    py = (np.arange(hh * SS, dtype=np.float32) + 0.5) / SS + miny
    gx, gy = np.meshgrid(px, py)
    tx = (gx / 21.0 + gy / 12.0) * 0.5
    ty = (gy / 12.0 - gx / 21.0) * 0.5

    macro = fbm_field(tx, ty, seed)
    mid = fbm_field(tx, ty, seed + 101)
    micro = noise_field(tx, ty, 0.16, seed + 207)

    # Global texture coordinates: swatches continue seamlessly across tiles.
    sgx = gx.astype(np.int64) + seed * 13
    sgy = gy.astype(np.int64) + seed * 29

    # Per-kind colour fields.
    fields = {}
    grass = sample_tex(tex["grass"], sgx, sgy)
    # Desaturate the neon green toward the farmhouse palette, add warm dry
    # patches and cool shade pools so clearings stop reading as flat fill.
    lum = grass.mean(axis=2, keepdims=True)
    grass = grass * 0.90 + lum * 0.10
    dry = np.clip((macro - 0.58) * 2.4, 0, 1)[..., None]
    shade = np.clip((0.42 - macro) * 2.2, 0, 1)[..., None]
    grass = grass * (1 - dry * 0.26) + np.array([146, 138, 82], np.float32) * (dry * 0.38)
    grass = grass * (1 - shade * 0.20) + np.array([34, 58, 40], np.float32) * (shade * 0.42)
    grass *= (0.90 + mid[..., None] * 0.20) * (0.96 + micro[..., None] * 0.08)
    fields["grass"] = grass

    forest = sample_tex(tex["forest"], sgx, sgy)
    litter = np.clip((mid - 0.55) * 2.6, 0, 1)[..., None]
    forest = forest * (1 - litter * 0.45) + np.array([96, 74, 46], np.float32) * (litter * 0.45)
    forest *= (0.82 + macro[..., None] * 0.30) * (0.92 + micro[..., None] * 0.16)
    fields["forest"] = forest

    dirt = sample_tex(tex["dirt"], sgx, sgy)
    worn = np.clip((macro - 0.45) * 2.0, 0, 1)[..., None]
    dirt = dirt * (1 - worn * 0.30) + np.array([168, 146, 108], np.float32) * (worn * 0.30)
    pebble = np.clip((micro - 0.78) * 4.0, 0, 1)[..., None]
    dirt = dirt * (1 - pebble * 0.5) + np.array([178, 170, 152], np.float32) * (pebble * 0.5)
    dirt *= 0.90 + mid[..., None] * 0.20
    fields["dirt"] = dirt

    road = sample_tex(tex["road"], sgx, sgy)
    # Flagstones: per-stone tint in rotated tile space, dark grout between,
    # moss creeping into the grout where the macro field is damp.
    cell_x, cell_y = tx * 1.6, ty * 1.6
    stone = hash_noise(np.floor(cell_x).astype(np.int64), np.floor(cell_y).astype(np.int64), seed + 7)
    grout = np.minimum(
        np.minimum(np.abs(cell_x - np.round(cell_x)), np.abs(cell_y - np.round(cell_y))) * 2.0, 1.0
    )
    grout_mask = np.clip((0.07 - grout) * 6.0, 0, 1)[..., None]
    road *= (0.82 + stone[..., None] * 0.34) * (0.94 + micro[..., None] * 0.12)
    road = road * (1 - grout_mask * 0.35) + np.array([52, 56, 50], np.float32) * (grout_mask * 0.55)
    moss = grout_mask * np.clip((mid - 0.45) * 2.2, 0, 1)[..., None]
    road = road * (1 - moss * 0.6) + np.array([74, 104, 62], np.float32) * (moss * 0.6)
    fields["road"] = road

    mountain = sample_tex(tex["mountain"], sgx, sgy)
    strata = 0.90 + 0.16 * np.sin((tx + ty) * 2.6 + mid * 3.0)
    scree = np.clip((micro - 0.72) * 3.4, 0, 1)[..., None]
    mountain = mountain * strata[..., None] * (0.88 + macro[..., None] * 0.24)
    mountain = mountain * (1 - scree * 0.4) + np.array([168, 172, 176], np.float32) * (scree * 0.4)
    fields["mountain"] = mountain

    # Water depth sampled bilinearly from the per-tile depth map.
    dxi = np.clip(tx, 0, map_w - 1.001)
    dyi = np.clip(ty, 0, map_h - 1.001)
    ix, iy = np.floor(dxi).astype(np.int64), np.floor(dyi).astype(np.int64)
    fx, fy = (dxi - ix)[..., None], (dyi - iy)[..., None]
    dep = (
        depth[iy, ix][..., None] * (1 - fx) * (1 - fy)
        + depth[iy, ix + 1][..., None] * fx * (1 - fy)
        + depth[iy + 1, ix][..., None] * (1 - fx) * fy
        + depth[iy + 1, ix + 1][..., None] * fx * fy
    )[..., 0]
    deep_t = np.clip(dep / 3.2, 0, 1)[..., None]
    water = np.array([86, 148, 152], np.float32) * (1 - deep_t) + np.array(
        [24, 74, 104], np.float32
    ) * deep_t
    water = water * 0.55 + sample_tex(tex["water"], sgx, sgy) * 0.45
    sparkle = np.clip((noise_field(tx, ty, 0.18, seed + 313) - 0.80) * 4.0, 0, 1)[..., None]
    water = water * (1 - sparkle * 0.45) + np.array([196, 232, 238], np.float32) * (sparkle * 0.45)
    water *= 0.94 + mid[..., None] * 0.12
    fields["water"] = water

    # Blend the four nearest tile kinds with sharpened bilinear weights so
    # terrain borders melt organically instead of showing diamond edges.
    bx = np.clip(tx, 0, map_w - 1.001)
    by = np.clip(ty, 0, map_h - 1.001)
    ix, iy = np.floor(bx).astype(np.int64), np.floor(by).astype(np.int64)
    fx, fy = bx - ix, by - iy
    # Organic wobble on the border.
    wob = (mid - 0.5) * 0.35
    fxw = np.clip(fx + wob, 0, 1)
    fyw = np.clip(fy - wob, 0, 1)
    corners = [
        (kind_idx[iy, ix], (1 - fxw) * (1 - fyw)),
        (kind_idx[iy, ix + 1], fxw * (1 - fyw)),
        (kind_idx[iy + 1, ix], (1 - fxw) * fyw),
        (kind_idx[iy + 1, ix + 1], fxw * fyw),
    ]
    weights = {}
    for idx_map, w in corners:
        sharp = np.power(w, 2.6)
        for kid, kind in enumerate(KINDS):
            sel = idx_map == kid
            if sel.any():
                weights[kind] = weights.get(kind, 0) + np.where(sel, sharp, 0)
    total = sum(weights.values()) + 1e-6
    colour = sum(fields[k] * (w / total)[..., None] for k, w in weights.items())

    # Foam/sand shore where water meets land (blend weight near half).
    water_w = weights.get("water", np.zeros_like(total)) / total
    shore = np.clip(1.0 - np.abs(water_w - 0.5) * 4.0, 0, 1)
    foam = (shore * np.clip((micro - 0.35) * 1.8, 0, 1))[..., None]
    colour = colour * (1 - foam * 0.55) + np.array([214, 226, 214], np.float32) * (foam * 0.55)
    damp = (np.clip((water_w - 0.08) * 3.0, 0, 1) * np.clip((0.5 - water_w) * 3.0, 0, 1))[..., None]
    colour *= 1.0 - damp * 0.18

    # Gentle warm key light from the upper-left, cool ambient in shade.
    colour *= (0.97 + macro[..., None] * 0.07)

    # Alpha only inside this chunk's own tile diamonds (square in tile
    # space), so neighbouring chunks never double-draw the corners.
    alpha = (
        (tx >= x0 - 0.54) & (tx <= x0 + sx - 0.46)
        & (ty >= y0 - 0.54) & (ty <= y0 + sy - 0.46)
        & (tx >= -0.5) & (tx <= map_w - 0.5) & (ty >= -0.5) & (ty <= map_h - 0.5)
    ).astype(np.float32)
    rgba = np.dstack([np.clip(colour, 0, 255), alpha * 255]).astype(np.uint8)
    img = Image.fromarray(rgba, "RGBA")
    return img.resize((ww, hh), Image.Resampling.LANCZOS)


def bake_map(map_id, tex):
    data = json.loads((BASE / "data" / "maps" / f"{map_id}.json").read_text(encoding="utf8"))
    rows = data["tiles"]["rows"]
    w, h = int(data["width"]), int(data["height"])
    kind_idx = np.zeros((h, w), dtype=np.int64)
    for y in range(h):
        for x in range(w):
            kind_idx[y, x] = KINDS.index(readable_kind(rows, x, y))
    depth = water_depth(kind_idx, KINDS.index("water"))
    seed = sum(ord(c) for c in map_id) % 71
    dest = ENV / "chunks" / map_id
    dest.mkdir(parents=True, exist_ok=True)
    count = 0
    for y0 in range(0, h, 12):
        for x0 in range(0, w, 12):
            sx, sy = min(12, w - x0), min(12, h - y0)
            img = bake_chunk(kind_idx, depth, tex, seed, x0, y0, sx, sy, w, h)
            img.save(dest / f"{x0}_{y0}.png", optimize=True, compress_level=6)
            count += 1
    print(f"baked {map_id}: {count} chunks ({w}x{h})", flush=True)
    return count


def main():
    tex = load_swatches()
    maps = sys.argv[1:] or [
        "co_nguyet_trai", "dam_nguyet_quang", "duoi_chan_nui", "ngoai_trai", "nui_thanh_mao"
    ]
    for map_id in maps:
        bake_map(map_id, tex)


if __name__ == "__main__":
    main()
