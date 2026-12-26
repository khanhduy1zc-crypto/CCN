"""Old-base environment upgrade: visual-only props, biome detail, halo.

Props must never become collision: they live in objects.props, are only
rendered by main_controller, and placement keeps them off roads/spawns.
"""
import json
import math
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
MAPS = ["co_nguyet_trai", "ngoai_trai", "duoi_chan_nui", "nui_thanh_mao"]


def load_map(map_id):
    return json.loads((PROJECT / "data" / "maps" / f"{map_id}.json").read_text(encoding="utf-8"))


def test_every_map_has_visual_only_props_with_assets():
    area = (PROJECT / "world" / "area_view.gd").read_text(encoding="utf-8")
    for map_id in MAPS:
        data = load_map(map_id)
        props = data["objects"]["props"]
        assert len(props) >= 12, map_id
        for prop in props:
            kind = prop["kind"]
            assert f'"{kind}": "{kind}"' in area, kind
            assert (PROJECT / "assets" / "environment_v025" / f"{kind}.png").is_file(), kind


def test_props_avoid_roads_spawns_and_interactables():
    for map_id in MAPS:
        data = load_map(map_id)
        rows = data["tiles"]["rows"]
        objs = data["objects"]
        spawns = [tuple(v) for v in data["spawns"].values()]
        npcs = [(n["x"], n["y"]) for n in objs.get("npcs", [])]
        resources = [(r["x"], r["y"]) for r in objs.get("resources", [])]
        for prop in objs["props"]:
            x, y = prop["x"], prop["y"]
            if prop["kind"] != "cliff_wall":
                assert rows[y][x] not in "XWwRr", (map_id, prop)
            for sx, sy in spawns:
                assert math.hypot(x - sx, y - sy) >= 4.0, (map_id, prop)
            for px, py in npcs + resources:
                assert math.hypot(x - px, y - py) >= 2.3, (map_id, prop)


def test_props_are_not_part_of_collision():
    area = (PROJECT / "world" / "area_view.gd").read_text(encoding="utf-8")
    walkable = area[area.index("func is_walkable_tile("):area.index("func is_walkable_world(")]
    assert "props" not in walkable
    main = (PROJECT / "modules" / "main_controller.gd").read_text(encoding="utf-8")
    assert 'objects.get("props", [])' in main
    assert "PROP_SCALES" in main


def test_biome_detail_atmosphere_and_pickup_halo_exist():
    chunk = (PROJECT / "world" / "tile_chunk.gd").read_text(encoding="utf-8")
    for token in ["biome_map", "_draw_dirt_detail", "ngoai_trai", "duoi_chan_nui", "nui_thanh_mao"]:
        assert token in chunk, token
    main = (PROJECT / "modules" / "main_controller.gd").read_text(encoding="utf-8")
    for token in ["mote_direction", "mote_amount", '"rare": bool(raw.get("rare", false))']:
        assert token in main, token
    pickup = (PROJECT / "world" / "pickup.gd").read_text(encoding="utf-8")
    for token in ["_draw_halo", "_draw_rare_sparkles", "rare"]:
        assert token in pickup, token
