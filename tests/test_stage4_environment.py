"""Stage 4 regression: Dam Nguyet Quang area, connection, props, chunks."""
from pathlib import Path
import collections
import json
import math

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MAPS = ROOT / "data/maps"
ENV = ROOT / "assets/environment_v025"
NEW_PROPS = ["den_da", "lau_say", "nguyet_thach", "bien_chi", "nguyet_dinh"]


def load(area_id):
    return json.loads((MAPS / f"{area_id}.json").read_text(encoding="utf8"))


def reachable(data):
    w, h = data["width"], data["height"]
    rows = data["tiles"]["rows"]
    buildings = data["objects"]["buildings"]
    decorations = data["objects"]["decorations"]
    obstacles = data["objects"].get("traversal_obstacles", [])

    def walkable(x, y):
        if not (0 <= x < w and 0 <= y < h) or rows[y][x] in "WwX":
            return False
        for b in buildings:
            half = 1.85 if b["rad"] >= 2.2 else (1.70 if b["rad"] >= 2.0 else 1.55)
            if abs(x - b["x"]) < half and abs(y - b["y"]) < half:
                return False
        if any((x - d["x"]) ** 2 + (y - d["y"]) ** 2 < 0.65 for d in decorations):
            return False
        if any((x - o["x"]) ** 2 + (y - o["y"]) ** 2 < 0.65 for o in obstacles):
            return False
        return True

    start = tuple(data["spawns"]["from_west"])
    assert walkable(*start)
    seen = {start}
    todo = collections.deque([start])
    while todo:
        x, y = todo.popleft()
        for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
            cell = (x + dx, y + dy)
            if cell not in seen and walkable(*cell):
                seen.add(cell)
                todo.append(cell)
    return seen, walkable


def test_new_area_connects_reciprocally_with_ngoai_trai():
    dam = load("dam_nguyet_quang")
    field = load("ngoai_trai")
    assert dam["exits"]["west"] == {"to": "ngoai_trai", "entry": "east"}
    assert field["exits"]["east"] == {"to": "dam_nguyet_quang", "entry": "west"}
    assert "from_west" in dam["spawns"] and "from_east" in field["spawns"]
    scene = ROOT / "scenes/areas/dam_nguyet_quang.tscn"
    assert 'initial_area_id = "dam_nguyet_quang"' in scene.read_text(encoding="utf8")
    # The return spawn in ngoai_trai must stand on open ground.
    x, y = field["spawns"]["from_east"]
    assert field["tiles"]["rows"][y][x] not in "WwX"
    assert all((x - d["x"]) ** 2 + (y - d["y"]) ** 2 >= 0.65
               for d in field["objects"]["decorations"])


def test_pond_causeway_island_and_slope_are_reachable():
    dam = load("dam_nguyet_quang")
    rows = dam["tiles"]["rows"]
    water = sum(row.count("W") + row.count("w") for row in rows)
    assert water >= 400  # a real pond, not a puddle
    seen, walkable = reachable(dam)
    assert len(seen) > 0.68 * dam["width"] * dam["height"]
    assert any(x <= 1 for x, _ in seen)  # west exit edge reachable
    # Causeway crosses the pond: road cells with water on both sides.
    causeway = [(x, y) for y in range(dam["height"]) for x in range(dam["width"])
                if rows[y][x] in "Rr" and rows[y - 2][x] in "Ww" and rows[y + 2][x] in "Ww"]
    assert len(causeway) >= 20
    for target in [(39, 32), (42, 30), (66, 20), (70, 36), (18, 9), (31, 47)]:
        assert target in seen, target
    for res in dam["objects"]["resources"]:
        assert (res["x"], res["y"]) in seen, res
    for npc in dam["objects"]["npcs"]:
        assert any((x - npc["x"]) ** 2 + (y - npc["y"]) ** 2 <= 4 for x, y in seen)
    # Water blocks ground movement but the area allows aerial traversal.
    assert dam["traversal"]["allow_aerial"] is True
    assert dam["traversal"]["terrain_flags"]["W"] == "shallow_water"
    assert not walkable(42, 22)  # open pond north of the island


def test_area_content_density():
    dam = load("dam_nguyet_quang")
    objects = dam["objects"]
    kinds = collections.Counter(d["kind"] for d in objects["decorations"])
    assert kinds["bamboo_0"] >= 20
    assert kinds["lau_say"] >= 15
    assert kinds["den_da"] >= 10
    assert len(objects["decorations"]) >= 140
    assert len(objects["resources"]) >= 16
    assert {r["kind"] for r in objects["resources"]} >= {"herb", "ore", "clue"}
    assert len(dam["enemySpawns"]) >= 5
    assert {e["kind"] for e in dam["enemySpawns"]} >= {"wolf", "boar", "crazy_wolf"}
    assert any(n.get("special") == "herbalist" for n in objects["npcs"])
    assert any(b["kind"] == "nguyet_dinh" and b["interact"] == "shrine"
               for b in objects["buildings"])


def test_stage4_props_chunks_manifest_and_preview():
    manifest = json.loads((ENV / "MANIFEST.json").read_text(encoding="utf8"))
    assert manifest["stage4"]["area"] == "dam_nguyet_quang"
    fallback = (ROOT / "world/procedural_prop_fallback.gd").read_text(encoding="utf8")
    for name in NEW_PROPS:
        assert manifest["object_variants"][name]["pixel_created"] == "stage4_original_pillow"
        # Text-only checkout: PNG may be absent; procedural fallback must
        # then cover the prop at the manifest size instead.
        assert f'"{name}": Vector2i(' in fallback
        png = ENV / f"{name}.png"
        if png.is_file():
            with Image.open(png) as im:
                assert im.mode == "RGBA"
                assert im.getchannel("A").getbbox()
                assert im.getpixel((0, 0))[3] == 0
    dam = load("dam_nguyet_quang")
    w, h = dam["width"], dam["height"]
    found = set()
    for y in range(0, h, 12):
        for x in range(0, w, 12):
            sx, sy = min(12, w - x), min(12, h - y)
            p = ENV / "chunks/dam_nguyet_quang" / f"{x}_{y}.png"
            if p.is_file():
                with Image.open(p) as im:
                    assert im.mode == "RGBA"
                    assert im.size == ((sx + sy) * 21, (sx + sy) * 12)
                found.add(p.name)
    expected_chunks = math.ceil(w / 12) * math.ceil(h / 12)
    # All baked chunks or none (text-only): tile fallback covers the latter.
    assert len(found) in (0, expected_chunks)
    assert manifest["maps"]["dam_nguyet_quang"]["chunks"] == expected_chunks
    preview = ROOT / "docs/Environment_dam_nguyet_quang_stage4.jpg"
    if preview.is_file():
        assert preview.stat().st_size > 100_000
    area = (ROOT / "world/area_view.gd").read_text(encoding="utf8")
    for name in NEW_PROPS:
        assert f'"{name}": "{name}"' in area
    minimap = (ROOT / "ui/minimap_controller.gd").read_text(encoding="utf8")
    assert "exit_edges" in minimap
