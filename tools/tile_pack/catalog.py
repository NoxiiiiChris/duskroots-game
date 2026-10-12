#!/usr/bin/env python3
"""Writes the biome table and particle groups of
game/assets/registry/biome_props.json from the cleaned tile pack.

The pack's 2D props (trees, bushes, plants, rocks, wood) were removed
(user 2026-09-27); the props in the registry come from the Blender pipeline
(tools/blender_pixel/props/world_props.py) and are kept as they are.

Usage: python3 tools/tile_pack/catalog.py
"""
from __future__ import annotations

import functools
import json
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACK = ROOT / "game/assets/runtime/world/pack"
OUT = ROOT / "game/assets/registry/biome_props.json"

# Biome ids (magic is built but not generated yet). Every biome states its
# props here, so a new biome cannot stay empty unnoticed (user 2026-10-02):
# - cover_density: the cover layer's plants and round bushes (flora_props.py,
#   user 2026-10-02 on in-game captures: "Mehr Pflanzen", twice the first
#   "dezent" setting, about seven per 16 m chunk); the bare biomes' own
#   plants (flora_bare.py) stand staggered, stone and snow denser than
#   desert and ash (user 2026-10-04 on in-game captures: twice the first
#   setting; fewer of them find a place than in grass); 0.0: no plants there. prop_sets.py refuses a build where a biome has a density but no
#   cover props, or cover props but no density.
# - ruin_cap: the cap (world_props.CAPS) of the ruins standing there
#   (ruin_props.py; RuinSites reads it); prop_sets.py refuses a biome
#   without one.
# - water_density: the water plants (aquatic_props.py, scatter layer
#   "water"): the chance of a plant in a cell of a grown stretch of water or
#   bank (WorldWaterPlants; first setting, the user tunes it on a map);
#   0.0: none (the ash fields hold lava).
BIOMES = {
    "grass": {"density": 0.34, "cover_density": 0.14, "water_density": 0.5, "ruin_cap": "moss",
              "particles": ["leaf_green", "seed"], "night_particles": ["firefly"]},
    "grove": {"density": 0.4, "cover_density": 0.14, "water_density": 0.5, "ruin_cap": "moss",
              "particles": ["leaf_orange", "leaf_red"], "night_particles": ["firefly"]},
    "forest": {"density": 0.5, "cover_density": 0.12, "water_density": 0.45, "ruin_cap": "moss",
               "particles": ["needle"], "night_particles": ["firefly"]},
    "stone": {"density": 0.22, "cover_density": 0.12, "water_density": 0.25, "ruin_cap": "bare",
              "particles": ["dust"], "night_particles": []},
    "snow": {"density": 0.26, "cover_density": 0.12, "water_density": 0.3, "ruin_cap": "snow",
             "particles": ["snow"], "night_particles": ["snow"]},
    "desert": {"density": 0.1, "cover_density": 0.08, "water_density": 0.4, "ruin_cap": "sand",
               "particles": ["dust"], "night_particles": []},
    "swamp": {"density": 0.34, "cover_density": 0.08, "water_density": 0.6, "ruin_cap": "swamp",
              "particles": ["leaf_green"], "night_particles": ["wisp"]},
    "magic": {"density": 0.3, "cover_density": 0.14, "water_density": 0.5, "ruin_cap": "magic",
              "particles": ["spark_blue", "spark_purple"], "night_particles": ["spark_purple"]},
    # Ash fields (fragment mobs 2026-09-29): sparse stone rocks (world_props.ROCKS_LIKE).
    "ash": {"density": 0.08, "cover_density": 0.08, "water_density": 0.0, "ruin_cap": "ash",
            "particles": ["dust"], "night_particles": []},
}

# Groves (forest composition, user 2026-10-03, chosen on mockups): the main
# layer's trees stand in stands with clearings between them (WorldGroves; in
# worlds of the A4.8 world format and later, user 2026-10-03: new worlds
# only). Per biome: "cell_m" the size of the stands' pattern, "cover" the
# share of the ground above the stands' threshold (the trees start a little
# inside it, WorldGroves.INNER, so the ground under trees is a few points
# less and the rim shows the edge bushes). Forest and grove: medium stands ("B"),
# snow: medium conifer stands, grass, swamp and magic: small groups ("C"),
# stone: a few small groups; desert and ash keep the scattered props.
GROVES = {
    "forest": {"cell_m": 24.0, "cover": 0.45}, "grove": {"cell_m": 24.0, "cover": 0.45},
    "snow": {"cell_m": 24.0, "cover": 0.4}, "grass": {"cell_m": 14.0, "cover": 0.3},
    "swamp": {"cell_m": 14.0, "cover": 0.3}, "magic": {"cell_m": 14.0, "cover": 0.3},
    "stone": {"cell_m": 12.0, "cover": 0.15},
}
# The grove field: value noise in octaves of [scale, weight] (the second
# finer by its scale), and how far below a stand's threshold its edge band
# reaches (field units; the band ends where the trees start). WorldGroves
# reads both from the registry; change them here and re-run this tool, the
# thresholds depend on the octaves.
GROVE_OCTAVES = [[1.0, 0.65], [2.3, 0.35]]
GROVE_EDGE = 0.07
GROVE_SAMPLES = 400000


@functools.cache
def grove_threshold(cover: float) -> float:
    """The field value above which `cover` of the ground lies: the field's
    quantile, sampled (value noise of uniform lattice values, smoothstep
    blend; the same in every world, whatever its seed and cell size)."""
    rnd = random.Random(0)
    values = []
    for _ in range(GROVE_SAMPLES):
        total = 0.0
        for _, weight in GROVE_OCTAVES:
            fx, fz = rnd.random(), rnd.random()
            sx, sz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
            a, b, c, d = rnd.random(), rnd.random(), rnd.random(), rnd.random()
            total += weight * ((a * (1 - sx) + b * sx) * (1 - sz) + (c * (1 - sx) + d * sx) * sz)
        values.append(total)
    values.sort()
    return round(values[int(len(values) * (1.0 - cover))], 4)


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
    biomes = {biome: {**entry, **({"groves": {**GROVES[biome], "threshold": grove_threshold(GROVES[biome]["cover"])}}
                                  if biome in GROVES else {})} for biome, entry in BIOMES.items()}
    data = {"schema": 3, "px_per_metre": manifest["px_per_metre"], "biomes": biomes,
            "grove_field": {"octaves": GROVE_OCTAVES, "edge": GROVE_EDGE},
            "particles": particles, "props": [p for p in props if not p["id"].startswith("pack_")]}
    OUT.write_text(json.dumps(data, indent=2) + "\n")
    print(f"props kept {len(data['props'])}, particle groups " + ", ".join(f"{k}:{len(v)}" for k, v in sorted(particles.items())))

if __name__ == "__main__":
    main()
