"""Assemble actors-v2 atlases from Godot pre-render frames.

Frames: .scratch3d/frames_v2/<identity>_<state>_<DIR>_<frame>.png (320x480)
plus sword_/wings_ frames. Output atlases keep the runtime contract:
characters 64x96 cells, mobility 128x128 cells, 6 frames x 8 direction rows
(S,SE,E,NE,N,NW,W,SW). One world scale for every identity; anchors are the
render-space world origin mapped to a fixed cell point, so feet/shoulder
roots never drift between frames, states or layers.
"""
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
FRAMES = ROOT / ".scratch3d" / "frames_v2"
DIRS = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
# Render-space world origin (camera target y=0.95, 30deg elevation,
# ortho span 2.60 over 480px): x is frame centre, y = 240 + 0.95*cos30*480/2.6
ORIGIN = (160.0, 391.9)
HERO_STATES = ["idle", "walk", "run", "punch", "kick", "cast", "hit",
               "death", "ride_idle", "ride_move", "fly_idle", "fly_move"]
NPC_ROLES = ["elder", "guard", "merchant", "waiter", "cultivator", "smith",
             "villager", "female"]
NPC_STATES = ["idle", "walk", "run", "attack", "cast", "hit", "death"]


def frame_path(name):
    return FRAMES / (name + ".png")


def load(name):
    return Image.open(frame_path(name)).convert("RGBA")


def hero_scale():
    """Cell px per render px so hero idle fills ~90 of 96 cell px."""
    bbox = load("hero_idle_S_0").getchannel("A").getbbox()
    return 84.0 / (bbox[3] - bbox[1])


def place(frame_img, cell, anchor, scale):
    """Paste a render frame into a cell with world origin at anchor."""
    w = max(1, round(frame_img.width * scale))
    h = max(1, round(frame_img.height * scale))
    small = frame_img.resize((w, h), Image.LANCZOS)
    x = round(anchor[0] - ORIGIN[0] * scale)
    y = round(anchor[1] - ORIGIN[1] * scale)
    cell.alpha_composite(small, (x, y))


def build_atlas(names, cell_w, cell_h, anchor, scale):
    atlas = Image.new("RGBA", (cell_w * 6, cell_h * 8), (0, 0, 0, 0))
    for row, direction in enumerate(DIRS):
        for col in range(6):
            cell = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
            place(load(names(direction, col)), cell, anchor, scale)
            atlas.alpha_composite(cell, (col * cell_w, row * cell_h))
    return atlas


def save(atlas, rel):
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(path)
    print("wrote", rel, atlas.size)
    return rel


def main():
    scale = hero_scale()
    print("scale", scale)
    written = []
    # Hero: rc2 serves idle/walk/run/fly_*, v024 the rest; write both banks
    # for the shared states so no stale sprite survives anywhere.
    for state in HERO_STATES:
        atlas = build_atlas(lambda d, f, s=state: f"hero_{s}_{d}_{f}",
                            64, 96, (32, 84), scale)
        if state in ("idle", "walk", "run", "fly_idle", "fly_move"):
            written.append(save(atlas, f"assets/rc2/hero_{state}_8dir.png"))
        written.append(save(atlas, f"assets/v024/hero_{state}_8dir.png"))
    for role in NPC_ROLES:
        for state in NPC_STATES:
            atlas = build_atlas(lambda d, f, r=role, s=state: f"{r}_{s}_{d}_{f}",
                                64, 96, (32, 84), scale)
            if state in ("idle", "walk"):
                written.append(save(atlas, f"assets/rc2/npc_{role}_{state}_8dir.png"))
            written.append(save(atlas, f"assets/v024/npc_{role}_{state}_8dir.png"))
    # Mobility: same world scale; wings anchor puts the shoulder root at
    # cell y~44 (feet line 109), sword anchor keeps the blade under the feet.
    for state in ("idle", "move", "activate", "end"):
        atlas = build_atlas(lambda d, f, s=state: f"sword_{s}_{d}_{f}",
                            128, 128, (64, 106), scale)
        written.append(save(atlas, f"assets/v024/mobility_sword_{state}_8dir.png"))
    for layer in ("back", "front"):
        for state in ("idle", "move", "activate", "end"):
            atlas = build_atlas(
                lambda d, f, s=state, l=layer: f"wings_{l}_{s}_{d}_{f}",
                128, 128, (64, 103), scale)
            written.append(save(
                atlas, f"assets/rc2/mobility_wings_{state}_{layer}_8dir.png"))
    update_manifest(written)
    print("ACTORS V2 COMPOSE COMPLETE", len(written), "atlases")


def update_manifest(written):
    manifest_path = ROOT / "docs" / "ACTOR_POLISH_STAGE4_MANIFEST.json"
    data = json.loads(manifest_path.read_text(encoding="utf-8"))
    by_path = {entry["path"]: entry for entry in data["files"]}
    for rel in written:
        entry = by_path.get(rel)
        if entry is None:
            print("manifest: no entry for", rel)
            continue
        path = ROOT / rel
        entry["sha256_after"] = hashlib.sha256(path.read_bytes()).hexdigest()
        with Image.open(path) as image:
            frame_w, frame_h = entry["frame"]
            bottoms = []
            opaque = 0
            for row in range(8):
                for col in range(6):
                    frame = image.crop((col * frame_w, row * frame_h,
                                        (col + 1) * frame_w, (row + 1) * frame_h))
                    alpha = frame.getchannel("A")
                    bbox = alpha.getbbox()
                    bottoms.append(bbox[3] if bbox else 0)
                    opaque += sum(1 for v in alpha.getdata() if v > 16)
            entry["frame_bbox_bottoms"] = bottoms
            entry["opaque_after"] = opaque
            entry["size"] = list(image.size)
        entry["render_3d"] = True
    manifest_path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    print("manifest updated")


if __name__ == "__main__":
    main()
