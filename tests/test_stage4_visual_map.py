"""Stage 4 QA harness: static invariants for visual/map expansion.

These tests deliberately discover maps, object kinds and VFX kinds from the
project data/code instead of pinning the stage-3 file list.  A new area should
pass as long as it follows the same contracts the runtime already relies on:
matching area scene, reciprocal exits, walkable inset spawns, reachable
content, resolvable assets and bounded short-lived VFX.

This suite does NOT render the game and does not replace visual playtest;
see docs/QA_STAGE4.md.
"""

from __future__ import annotations

import collections
import json
import math
import re
from functools import lru_cache
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MAP_DIR = ROOT / "data" / "maps"
CARDINALS = ("north", "south", "east", "west")


# --------------------------------------------------------------------------- #
# Loading / parsing helpers
# --------------------------------------------------------------------------- #
@lru_cache(maxsize=1)
def load_maps() -> dict[str, dict]:
    maps: dict[str, dict] = {}
    for path in sorted(MAP_DIR.glob("*.json")):
        data = json.loads(path.read_text(encoding="utf8"))
        assert isinstance(data, dict), f"{path.name}: map JSON must be an object"
        maps[path.stem] = data
    return maps


def read_text(relative: str) -> str:
    path = ROOT / relative
    return path.read_text(encoding="utf8") if path.exists() else ""


def gd_string_literals(*relatives: str) -> set[str]:
    """Quoted literals in GDScript sources; lets enums grow with the code."""
    found: set[str] = set()
    for relative in relatives:
        found.update(re.findall(r'"([^"\n]+)"', read_text(relative)))
    return found


def parse_gd_string_dict(source: str, const_name: str) -> dict[str, str]:
    """Parse a simple ``const NAME: Dictionary = {"a": "b", ...}`` block."""
    match = re.search(
        rf"const\s+{re.escape(const_name)}\b[^=]*=\s*\{{(.*?)\n\}}",
        source,
        flags=re.DOTALL,
    )
    if not match:
        return {}
    return dict(re.findall(r'"([^"]+)"\s*:\s*"([^"]+)"', match.group(1)))


@lru_cache(maxsize=1)
def environment_mapping() -> dict[str, str]:
    return parse_gd_string_dict(read_text("world/area_view.gd"), "ENVIRONMENT_V025")


@lru_cache(maxsize=1)
def terrain_prefixes() -> dict[str, str]:
    return parse_gd_string_dict(read_text("world/area_view.gd"), "TERRAIN_PREFIX")


def is_number(value: object) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value)


def object_entries(data: dict, category: str) -> list[dict]:
    entries = data.get("objects", {}).get(category, [])
    assert isinstance(entries, list), f"{data.get('id')}: objects.{category} must be a list"
    return entries


# --------------------------------------------------------------------------- #
# Walkability model mirrored from world/area_view.gd:is_walkable_tile
# --------------------------------------------------------------------------- #
def terrain_flag(data: dict, x: int, y: int) -> str:
    if not (0 <= x < data["width"] and 0 <= y < data["height"]):
        return "solid"
    char = data["tiles"]["rows"][y][x]
    flags = data.get("traversal", {}).get("terrain_flags", {})
    if char in flags:
        return str(flags[char])
    if char == "X":
        return "solid"
    if char in ("W", "w"):
        return "shallow_water"
    return "ground"


def walkable_ground(data: dict, x: int, y: int) -> bool:
    if terrain_flag(data, x, y) in ("solid", "shallow_water", "low_gap", "low_rock"):
        return False
    for building in object_entries(data, "buildings"):
        rad = float(building.get("rad", 1.8))
        half = 1.85 if rad >= 2.2 else (1.70 if rad >= 2.0 else 1.55)
        if abs(x - float(building["x"])) < half and abs(y - float(building["y"])) < half:
            return False
    for category in ("decorations", "traversal_obstacles"):
        for item in object_entries(data, category):
            if (x - float(item["x"])) ** 2 + (y - float(item["y"])) ** 2 < 0.65:
                return False
    return True


@lru_cache(maxsize=None)
def reachable_cells(map_id: str) -> frozenset[tuple[int, int]]:
    data = load_maps()[map_id]
    start = tuple(int(v) for v in data["spawns"]["start"])
    seen = {start}
    queue: collections.deque[tuple[int, int]] = collections.deque([start])
    while queue:
        x, y = queue.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            cell = (x + dx, y + dy)
            if cell not in seen and walkable_ground(data, *cell):
                seen.add(cell)
                queue.append(cell)
    return frozenset(seen)


def edge_distance(data: dict, edge: str, x: int, y: int) -> int:
    if edge == "west":
        return x
    if edge == "east":
        return data["width"] - 1 - x
    if edge == "north":
        return y
    return data["height"] - 1 - y


# --------------------------------------------------------------------------- #
# Map schema / tiles / terrain assets
# --------------------------------------------------------------------------- #
def test_stage4_maps_discovered_and_schema_valid():
    maps = load_maps()
    assert len(maps) >= 4, "stage 4 must not drop the existing areas"
    for map_id, data in maps.items():
        assert data.get("id") == map_id, f"{map_id}: id field must match file name"
        assert str(data.get("name", "")).strip(), f"{map_id}: missing display name"
        assert str(data.get("biome", "")).strip(), f"{map_id}: missing biome"
        for key in ("width", "height"):
            assert isinstance(data.get(key), int) and data[key] >= 16, f"{map_id}: bad {key}"
        tile_size = data.get("tileSize")
        assert (
            isinstance(tile_size, list)
            and len(tile_size) == 2
            and all(is_number(v) and v > 0 for v in tile_size)
        ), f"{map_id}: tileSize must be [width, height]"
        rows = data.get("tiles", {}).get("rows", [])
        legend = data.get("tiles", {}).get("legend", {})
        assert len(rows) == data["height"], f"{map_id}: row count != height"
        assert all(isinstance(row, str) and len(row) == data["width"] for row in rows), (
            f"{map_id}: every tile row must be a string of length width"
        )
        assert legend, f"{map_id}: empty tile legend"
        assert all(len(str(char)) == 1 for char in legend), f"{map_id}: legend keys are 1 char"
        used = set("".join(rows))
        assert used <= set(legend), f"{map_id}: tile chars missing from legend: {used - set(legend)}"
        assert isinstance(data.get("spawns"), dict) and "start" in data["spawns"]
        assert isinstance(data.get("exits"), dict)
        assert isinstance(data.get("enemySpawns"), list)
        traversal = data.get("traversal", {})
        assert isinstance(traversal, dict)
        known_flags = {"ground", "solid", "shallow_water", "low", "low_gap", "low_rock"}
        known_flags |= gd_string_literals("world/area_view.gd")
        for char, flag in traversal.get("terrain_flags", {}).items():
            assert char in legend, f"{map_id}: terrain flag for unknown tile {char!r}"
            assert str(flag) in known_flags, (
                f"{map_id}: terrain flag {flag!r} is not handled in area_view.gd"
            )


def _asset_candidates_for_name(name: str) -> list[Path]:
    candidates = [ROOT / "assets" / f"{name}.png", ROOT / "assets" / "environment_v025" / f"{name}.png"]
    mapped = environment_mapping().get(name)
    if mapped:
        candidates.insert(0, ROOT / "assets" / "environment_v025" / f"{mapped}.png")
    return candidates


def test_stage4_legend_and_terrain_assets_resolve():
    prefixes = terrain_prefixes()
    for map_id, data in load_maps().items():
        used_chars = set("".join(data["tiles"]["rows"]))
        for char in sorted(used_chars):
            asset_name = str(data["tiles"]["legend"][char])
            kind = asset_name.split("_", 1)[0]
            if prefixes:
                assert kind in prefixes, (
                    f"{map_id}: terrain kind {kind!r} (tile {char!r}) has no "
                    "TERRAIN_PREFIX entry in area_view.gd, so it would render as grass"
                )
            assert any(path.exists() for path in _asset_candidates_for_name(asset_name)), (
                f"{map_id}: legend asset {asset_name!r} does not exist"
            )
            # tile_texture() picks variant seed % 12 from terrain_v0241 and
            # silently falls back per missing variant.  Partial variant sets
            # therefore mean an inconsistent-looking map: all 12 or none.
            variants = [
                ROOT / "assets" / "terrain_v0241" / f"{kind}_{index:02d}.png"
                for index in range(12)
            ]
            present = [path for path in variants if path.exists()]
            assert not present or len(present) == 12, (
                f"{map_id}: terrain {kind!r} has {len(present)}/12 variants; "
                "complete the set or remove it so the legend fallback is uniform"
            )
            for path in present:
                with Image.open(path) as image:
                    assert image.size == tuple(int(v) for v in data["tileSize"]), (
                        f"{path.relative_to(ROOT)}: terrain tile must match map tileSize"
                    )


def test_stage4_terrain_chunk_bakes_are_all_or_none():
    """A baked chunk set must cover the whole (possibly resized) map.

    No bake at all is fine (tile fallback), but a partial/stale bake mixes
    two terrain generations on one map.
    """
    chunk_size_match = re.search(r"const\s+CHUNK_SIZE\s*:\s*int\s*=\s*(\d+)", read_text("world/area_view.gd"))
    chunk_size = int(chunk_size_match.group(1)) if chunk_size_match else 12
    for map_id, data in load_maps().items():
        chunk_dir = ROOT / "assets" / "environment_v025" / "chunks" / map_id
        present = {path.stem for path in chunk_dir.glob("*.png")} if chunk_dir.exists() else set()
        if not present:
            continue
        expected = {
            f"{x}_{y}"
            for y in range(0, data["height"], chunk_size)
            for x in range(0, data["width"], chunk_size)
        }
        assert present == expected, (
            f"{map_id}: chunk bake mismatch; missing={sorted(expected - present)} "
            f"stale={sorted(present - expected)}"
        )


# --------------------------------------------------------------------------- #
# Spawns, exits, reachability
# --------------------------------------------------------------------------- #
def test_stage4_spawns_walkable_inset_and_reachable():
    for map_id, data in load_maps().items():
        reachable = reachable_cells(map_id)
        for spawn_name, point in data["spawns"].items():
            assert isinstance(point, list) and len(point) == 2 and all(is_number(v) for v in point), (
                f"{map_id}:{spawn_name} spawn must be [x, y]"
            )
            x, y = int(point[0]), int(point[1])
            assert 0 <= x < data["width"] and 0 <= y < data["height"], (
                f"{map_id}:{spawn_name} spawn out of bounds"
            )
            assert walkable_ground(data, x, y), f"{map_id}:{spawn_name} spawn is not walkable"
            assert (x, y) in reachable, f"{map_id}:{spawn_name} spawn unreachable from start"
            if spawn_name.startswith("from_"):
                edge = spawn_name.removeprefix("from_")
                assert edge in CARDINALS, f"{map_id}: unknown spawn edge {spawn_name!r}"
                # Entry spawns sit near their edge but outside the <=1 /
                # >=size-2 exit trigger band, otherwise arrival would bounce
                # straight back through the portal once the cooldown ends.
                distance = edge_distance(data, edge, x, y)
                assert 2 <= distance <= 12, (
                    f"{map_id}:{spawn_name} is {distance} tiles from the {edge} edge; "
                    "expected an inset of 2..12 tiles"
                )
        start = tuple(int(v) for v in data["spawns"]["start"])
        for edge in data["exits"]:
            assert edge_distance(data, edge, *start) > 1, (
                f"{map_id}: start spawn sits in the {edge} exit trigger band"
            )


def test_stage4_exits_reciprocal_and_area_graph_connected():
    maps = load_maps()
    for map_id, data in maps.items():
        for edge, portal in data["exits"].items():
            assert edge in CARDINALS, f"{map_id}: exit edge {edge!r} is not cardinal"
            assert isinstance(portal, dict), f"{map_id}:{edge} exit must be an object"
            target_id = str(portal.get("to", ""))
            entry = str(portal.get("entry", ""))
            assert target_id in maps, f"{map_id}:{edge} leads to unknown map {target_id!r}"
            assert entry in CARDINALS, f"{map_id}:{edge} entry {entry!r} is not cardinal"
            target = maps[target_id]
            assert f"from_{entry}" in target["spawns"], (
                f"{map_id}:{edge} -> {target_id} has no from_{entry} spawn"
            )
            back = target["exits"].get(entry, {})
            assert back.get("to") == map_id and back.get("entry") == edge, (
                f"exit {map_id}:{edge} -> {target_id}:{entry} is not reciprocal "
                f"(return portal is {back!r})"
            )
    # Every area reachable from the starting village (or first map).
    origin = "co_nguyet_trai" if "co_nguyet_trai" in maps else sorted(maps)[0]
    seen = {origin}
    queue: collections.deque[str] = collections.deque([origin])
    while queue:
        current = queue.popleft()
        for portal in maps[current]["exits"].values():
            if portal["to"] not in seen:
                seen.add(portal["to"])
                queue.append(portal["to"])
    assert seen == set(maps), f"areas unreachable from {origin}: {sorted(set(maps) - seen)}"


def test_stage4_content_reachable_from_start():
    for map_id, data in load_maps().items():
        reachable = reachable_cells(map_id)
        assert len(reachable) > 0.4 * data["width"] * data["height"], (
            f"{map_id}: only {len(reachable)} ground cells reachable from start"
        )
        for edge in data["exits"]:
            assert any(edge_distance(data, edge, x, y) <= 1 for x, y in reachable), (
                f"{map_id}: {edge} exit band cannot be reached on foot"
            )
        for category in ("npcs", "resources"):
            for item in object_entries(data, category):
                x, y = float(item["x"]), float(item["y"])
                assert any((cx - x) ** 2 + (cy - y) ** 2 <= 4 for cx, cy in reachable), (
                    f"{map_id}: {category[:-1]} {item.get('id', item)} has no "
                    "reachable ground within 2 tiles"
                )
        for building in object_entries(data, "buildings"):
            x, y = float(building["x"]), float(building["y"])
            radius = float(building.get("rad", 1.8)) + 1.0
            assert any((cx - x) ** 2 + (cy - y) ** 2 <= radius**2 for cx, cy in reachable), (
                f"{map_id}: building {building.get('id', building)} cannot be approached"
            )
        for enemy in data["enemySpawns"]:
            assert walkable_ground(data, int(enemy["x"]), int(enemy["y"])), (
                f"{map_id}: enemy {enemy.get('id')} spawns on unwalkable ground"
            )


# --------------------------------------------------------------------------- #
# Objects / referenced assets / scenes
# --------------------------------------------------------------------------- #
def test_stage4_object_ids_unique_and_coordinates_in_bounds():
    known_enemy_kinds = {"wolf", "boar", "crazy_wolf", "frenzied_wolf", "boss"}
    known_enemy_kinds |= gd_string_literals(
        "actors/enemy.gd", "actors/boar.gd", "modules/main_controller.gd", "modules/story_quests.gd"
    )
    for map_id, data in load_maps().items():
        ids: list[str] = []
        for category, entries in data.get("objects", {}).items():
            assert isinstance(entries, list), f"{map_id}: objects.{category} must be a list"
            for item in entries:
                assert isinstance(item, dict), f"{map_id}: objects.{category} entries must be objects"
                for axis, limit in (("x", data["width"]), ("y", data["height"])):
                    assert is_number(item.get(axis)) and 0 <= float(item[axis]) < limit, (
                        f"{map_id}: {category} entry {item.get('id', item)} has bad {axis}"
                    )
                if "id" in item:
                    ids.append(str(item["id"]))
                if category in ("buildings", "decorations", "traversal_obstacles"):
                    assert str(item.get("kind", "")).strip(), (
                        f"{map_id}: {category} entry without kind: {item}"
                    )
                if category == "buildings" and "rad" in item:
                    assert is_number(item["rad"]) and float(item["rad"]) > 0
                if category == "npcs":
                    assert str(item.get("role", "")).strip(), f"{map_id}: NPC without role: {item}"
                    assert str(item.get("name", "")).strip(), f"{map_id}: NPC without name: {item}"
        for enemy in data["enemySpawns"]:
            assert is_number(enemy.get("x")) and is_number(enemy.get("y"))
            assert 0 <= float(enemy["x"]) < data["width"]
            assert 0 <= float(enemy["y"]) < data["height"]
            assert is_number(enemy.get("hp")) and float(enemy["hp"]) > 0
            assert str(enemy.get("kind", "")) in known_enemy_kinds, (
                f"{map_id}: enemy kind {enemy.get('kind')!r} is not handled by actor code"
            )
            if "id" in enemy:
                ids.append(str(enemy["id"]))
        duplicates = [item_id for item_id, count in collections.Counter(ids).items() if count > 1]
        assert not duplicates, f"{map_id}: duplicate object/enemy ids {duplicates}"


def test_stage4_referenced_visual_assets_exist():
    # Every environment mapping target must exist, even if unused today:
    # texture_for_name() trusts the mapping before the generic fallback.
    procedural = {"nguyet_dinh", "den_da", "lau_say", "nguyet_thach", "bien_chi"}
    for kind, mapped in environment_mapping().items():
        path = ROOT / "assets" / "environment_v025" / f"{mapped}.png"
        # Stage 4 pond props may be absent in a text-only checkout; they are
        # rasterised procedurally at runtime instead.
        assert path.exists() or kind in procedural, f"ENVIRONMENT_V025[{kind!r}] -> missing {path.relative_to(ROOT)}"
    # Every kind placed on a map must resolve to a real texture (the runtime
    # silently substitutes grass_0 otherwise, which hides missing art).
    for map_id, data in load_maps().items():
        for category in ("buildings", "decorations", "traversal_obstacles"):
            for item in object_entries(data, category):
                kind = str(item["kind"])
                assert kind in procedural or any(path.exists() for path in _asset_candidates_for_name(kind)), (
                    f"{map_id}: {category} kind {kind!r} has no texture "
                    "(checked environment mapping, assets/, assets/environment_v025/)"
                )
    # Literal res:// references in active code/scenes (templates with %s are
    # covered by the mapping/atlas tests instead).
    literal = re.compile(r"res://([A-Za-z0-9_./-]+\.(?:gd|png|tscn|tres|json))")
    for folder in ("actors", "world", "modules", "ui", "scenes"):
        for path in sorted((ROOT / folder).rglob("*")):
            if path.suffix not in (".gd", ".tscn"):
                continue
            for reference in literal.findall(path.read_text(encoding="utf8")):
                assert (ROOT / reference).exists(), (
                    f"{path.relative_to(ROOT)} references missing res://{reference}"
                )
    # Gu icons referenced from data.
    catalog = json.loads((ROOT / "data" / "gu_database.json").read_text(encoding="utf8"))
    for entry in catalog:
        icon = str(entry.get("icon", "")).removeprefix("res://")
        assert icon and (ROOT / icon).exists(), f"gu {entry.get('id')}: missing icon {icon}"


def test_stage4_area_scenes_match_maps():
    for map_id in load_maps():
        scene = ROOT / "scenes" / "areas" / f"{map_id}.tscn"
        assert scene.exists(), (
            f"map {map_id} has no scenes/areas/{map_id}.tscn; "
            "main_controller._open_area() would fail to enter it"
        )
        text = scene.read_text(encoding="utf8")
        assert f'initial_area_id = "{map_id}"' in text, (
            f"{scene.relative_to(ROOT)}: initial_area_id must be {map_id!r}"
        )
        for reference in re.findall(r'path="res://([^"]+)"', text):
            assert (ROOT / reference).exists(), f"{scene.relative_to(ROOT)}: missing {reference}"


# --------------------------------------------------------------------------- #
# Actor atlases / Gu skills / VFX budget (static side)
# --------------------------------------------------------------------------- #
def test_stage4_actor_atlas_geometry():
    # DirectionSprite slices character sheets as 6 frames x 8 directions of
    # 64x96 and beast sheets as 6 x 8 of 128x96.  Any *_8dir sheet shipped
    # in the production folders must at least divide into 8 direction rows.
    checked = 0
    for folder in ("assets/rc2", "assets/v024"):
        for path in sorted((ROOT / folder).glob("*_8dir.png")):
            with Image.open(path) as image:
                width, height = image.size
            assert width % 64 == 0, f"{path.relative_to(ROOT)}: width {width} not a frame multiple"
            assert height % 8 == 0 and height // 8 in (96, 128), (
                f"{path.relative_to(ROOT)}: height {height} is not 8 direction rows"
            )
            checked += 1
    assert checked >= 20, "production 8-direction atlases disappeared"
    # Core sheets the current actor setup unconditionally requests.
    for relative in (
        "assets/rc2/hero_idle_8dir.png",
        "assets/rc2/hero_walk_8dir.png",
        "assets/rc2/npc_elder_idle_8dir.png",
        "assets/rc2/npc_guard_idle_8dir.png",
        "assets/v024/wolf_idle_8dir.png",
        "assets/v024/boar_idle_8dir.png",
    ):
        assert (ROOT / relative).exists(), f"missing core actor atlas {relative}"


def test_stage4_nine_implemented_gu_skills_have_icons():
    catalog = json.loads((ROOT / "data" / "gu_database.json").read_text(encoding="utf8"))
    implemented = [entry for entry in catalog if entry.get("implemented")]
    assert len(implemented) >= 9, f"only {len(implemented)} implemented Gu skills"
    for entry in implemented:
        assert str(entry.get("effect_key", "")) not in ("", "not_implemented"), entry
        icon = ROOT / str(entry["icon"]).removeprefix("res://")
        with Image.open(icon) as image:
            image.verify()


def test_stage4_vfx_static_node_and_lifetime_budget():
    source = read_text("world/gu_skill_fx.gd")
    assert source, "world/gu_skill_fx.gd missing"
    durations_block = re.search(r"const\s+DURATIONS\b[^=]*=\s*\{(.*?)\n\}", source, re.DOTALL)
    assert durations_block, "gu_skill_fx.gd: DURATIONS table not found"
    durations = {
        kind: float(value)
        for kind, value in re.findall(r'"([^"]+)"\s*:\s*([0-9]*\.?[0-9]+)', durations_block.group(1))
    }
    assert len(durations) >= 9, f"only {len(durations)} Gu VFX kinds defined"
    for kind, duration in durations.items():
        assert 0.05 <= duration <= 1.0, (
            f"VFX {kind!r} lives {duration}s; stage-4 budget is <=1.0s so "
            "trail/burst spawns cannot accumulate nodes"
        )
    # Every spawn kind requested by gameplay code must be defined, otherwise
    # it silently uses the default duration and draws nothing.
    requested: set[str] = set()
    for folder in ("actors", "world", "modules", "ui"):
        for path in (ROOT / folder).rglob("*.gd"):
            text = path.read_text(encoding="utf8")
            requested.update(
                re.findall(r'(?:GuSkillFxScript|SkillFx)\.spawn\([^)]*?,\s*"([^"]+)"', text)
            )
    assert requested, "no GuSkillFx spawn sites found; harness needs updating"
    assert requested <= set(durations), (
        f"spawned VFX kinds missing from DURATIONS: {sorted(requested - set(durations))}"
    )
    # One node per effect: the only add_child is the static spawn() itself,
    # particles are drawn motes (bounded), and _process frees the node.
    assert source.count("add_child(") == 1, (
        "gu_skill_fx.gd gained child nodes; re-check the per-effect node budget"
    )
    assert "queue_free()" in source, "gu_skill_fx.gd must free itself after its duration"
    seed_section = source.split("func _seed_motes", 1)[-1].split("func _draw", 1)[0]
    mote_counts = [int(n) for n in re.findall(r"for\s+\w+\s+in\s+range\((\d+)\)", seed_section)]
    assert mote_counts and max(mote_counts) <= 12, (
        f"a VFX kind seeds {max(mote_counts) if mote_counts else 0} motes; budget is 12"
    )
    # Companion one-node effects keep the same contract.
    for relative, max_children in (
        ("world/attack_fx.gd", 0),
        ("world/footstep_dust.gd", 0),
        ("world/damage_feedback.gd", 1),  # the popup Label
    ):
        text = read_text(relative)
        assert text, f"{relative} missing"
        assert text.count("add_child(") <= max_children + (1 if "static func spawn" in text else 0), (
            f"{relative}: child-node count grew past the stage-4 budget"
        )
        assert "queue_free()" in text, f"{relative} must free itself"


def test_stage4_preview_tool_is_valid_python():
    tool = ROOT / "tools" / "preview_stage4.py"
    assert tool.exists(), "tools/preview_stage4.py missing"
    compile(tool.read_text(encoding="utf8"), str(tool), "exec")
