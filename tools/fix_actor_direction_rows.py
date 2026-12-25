#!/usr/bin/env python3
"""Repair stage4 3D pre-rendered atlases whose direction rows are mirrored.

tools/prerender_actors_3d.gd originally used negative yaw, so the row
labelled SE actually depicts SW, E depicts W and NE depicts NW (and vice
versa). Each frame is a true view of the direction it depicts, just filed
under the mirrored label, so swapping those row pairs restores the atlas
contract (rows S, SE, E, NE, N, NW, W, SW in screen space) exactly.
The render tool's yaw sign is fixed separately for future re-renders.

Idempotent: refuses to run when hero_walk already faces the right way,
so running it twice cannot re-mirror the atlases.
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
# (atlas, frame height); row pairs to swap: SE<->SW, E<->W, NE<->NW.
ATLASES = [
    ("assets/rc2/hero_idle_8dir.png", 96),
    ("assets/rc2/hero_walk_8dir.png", 96),
    ("assets/rc2/hero_run_8dir.png", 96),
    ("assets/v024/hero_cast_8dir.png", 96),
    ("assets/rc2/npc_elder_idle_8dir.png", 96),
    ("assets/rc2/npc_elder_walk_8dir.png", 96),
    ("assets/rc2/npc_guard_idle_8dir.png", 96),
    ("assets/rc2/npc_guard_walk_8dir.png", 96),
    ("assets/v024/mobility_sword_idle_8dir.png", 128),
    ("assets/v024/mobility_sword_move_8dir.png", 128),
    ("assets/rc2/mobility_wings_idle_back_8dir.png", 128),
    ("assets/rc2/mobility_wings_move_back_8dir.png", 128),
    ("assets/rc2/mobility_wings_idle_front_8dir.png", 128),
    ("assets/rc2/mobility_wings_move_front_8dir.png", 128),
]
SWAPS = [(1, 7), (2, 6), (3, 5)]


def face_centroid_x(path: Path, row: int) -> float:
    """Mean x offset of face-skin pixels in one 64x96 hero row."""
    image = Image.open(path).convert("RGBA")
    total = 0.0
    count = 0
    for frame in range(6):
        for y in range(40):
            for x in range(64):
                r, g, b, a = (c / 255.0 for c in
                              image.getpixel((frame * 64 + x, row * 96 + y)))
                if a > 0.5 and r > 0.55 and 0.3 < g < 0.7 and b < 0.6 \
                        and r > g + 0.08 and g > b:
                    total += x - 32.0
                    count += 1
    return total / count if count >= 5 else 0.0


def main() -> None:
    hero = ROOT / "assets/rc2/hero_walk_8dir.png"
    if face_centroid_x(hero, 2) > 1.0:
        print("hero_walk E row already faces right; nothing to fix")
        return
    for rel, frame_h in ATLASES:
        path = ROOT / rel
        atlas = Image.open(path).convert("RGBA")
        assert atlas.height == frame_h * 8, (rel, atlas.size)
        fixed = atlas.copy()
        for a, b in SWAPS:
            row_a = atlas.crop((0, a * frame_h, atlas.width, (a + 1) * frame_h))
            row_b = atlas.crop((0, b * frame_h, atlas.width, (b + 1) * frame_h))
            fixed.paste(row_b, (0, a * frame_h))
            fixed.paste(row_a, (0, b * frame_h))
        fixed.save(path, optimize=True)
        print("row-swapped", rel)
    print("E centroid now", face_centroid_x(hero, 2))


if __name__ == "__main__":
    main()
