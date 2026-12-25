#!/usr/bin/env python3
"""Stage 4 QA contact sheet rendered from map JSON + real project assets.

This is a data/asset preview, NOT a Godot gameplay screenshot: it shows every
discovered area's tile layout with spawns/exits/content markers, the
environment props actually placed on maps, actor atlas frames, terrain
variants and the implemented Gu skill icons.  Use it to spot missing art,
broken portals and layout regressions before a visual playtest
(see docs/QA_STAGE4.md).

Usage:
    python3 tools/preview_stage4.py [--output docs/Stage4_visual_map_preview.png]
                                    [--allow-missing]

Exit code is 2 when a referenced asset is missing (the sheet is still
written, with magenta placeholders), unless --allow-missing is given.
"""

from __future__ import annotations

import argparse
import collections
import json
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUTPUT = ROOT / "docs" / "Stage4_visual_map_preview.png"

WIDTH = 1840
MARGIN = 28
BG = (16, 26, 28)
PANEL = (24, 38, 40)
PANEL_EDGE = (74, 96, 92)
TITLE_COLOR = (230, 213, 169)
TEXT = (222, 228, 214)
MUTED = (168, 184, 172)
MISSING_COLOR = (255, 0, 255)

TERRAIN_COLORS = {
    "grass": (63, 91, 59),
    "forest": (38, 66, 44),
    "dirt": (109, 90, 68),
    "road": (128, 124, 102),
    "mountain": (101, 103, 104),
    "water": (46, 98, 119),
}
MARKERS = {
    "spawn": ((255, 255, 255), "spawn"),
    "exit": ((255, 196, 64), "exit"),
    "building": ((227, 186, 107), "building"),
    "npc": ((131, 201, 239), "npc"),
    "enemy": ((231, 135, 85), "enemy"),
    "resource": ((140, 226, 161), "resource"),
}

FONT_CANDIDATES = [
    "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
]
FONT_BOLD_CANDIDATES = [
    "/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
]


def load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for candidate in FONT_BOLD_CANDIDATES if bold else FONT_CANDIDATES:
        if Path(candidate).exists():
            return ImageFont.truetype(candidate, size)
    return ImageFont.load_default()


FONTS = {
    "title": load_font(30, bold=True),
    "section": load_font(22, bold=True),
    "label": load_font(15),
    "small": load_font(13),
    "tiny": load_font(11),
}

missing_assets: list[str] = []


def note_missing(description: str) -> None:
    if description not in missing_assets:
        missing_assets.append(description)


# --------------------------------------------------------------------------- #
# Project data
# --------------------------------------------------------------------------- #
def load_maps() -> dict[str, dict]:
    maps = {}
    for path in sorted((ROOT / "data" / "maps").glob("*.json")):
        maps[path.stem] = json.loads(path.read_text(encoding="utf8"))
    return maps


def environment_mapping() -> dict[str, str]:
    area_view = ROOT / "world" / "area_view.gd"
    if not area_view.exists():
        return {}
    match = re.search(
        r"const\s+ENVIRONMENT_V025\b[^=]*=\s*\{(.*?)\n\}",
        area_view.read_text(encoding="utf8"),
        flags=re.DOTALL,
    )
    if not match:
        return {}
    return dict(re.findall(r'"([^"]+)"\s*:\s*"([^"]+)"', match.group(1)))


ENV_MAPPING = environment_mapping()


def resolve_kind_asset(kind: str) -> Path | None:
    """Same resolution order as AreaView.texture_for_name()."""
    mapped = ENV_MAPPING.get(kind)
    candidates = []
    if mapped:
        candidates.append(ROOT / "assets" / "environment_v025" / f"{mapped}.png")
    candidates.append(ROOT / "assets" / f"{kind}.png")
    candidates.append(ROOT / "assets" / "environment_v025" / f"{kind}.png")
    for candidate in candidates:
        if candidate.exists():
            return candidate
    return None


def open_rgba(path: Path | None, description: str) -> Image.Image | None:
    if path is None or not path.exists():
        note_missing(description)
        return None
    return Image.open(path).convert("RGBA")


# --------------------------------------------------------------------------- #
# Drawing helpers
# --------------------------------------------------------------------------- #
class Sheet:
    """Vertical stack of sections drawn onto one tall image."""

    def __init__(self) -> None:
        self.parts: list[Image.Image] = []

    def add(self, image: Image.Image) -> None:
        self.parts.append(image)

    def render(self) -> Image.Image:
        height = sum(part.height for part in self.parts)
        sheet = Image.new("RGB", (WIDTH, height), BG)
        y = 0
        for part in self.parts:
            sheet.paste(part, (0, y))
            y += part.height
        return sheet


def section_header(text: str, subtitle: str = "") -> Image.Image:
    height = 64 if subtitle else 44
    image = Image.new("RGB", (WIDTH, height), BG)
    draw = ImageDraw.Draw(image)
    draw.text((MARGIN, 8), text, font=FONTS["section"], fill=TITLE_COLOR)
    if subtitle:
        draw.text((MARGIN, 38), subtitle, font=FONTS["small"], fill=MUTED)
    return image


def paste_contained(
    base: Image.Image,
    sprite: Image.Image | None,
    box: tuple[int, int, int, int],
    nearest: bool = False,
) -> None:
    x0, y0, x1, y1 = box
    draw = ImageDraw.Draw(base)
    draw.rectangle(box, fill=(30, 46, 46), outline=PANEL_EDGE)
    if sprite is None:
        draw.rectangle((x0 + 6, y0 + 6, x1 - 6, y1 - 6), outline=MISSING_COLOR, width=3)
        draw.line((x0 + 6, y0 + 6, x1 - 6, y1 - 6), fill=MISSING_COLOR, width=2)
        draw.line((x0 + 6, y1 - 6, x1 - 6, y0 + 6), fill=MISSING_COLOR, width=2)
        return
    scale = min((x1 - x0 - 8) / sprite.width, (y1 - y0 - 8) / sprite.height)
    size = (max(1, int(sprite.width * scale)), max(1, int(sprite.height * scale)))
    resized = sprite.resize(
        size, Image.Resampling.NEAREST if nearest else Image.Resampling.LANCZOS
    )
    base.paste(
        resized,
        (x0 + (x1 - x0 - size[0]) // 2, y0 + (y1 - y0 - size[1]) // 2),
        resized,
    )


def grid_section(
    cells: list[tuple[Image.Image | None, str, str]],
    columns: int,
    cell_w: int,
    cell_h: int,
    nearest: bool = False,
) -> Image.Image:
    rows = (len(cells) + columns - 1) // columns
    image = Image.new("RGB", (WIDTH, rows * cell_h + 16), BG)
    draw = ImageDraw.Draw(image)
    for index, (sprite, label, sublabel) in enumerate(cells):
        x = MARGIN + (index % columns) * cell_w
        y = 8 + (index // columns) * cell_h
        paste_contained(image, sprite, (x, y, x + cell_w - 12, y + cell_h - 44), nearest)
        draw.text((x + 2, y + cell_h - 40), label, font=FONTS["label"], fill=TEXT)
        if sublabel:
            draw.text((x + 2, y + cell_h - 20), sublabel, font=FONTS["tiny"], fill=MUTED)
    return image


# --------------------------------------------------------------------------- #
# Sections
# --------------------------------------------------------------------------- #
def header_section(maps: dict[str, dict]) -> Image.Image:
    image = Image.new("RGB", (WIDTH, 104), BG)
    draw = ImageDraw.Draw(image)
    draw.text(
        (MARGIN, 14),
        "CỔ TRÙNG — Stage 4 visual/map QA preview",
        font=FONTS["title"],
        fill=TITLE_COLOR,
    )
    total_objects = sum(
        len(entries)
        for data in maps.values()
        for entries in data.get("objects", {}).values()
    )
    draw.text(
        (MARGIN, 58),
        f"Render từ data/maps/*.json + asset thật ({len(maps)} khu vực, "
        f"{total_objects} object) — KHÔNG phải screenshot gameplay. "
        "Ô hồng = asset thiếu.",
        font=FONTS["label"],
        fill=MUTED,
    )
    return image


def map_panel(map_id: str, data: dict, panel_w: int, panel_h: int) -> Image.Image:
    image = Image.new("RGB", (panel_w, panel_h), PANEL)
    draw = ImageDraw.Draw(image)
    draw.rectangle((0, 0, panel_w - 1, panel_h - 1), outline=PANEL_EDGE)
    draw.text((12, 8), f"{data.get('name', map_id)}", font=FONTS["label"], fill=TITLE_COLOR)
    counts = {
        category: len(data.get("objects", {}).get(category, []))
        for category in ("buildings", "npcs", "decorations", "resources")
    }
    draw.text(
        (12, 30),
        f"{map_id} · {data['width']}x{data['height']} · nhà {counts['buildings']} · "
        f"NPC {counts['npcs']} · cây {counts['decorations']} · quái {len(data['enemySpawns'])}",
        font=FONTS["tiny"],
        fill=MUTED,
    )
    # Tile grid fitted into the panel body.
    grid_w, grid_h = panel_w - 24, panel_h - 96
    cell = min(grid_w / data["width"], grid_h / data["height"])
    grid_w, grid_h = data["width"] * cell, data["height"] * cell
    grid_x = 12 + (panel_w - 24 - grid_w) / 2
    grid_y = 54 + (panel_h - 96 - grid_h) / 2
    legend = data["tiles"]["legend"]
    for y, row in enumerate(data["tiles"]["rows"]):
        for x, char in enumerate(row):
            kind = str(legend.get(char, "grass_0")).split("_", 1)[0]
            color = TERRAIN_COLORS.get(kind, (90, 90, 90))
            if char == "X":
                color = (52, 54, 56)
            draw.rectangle(
                (
                    grid_x + x * cell,
                    grid_y + y * cell,
                    grid_x + (x + 1) * cell,
                    grid_y + (y + 1) * cell,
                ),
                fill=color,
            )

    def marker(x: float, y: float, color: tuple[int, int, int], radius: float = 3.2) -> None:
        cx, cy = grid_x + (x + 0.5) * cell, grid_y + (y + 0.5) * cell
        draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=color, outline=(10, 14, 14))

    objects = data.get("objects", {})
    for item in objects.get("resources", []):
        marker(item["x"], item["y"], MARKERS["resource"][0], 2.0)
    for item in objects.get("buildings", []):
        marker(item["x"], item["y"], MARKERS["building"][0], 3.4)
    for item in objects.get("npcs", []):
        marker(item["x"], item["y"], MARKERS["npc"][0], 2.4)
    for enemy in data["enemySpawns"]:
        marker(enemy["x"], enemy["y"], MARKERS["enemy"][0], 3.0)
    for name, point in data["spawns"].items():
        marker(point[0], point[1], MARKERS["spawn"][0], 3.6)
        if name == "start":
            cx, cy = grid_x + (point[0] + 0.5) * cell, grid_y + (point[1] + 0.5) * cell
            draw.ellipse((cx - 6, cy - 6, cx + 6, cy + 6), outline=(255, 255, 255), width=2)
    # Exit labels on the corresponding edges.
    for edge, portal in data["exits"].items():
        label = f"{edge} -> {portal['to']}"
        if edge == "west":
            pos = (grid_x + 2, grid_y + grid_h / 2)
        elif edge == "east":
            pos = (grid_x + grid_w - 118, grid_y + grid_h / 2)
        elif edge == "north":
            pos = (grid_x + grid_w / 2 - 50, grid_y + 2)
        else:
            pos = (grid_x + grid_w / 2 - 50, grid_y + grid_h - 16)
        label_x = min(max(pos[0], 4), panel_w - 120)
        label_y = min(max(pos[1], 52), panel_h - 18)
        draw.rectangle((label_x - 2, label_y - 1, label_x + 116, label_y + 14), fill=(10, 16, 16))
        draw.text((label_x, label_y), label, font=FONTS["tiny"], fill=MARKERS["exit"][0])
    return image


def maps_section(maps: dict[str, dict]) -> Image.Image:
    columns = 4 if len(maps) <= 8 else 2
    panel_w = (WIDTH - MARGIN * 2 - 16 * (columns - 1)) // columns
    panel_h = 462
    rows = (len(maps) + columns - 1) // columns
    image = Image.new("RGB", (WIDTH, rows * (panel_h + 14) + 34), BG)
    draw = ImageDraw.Draw(image)
    legend_x = MARGIN
    for color, label in MARKERS.values():
        draw.ellipse((legend_x, 8, legend_x + 10, 18), fill=color)
        draw.text((legend_x + 14, 6), label, font=FONTS["small"], fill=TEXT)
        legend_x += 14 + int(draw.textlength(label, font=FONTS["small"])) + 26
    draw.text(
        (legend_x + 8, 6),
        "vòng trắng = start spawn",
        font=FONTS["small"],
        fill=MUTED,
    )
    for index, (map_id, data) in enumerate(maps.items()):
        panel = map_panel(map_id, data, panel_w, panel_h)
        x = MARGIN + (index % columns) * (panel_w + 16)
        y = 32 + (index // columns) * (panel_h + 14)
        image.paste(panel, (x, y))
    return image


def terrain_section(maps: dict[str, dict]) -> Image.Image:
    used_kinds: collections.Counter[str] = collections.Counter()
    for data in maps.values():
        legend = data["tiles"]["legend"]
        for row in data["tiles"]["rows"]:
            for char in row:
                used_kinds[str(legend.get(char, "grass_0")).split("_", 1)[0]] += 1
    cells = []
    for kind, tile_count in sorted(used_kinds.items()):
        variant = ROOT / "assets" / "terrain_v0241" / f"{kind}_00.png"
        sprite = open_rgba(variant if variant.exists() else None, f"terrain {kind}_00")
        if sprite is not None:
            sprite = sprite.resize((sprite.width * 2, sprite.height * 2), Image.Resampling.NEAREST)
        variants = len(list((ROOT / "assets" / "terrain_v0241").glob(f"{kind}_*.png")))
        cells.append((sprite, kind, f"{tile_count} ô · {variants}/12 variant"))
    return grid_section(cells, columns=6, cell_w=296, cell_h=190, nearest=True)


def props_section(maps: dict[str, dict]) -> Image.Image:
    usage: collections.Counter[str] = collections.Counter()
    category_of: dict[str, str] = {}
    for data in maps.values():
        for category in ("buildings", "decorations", "traversal_obstacles"):
            for item in data.get("objects", {}).get(category, []):
                usage[str(item["kind"])] += 1
                category_of.setdefault(str(item["kind"]), category)
    order = {"buildings": 0, "decorations": 1, "traversal_obstacles": 2}
    cells = []
    for kind in sorted(usage, key=lambda k: (order[category_of[k]], k)):
        path = resolve_kind_asset(kind)
        sprite = open_rgba(path, f"prop kind {kind}")
        source = path.relative_to(ROOT).as_posix() if path else "THIẾU ASSET"
        cells.append(
            (sprite, f"{kind} ×{usage[kind]}", f"{category_of[kind]} · {source}")
        )
    return grid_section(cells, columns=5, cell_w=356, cell_h=252)


def atlas_frame(path: Path, frame_w: int, frame_h: int, column: int, row: int) -> Image.Image | None:
    sheet = open_rgba(path if path.exists() else None, f"atlas {path.name}")
    if sheet is None:
        return None
    if sheet.width < (column + 1) * frame_w or sheet.height < (row + 1) * frame_h:
        note_missing(f"atlas {path.name} quá nhỏ cho frame ({column},{row})")
        return None
    return sheet.crop(
        (column * frame_w, row * frame_h, (column + 1) * frame_w, (row + 1) * frame_h)
    )


def actors_section(maps: dict[str, dict]) -> Image.Image:
    cells: list[tuple[Image.Image | None, str, str]] = []
    # Hero: idle S / walk S / walk E / cast S from the production sheets.
    hero_specs = [
        ("hero idle S", ROOT / "assets/rc2/hero_idle_8dir.png", 2, 0),
        ("hero walk S", ROOT / "assets/rc2/hero_walk_8dir.png", 2, 0),
        ("hero walk E", ROOT / "assets/rc2/hero_walk_8dir.png", 2, 2),
        ("hero cast S", ROOT / "assets/v024/hero_cast_8dir.png", 2, 0),
    ]
    for label, path, column, row in hero_specs:
        cells.append((atlas_frame(path, 64, 96, column, row), label, path.name))
    # One idle frame per NPC skin actually requested by the map roles.
    roles = sorted(
        {
            str(npc.get("role", "villager"))
            for data in maps.values()
            for npc in data.get("objects", {}).get("npcs", [])
        }
    )
    skin_for_role = {"student": "villager"}
    shown_skins: set[str] = set()
    for role in roles:
        skin = skin_for_role.get(role, role)
        if skin in shown_skins:
            continue
        shown_skins.add(skin)
        path = ROOT / f"assets/rc2/npc_{skin}_idle_8dir.png"
        if not path.exists():
            path = ROOT / f"assets/v024/npc_{skin}_idle_8dir.png"
        cells.append(
            (atlas_frame(path, 64, 96, 2, 0), f"NPC {role}", path.name)
        )
    # Beasts present in enemy spawns (boss/crazy variants share wolf sheets).
    enemy_kinds = sorted(
        {str(enemy["kind"]) for data in maps.values() for enemy in data["enemySpawns"]}
    )
    beast_sheet = {
        "wolf": "wolf",
        "crazy_wolf": "wolf_crazy",
        "frenzied_wolf": "wolf_crazy",
        "boss": "wolf_king",
        "boar": "boar",
    }
    for kind in enemy_kinds:
        sheet_name = beast_sheet.get(kind, kind)
        path = ROOT / f"assets/v024/{sheet_name}_idle_8dir.png"
        cells.append((atlas_frame(path, 128, 96, 2, 0), f"mob {kind}", path.name))
    return grid_section(cells, columns=6, cell_w=296, cell_h=252, nearest=True)


def gu_section() -> Image.Image:
    catalog_path = ROOT / "data" / "gu_database.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf8")) if catalog_path.exists() else []
    cells = []
    for entry in catalog:
        if not entry.get("implemented"):
            continue
        icon = ROOT / str(entry.get("icon", "")).removeprefix("res://")
        sprite = open_rgba(icon if icon.exists() else None, f"gu icon {entry.get('id')}")
        cells.append(
            (
                sprite,
                str(entry.get("name", entry.get("id", "?"))),
                f"{entry.get('id')} · {entry.get('effect_key')}",
            )
        )
    return grid_section(cells, columns=5, cell_w=356, cell_h=210, nearest=True)


def footer_section(maps: dict[str, dict]) -> Image.Image:
    lines = [
        "Kiểm tra bằng mắt: cổng exit hai chiều, spawn không nằm trong nhà/nước, "
        "nhà/cây không che đường chính, mob/NPC đúng skin, icon Cổ đủ 9 skill.",
        "Headless test (tests/test_stage4_visual_map.py, tests/stage4_runtime.gd) "
        "kiểm bất biến dữ liệu/node; cảm giác hình ảnh vẫn cần playtest F5 — docs/QA_STAGE4.md.",
    ]
    if missing_assets:
        lines.append("ASSET THIẾU: " + ", ".join(missing_assets))
    image = Image.new("RGB", (WIDTH, 34 + 24 * len(lines)), BG)
    draw = ImageDraw.Draw(image)
    for index, line in enumerate(lines):
        color = (255, 150, 150) if line.startswith("ASSET THIẾU") else MUTED
        draw.text((MARGIN, 12 + index * 24), line, font=FONTS["small"], fill=color)
    return image


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument(
        "--allow-missing",
        action="store_true",
        help="exit 0 even when referenced assets are missing",
    )
    args = parser.parse_args(argv)

    maps = load_maps()
    if not maps:
        print("Không tìm thấy data/maps/*.json", file=sys.stderr)
        return 1

    sheet = Sheet()
    sheet.add(header_section(maps))
    sheet.add(section_header("1 · Khu vực (tile + spawn/exit/content)"))
    sheet.add(maps_section(maps))
    sheet.add(section_header("2 · Địa hình đang dùng", "Variant _00 phóng x2 nearest; số variant phải đủ 12 hoặc 0."))
    sheet.add(terrain_section(maps))
    sheet.add(
        section_header(
            "3 · Nhà / cây / vật cản đặt trên map",
            "Resolve theo ENVIRONMENT_V025 trong world/area_view.gd, fallback assets/<kind>.png.",
        )
    )
    sheet.add(props_section(maps))
    sheet.add(section_header("4 · Nhân vật / NPC / mob (frame atlas thật)"))
    sheet.add(actors_section(maps))
    sheet.add(section_header("5 · Icon 9 kỹ năng Cổ đã triển khai"))
    sheet.add(gu_section())
    sheet.add(footer_section(maps))

    output = args.output if args.output.is_absolute() else ROOT / args.output
    output.parent.mkdir(parents=True, exist_ok=True)
    image = sheet.render()
    image.save(output)
    print(f"Preview: {output.relative_to(ROOT) if output.is_relative_to(ROOT) else output} "
          f"({image.width}x{image.height}, {len(maps)} khu vực)")
    if missing_assets:
        print("Asset thiếu: " + ", ".join(missing_assets), file=sys.stderr)
        return 0 if args.allow_missing else 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
