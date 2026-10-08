"""Water plants as world props in the binding C+ look (user 2026-10-04:
water plants under and above water for every water but puddles; user
2026-10-08, on a mock-up after two references: all of them, the coral forms
only in special waters, frosted stalks at frozen water; all self-modelled,
at most 10k triangles per prop).

    python3 tools/blender_pixel/props/aquatic_props.py build [--post-only] [--review-only] [--only id,id]

Models: `aquatic_models.py` (Blender side); every part carries a flat
colour of FLAT. Three habitats: bank plants stand in shallow water and on
the wet bank, floating plants lie on still water, submerged plants stand on
the bed under the surface (the scatter's layer "water", WorldWaterPlants).
Build steps, outputs and the prop table's fields: `prop_sets.py`.
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import prop_sets  # noqa: E402

SET = prop_sets.PropSet("aquatic", "aqua", "tools/blender_pixel/props/aquatic_props.py")
# No pattern textures: the kit's pattern scale is unused.
TEX_METRES = 2.0
# Flat colours. None may lie in prop_sets' key-edge range (cyan to teal, see
# flora_bare.FLAT); the C+ look leans every green towards teal anyway.
FLAT = {
    # Bank plants.
    "reed": (98, 148, 76), "reed_dark": (70, 120, 66), "cattail": (110, 72, 50), "cattail_tip": (160, 128, 84),
    "reed_leaf": (150, 164, 88), "reed_leaf_dark": (112, 136, 76), "straw": (190, 168, 112), "plume": (156, 116, 120),
    "plume_light": (212, 188, 158),
    "rush": (78, 118, 70), "rush_dark": (58, 96, 62), "rush_seed": (132, 94, 60),
    "frost_blade": (176, 170, 128), "frost_blade_dark": (138, 130, 100), "rime": (214, 236, 246),
    "stem": (66, 124, 62), "leaf": (84, 150, 72), "loosestrife": (186, 76, 168), "loosestrife_light": (222, 126, 198),
    "iris_leaf": (90, 152, 92), "iris_leaf_dark": (64, 122, 74), "iris_bloom": (240, 204, 72), "iris_heart": (214, 146, 48),
    "arrow_leaf": (86, 148, 80), "arrow_leaf_dark": (62, 120, 68), "arrow_bloom": (238, 236, 226),
    "arrow_heart": (150, 84, 150),
    # Floating plants.
    "pad": (84, 142, 78), "pad_dark": (62, 116, 68), "lily_pink": (236, 150, 188), "lily_white": (240, 238, 228),
    "lily_heart": (244, 204, 84), "lotus_stem": (92, 132, 84), "lotus_leaf": (104, 154, 100),
    "lotus_bloom": (240, 160, 196), "lotus_bloom_light": (250, 214, 226), "duckweed": (128, 168, 80),
    "duckweed_dark": (98, 140, 70),
    # Submerged plants.
    "seagrass": (72, 138, 80), "seagrass_dark": (54, 108, 66), "pondweed_stem": (104, 96, 62),
    "pondweed": (118, 136, 70), "pondweed_dark": (90, 108, 60), "kelp_stem": (112, 92, 52), "kelp": (156, 132, 62),
    "kelp_dark": (118, 100, 54), "kelp_float": (196, 174, 92), "coral": (212, 104, 122), "coral_dark": (168, 74, 104),
    "coral_tip": (246, 200, 176), "antler": (178, 162, 204), "antler_dark": (126, 110, 160),
    "cap_stem": (150, 70, 92), "cap": (232, 214, 176), "bell_stalk": (116, 88, 156), "bell": (236, 140, 116),
    "bell_mouth": (255, 228, 150),
}
# Four real turns per prop, never mirrored (as the flora set, user 2026-10-01).
YAWS = [0.0, 45.0, 90.0, 135.0]
PLANT = {"stylise": "bush", "category": "plant", "wind": 0.6, "layer": "water", "footprint": None, "yaws": YAWS}
# How far a plant sways (texels at its top in a breeze; user 2026-10-08: the
# water plants answer wind, weather and water): tall stalks bend most, a
# submerged plant waves by it in the water's swell; the others take PLANT's.
SWAY = {"reed": 2.0, "cattail": 1.6, "rush": 1.0, "loosestrife": 1.0, "water_iris": 0.9, "arrowhead": 0.8,
        "seagrass_a": 2.0, "seagrass_b": 1.4, "pondweed": 1.6, "kelp_a": 2.0, "kelp_b": 1.8,
        "finger_coral": 0.5, "antler_coral": 0.3, "cap_coral": 0.4, "bell_anemone": 1.0}
# The one glowing detail of a water plant glows softly (user 2026-10-08:
# bell mouths, the lotus's blossom, the finger coral's tips).
GLOW_SOFT = 0.25
# Frozen water (user 2026-10-08): the tall bank plants stand frosted out of
# the ice: their winter models (aquatic_models.FROST: dry blades, rime), the
# ruins' snow cap on SNOW_SHARE of their up faces.
SNOW = "snow"
FROST = "_frost"          # aquatic_models.FROST (that module is Blender's)
SNOW_SHARE = 0.5
# Water depth (m) at a plant's spot. A bank plant stands on the wet bank (0)
# or this deep in the shallows; a floating plant needs AFLOAT_DEPTH under it;
# a submerged plant's range comes from its model's height (prop_sets).
BANK_DEPTH = {"cattail": 0.5, "reed": 0.5, "rush": 0.25, "loosestrife": 0.15, "water_iris": 0.3, "arrowhead": 0.4}
AFLOAT_DEPTH = [0.25, prop_sets.WATER_DEPTH_MAX_M]
# Water lilies and the lotus root in the bed: no deeper than this (duckweed
# drifts over any depth).
ROOTED = ("lily_pads_a", "lily_pads_b", "lotus")
ROOTED_DEPTH = 1.8
# Scatter weights per turn and climate of the water's ground (the snow's
# water is frozen: only FROSTED stand there, each with SNOW_WEIGHT; the ash
# fields hold lava).
BANK = {
    "cattail": {"grass": 3, "grove": 2, "forest": 2, "swamp": 4, "stone": 1, "desert": 1},
    "reed": {"grass": 3, "grove": 2, "forest": 1, "swamp": 3, "desert": 2},
    "rush": {"grass": 2, "grove": 2, "forest": 2, "swamp": 3, "stone": 3, "desert": 1},
    "loosestrife": {"grass": 2, "grove": 3, "forest": 1, "swamp": 2},
    "water_iris": {"grass": 2, "grove": 2, "forest": 2, "swamp": 2},
    "arrowhead": {"grass": 2, "forest": 2, "swamp": 3},
}
FROSTED = ("cattail", "reed", "rush")
SNOW_WEIGHT = 2
AFLOAT = {
    "lily_pads_a": {"grass": 3, "grove": 3, "forest": 2, "swamp": 2},
    "lily_pads_b": {"grass": 2, "grove": 2, "forest": 3, "swamp": 2, "stone": 1},
    "lotus": {"grove": 1, "swamp": 2, "desert": 2},
    "duckweed": {"swamp": 5, "forest": 1},
}
# Floating plants with parts standing up out of the water (a raised leaf, a
# blossom on a stalk): upright sprites; the others lie on the surface.
UPRIGHT = ("lotus",)
BED = {
    "seagrass_a": {"grass": 2, "grove": 2, "forest": 2, "swamp": 1, "stone": 1, "desert": 1},
    "seagrass_b": {"grass": 2, "grove": 2, "forest": 2, "swamp": 2, "stone": 2, "desert": 2},
    "pondweed": {"grass": 2, "grove": 2, "forest": 3, "swamp": 3, "stone": 1},
    "kelp_a": {"grass": 1, "grove": 1, "forest": 1, "stone": 2, "desert": 1},
    "kelp_b": {"grass": 1, "grove": 1, "forest": 1, "stone": 2, "desert": 1},
}
# The coral forms grow in special waters only (user 2026-10-08: the magic
# biome, mountain lakes, flooded sinkholes and craters), all equally often.
CORALS = ("finger_coral", "antler_coral", "cap_coral", "bell_anemone")
CORAL_BIOMES = ("grass", "grove", "forest", "swamp", "stone", "desert", prop_sets.MAGIC)
CORAL_WEIGHT = 2
# Magic biome (user 2026-10-02: every biome gets its props, also biomes
# generated later): the scatter weight per turn of each plant's magic
# variant (violet leaves, pale glowing blossoms; kelp and pondweed are no
# greens, they would turn pale as a whole).
MAGIC_WEIGHTS = {"cattail": 2, "reed": 2, "rush": 2, "loosestrife": 2, "water_iris": 2, "arrowhead": 1,
                 "lily_pads_a": 2, "lily_pads_b": 2, "lotus": 2, "seagrass_a": 2, "seagrass_b": 2}
GLOWS = {"lotus": ["lotus_bloom", "lotus_bloom_light"], "finger_coral": ["coral_tip"], "bell_anemone": ["bell_mouth"]}


def _prop(name: str, habitat: str, biomes: dict, depth: list | None = None, special: bool = False) -> dict:
    spec = {**PLANT, "wind": SWAY.get(name, PLANT["wind"]), "biomes": biomes,
            "water": {"habitat": habitat, "depth": depth, "special": special}}
    caps, cap_weights = [None], {}
    if name in MAGIC_WEIGHTS:
        caps.append(prop_sets.MAGIC)
        cap_weights[prop_sets.MAGIC] = MAGIC_WEIGHTS[name]
    if name in FROSTED:
        caps.append(SNOW)
        cap_weights[SNOW] = SNOW_WEIGHT
        spec.update({"dusted": [SNOW], "cap_share": SNOW_SHARE, "objects": {SNOW: f"{SET.name}_{name}{FROST}"}})
    if len(caps) > 1:
        spec.update({"caps": caps, "cap_weights": cap_weights})
    if name in GLOWS:
        spec["glow"] = {"colours": [FLAT[c] for c in GLOWS[name]], "strength": GLOW_SOFT}
    if habitat == "afloat":
        # Floating plants lie on the water: flat leaves are drawn lying on
        # it (they ride it, the game's own shader), the lotus stands up out
        # of it and sways.
        spec["afloat"] = True
        spec["water"]["lying"] = name not in UPRIGHT
    return spec


PROPS = {**{name: _prop(name, "bank", biomes, [0.0, BANK_DEPTH[name]]) for name, biomes in BANK.items()},
         **{name: _prop(name, "afloat", biomes, [AFLOAT_DEPTH[0], ROOTED_DEPTH] if name in ROOTED else AFLOAT_DEPTH)
            for name, biomes in AFLOAT.items()},
         **{name: _prop(name, "bed", biomes) for name, biomes in BED.items()},
         **{name: _prop(name, "bed", {biome: CORAL_WEIGHT for biome in CORAL_BIOMES}, special=True) for name in CORALS}}


def write_textures() -> None:
    (SET.source / "tex").mkdir(parents=True, exist_ok=True)


def main() -> None:
    if "--blender-models" in sys.argv:
        import aquatic_models
        aquatic_models.build(SET, TEX_METRES, FLAT)
        return
    taken = [name for name, colour in FLAT.items() if prop_sets.key_edge(colour) or prop_sets.is_key(colour)]
    if taken:
        raise SystemExit(f"flat colours in the glow key's range (prop_sets.EDGE_HUE, EDGE_SAT): {taken}")
    prop_sets.build(SET, PROPS, __file__, write_textures)


if __name__ == "__main__":
    main()
