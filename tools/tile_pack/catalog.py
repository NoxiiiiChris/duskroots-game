#!/usr/bin/env python3
"""Writes the biome table and particle groups of
game/assets/registry/biome_props.json from the cleaned tile pack.

The pack's 2D props (trees, bushes, plants, rocks, wood) were removed
(user 2026-09-27); the props in the registry come from the Blender pipeline
(tools/blender_pixel/props/world_props.py) and are kept as they are.

Usage: python3 tools/tile_pack/catalog.py
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACK = ROOT / "game/assets/runtime/world/pack"
OUT = ROOT / "game/assets/registry/biome_props.json"

# Biome ids (magic is built but not generated yet). Every biome states its
# props here, so a new biome cannot stay empty unnoticed (user 2026-10-02):
# - cover_density: the cover layer's plants and round bushes (flora_props.py,
#   user 2026-10-02 on in-game captures: "Mehr Pflanzen", twice the first
#   "dezent" setting, about seven per 16 m chunk); the bare biomes' own
#   plants (flora_bare.py, user 2026-10-02: staggered) stand at about three
#   per chunk in stone and snow and two in desert and ash; 0.0: no plants
#   there. prop_sets.py refuses a build where a biome has a density but no
#   cover props, or cover props but no density.
# - ruin_cap: the cap (world_props.CAPS) of the ruins standing there
#   (ruin_props.py; RuinSites reads it); prop_sets.py refuses a biome
#   without one.
BIOMES = {
    "grass": {"density": 0.34, "cover_density": 0.14, "ruin_cap": "moss",
              "particles": ["leaf_green", "seed"], "night_particles": ["firefly"]},
    "grove": {"density": 0.4, "cover_density": 0.14, "ruin_cap": "moss",
              "particles": ["leaf_orange", "leaf_red"], "night_particles": ["firefly"]},
    "forest": {"density": 0.5, "cover_density": 0.12, "ruin_cap": "moss",
               "particles": ["needle"], "night_particles": ["firefly"]},
    "stone": {"density": 0.22, "cover_density": 0.06, "ruin_cap": "bare", "particles": ["dust"], "night_particles": []},
    "snow": {"density": 0.26, "cover_density": 0.06, "ruin_cap": "snow", "particles": ["snow"], "night_particles": ["snow"]},
    "desert": {"density": 0.1, "cover_density": 0.04, "ruin_cap": "sand", "particles": ["dust"], "night_particles": []},
    "swamp": {"density": 0.34, "cover_density": 0.08, "ruin_cap": "swamp",
              "particles": ["leaf_green"], "night_particles": ["wisp"]},
    "magic": {"density": 0.3, "cover_density": 0.14, "ruin_cap": "magic",
              "particles": ["spark_blue", "spark_purple"], "night_particles": ["spark_purple"]},
    # Ash fields (fragment mobs 2026-09-29): sparse stone rocks (world_props.ROCKS_LIKE).
    "ash": {"density": 0.08, "cover_density": 0.04, "ruin_cap": "ash", "particles": ["dust"], "night_particles": []},
}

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
    particles: dict[str, list[str]] = {}
    for sprite in manifest["sprites"]:
        if sprite["kind"] != "particle":
            continue
        group = particle_group(sprite["source_box"])
        w, h = sprite["size"]
        # Tiny specks and oversized clusters make noisy particles.
        if group and 3 <= w <= 16 and 3 <= h <= 16:
            particles.setdefault(group, []).append(sprite["texture"])
    props = json.loads(OUT.read_text())["props"] if OUT.exists() else []
    data = {"schema": 3, "px_per_metre": manifest["px_per_metre"], "biomes": BIOMES,
            "particles": particles, "props": [p for p in props if not p["id"].startswith("pack_")]}
    OUT.write_text(json.dumps(data, indent=2) + "\n")
    print(f"props kept {len(data['props'])}, particle groups " + ", ".join(f"{k}:{len(v)}" for k, v in sorted(particles.items())))

if __name__ == "__main__":
    main()
