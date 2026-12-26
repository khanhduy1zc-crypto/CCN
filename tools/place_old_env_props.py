"""Place visual-only props (objects.props) into the four old-base maps.

Props never touch tiles.rows / collision / ids / spawns / exits: they are
only rendered by main_controller._build_objects and are absent from
area_view.is_walkable_tile.  Placement still avoids roads, spawns, exits,
NPCs, resources, enemy spawns, buildings and decorations so nothing
visually covers the path or an interactable.

Run: python3 tools/place_old_env_props.py   (idempotent: replaces props)
"""
import hashlib
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# kind -> (count, preference) per map. Preference drives candidate scoring.
PLAN = {
    "co_nguyet_trai": [
        ("stone_lantern", 6, "roadside"),
        ("stone_stele", 3, "roadside"),
        ("gu_jars", 4, "building"),
        ("market_crates", 2, "building"),
        ("fallen_log", 1, "forest"),
    ],
    "ngoai_trai": [
        ("stream_rocks", 5, "waterside"),
        ("fallen_bamboo", 4, "waterside_forest"),
        ("fallen_log", 3, "forest"),
        ("stone_stele", 2, "roadside"),
        ("stone_lantern", 2, "roadside"),
        ("beast_bones", 1, "forest"),
    ],
    "duoi_chan_nui": [
        ("market_stall", 4, "market"),
        ("market_crates", 5, "market"),
        ("stone_lantern", 4, "roadside"),
        ("gu_jars", 3, "building"),
        ("stone_stele", 1, "roadside"),
    ],
    "nui_thanh_mao": [
        ("cliff_wall", 4, "cliff"),
        ("beast_bones", 3, "mountain"),
        ("fallen_log", 2, "forest"),
        ("stone_stele", 2, "roadside"),
        ("stone_lantern", 2, "roadside"),
    ],
}

BIG = {"market_stall", "cliff_wall", "fallen_bamboo", "fallen_log"}


def dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def jitter(map_id, kind, x, y):
    h = hashlib.md5(f"{map_id}/{kind}/{x}/{y}".encode()).hexdigest()
    return int(h[:6], 16) / 0xFFFFFF


def place(map_id):
    path = ROOT / "data" / "maps" / f"{map_id}.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    rows = data["tiles"]["rows"]
    W, H = data["width"], data["height"]
    objs = data["objects"]
    buildings = [(b["x"], b["y"]) for b in objs.get("buildings", [])]
    decorations = [(d["x"], d["y"]) for d in objs.get("decorations", [])]
    npcs = [(n["x"], n["y"]) for n in objs.get("npcs", [])]
    resources = [(r["x"], r["y"]) for r in objs.get("resources", [])]
    enemies = [(e["x"], e["y"]) for e in data.get("enemySpawns", [])]
    spawns = [tuple(v) for v in data["spawns"].values()]

    def tile(x, y):
        return rows[y][x] if 0 <= x < W and 0 <= y < H else "X"

    def near_char(x, y, chars, r=1):
        return any(tile(x + dx, y + dy) in chars
                   for dx in range(-r, r + 1) for dy in range(-r, r + 1))

    path_chars = "Rr"

    def road_dist(x, y):
        best = 99
        for dy in range(-6, 7):
            for dx in range(-6, 7):
                if tile(x + dx, y + dy) in path_chars:
                    best = min(best, math.hypot(dx, dy))
        return best

    placed = []

    def hard_ok(kind, x, y):
        if x < 2 or y < 2 or x >= W - 2 or y >= H - 2:
            return False
        ch = tile(x, y)
        if kind == "cliff_wall":
            if ch not in "XMm":
                return False
        elif ch in "XWwRr":
            return False
        if any(dist((x, y), s) < 4.0 for s in spawns):
            return False
        if any(dist((x, y), p) < 2.3 for p in npcs + resources):
            return False
        if any(dist((x, y), p) < 2.0 for p in enemies):
            return False
        dmin = 2.6 if kind in BIG else 1.7
        if any(dist((x, y), p) < dmin for p in decorations):
            return False
        bmin = 3.2 if kind in BIG else 2.5
        if any(dist((x, y), p) < bmin for p in buildings):
            return False
        gap = 5.0 if kind in BIG else 4.0
        if any(dist((x, y), (p["x"], p["y"])) < gap for p in placed):
            return False
        return True

    def score(kind, pref, x, y):
        ch = tile(x, y)
        rd = road_dist(x, y)
        bd = min([dist((x, y), p) for p in buildings], default=99)
        s = jitter(map_id, kind, x, y) * 2.0
        if pref == "roadside":
            if rd > 2.2:
                return None
            s += 6 - rd * 2 + (2 if ch in "Dd" else 0)
        elif pref == "building":
            if bd > 5.0 or rd > 4.0:
                return None
            s += 6 - abs(bd - 3.2) + (2 if rd <= 2.2 else 0)
        elif pref == "market":
            if rd > 2.6 or bd > 9.0:
                return None
            s += 7 - rd * 2 - bd * 0.35
        elif pref == "waterside":
            if not near_char(x, y, "Ww", 1):
                return None
            s += 6 + (2 if ch in "Ff" else 0)
        elif pref == "waterside_forest":
            if not (near_char(x, y, "Ww", 2) or ch in "Ff"):
                return None
            s += 4 + (3 if near_char(x, y, "Ww", 2) else 0) + (2 if ch in "Ff" else 0)
        elif pref == "forest":
            if ch not in "FfGg":
                return None
            s += (4 if ch in "Ff" else 1) + min(rd, 6) * 0.4
        elif pref == "mountain":
            if ch not in "MmDd":
                return None
            s += 4 + min(rd, 6) * 0.3
        elif pref == "cliff":
            # Sealed X rock sits far from the trail, so anchor the cliff
            # face on mountain stone a few tiles off the route: clearly
            # visible from the path, never covering it.
            if rd < 2.8 or rd > 6.0:
                return None
            s += 7 - abs(rd - 4.2) + (2 if near_char(x, y, "X", 2) else 0)
        return s

    for kind, count, pref in PLAN[map_id]:
        cands = []
        for y in range(H):
            for x in range(W):
                if not hard_ok(kind, x, y):
                    continue
                sc = score(kind, pref, x, y)
                if sc is not None:
                    cands.append((sc, x, y))
        cands.sort(reverse=True)
        got = 0
        for sc, x, y in cands:
            if got >= count:
                break
            if not hard_ok(kind, x, y):  # spacing vs props placed meanwhile
                continue
            placed.append({"kind": kind, "x": x, "y": y})
            got += 1
        print(f"{map_id}: {kind} placed {got}/{count}")
        if got < count:
            raise SystemExit(f"could not place {kind} in {map_id}: {got}/{count}")

    objs["props"] = placed
    # Match the original file formatting exactly (indent=2, no trailing
    # newline) so the diff shows only the added props.
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"{map_id}: total props {len(placed)}")


if __name__ == "__main__":
    for mid in PLAN:
        place(mid)
