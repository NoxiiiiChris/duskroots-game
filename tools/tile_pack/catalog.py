#!/usr/bin/env python3
"""Writes game/assets/registry/biome_props.json from the cleaned tile pack.

Assignments were made by looking at every sprite in the contact sheets
(tools/tile_pack/build.py output). Status "review": the user chose to use the
cleaned pack; the screenshot sign-off is still pending, so entries are not
"approved" yet.

Usage: python3 tools/tile_pack/catalog.py
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

import depth_maps

ROOT = Path(__file__).resolve().parents[2]
PACK = ROOT / "game/assets/runtime/world/pack"
OUT = ROOT / "game/assets/registry/biome_props.json"

# Biome ids (magic is built but not generated yet).
BIOMES = {
    "grass": {"density": 0.34, "cover_density": 0.42, "particles": ["leaf_green", "seed"], "night_particles": ["firefly"]},
    "grove": {"density": 0.4, "cover_density": 0.36, "particles": ["leaf_orange", "leaf_red"], "night_particles": ["firefly"]},
    "forest": {"density": 0.5, "cover_density": 0.3, "particles": ["needle"], "night_particles": ["firefly"]},
    "stone": {"density": 0.22, "cover_density": 0.14, "particles": ["dust"], "night_particles": []},
    "snow": {"density": 0.26, "cover_density": 0.1, "particles": ["snow"], "night_particles": ["snow"]},
    "desert": {"density": 0.1, "cover_density": 0.08, "particles": ["dust"], "night_particles": []},
    "swamp": {"density": 0.34, "cover_density": 0.4, "particles": ["leaf_green"], "night_particles": ["wisp"]},
    "magic": {"density": 0.3, "cover_density": 0.3, "particles": ["spark_blue", "spark_purple"], "night_particles": ["spark_purple"]},
}

# role -> (category, layer, wind 0..1, solid, footprint depth as fraction of
# its width, depth strength for the normal/height map; 0 stays flat)
ROLES = {
    "tree": ("tree", "main", 1.0, True, 1.0, 0.7),
    "shrub": ("bush", "main", 0.7, False, 0.0, 0.8),
    "bush": ("bush", "main", 0.6, True, 0.6, 0.8),
    "cover": ("plant", "cover", 0.8, False, 0.0, 0.0),
    "rock": ("rock", "main", 0.0, True, 0.6, 1.0),
    "pebble": ("rock", "cover", 0.0, False, 0.0, 0.0),
    "wood": ("prop", "main", 0.0, True, 0.45, 0.6),
}
# Collision stays a little inside the visible silhouette so the player can
# brush past edges without snagging on transparent-looking air.
FOOTPRINT_INSET = 0.9
# The lowest sprite row is the object's front edge (the camera looks down
# north at 35 deg), so the footprint centre sits behind the anchor.
BEHIND_ANCHOR = 0.4
DEPTH_DIR = PACK / "depth"

# sprite id -> (role, {biome: weight})
G, F, S, D, W, M, A = "grass", "forest", "snow", "desert", "swamp", "magic", "grove"
ASSIGN: dict[str, tuple[str, dict[str, int]]] = {}


def put(ids: list[int], kind: str, role: str, weights: dict[str, int]) -> None:
    for number in ids:
        ASSIGN[f"{kind}_{number:02d}"] = (role, weights)


# Trees sheet (ids from the labelled contact sheet).
put([0, 4, 9], "tree", "tree", {F: 6, "stone": 2})           # large pines
put([2, 6], "tree", "tree", {F: 6, "stone": 2, G: 1})           # medium pines
put([3, 7, 8, 16], "tree", "tree", {F: 4, "stone": 2})          # small pines
put([1, 5, 10], "tree", "shrub", {F: 4, "stone": 1})            # pine shrubs
put([11, 12, 13, 15, 17], "tree", "tree", {S: 6})               # snowy pines
put([14, 46], "tree", "shrub", {S: 3})                          # snow shrubs
put([18, 20], "tree", "tree", {G: 8})                           # green oaks
put([21, 24, 44, 53], "tree", "tree", {G: 4})                   # small green trees
put([41, 43], "tree", "tree", {G: 4, W: 3})                     # olive trees
put([49], "tree", "tree", {G: 3})                               # birch
put([19, 23, 42, 50, 52, 57], "tree", "shrub", {G: 3, W: 1})    # green shrubs
put([81, 82, 86], "tree", "tree", {G: 2})                       # fruit trees
put([83, 87], "tree", "tree", {G: 1, M: 2})                     # cherry blossom
put([25, 27, 35, 37, 39, 51], "tree", "tree", {A: 6})           # autumn grove
put([26, 28, 36, 38, 40], "tree", "shrub", {A: 3})              # autumn shrubs
put([29, 31, 32, 33], "tree", "tree", {M: 5})                   # pink/purple (magic)
put([30, 34], "tree", "shrub", {M: 3})
put([45, 47, 48, 54, 55], "tree", "tree", {S: 4})               # snow oaks/birches
put([78, 79, 80], "tree", "tree", {S: 2})                       # snow willows
put([56, 58, 59], "tree", "tree", {S: 2, D: 1})                 # bare birches
put([61, 62, 63, 68], "tree", "tree", {D: 5, W: 2, "stone": 1}) # dead trees
put([60, 74, 88], "tree", "wood", {D: 3, F: 1})                 # twigs / branches
put([64, 65, 67, 69, 70, 71], "tree", "wood", {G: 1, F: 2, W: 3, D: 1})  # stumps
put([66, 72, 73], "tree", "wood", {G: 1, F: 2, W: 3})           # logs
put([75, 76], "tree", "tree", {W: 6, G: 1})                     # willows
put([77], "tree", "tree", {W: 1, A: 2})                         # autumn willow
# Bushes sheet.
put([0, 1, 11], "bush", "bush", {G: 5, F: 3, W: 2})
put([2, 3, 9, 12], "bush", "bush", {G: 3, A: 2})                # flowering / berries
put([4, 5, 10], "bush", "bush", {G: 2, W: 4})                   # broad leaves
put([6, 30], "bush", "cover", {F: 4, W: 4, G: 1})               # ferns
put([7, 15, 16, 24, 31], "bush", "cover", {G: 4, A: 2})         # flowers
put([14], "bush", "cover", {G: 1, M: 4})                        # purple lavender
put([8, 13, 17, 19, 20, 21, 22, 23, 25, 26, 27, 29], "bush", "cover", {G: 5, A: 3, W: 3, F: 2})
put([18, 28], "bush", "cover", {G: 4, W: 4, D: 1, F: 2})        # grass tufts
# Rocks sheet.
put([0, 1, 2, 3, 6, 8], "rock", "rock", {"stone": 6, F: 2, G: 1, M: 1})
put([4, 5, 7, 9, 10, 11, 12, 13, 14, 15], "rock", "rock", {G: 2, F: 3, "stone": 5, W: 1, S: 1, D: 1})
put([16, 17, 18, 19, 20, 21, 22, 23], "rock", "rock", {G: 2, F: 2, "stone": 4, S: 2, D: 2})
put([24, 25, 26, 27, 28, 29, 30, 31], "rock", "pebble", {G: 3, F: 3, "stone": 6, S: 2, D: 4, W: 1})

# Particle groups by the sheet row (source centre y) and colour column.
def particle_group(box: list[int]) -> str | None:
    cx = (box[0] + box[2]) / 2
    cy = (box[1] + box[3]) / 2
    if cy < 135: return "leaf_green"
    if cy < 240: return "leaf_orange"
    if cy < 355: return "leaf_red"
    if cy < 450: return "petal"
    if cy < 560: return "needle"
    if cy < 690:
        if cx < 200: return "firefly"
        if cx < 540: return "wisp"
        if cx < 830: return "spark_blue"
        if cx < 1010: return "spark_purple"
        return "ember"
    if cy < 810: return "seed"
    if cy < 930: return "dust"
    return "snow"


def main() -> None:
    manifest = json.loads((PACK / "pack_manifest.json").read_text())
    density = manifest["px_per_metre"]
    props = []
    particles: dict[str, list[str]] = {}
    for sprite in manifest["sprites"]:
        if sprite["kind"] == "particle":
            group = particle_group(sprite["source_box"])
            w, h = sprite["size"]
            # Tiny specks and oversized clusters make noisy particles.
            if group and 3 <= w <= 16 and 3 <= h <= 16:
                particles.setdefault(group, []).append(sprite["texture"])
            continue
        if sprite["id"] not in ASSIGN:
            continue
        role, weights = ASSIGN[sprite["id"]]
        category, layer, wind, solid, depth_share, depth_strength = ROLES[role]
        w, h = sprite["size"]
        source = Image.open(PACK / sprite["kind"] / f"{sprite['id']}.png").convert("RGBA")
        image = source.getchannel("A")
        # Anchor: centre of the lowest opaque row (the foot of the sprite).
        row = [x for x in range(w) if image.getpixel((x, h - 1)) > 0]
        anchor_x = (row[0] + row[-1] + 1) / 2 if row else w / 2
        entry = {
            "id": "pack_" + sprite["id"], "category": category, "status": "review",
            "texture": sprite["texture"], "anchor_px": [anchor_x, h],
            "world_height_m": round(h / density, 3),
            "collision_radius_m": 0.0,
            "layer": layer, "wind": wind, "biomes": weights,
            "source": "tools/tile_pack/build.py:" + sprite["sheet"],
        }
        if solid:
            foot = depth_maps.footprint(source, "tree" if role == "tree" else role)
            width = foot["width_px"] / density * FOOTPRINT_INSET
            depth = width * depth_share
            entry["collision_radius_m"] = round(width / 2, 3)
            entry["collision_footprint_m"] = [round(width, 3), round(depth, 3)]
            entry["collision_offset_m"] = [round((foot["center_px"] - anchor_x) / density, 3),
                                           round(-depth * BEHIND_ANCHOR, 3)]
        if depth_strength > 0:
            normal = DEPTH_DIR / f"{sprite['id']}_n.png"
            depth_maps.write_normal(source, "bush" if role == "shrub" else role, normal)
            entry["normal_texture"] = "res://" + str(normal.relative_to(ROOT / "game"))
            entry["depth_strength"] = depth_strength
        props.append(entry)
    data = {"schema": 3, "px_per_metre": density, "biomes": BIOMES,
            "particles": particles, "props": props}
    OUT.write_text(json.dumps(data, indent=2) + "\n")
    print(f"props {len(props)}, particle groups " + ", ".join(f"{k}:{len(v)}" for k, v in sorted(particles.items())))


if __name__ == "__main__":
    main()
