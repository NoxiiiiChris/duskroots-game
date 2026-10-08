"""Nature fillers as world props in the binding C+ look (user 2026-10-01:
flower clumps, leafy plants and ferns, round leafy bushes; all self-modelled,
at most 10k triangles per prop).

    python3 tools/blender_pixel/props/flora_props.py build [--post-only] [--review-only] [--only id,id]

Models: built here in Blender (`model_kit.py`) at real metric size after the
user's style reference (`art/references/inspo/props_rocks_foliage/`; shapes
only, nothing traced): bushes are leaf clumps round a core, flowers are
stems with two ground leaves and a blossom, ferns and leafy plants are
rosettes of bent blades (the coordinates inside a builder are that plant's
shape, its model data). Flowers and plants are taller than the standing
ground cover they grow in. The plants of the bare biomes (stone, snow,
desert, ash; user 2026-10-02) are the tables and builders of `flora_bare.py`.
Yarrow and wild grain (grass, grove) and the magic biome's bell shrub came
with the water plants (user 2026-10-08, after two references); the bell
shrub's shape is their bell anemone (`aquatic_models.py`).
Build steps, outputs and the prop table's fields: `prop_sets.py`.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import flora_bare  # noqa: E402
import prop_sets  # noqa: E402

SET = prop_sets.PropSet("flora", "flora", "tools/blender_pixel/props/flora_props.py")
LEAF_PX = 64
LEAF_METRES = 2.0
BUSH_GREEN = (70, 150, 64)
# Flat colours of stems, blades and blossoms.
FLAT = {"stem": (62, 126, 60), "blade": (86, 160, 70), "blade_dark": (60, 128, 66), "frond": (70, 150, 78),
        "frond_dark": (52, 120, 70), "white": (236, 234, 222), "yellow": (240, 198, 70), "red": (206, 66, 56),
        "blue": (112, 118, 218), "pink": (226, 124, 172), "yarrow_light": (250, 228, 140), "grain": (214, 182, 104),
        "straw_leaf": (160, 156, 96), "shrub_stalk": (104, 84, 160), "shrub_bell": (170, 132, 226),
        "shrub_mouth": (226, 214, 255)}
ALL_FLAT = {**FLAT, **flora_bare.FLAT}
# Round bushes: lobes (x, y, radius in m).
BUSHES = {
    "bush_round_a": [(0.0, 0.0, 0.52)],
    "bush_round_b": [(-0.3, 0.05, 0.6), (0.38, -0.1, 0.46)],
    "bush_round_c": [(-0.75, 0.1, 0.44), (0.05, -0.15, 0.56), (0.8, 0.12, 0.38)],
}
# A lobe: its core (share of the radius), leaf clumps per 0.5 m of radius
# standing out of it (their centres at CLUMP_REACH, radii CLUMP_SHARE).
CORE_SHARE = 0.72
CLUMPS = 14
CLUMP_REACH = 0.74
CLUMP_SHARE = (0.3, 0.42)
# Flowers: petal colour, heart colour (None: none), stems, height (m),
# clump radius, blossom radius, blossoms per stem.
FLOWERS = {
    "flower_white": ("white", "yellow", 5, 0.72, 0.34, 0.085, 1),
    "flower_red": ("red", None, 4, 0.8, 0.3, 0.09, 1),
    "flower_blue": ("blue", None, 4, 0.85, 0.28, 0.06, 3),
    "flower_pink": ("pink", "yellow", 5, 0.66, 0.36, 0.08, 1),
    "flower_yellow": ("yellow", None, 6, 0.6, 0.36, 0.065, 1),
}
STEM_RADIUS = 0.024
LEAF_FOLD = 0.5
# A rosette blade's segments (two faces each).
BLADE_SEGMENTS = 6
# Rosettes: blades, length, width, start slope, bend, serrated edge, colours.
PLANTS = {
    "fern_a": (10, 0.85, 0.24, 2.4, 2.9, 0.4, ("frond", "frond_dark")),
    "fern_b": (8, 0.62, 0.2, 2.2, 2.8, 0.4, ("frond", "frond_dark")),
    "leafy_a": (7, 0.6, 0.34, 1.6, 2.0, 0.0, ("blade", "blade_dark")),
    "leafy_b": (8, 0.85, 0.16, 3.2, 2.9, 0.0, ("blade", "blade_dark")),
}

# Yarrow: stems (x, y, height), each under a flat umbel of YARROW_HEADS
# heads YARROW_UMBEL from its middle. Wild grain: stalks (count, height,
# spread) leaning out by GRAIN_LEAN of their height, the ear's profile and
# tilt (radians).
YARROW = [(-0.16, 0.02, 0.55), (0.0, -0.05, 0.7), (0.15, 0.05, 0.6), (0.04, 0.12, 0.45)]
YARROW_HEADS = 5
YARROW_UMBEL = 0.065
GRAIN = (7, (0.75, 1.05), 0.2)
GRAIN_LEAN = 0.26
GRAIN_EAR = [(0.0, 0.0), (0.034, 0.03), (0.038, 0.1), (0.022, 0.19), (0.0, 0.24)]
GRAIN_NOD = 0.7
# A clump's spread along the view, as a share of its width.
DEPTH_SHARE = 0.7
# The bell shrub: the bell anemone's shape, this much larger.
BELL_SHRUB = "bell_shrub"
BELL_SHRUB_SCALE = 1.4
BELL_SHRUB_WEIGHT = 2

# Orientations per prop (user 2026-10-01: four real turns, never mirrored).
YAWS = [0.0, 45.0, 90.0, 135.0]
# The cover layer has its own scatter rolls: the trees, rocks and bushes of
# existing worlds stay where they are.
BUSH_PROP = {"stylise": "bush", "category": "bush", "wind": 0.6, "layer": "cover", "yaws": YAWS}
PLANT_PROP = {"stylise": "bush", "category": "plant", "wind": 0.6, "layer": "cover", "footprint": None, "yaws": YAWS}
# Magic biome (user 2026-10-02: own variants, prop_sets.MAGIC): the scatter
# weight per turn of each plant that grows there (the red and yellow
# blossoms do not: they turn dull under the pale violet). The blue flower
# grows there in two variants, each with this weight (user 2026-10-02, "Baue
# beide ein"; together as likely as the one before): with pale blossoms, and
# MOSSY, whose blossoms the violet moss has settled on.
MAGIC_WEIGHTS = {"bush_round_a": 2, "bush_round_b": 2, "bush_round_c": 1, "flower_white": 3, "flower_blue": 1,
                 "flower_pink": 2, "fern_a": 2, "fern_b": 2, "leafy_a": 2, "leafy_b": 2}
MOSSY = "flower_blue_mossy"
# Scatter weights per turn and biome (user 2026-10-02, "Mehr Pflanzen":
# about seven cover props per 16 m chunk in the green biomes,
# tile_pack/catalog.py cover_density; these are the cover layer's only props
# there, about one in four of them a round bush).
WEIGHTS = {
    "bush_round_a": {"grass": 2, "grove": 2, "forest": 2}, "bush_round_b": {"grass": 2, "grove": 2, "forest": 1},
    "bush_round_c": {"grass": 1, "grove": 1},
    "flower_white": {"grass": 3, "grove": 2, "forest": 1}, "flower_yellow": {"grass": 3, "grove": 2},
    "flower_pink": {"grass": 2, "grove": 3}, "flower_red": {"grass": 2}, "flower_blue": {"grass": 1, "forest": 2, "swamp": 1},
    "fern_a": {"forest": 4, "swamp": 3}, "fern_b": {"grass": 1, "grove": 1, "forest": 3, "swamp": 2},
    "leafy_a": {"grass": 2, "grove": 2, "forest": 2}, "leafy_b": {"grass": 1, "forest": 2, "swamp": 3},
    "yarrow": {"grass": 2, "grove": 2}, "wild_grain": {"grass": 2, "grove": 1},
}
MEADOW = ("yarrow", "wild_grain")


def _prop(name: str, base: dict) -> dict:
    spec = {**base, "biomes": WEIGHTS[name]}
    if name in MAGIC_WEIGHTS:
        spec.update({"caps": [None, prop_sets.MAGIC], "cap_weights": {prop_sets.MAGIC: MAGIC_WEIGHTS[name]}})
    return spec


PROPS = {**{name: _prop(name, BUSH_PROP) for name in BUSHES},
         **{name: _prop(name, PLANT_PROP) for name in list(FLOWERS) + list(PLANTS) + list(MEADOW)},
         # The magic biome's own shrub: its bells' mouths glow like the magic blossoms.
         BELL_SHRUB: {**PLANT_PROP, "biomes": {prop_sets.MAGIC: BELL_SHRUB_WEIGHT},
                      "glow": {"colours": [FLAT["shrub_mouth"]], "strength": prop_sets.MAGIC_GLOW}},
         MOSSY: {**PLANT_PROP, "object": "flora_flower_blue", "caps": [prop_sets.MAGIC], "capped": True,
                 "cap_weights": {prop_sets.MAGIC: MAGIC_WEIGHTS["flower_blue"]}},
         **flora_bare.props(PLANT_PROP)}


# --------------------------------------------------------------------------
# Blender side: the models

def blender_models() -> None:
    import aquatic_models
    from model_kit import Kit, Piece, blade, blob, lathe, rng, split_end, stick, tilt, whorl

    kit = Kit(SET.source / "tex", LEAF_METRES, ALL_FLAT)
    objects = []

    def bush(name: str, lobes: list) -> None:
        p = Piece(kit, f"flora_{name}")
        rnd = rng(name)
        for x, y, radius in lobes:
            core = radius * 0.85
            p.add(blob((x, y, core), radius * CORE_SHARE, rnd, 0.08, (1.0, 1.0, 0.9), 2), "leaf")
            for _ in range(round(CLUMPS * radius / 0.5)):
                yaw, lift = rnd.uniform(0.0, math.tau), rnd.uniform(-0.25, 1.0)
                flat = math.sqrt(1.0 - lift * lift)
                at = (x + math.cos(yaw) * flat * radius * CLUMP_REACH, y + math.sin(yaw) * flat * radius * CLUMP_REACH,
                      core + lift * radius * CLUMP_REACH * 0.9)
                p.add(blob(at, radius * rnd.uniform(*CLUMP_SHARE), rnd, 0.2, (1.0, 1.0, 0.85), 2), "leaf")
        objects.append(p.finish())

    def flowers(name: str, petal: str, heart, stems: int, height: float, spread: float, head: float, per: int,
                green: str = "stem") -> None:
        p = Piece(kit, f"flora_{name}")
        rnd = rng(name)
        for i in range(stems):
            yaw = math.tau * i / stems + rnd.uniform(-0.3, 0.3)
            reach = spread * rnd.uniform(0.55, 1.0)
            x, y = math.cos(yaw) * reach, math.sin(yaw) * reach * 0.6
            top = height * rnd.uniform(0.7, 1.0)
            p.prism(x, y, STEM_RADIUS, 0.0, top, 4, green)
            for k in range(2):
                p.add(blade((x, y, 0.03), yaw + math.pi * k + rnd.uniform(-0.6, 0.6), rnd.uniform(0.26, 0.36), 0.11,
                            2.0, 2.2, 4, fold=LEAF_FOLD), green)
            for k in range(per):
                z = top - k * head * 2.4
                side = (k % 2 * 2 - 1) * head * 0.8 if per > 1 else 0.0
                p.add(blob((x + side, y, z), head, rnd, 0.1, (1.0, 1.0, 0.75), 1), petal)
                if heart:
                    p.add(blob((x + side, y - head * 0.5, z + head * 0.3), head * 0.45, rnd, 0.0, (1.0, 1.0, 0.8), 1),
                          heart)
        objects.append(p.finish())

    def rosette(name: str, blades: int, length: float, width: float, rise: float, droop: float, teeth: float,
                mats: tuple, tip: tuple | None = None) -> None:
        p = Piece(kit, f"flora_{name}")
        rnd = rng(name)
        for ring, (count, scale, lift) in enumerate(((blades, 1.0, 0.0), (blades // 2 + 1, 0.65, 1.0))):
            for i in range(count):
                yaw = math.tau * (i + 0.5 * ring) / count + rnd.uniform(-0.2, 0.2)
                reach = length * scale * rnd.uniform(0.85, 1.1)
                slope = rise + lift + rnd.uniform(-0.3, 0.3)
                frond = blade((0.0, 0.0, 0.03), yaw, reach, width * scale, slope, droop, BLADE_SEGMENTS, 0.15, teeth,
                              LEAF_FOLD)
                if tip:
                    # The blade's last segments in a colour of their own (a frond's rime).
                    p.add(split_end(frond, 2 * tip[1]), tip[0])
                p.add(frond, mats[(i + ring) % 2])
        objects.append(p.finish())

    def yarrow(name: str) -> None:
        p = Piece(kit, f"flora_{name}")
        rnd = rng(name)
        whorl(p, rnd, (0.0, 0.0, 0.03), 7, 0.3, 0.1, 1.6, 2.4, "blade", 0.0, LEAF_FOLD)
        for x, y, height in YARROW:
            stick(p, "stem", (x * 0.3, y * 0.3, 0.0), (x, y, height), STEM_RADIUS)
            for k in range(YARROW_HEADS):
                yaw = math.tau * k / YARROW_HEADS
                at = (x + math.cos(yaw) * YARROW_UMBEL, y + math.sin(yaw) * YARROW_UMBEL * DEPTH_SHARE, height + 0.01)
                p.add(blob(at, 0.05, rnd, 0.1, (1.0, 1.0, 0.6), 1), ("yellow", "yarrow_light")[k % 2])
        objects.append(p.finish())

    def wild_grain(name: str) -> None:
        p = Piece(kit, f"flora_{name}")
        rnd = rng(name)
        count, height, spread = GRAIN
        for i in range(count):
            yaw = math.tau * i / count + rnd.uniform(-0.3, 0.3)
            reach = spread * rnd.uniform(0.4, 1.0)
            x, y = math.cos(yaw) * reach, math.sin(yaw) * reach * DEPTH_SHARE
            tall = rnd.uniform(*height)
            top = (x + math.cos(yaw) * GRAIN_LEAN * tall, y + math.sin(yaw) * GRAIN_LEAN * tall * DEPTH_SHARE, tall)
            stick(p, "straw", (x, y, 0.0), top, STEM_RADIUS * 0.9)
            p.add(tilt(lathe(top, GRAIN_EAR, 5), top, yaw, GRAIN_NOD), "grain")
            p.add(blade((x, y, 0.0), yaw + rnd.uniform(-1.0, 1.0), tall * 0.6, 0.05, 4.0, 3.0, 4), "straw_leaf")
        objects.append(p.finish())

    def bell_shrub(name: str) -> None:
        p = Piece(kit, f"flora_{name}")
        aquatic_models.bell_anemone(p, rng(name), ("shrub_stalk", "shrub_bell", "shrub_mouth"), BELL_SHRUB_SCALE)
        objects.append(p.finish())

    for name, lobes in BUSHES.items():
        bush(name, lobes)
    for name, spec in FLOWERS.items():
        flowers(name, *spec)
    for name, spec in PLANTS.items():
        rosette(name, *spec)
    for name, spec in flora_bare.FLOWERS.items():
        flowers(name, *spec)
    for name, spec in flora_bare.ROSETTES.items():
        rosette(name, *spec)
    yarrow("yarrow")
    wild_grain("wild_grain")
    bell_shrub(BELL_SHRUB)
    flora_bare.models(kit, objects, LEAF_FOLD)
    index = kit.export(SET.glb, SET.source / "flora_split.json", objects)
    print("exported", SET.glb, {e["id"]: e["triangles"] for e in index})


def write_textures() -> None:
    folder = SET.source / "tex"
    folder.mkdir(parents=True, exist_ok=True)
    prop_sets.leaf_pattern(BUSH_GREEN, "leaf", LEAF_PX).save(folder / "leaf.png")


def main() -> None:
    if "--blender-models" in sys.argv:
        blender_models()
        return
    shared = sorted(set(FLAT) & set(flora_bare.FLAT))
    taken = [name for name, colour in ALL_FLAT.items() if prop_sets.key_edge(colour) or prop_sets.is_key(colour)]
    if shared or taken:
        raise SystemExit(f"flat colours named twice: {shared}; in the glow key's range (prop_sets.EDGE_HUE, "
                         f"EDGE_SAT): {taken}")
    prop_sets.build(SET, PROPS, __file__, write_textures)


if __name__ == "__main__":
    main()
