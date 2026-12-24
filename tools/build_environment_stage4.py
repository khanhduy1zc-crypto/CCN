"""Stage 4 environment builder: Dam Nguyet Quang (Moonlit Pond) area.

Original content/assets only. Deterministically generates:
  * data/maps/dam_nguyet_quang.json (new area east of ngoai_trai)
  * the reciprocal east exit / from_east spawn in data/maps/ngoai_trai.json
  * original prop sprites in assets/environment_v025/ (Pillow-drawn)
  * baked isometric terrain chunks for the new map (depth-shaded water,
    shore blending, stone causeway) from the existing terrain swatches
  * docs/Environment_dam_nguyet_quang_stage4.jpg preview render
  * manifest entries in assets/environment_v025/MANIFEST.json

Run: python3 tools/build_environment_stage4.py
"""
from pathlib import Path
import collections
import json
import math
import random

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

BASE = Path(__file__).resolve().parents[1]
MAP_ID = "dam_nguyet_quang"
W, H = 76, 62
LEGEND = {
    "G": "grass_0", "g": "grass_1", "F": "forest_0", "f": "forest_1",
    "D": "dirt_0", "d": "dirt_1", "R": "road_0", "r": "road_2",
    "M": "mountain_0", "m": "mountain_1", "X": "mountain_1",
    "W": "water_0", "w": "water_1",
}
POND = (42.0, 30.0, 17.0, 11.0)      # cx, cy, rx, ry
ISLAND = (42.0, 30.0, 6.5, 4.2)
POOLS = [(14.0, 15.0, 3.2, 2.4), (57.0, 48.0, 4.0, 2.8)]


def ellipse_d(x, y, e):
    cx, cy, rx, ry = e
    return ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2


def build_grid(rng):
    grid = [["G"] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            n = math.sin(x * 0.31 + y * 0.17) + math.cos(y * 0.43 - x * 0.11)
            r = rng.random()
            if x >= 69:  # eastern rocky slope crest
                ch = "M" if r < 0.5 else ("m" if r < 0.8 else "F")
            elif x >= 63:  # slope foot: rock breaking through forest
                ch = "m" if r < 0.32 else ("F" if r < 0.62 else ("f" if r < 0.82 else "G"))
            elif y < 16:  # northern bamboo forest floor
                ch = "F" if r < 0.62 else ("f" if r < 0.85 else "G")
            elif y >= 47:  # southern herb shore
                ch = "G" if r < 0.5 else ("g" if r < 0.75 else ("D" if n > 0.9 else "f"))
            else:
                ch = "G" if r < 0.45 else ("g" if r < 0.68 else ("F" if n > 0.55 else "f"))
            grid[y][x] = ch
    # Pond + satellite pools, with a damp dirt shore ring.
    for e in [POND] + POOLS:
        cx, cy, rx, ry = e
        for y in range(H):
            for x in range(W):
                d = ellipse_d(x, y, e)
                if d <= 1.0:
                    grid[y][x] = "W" if (x + y) % 3 else "w"
                elif d <= 1.22 and grid[y][x] not in "Ww":
                    grid[y][x] = "D" if rng.random() < 0.6 else "d"
    # Island in the middle of the pond.
    for y in range(H):
        for x in range(W):
            d = ellipse_d(x, y, ISLAND)
            if d <= 1.0:
                grid[y][x] = "D" if d < 0.38 else ("G" if rng.random() < 0.6 else "g")
    protected = set()

    def paint_path(points, width, chars):
        for (x, y) in points:
            for dy in range(-width, width + 1):
                for dx in range(-width, width + 1):
                    if abs(dx) + abs(dy) > width:
                        continue
                    px, py = x + dx, y + dy
                    if 0 <= px < W and 0 <= py < H:
                        grid[py][px] = chars[(px + py) % len(chars)]
                        protected.add((px, py))

    def curve(p0, p1, bend, steps=60):
        pts = []
        for i in range(steps + 1):
            t = i / steps
            x = p0[0] + (p1[0] - p0[0]) * t
            y = p0[1] + (p1[1] - p0[1]) * t + math.sin(t * math.pi) * bend
            pts.append((round(x), round(y)))
        return pts

    # Stone causeway across the pond (3 cells wide so body samples stay dry).
    paint_path([(x, 30) for x in range(21, 64)], 1, "RrR")
    # West entrance road, north grove trail, south shore trail, slope trails.
    paint_path(curve((0, 31), (24, 30), 1.5), 1, "DrD")
    paint_path(curve((15, 30), (18, 10), -2.0), 0, "Dd")
    paint_path(curve((20, 33), (31, 48), 2.5), 0, "Dd")
    paint_path(curve((60, 30), (66, 19), 1.5), 0, "Dr")
    paint_path(curve((62, 31), (68, 43), -1.5), 0, "Dd")
    # Clearings: keeper hut, moonstone shrine, grove heart.
    for (cx, cy, rad) in [(17, 23, 3), (66, 17, 2), (18, 9, 2), (42, 30, 2)]:
        for y in range(cy - rad, cy + rad + 1):
            for x in range(cx - rad, cx + rad + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= rad * rad + 1:
                    grid[y][x] = "D" if (x + y) % 3 else "d"
                    protected.add((x, y))
    # Cliff/forest border ring (solid X) with only the west entrance gap.
    for x in range(W):
        grid[0][x] = grid[H - 1][x] = "X"
    for y in range(H):
        grid[y][W - 1] = "X"
        if not (28 <= y <= 34):
            grid[y][0] = "X"
    for y in range(28, 35):
        for x in range(0, 4):
            grid[y][x] = "R" if (x + y) % 2 else "r"
            protected.add((x, y))
    # Extra cliff teeth on the far east slope (visual depth, still passable).
    for (cx, cy) in [(72, 8), (73, 24), (71, 52), (69, 6), (74, 40)]:
        for y in range(cy - 2, cy + 3):
            for x in range(cx - 2, cx + 3):
                if 0 <= x < W and 0 <= y < H and (x - cx) ** 2 + (y - cy) ** 2 <= 5:
                    if (x, y) not in protected:
                        grid[y][x] = "X"
    return grid, protected


BUILDINGS = [
    {"id": "nguyet_dinh", "x": 42, "y": 27, "kind": "nguyet_dinh",
     "label": "Nguyệt Đình", "interact": "shrine", "rad": 1.8},
    {"id": "leu_giu_dam", "x": 17, "y": 23, "kind": "cottage_0",
     "label": "Lều giữ đầm", "interact": "watch", "rad": 1.8},
    {"id": "be_da_trang", "x": 66, "y": 17, "kind": "shrine_1",
     "label": "Bệ đá trăng", "interact": "shrine", "rad": 1.5},
]
NPCS = [
    {"id": "a_lam", "name": "Người giữ đầm A Lam", "x": 39, "y": 32,
     "role": "cultivator", "special": "herbalist", "stationary": True},
    {"id": "tuan_dam", "name": "Tuần đầm Cổ Nguyệt", "x": 9, "y": 28,
     "role": "guard", "special": "guard", "stationary": True},
    {"id": "hai_thuoc", "name": "Tộc nhân hái thuốc", "x": 31, "y": 47,
     "role": "cultivator", "stationary": False},
]
ENEMIES = [
    {"id": "dam_wolf_0", "kind": "wolf", "x": 24, "y": 11, "hp": 20, "damage": 5},
    {"id": "dam_wolf_1", "kind": "wolf", "x": 55, "y": 13, "hp": 20, "damage": 5},
    {"id": "dam_wolf_2", "kind": "wolf", "x": 48, "y": 52, "hp": 20, "damage": 5},
    {"id": "dam_boar_0", "kind": "boar", "x": 64, "y": 39, "hp": 30, "damage": 6},
    {"id": "dam_boar_1", "kind": "boar", "x": 58, "y": 52, "hp": 30, "damage": 6},
    {"id": "dam_crazy_wolf", "kind": "crazy_wolf", "x": 68, "y": 31,
     "hp": 42, "damage": 7, "elite": True},
]
RESOURCES = [
    ("herb", 13, 36, False), ("herb", 22, 40, False), ("herb", 33, 44, True),
    ("herb", 52, 43, False), ("herb", 61, 47, False), ("herb", 18, 13, True),
    ("herb", 30, 18, False), ("clue", 46, 32, True), ("clue", 18, 8, False),
    ("clue", 66, 20, False), ("ore", 65, 26, False), ("ore", 70, 36, True),
    ("ore", 67, 47, False), ("ore", 63, 12, False), ("stone", 59, 20, False),
    ("stone", 12, 44, False), ("herb", 44, 17, False), ("stone", 36, 50, False),
]
OBSTACLES = [
    {"id": "dam_low_rock_0", "x": 63, "y": 34, "kind": "low_rock", "traversal_flag": "low"},
    {"id": "dam_low_bush_0", "x": 64, "y": 34, "kind": "low_bush", "traversal_flag": "low"},
    {"id": "dam_low_rock_1", "x": 21, "y": 20, "kind": "low_rock", "traversal_flag": "low"},
]
# Fixed landmark props: (kind, x, y). Lanterns flank the causeway from the
# water so the walking lane itself stays fully open.
FIXED_PROPS = [
    ("bien_chi", 7, 27), ("den_da", 12, 27), ("den_da", 12, 34),
    ("den_da", 28, 27), ("den_da", 28, 33), ("den_da", 36, 27),
    ("den_da", 36, 33), ("den_da", 48, 27), ("den_da", 48, 33),
    ("den_da", 56, 27), ("den_da", 56, 33), ("den_da", 38, 28),
    ("den_da", 46, 28), ("den_da", 64, 16), ("den_da", 68, 19),
    ("nguyet_thach", 45, 27), ("nguyet_thach", 69, 27),
    ("nguyet_thach", 63, 45), ("nguyet_thach", 20, 8),
]


def walkable(grid, x, y, blocked):
    return (0 <= x < W and 0 <= y < H and grid[y][x] not in "WwX"
            and (x, y) not in blocked)


def build_map():
    rng = random.Random(20261225)
    grid, protected = build_grid(rng)
    blocked = set()
    for b in BUILDINGS:
        half = 1.85 if b["rad"] >= 2.2 else (1.70 if b["rad"] >= 2.0 else 1.55)
        for y in range(H):
            for x in range(W):
                if abs(x - b["x"]) < half and abs(y - b["y"]) < half:
                    blocked.add((x, y))
    keep_clear = set(protected) | blocked
    for n in NPCS:
        keep_clear.add((n["x"], n["y"]))
    for e in ENEMIES:
        keep_clear.add((e["x"], e["y"]))
    for (_, x, y, _) in RESOURCES:
        keep_clear.add((x, y))
    keep_clear |= {(5, 31), (6, 31), (42, 30), (39, 32)}
    decorations = [{"x": x, "y": y, "kind": k} for (k, x, y) in FIXED_PROPS]
    placed = {(d["x"], d["y"]) for d in decorations}
    # Reeds hug the shoreline (land or shallow edge cells).
    shore = []
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if grid[y][x] in "DdGg" and any(
                    grid[y + dy][x + dx] in "Ww"
                    for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]):
                shore.append((x, y))
    rng.shuffle(shore)
    for (x, y) in shore:
        if len([d for d in decorations if d["kind"] == "lau_say"]) >= 26:
            break
        if (x, y) in keep_clear or (x, y) in placed:
            continue
        if any(abs(x - px) + abs(y - py) < 3 for (px, py) in placed):
            continue
        decorations.append({"x": x, "y": y, "kind": "lau_say"})
        placed.add((x, y))
    # Trees by region, spaced so the map stays readable and passable.
    candidates = [(x, y) for y in range(1, H - 1) for x in range(1, W - 1)
                  if grid[y][x] in "FfGgMm"]
    rng.shuffle(candidates)
    tree_count = 0
    for (x, y) in candidates:
        if tree_count >= 118:
            break
        if (x, y) in keep_clear or (x, y) in placed:
            continue
        if any(abs(x - px) + abs(y - py) < 2 for (px, py) in placed):
            continue
        if y < 18:
            kind = rng.choice(["bamboo_0", "bamboo_0", "cedar_0", "broadleaf_0"])
        elif x >= 62:
            kind = rng.choice(["pine_0", "cedar_0", "broadleaf_1"])
        elif y >= 45:
            kind = rng.choice(["broadleaf_0", "broadleaf_1", "bamboo_0"])
        else:
            kind = rng.choice(["bamboo_0", "broadleaf_0", "broadleaf_1", "pine_0"])
        decorations.append({"x": x, "y": y, "kind": kind})
        placed.add((x, y))
        tree_count += 1
    deco_blocked = {(d["x"], d["y"]) for d in decorations
                    if grid[d["y"]][d["x"]] not in "Ww"}
    solid = blocked | deco_blocked | {(o["x"], o["y"]) for o in OBSTACLES}
    # Connectivity proof: entrance reaches island, shrine, slope and most land.
    start = (5, 31)
    seen = {start}
    todo = collections.deque([start])
    while todo:
        x, y = todo.popleft()
        for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
            cell = (x + dx, y + dy)
            if cell not in seen and walkable(grid, cell[0], cell[1], solid):
                seen.add(cell)
                todo.append(cell)
    for target in [(39, 32), (42, 30), (66, 20), (70, 36), (18, 9), (31, 47), (1, 31)]:
        assert target in seen, f"unreachable {target}"
    frac = len(seen) / (W * H)
    assert frac > 0.68, f"reachable fraction too low: {frac:.2f}"
    for (_, x, y, _) in RESOURCES:
        assert (x, y) in seen, f"resource unreachable {(x, y)}"
    data = {
        "id": MAP_ID,
        "name": "Đầm Nguyệt Quang · Rừng Trúc",
        "biome": "pond",
        "width": W,
        "height": H,
        "tileSize": [84, 48],
        "tiles": {"legend": LEGEND, "rows": ["".join(row) for row in grid]},
        "objects": {
            "buildings": BUILDINGS,
            "npcs": NPCS,
            "decorations": decorations,
            "resources": [
                {"id": f"{MAP_ID}_resource_{i}", "x": x, "y": y,
                 "kind": kind, "rare": rare}
                for i, (kind, x, y, rare) in enumerate(RESOURCES)
            ],
            "traversal_obstacles": OBSTACLES,
        },
        "enemySpawns": ENEMIES,
        "spawns": {"start": [5, 31], "from_west": [5, 31]},
        "exits": {"west": {"to": "ngoai_trai", "entry": "east"}},
        "traversal": {
            "allow_aerial": True,
            "terrain_flags": {"X": "solid", "W": "shallow_water", "w": "shallow_water"},
        },
    }
    counts = collections.Counter("".join("".join(r) for r in grid))
    print(f"map {W}x{H} reachable={frac:.1%} decorations={len(decorations)} tiles={dict(counts)}")
    return data


def patch_ngoai_trai():
    path = BASE / "data/maps/ngoai_trai.json"
    data = json.loads(path.read_text(encoding="utf8"))
    data["spawns"]["from_east"] = [79, 34]
    data["exits"]["east"] = {"to": MAP_ID, "entry": "west"}
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf8")
    print("ngoai_trai: east exit -> dam_nguyet_quang, from_east spawn [79, 34]")


# ---------------------------------------------------------------------------
# Original prop sprites, drawn with Pillow at 3x and downscaled.
# ---------------------------------------------------------------------------
SS = 3


def canvas(w, h):
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def finish(im, w, h, seed=7):
    im = im.resize((w, h), Image.Resampling.LANCZOS)
    rng = random.Random(seed)
    px = im.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 40:
                n = rng.randint(-11, 11)
                shade = 1.06 - 0.18 * (y / max(1, h - 1))  # light from above
                px[x, y] = (max(0, min(255, int(r * shade) + n)),
                            max(0, min(255, int(g * shade) + n)),
                            max(0, min(255, int(b * shade) + n)), a)
    return im


def poly(d, pts, fill, outline=None, width=1):
    d.polygon([(x * SS, y * SS) for x, y in pts], fill=fill,
              outline=outline, width=width * SS if outline else 1)


def line(d, pts, fill, width=1):
    d.line([(x * SS, y * SS) for x, y in pts], fill=fill, width=width * SS)


def rect(d, box, fill, outline=None):
    d.rectangle([v * SS for v in box], fill=fill, outline=outline,
                width=SS if outline else 1)


def ellipse(d, box, fill, outline=None):
    d.ellipse([v * SS for v in box], fill=fill, outline=outline,
              width=SS if outline else 1)


STONE = (128, 132, 130, 255)
STONE_D = (84, 90, 90, 255)
STONE_L = (168, 172, 166, 255)
WOOD = (96, 66, 42, 255)
WOOD_D = (64, 42, 28, 255)
ROOF = (52, 78, 84, 255)
ROOF_L = (84, 118, 122, 255)
GLOW = (255, 196, 96, 255)
MOON = (226, 238, 240, 255)


def draw_den_da():
    """Stone lantern with a warm window, standing on a mossy rock base."""
    w, h = 64, 104
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    ellipse(d, (8, 92, 56, 103), (52, 66, 54, 255))          # mossy base shadow
    poly(d, [(18, 94), (46, 94), (42, 84), (22, 84)], STONE_D)
    rect(d, (27, 58, 37, 86), STONE, STONE_D)                  # pillar
    rect(d, (30, 58, 34, 86), STONE_L)
    poly(d, [(16, 60), (48, 60), (43, 52), (21, 52)], STONE)  # platform
    rect(d, (21, 34, 43, 53), STONE, STONE_D)                  # fire box
    rect(d, (26, 38, 38, 49), GLOW)                            # lit window
    rect(d, (30, 38, 34, 49), (255, 226, 150, 255))
    poly(d, [(12, 36), (52, 36), (44, 24), (20, 24)], ROOF, (30, 48, 52, 255))
    poly(d, [(20, 24), (44, 24), (40, 19), (24, 19)], ROOF_L)
    ellipse(d, (28, 10, 36, 19), STONE_L, STONE_D)             # jewel knob
    for (x, y) in [(20, 90), (44, 88), (24, 55), (40, 30)]:
        ellipse(d, (x, y, x + 6, y + 3), (74, 112, 66, 220))   # moss
    return finish(im, w, h, 11)


def draw_lau_say():
    """Reed clump with cattails for the pond shoreline."""
    w, h = 92, 112
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    rng = random.Random(23)
    ellipse(d, (18, 100, 76, 111), (40, 62, 52, 200))
    for i in range(26):
        x = 14 + i * 2.6 + rng.uniform(-2, 2)
        top = rng.uniform(14, 52)
        lean = rng.uniform(-9, 9)
        col = rng.choice([(46, 92, 54, 255), (62, 112, 60, 255),
                          (38, 78, 50, 255), (78, 128, 68, 255)])
        line(d, [(x, 106), (x + lean * 0.4, (106 + top) / 2), (x + lean, top)], col, 2)
    for (x, top) in [(30, 26), (48, 16), (63, 32), (40, 40)]:
        line(d, [(x, 106), (x + 2, top + 16)], (70, 124, 70, 255), 2)
        rect(d, (x - 2, top, x + 4, top + 17), (110, 76, 44, 255), (74, 50, 30, 255))
        line(d, [(x + 1, top), (x + 1, top - 7)], (150, 124, 82, 255), 1)
    for i in range(10):
        x = rng.uniform(16, 76)
        ellipse(d, (x, 98, x + 9, 104), (58, 108, 62, 230))
    return finish(im, w, h, 23)


def draw_nguyet_thach():
    """Pale moonstone crystal cluster on a dark rock."""
    w, h = 104, 96
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    ellipse(d, (10, 82, 96, 95), (44, 58, 56, 220))
    poly(d, [(16, 88), (88, 88), (76, 68), (30, 66)], (70, 78, 80, 255), STONE_D)
    shards = [((30, 72), (40, 26), (50, 72)), ((46, 74), (58, 12), (68, 74)),
              ((62, 74), (76, 34), (84, 74)), ((22, 76), (28, 48), (38, 76))]
    for (a, tip, b) in shards:
        poly(d, [a, tip, b], (168, 206, 214, 255), (96, 138, 150, 255))
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        poly(d, [tip, b, mid], (206, 234, 238, 255))
        line(d, [tip, mid], MOON, 1)
    for (x, y) in [(24, 80), (78, 82), (52, 86)]:
        ellipse(d, (x, y, x + 8, y + 4), (74, 112, 66, 220))
    return finish(im, w, h, 31)


def draw_bien_chi():
    """Wooden signpost with a carved crescent (no text)."""
    w, h = 76, 104
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    ellipse(d, (20, 94, 58, 103), (52, 66, 54, 220))
    rect(d, (34, 30, 42, 98), WOOD, WOOD_D)
    rect(d, (37, 30, 40, 98), (122, 88, 56, 255))
    poly(d, [(8, 22), (58, 16), (66, 24), (58, 34), (8, 38)], WOOD, WOOD_D)
    poly(d, [(14, 46), (62, 42), (70, 50), (62, 58), (14, 60)], (110, 78, 50, 255), WOOD_D)
    ellipse(d, (16, 21, 28, 33), MOON)                          # crescent carving
    ellipse(d, (20, 20, 31, 32), WOOD)
    line(d, [(20, 52), (52, 49)], (66, 44, 28, 255), 2)        # carved grooves
    line(d, [(36, 24), (54, 22)], (66, 44, 28, 255), 2)
    ellipse(d, (30, 8, 46, 20), STONE_L, STONE_D)               # cap stone
    return finish(im, w, h, 41)


def draw_nguyet_dinh():
    """Open moon-viewing pavilion: tiled roof, pillars, lanterns, platform."""
    w, h = 224, 208
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    ellipse(d, (22, 182, 204, 204), (46, 62, 54, 210))          # ground shade
    poly(d, [(112, 206), (196, 182), (112, 158), (28, 182)], STONE, STONE_D)  # iso platform
    poly(d, [(112, 196), (178, 178), (112, 162), (46, 178)], STONE_L, STONE_D)
    poly(d, [(96, 196), (128, 196), (120, 186), (104, 186)], STONE_D)  # steps
    for x in (66, 104, 142):                                    # back pillars
        rect(d, (x, 92, x + 9, 158), WOOD_D)
    rect(d, (58, 128, 166, 136), (74, 52, 34, 255))             # back rail
    for x in range(62, 162, 12):
        rect(d, (x, 136, x + 4, 154), WOOD)
    ellipse(d, (96, 104, 128, 132), MOON, (150, 178, 184, 255))  # moon disc screen
    ellipse(d, (104, 102, 130, 128), (238, 246, 246, 255))
    for x in (52, 162):                                         # front pillars
        rect(d, (x, 84, x + 11, 166), WOOD, WOOD_D)
        rect(d, (x + 3, 84, x + 6, 166), (128, 92, 58, 255))
    rect(d, (46, 76, 178, 88), WOOD_D)                          # beam
    # Two-tier curved tile roof.
    poly(d, [(14, 82), (210, 82), (188, 52), (36, 52)], ROOF, (28, 46, 50, 255))
    poly(d, [(112, 82), (210, 82), (188, 52), (112, 52)], (42, 66, 72, 255))  # shaded roof side
    poly(d, [(36, 52), (188, 52), (172, 38), (52, 38)], ROOF_L, (28, 46, 50, 255))
    poly(d, [(58, 40), (166, 40), (150, 18), (74, 18)], ROOF, (28, 46, 50, 255))
    rect(d, (88, 10, 136, 19), (40, 64, 70, 255), (28, 46, 50, 255))
    for x in range(30, 200, 14):                                # tile ribs
        line(d, [(x, 80), (x + 8, 54)], (38, 60, 66, 200), 2)
    for x in range(70, 160, 14):
        line(d, [(x, 38), (x + 6, 20)], (38, 60, 66, 200), 2)
    poly(d, [(14, 82), (30, 66), (36, 52), (24, 70)], ROOF_L)   # upturned eaves
    poly(d, [(210, 82), (194, 66), (188, 52), (200, 70)], ROOF_L)
    ellipse(d, (104, 0, 120, 12), MOON, (150, 178, 184, 255))   # roof moon finial
    for x in (70, 146):                                         # hanging lanterns
        line(d, [(x + 5, 88), (x + 5, 98)], WOOD_D, 2)
        ellipse(d, (x - 4, 98, x + 14, 118), GLOW, (150, 96, 40, 255))
        ellipse(d, (x, 101, x + 10, 115), (255, 226, 150, 255))
    for (x, y) in [(40, 184), (176, 180), (96, 190)]:
        ellipse(d, (x, y, x + 14, y + 6), (74, 112, 66, 220))
    return finish(im, w, h, 53)


PROPS = {
    "den_da": draw_den_da,
    "lau_say": draw_lau_say,
    "nguyet_thach": draw_nguyet_thach,
    "bien_chi": draw_bien_chi,
    "nguyet_dinh": draw_nguyet_dinh,
}


# ---------------------------------------------------------------------------
# Terrain chunk baking (half resolution, same layout as environment_v025).
# ---------------------------------------------------------------------------
PW, PH = 42, 24  # baked diamond size; engine draws it x2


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


def load_swatches():
    out = {}
    for kind in ["grass", "dirt", "road", "water"]:
        p = BASE / f"assets/environment_v025/terrain_swatch_{kind}.png"
        out[kind] = Image.open(p).convert("RGB")
    forest = ImageEnhance.Brightness(out["grass"]).enhance(0.78)
    forest = Image.blend(forest, Image.new("RGB", forest.size, (24, 52, 34)), 0.22)
    out["forest"] = forest
    mountain = ImageEnhance.Color(out["road"]).enhance(0.55)
    mountain = ImageEnhance.Brightness(mountain).enhance(0.88)
    out["mountain"] = mountain
    # Moonlit pond: deepen the shared water swatch for this area only.
    water = ImageEnhance.Color(out["water"]).enhance(1.12)
    out["water"] = Image.blend(water, Image.new("RGB", water.size, (18, 62, 84)), 0.30)
    return out


def swatch_crop(tex, gx, gy):
    """Wrap-around crop of a swatch at global baked-pixel coordinates."""
    tw, th = tex.size
    tile = Image.new("RGB", (PW, PH))
    x0, y0 = gx % tw, gy % th
    for oy in range(-th, PH + th, th):
        for ox in range(-tw, PW + tw, tw):
            tile.paste(tex, (ox - x0, oy - y0))
    return tile


def _edge_masks():
    """Gradient masks blending each diamond edge toward its neighbour."""
    masks = {}
    for name in ["east", "west", "south", "north"]:
        m = Image.new("L", (PW, PH), 0)
        px = m.load()
        for ly in range(PH):
            for lx in range(PW):
                dx, dy = lx + 0.5 - PW / 2, ly + 0.5 - PH / 2
                u = (dx / (PW / 2) + dy / (PH / 2)) * 0.5
                v = (-dx / (PW / 2) + dy / (PH / 2)) * 0.5
                dist = {"east": 0.5 - u, "west": 0.5 + u,
                        "south": 0.5 - v, "north": 0.5 + v}[name]
                noise = (math.sin(lx * 3.13 + ly * 1.31)
                         + math.sin(ly * 4.23 - lx * 1.73)) * 0.018
                edge = max(0.0, min(0.5, (0.23 - dist + noise) / 0.46))
                px[lx, ly] = int(edge * 255)
        masks[name] = m
    diamond = Image.new("L", (PW, PH), 0)
    px = diamond.load()
    for ly in range(PH):
        for lx in range(PW):
            dx, dy = lx + 0.5 - PW / 2, ly + 0.5 - PH / 2
            if abs(dx) / (PW / 2) + abs(dy) / (PH / 2) <= 1.025:
                px[lx, ly] = 255
    return masks, diamond


def water_depths(rows):
    depth = [[0] * W for _ in range(H)]
    todo = collections.deque()
    for y in range(H):
        for x in range(W):
            if rows[y][x] not in "Ww":
                todo.append((x, y))
    seen = set(todo)
    while todo:
        x, y = todo.popleft()
        for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen:
                seen.add((nx, ny))
                depth[ny][nx] = depth[y][x] + 1
                todo.append((nx, ny))
    return depth


def bake_chunks(data):
    rows = data["tiles"]["rows"]
    kinds = [[kind_of(rows[y][x]) for x in range(W)] for y in range(H)]
    depth = water_depths(rows)
    swatches = load_swatches()
    masks, diamond = _edge_masks()
    dest = BASE / "assets/environment_v025/chunks" / MAP_ID
    dest.mkdir(parents=True, exist_ok=True)
    seed = sum(ord(c) for c in MAP_ID) % 71
    count = 0
    for y0 in range(0, H, 12):
        for x0 in range(0, W, 12):
            sx, sy = min(12, W - x0), min(12, H - y0)
            minx = (x0 - (y0 + sy - 1)) * 21 - 21
            miny = (x0 + y0) * 12 - 12
            canvas = Image.new("RGBA", ((sx + sy) * 21, (sx + sy) * 12), (0, 0, 0, 0))
            for ry in range(y0, y0 + sy):
                for rx in range(x0, x0 + sx):
                    cx, cy = (rx - ry) * 21, (rx + ry) * 12
                    gx, gy = cx - 21 + seed * 13, cy - 12 + seed * 29
                    tile = swatch_crop(swatches[kinds[ry][rx]], gx, gy)
                    for name, (dx, dy) in [("east", (1, 0)), ("west", (-1, 0)),
                                           ("south", (0, 1)), ("north", (0, -1))]:
                        nx, ny = rx + dx, ry + dy
                        if not (0 <= nx < W and 0 <= ny < H):
                            continue
                        other = kinds[ny][nx]
                        if other == kinds[ry][rx]:
                            continue
                        blend = swatch_crop(swatches[other], gx, gy)
                        if other == "water" and kinds[ry][rx] != "water":
                            # Damp pale shore where land meets the pond.
                            blend = Image.blend(
                                blend, Image.new("RGB", blend.size, (122, 128, 102)), 0.45)
                        tile = Image.composite(blend, tile, masks[name])
                    # Depth / relief shading gives the ground real volume.
                    kind = kinds[ry][rx]
                    if kind == "water":
                        d = min(depth[ry][rx], 7)
                        factor = 1.14 - d * 0.09
                        tile = ImageEnhance.Brightness(tile).enhance(factor)
                        if d >= 4:
                            tile = Image.blend(tile, Image.new(
                                "RGB", tile.size, (14, 48, 72)), 0.22)
                    elif kind == "mountain":
                        tile = ImageEnhance.Brightness(tile).enhance(
                            0.92 + 0.10 * ((rx - 60) / 16.0))
                    elif kind == "forest":
                        tile = ImageEnhance.Brightness(tile).enhance(
                            0.94 + 0.05 * math.sin(rx * 0.4 + ry * 0.3))
                    else:
                        tile = ImageEnhance.Brightness(tile).enhance(
                            1.0 + 0.03 * math.sin(rx * 0.16 + seed)
                            + 0.025 * math.cos(ry * 0.14))
                    rgba = tile.convert("RGBA")
                    rgba.putalpha(diamond)
                    canvas.paste(rgba, (cx - 21 - minx, cy - 12 - miny), rgba)
            canvas.save(dest / f"{x0}_{y0}.png", optimize=True)
            count += 1
    print(f"baked {count} terrain chunks for {MAP_ID}")
    return count


# ---------------------------------------------------------------------------
# Preview render: full isometric map + new prop contact strip.
# ---------------------------------------------------------------------------
def render_preview(data):
    tw, th = 21, 12  # baked pixels; engine world is x2
    min_x = (0 - (H - 1)) * tw - tw
    width = (W + H) * tw
    height = (W + H) * th
    img = Image.new("RGBA", (width, height + 150), (16, 34, 38, 255))
    chunk_dir = BASE / "assets/environment_v025/chunks" / MAP_ID
    for y0 in range(0, H, 12):
        for x0 in range(0, W, 12):
            sx, sy = min(12, W - x0), min(12, H - y0)
            chunk = Image.open(chunk_dir / f"{x0}_{y0}.png").convert("RGBA")
            px = (x0 - (y0 + sy - 1)) * 21 - 21 - min_x
            py = (x0 + y0) * 12 - 12
            img.alpha_composite(chunk, (px, py))
    env = BASE / "assets/environment_v025"
    kind_file = {
        "broadleaf_0": "old_tree", "broadleaf_1": "small_tree",
        "cedar_0": "pine_tree", "pine_0": "pine_tree_moss",
        "bamboo_0": "bamboo_grove", "low_rock": "moss_boulder",
        "low_bush": "forest_bush", "cottage_0": "farmhouse",
        "shrine_1": "ancestral_hall_dark",
    }
    sprites = {}

    def sprite_for(kind):
        if kind not in sprites:
            name = kind_file.get(kind, kind)
            p = env / f"{name}.png"
            sprites[kind] = Image.open(p).convert("RGBA") if p.exists() else None
        return sprites[kind]

    drawables = []
    for b in data["objects"]["buildings"]:
        drawables.append((b["x"] + b["y"], b["x"], b["y"], b["kind"], 0.53))
    for deco in data["objects"]["decorations"]:
        drawables.append((deco["x"] + deco["y"], deco["x"], deco["y"], deco["kind"], 0.53))
    for ob in data["objects"]["traversal_obstacles"]:
        drawables.append((ob["x"] + ob["y"], ob["x"], ob["y"], ob["kind"], 0.36))
    for _, x, y, kind, s in sorted(drawables):
        spr = sprite_for(kind)
        if spr is None:
            continue
        w2, h2 = max(1, int(spr.width * s)), max(1, int(spr.height * s))
        spr2 = spr.resize((w2, h2), Image.Resampling.LANCZOS)
        cx = (x - y) * tw - min_x
        cy = (x + y) * th
        img.alpha_composite(spr2, (cx - w2 // 2, cy - h2 + int(12 * s) + 6))
    # Markers: spawn (jade), NPCs (blue), resources (gold), enemies (red).
    d = ImageDraw.Draw(img)

    def marker(x, y, color, r=5):
        cx = (x - y) * tw - min_x
        cy = (x + y) * th
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color,
                  outline=(10, 20, 22, 255), width=2)
    marker(5, 31, (110, 240, 180, 255), 7)
    for n in data["objects"]["npcs"]:
        marker(n["x"], n["y"], (120, 200, 245, 255))
    for r in data["objects"]["resources"]:
        marker(r["x"], r["y"], (240, 205, 100, 255), 4)
    for e in data["enemySpawns"]:
        marker(e["x"], e["y"], (235, 105, 85, 255))
    # Contact strip of the new original props along the bottom.
    strip_y = height + 8
    d.rectangle([0, height, width, height + 150], fill=(24, 42, 44, 255))
    x = 30
    for name in PROPS:
        spr = Image.open(env / f"{name}.png").convert("RGBA")
        s = min(1.0, 138 / spr.height)
        spr2 = spr.resize((max(1, int(spr.width * s)), int(spr.height * s)),
                          Image.Resampling.LANCZOS)
        img.alpha_composite(spr2, (x, strip_y + 138 - spr2.height))
        d.text((x, strip_y + 140), name, fill=(220, 232, 220, 255))
        x += spr2.width + 42
    out = BASE / "docs/Environment_dam_nguyet_quang_stage4.jpg"
    img.convert("RGB").save(out, quality=90)
    print(f"preview -> {out.relative_to(BASE)} {img.size}")
    return out


def update_manifest(data, chunk_count, prop_sizes):
    path = BASE / "assets/environment_v025/MANIFEST.json"
    manifest = json.loads(path.read_text(encoding="utf8"))
    for name, size in prop_sizes.items():
        manifest["object_variants"][name] = {
            "size": list(size), "pixel_created": "stage4_original_pillow",
        }
    rows = data["tiles"]["rows"]
    manifest.setdefault("maps", {})[MAP_ID] = {
        "size": [W, H], "chunks": chunk_count,
        "counts": {k: sum(1 for row in rows for ch in row if kind_of(ch) == k)
                   for k in ["grass", "forest", "dirt", "road", "mountain", "water"]},
    }
    manifest["stage4"] = {
        "area": MAP_ID, "name": data["name"],
        "builder": "tools/build_environment_stage4.py",
        "original_props": sorted(prop_sizes),
        "preview": "docs/Environment_dam_nguyet_quang_stage4.jpg",
    }
    path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
                    encoding="utf8")
    print("manifest updated")


def main():
    data = build_map()
    (BASE / f"data/maps/{MAP_ID}.json").write_text(
        json.dumps(data, indent=2, ensure_ascii=False), encoding="utf8")
    patch_ngoai_trai()
    scene = BASE / f"scenes/areas/{MAP_ID}.tscn"
    scene.write_text(
        '[gd_scene load_steps=2 format=3]\n\n'
        '[ext_resource type="Script" path="res://world/area_view.gd" id="1_area"]\n\n'
        '[node name="DamNguyetQuang" type="Node2D"]\n'
        'script = ExtResource("1_area")\n'
        f'initial_area_id = "{MAP_ID}"\n', encoding="utf8")
    prop_sizes = {}
    for name, draw in PROPS.items():
        im = draw()
        im.save(BASE / f"assets/environment_v025/{name}.png", optimize=True)
        prop_sizes[name] = im.size
        print(f"prop {name} {im.size}")
    chunk_count = bake_chunks(data)
    render_preview(data)
    update_manifest(data, chunk_count, prop_sizes)
    print("stage4 environment done")


if __name__ == "__main__":
    main()
