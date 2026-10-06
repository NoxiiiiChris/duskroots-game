"""The plants of the bare biomes for `flora_props.py` (user 2026-10-02:
stone, snow, desert and ash get a small flora of their own, four kinds each,
all equally frequent, one faintly glowing detail per biome).

Stone: alpine flower clump, houseleek rosettes, mountain grass tussock, dwarf
heath. Snow: snowdrop clump, frost fern, winterberry twigs, frosted seed
stalks. Desert: barrel and column cacti, agave, dry thorn bush, desert
flower. Ash: ember bloom, fireweed, ember mushrooms, ash rose.

The flower clumps and rosettes among them are rows in flora_props' own
layouts (FLOWERS, ROSETTES: its builders model them); `models` builds the
other shapes. As in flora_props, the coordinates inside a builder are that
plant's shape, its model data.
"""
from __future__ import annotations

import math

# Flat colours. None may lie in prop_sets' key-edge range (cyan to teal: it
# would count as the blended edge of a glow face and lose its colour;
# flora_props checks it), and a green keeps a clear margin to it (a render
# shifts a tone by a step or two); the C+ look leans every green towards
# teal anyway.
FLAT = {
    # Stone.
    "felt": (150, 170, 140), "edelweiss": (238, 236, 224), "edel_heart": (236, 200, 90),
    "leek": (104, 150, 96), "leek_tip": (170, 74, 70), "leek_bloom": (220, 136, 160),
    "tussock": (132, 150, 104), "tussock_dry": (176, 160, 104), "heath": (74, 112, 72), "heath_bloom": (176, 98, 178),
    # Snow.
    "drop_leaf": (58, 120, 84), "drop": (240, 242, 236), "frost": (96, 176, 132), "frost_dark": (60, 136, 92),
    "rime": (214, 236, 246), "bark_dark": (74, 58, 60), "berry": (206, 52, 48), "straw": (186, 164, 112),
    "seed": (120, 88, 62),
    # Desert.
    "cactus": (98, 150, 88), "cactus_bloom": (232, 110, 150), "agave": (116, 156, 132), "agave_dark": (84, 128, 104),
    "thorn": (150, 118, 76), "succulent": (132, 160, 116), "desert_bloom": (232, 88, 52), "desert_heart": (246, 200, 80),
    # Ash.
    "char": (84, 60, 58), "ember": (240, 110, 40), "ember_heart": (252, 196, 80), "fire_stem": (78, 100, 72),
    "fireweed": (206, 72, 150), "fireweed_light": (232, 120, 180), "shroom_stem": (168, 160, 160),
    "shroom_cap": (62, 50, 58), "ash_rose": (156, 136, 176), "ash_rose_dark": (112, 96, 134),
}
# Kinds per biome, each a list of its models (the cacti are one kind in two
# models). User 2026-10-02: all kinds of a biome equally frequent, so a
# kind's scatter weight per turn is shared by its models.
KINDS = {
    "stone": [["alpine_flower"], ["houseleek"], ["mountain_grass"], ["dwarf_heath"]],
    "snow": [["snowdrop"], ["frost_fern"], ["winterberry"], ["seed_stalks"]],
    "desert": [["cactus_barrel", "cactus_column"], ["agave"], ["thorn_bush"], ["desert_flower"]],
    "ash": [["ember_bloom"], ["fireweed"], ["ember_mushrooms"], ["ash_rose"]],
}
KIND_WEIGHT = 2
# The glowing detail per biome (user 2026-10-02): the plant's faces in these
# colours keep their colour and glow with this strength (the magic blossoms
# glow with prop_sets.MAGIC_GLOW 0.4).
GLOW_FAINT = 0.15
GLOW_SOFT = 0.25
GLOW_EMBER = 0.5
GLOW = {"alpine_flower": (["edelweiss"], GLOW_FAINT), "frost_fern": (["rime"], GLOW_SOFT),
        "desert_flower": (["desert_bloom", "desert_heart"], GLOW_FAINT),
        "ember_bloom": (["ember", "ember_heart"], GLOW_EMBER), "ember_mushrooms": (["ember"], GLOW_EMBER)}
# What a biome lays on its plants (user 2026-10-02 on mockups, "Alle mit
# Auflage": the ruins' caps, snow, sand dust and ash dust; stone has none)
# and the share of their up faces it takes.
DUST = {"snow": ("snow", 0.5), "desert": ("sand", 0.6), "ash": ("ash", 0.6)}
# Blossoms that stay free of it (the glowing ones do anyway).
DUST_FREE = {"cactus_barrel": ["cactus_bloom"], "cactus_column": ["cactus_bloom"],
             "fireweed": ["fireweed", "fireweed_light"]}
# Obstacles like the round bushes (user 2026-10-02: only the cacti; every
# other plant is walked through); they stand still in the wind.
SOLID = ("cactus_barrel", "cactus_column")

# Flower clumps in flora_props.FLOWERS' layout plus the colour of stems and
# leaves: petal, heart, stems, height (m), clump radius, blossom radius,
# blossoms per stem, stem colour.
FLOWERS = {
    "alpine_flower": ("edelweiss", "edel_heart", 5, 0.42, 0.27, 0.065, 1, "felt"),
    "ember_bloom": ("ember", "ember_heart", 3, 0.48, 0.2, 0.085, 1, "char"),
}
# Rosettes in flora_props.PLANTS' layout plus every blade's tip in a colour
# of its own (colour, segments of the blade's flora_props.BLADE_SEGMENTS;
# None: none).
ROSETTES = {
    "mountain_grass": (14, 0.6, 0.1, 3.4, 3.6, 0.0, ("tussock", "tussock_dry"), None),
    "frost_fern": (9, 0.8, 0.26, 2.3, 2.8, 0.4, ("frost", "frost_dark"), ("rime", 1)),
    "agave": (8, 0.6, 0.15, 1.9, 0.6, 0.0, ("agave", "agave_dark"), None),
}
# A model's depth (along the view) is this share of its width: clumps and
# twigs spread more across than towards the camera.
DEPTH_SHARE = 0.7
# Houseleek: rosettes (x, y, radius in m), each a dome of leaves with red
# tips; the one at LEEK_STALK sends up a flower stalk.
LEEKS = [(-0.24, 0.04, 0.15), (0.05, -0.1, 0.19), (0.3, 0.06, 0.13), (0.03, 0.2, 0.14)]
LEEK_STALK = 1
LEEK_STALK_M = 0.42
# Dwarf heath: leaf clumps (x, y, radius), blossoms on a clump of
# HEATH_BLOOM_RADIUS (more on a larger one).
HEATH = [(-0.2, 0.02, 0.15), (0.03, -0.06, 0.17), (0.22, 0.05, 0.13), (0.05, 0.16, 0.14), (-0.08, -0.17, 0.11)]
HEATH_BLOOMS = 5
HEATH_BLOOM_RADIUS = 0.15
# Snowdrops: stems, height, clump radius.
SNOWDROP = (5, 0.64, 0.3)
# Twig shrubs: main limbs, their height, lean (run per rise), radius, how
# deep they fork, colour. A fork sends two twigs off a limb (share along it,
# turn in radians), each TWIG_SHRINK as long, TWIG_TAPER as thick and
# leaning TWIG_SPREAD more.
WINTERBERRY = (5, (0.55, 0.8), (0.25, 0.5), 0.04, 1, "bark_dark")
THORN_BUSH = (6, (0.36, 0.46), (0.5, 0.9), 0.042, 2, "thorn")
TWIG_FORKS = ((0.45, 0.9), (0.7, -0.8))
TWIG_SHRINK = 0.6
TWIG_TAPER = 0.85
TWIG_SPREAD = 0.3
BERRIES = 2
# Seed stalks: (x, y, lean of the top in m, height); the seed head's profile.
SEED_STALKS = [(-0.26, 0.03, -0.07, 0.6), (-0.07, -0.06, 0.02, 0.8), (0.12, 0.06, 0.07, 0.68), (0.3, -0.02, 0.12, 0.5)]
SEED_HEAD = [(0.0, -0.01), (0.06, 0.05), (0.07, 0.13), (0.05, 0.21), (0.0, 0.25)]
# Cacti: bodies (x, y, radius, height, blossom on top); a column's arm
# (height it leaves the trunk at, reach, radius, its own height).
CACTI = {
    "cactus_barrel": [(-0.2, 0.04, 0.17, 0.36, False), (0.12, -0.08, 0.21, 0.46, True), (0.3, 0.14, 0.13, 0.26, False)],
    "cactus_column": [(0.0, 0.0, 0.13, 0.88, True), (-0.26, -0.1, 0.11, 0.22, False)],
}
CACTUS_SIDES = 12
CACTUS_RIBS = 0.2
COLUMN_ARM = (0.4, 0.27, 0.075, 0.3)
# Desert flower: blossoms (x, y, height).
DESERT_BLOOMS = [(-0.14, 0.02, 0.34), (0.06, -0.06, 0.42), (0.18, 0.09, 0.3)]
# Fireweed: stems (x, y, height), blossom beads per spike.
FIREWEED = [(-0.12, 0.03, 0.7), (0.02, -0.05, 0.8), (0.14, 0.06, 0.62), (0.0, 0.12, 0.55)]
SPIKE_BEADS = 5
# Ember mushrooms: (x, y, stem height, cap radius).
SHROOMS = [(-0.3, 0.06, 0.16, 0.12), (0.04, -0.05, 0.36, 0.15), (0.36, 0.1, 0.1, 0.09)]
SHROOM_SIDES = 10
# Ash rose: rings of blades from the outside in (count, length, width,
# start slope, bend, colour).
ASH_ROSE = [(9, 0.32, 0.18, 1.5, 0.9, "ash_rose"), (7, 0.26, 0.15, 2.6, 1.0, "ash_rose_dark"),
            (5, 0.18, 0.11, 3.8, 1.2, "ash_rose")]


def props(base: dict) -> dict:
    """The prop table rows (prop_sets.py) of every plant here; `base` is
    flora_props' plant row."""
    table = {}
    for biome, kinds in KINDS.items():
        for kind in kinds:
            if KIND_WEIGHT % len(kind):
                raise SystemExit(f"{biome}: KIND_WEIGHT {KIND_WEIGHT} cannot be shared by {len(kind)} models")
            for name in kind:
                spec, weight = dict(base), KIND_WEIGHT // len(kind)
                if name in GLOW:
                    colours, strength = GLOW[name]
                    spec["glow"] = {"colours": [FLAT[c] for c in colours], "strength": strength}
                if biome in DUST:
                    cap, share = DUST[biome]
                    spec.update({"caps": [cap], "cap_weights": {cap: weight}, "dusted": True, "cap_share": share,
                                 "dust_free": [FLAT[c] for c in DUST_FREE.get(name, [])]})
                else:
                    spec["biomes"] = {biome: weight}
                if name in SOLID:
                    # Without a footprint entry the build measures the body.
                    del spec["footprint"]
                    spec["wind"] = 0.0
                table[name] = spec
    return table


def models(kit, objects: list, fold: float) -> None:
    """Blender side: the plants no builder of flora_props covers; `fold` is
    its leaves' midrib fold."""
    from model_kit import Piece, blade, blob, lathe, limb, rng

    def stick(p, mat: str, start, end, radius: float, end_radius: float | None = None, sides: int = 4) -> None:
        """A straight twig or stalk: model_kit's limb through two points,
        smooth; its ring's spin comes from the piece's name, so the plant's
        own random sequence stays as it is."""
        ends = [radius, radius if end_radius is None else end_radius]
        p.add(limb([start, end], ends, rng(p.name, "limb"), sides, 0.0), mat)

    def whorl(p, rnd, at, count: int, length: float, width: float, rise: float, droop: float, mat: str,
              turn: float = 0.0) -> None:
        """A ring of blades round `at`."""
        for i in range(count):
            yaw = turn + math.tau * i / count + rnd.uniform(-0.2, 0.2)
            p.add(blade(at, yaw, length * rnd.uniform(0.85, 1.1), width, rise + rnd.uniform(-0.2, 0.2), droop, 4,
                        fold=fold), mat)

    def twigs(p, rnd, start, yaw: float, height: float, lean: float, radius: float, mat: str, forks: int) -> list:
        """A limb from `start` and, `forks` deep, the twigs off it; returns
        every end."""
        end = (start[0] + math.cos(yaw) * lean * height, start[1] + math.sin(yaw) * lean * height * DEPTH_SHARE,
               start[2] + height)
        stick(p, mat, start, end, radius, radius * TWIG_TAPER)
        ends = [end]
        if forks:
            for share, turn in TWIG_FORKS:
                at = tuple(a + (b - a) * share for a, b in zip(start, end))
                ends += twigs(p, rnd, at, yaw + turn + rnd.uniform(-0.3, 0.3), height * TWIG_SHRINK, lean + TWIG_SPREAD,
                              radius * TWIG_TAPER, mat, forks - 1)
        return ends

    def shrub(p, rnd, spec: tuple) -> list:
        limbs, height, lean, radius, forks, mat = spec
        ends = []
        for i in range(limbs):
            yaw = math.tau * i / limbs + rnd.uniform(-0.3, 0.3)
            start = (math.cos(yaw) * radius, math.sin(yaw) * radius, 0.0)
            ends += twigs(p, rnd, start, yaw, rnd.uniform(*height), rnd.uniform(*lean), radius, mat, forks)
        return ends

    def cactus(p, rnd, at, radius: float, height: float, bloom: bool) -> None:
        # The body meets the ground at its full width (the seat rule: a
        # narrower foot would leave the sprite's bottom contour hanging).
        profile = [(radius, 0.0), (radius, height * 0.65), (radius * 0.78, height * 0.88), (radius * 0.4, height * 0.98),
                   (0.0, height)]
        p.add(lathe(at, profile, CACTUS_SIDES, CACTUS_RIBS, rnd.uniform(0.0, math.pi)), "cactus")
        if bloom:
            p.add(blob((at[0], at[1] - radius * 0.2, at[2] + height), 0.075, rnd, 0.1, (1.0, 1.0, 0.7), 1),
                  "cactus_bloom")

    def houseleek(p, rnd) -> None:
        for x, y, r in LEEKS:
            p.add(blob((x, y, r * 0.6), r * 0.8, rnd, 0.05, (1.0, 1.0, 0.8), 1), "leek")
            whorl(p, rnd, (x, y, r * 0.3), 7, r * 1.1, r * 0.8, 1.0, 1.2, "leek")
            whorl(p, rnd, (x, y, r * 0.9), 5, r * 0.6, r * 0.6, 1.6, 1.6, "leek_tip", 0.4)
            p.add(blob((x, y, r * 1.15), r * 0.35, rnd, 0.0, (1.0, 1.0, 0.8), 1), "leek_tip")
        x, y, r = LEEKS[LEEK_STALK]
        p.prism(x, y, 0.035, r, LEEK_STALK_M, 5, "leek_tip")
        for k in (-1, 0, 1):
            p.add(blob((x + k * 0.06, y, LEEK_STALK_M + 0.03 * (k == 0)), 0.06, rnd, 0.1, (1.0, 1.0, 0.8), 1),
                  "leek_bloom")

    def dwarf_heath(p, rnd) -> None:
        for x, y, r in HEATH:
            mid = r * 0.7
            p.add(blob((x, y, mid), r, rnd, 0.18, (1.0, 1.0, 0.75), 2), "heath")
            for _ in range(round(HEATH_BLOOMS * r / HEATH_BLOOM_RADIUS)):
                yaw, lift = rnd.uniform(0.0, math.tau), rnd.uniform(0.2, 1.0)
                flat = math.sqrt(1.0 - lift * lift)
                p.add(blob((x + math.cos(yaw) * flat * r, y + math.sin(yaw) * flat * r, mid + lift * r * 0.75),
                           rnd.uniform(0.035, 0.05), rnd, 0.0, (1.0, 1.0, 1.0), 1), "heath_bloom")

    def snowdrop(p, rnd) -> None:
        stems, height, spread = SNOWDROP
        for i in range(stems):
            yaw = math.tau * i / stems + rnd.uniform(-0.3, 0.3)
            reach = spread * rnd.uniform(0.4, 1.0)
            x, y = math.cos(yaw) * reach, math.sin(yaw) * reach * DEPTH_SHARE
            top = height * rnd.uniform(0.7, 1.0)
            nod = 0.09 if i % 2 else -0.09
            stick(p, "drop_leaf", (x, y, 0.0), (x, y, top), 0.024)
            stick(p, "drop_leaf", (x, y, top), (x + nod, y - 0.03, top - 0.02), 0.02)
            p.add(blob((x + nod * 1.2, y - 0.04, top - 0.09), 0.08, rnd, 0.05, (0.85, 0.85, 1.25), 1), "drop")
            for k in range(2):
                p.add(blade((x, y, 0.02), yaw + math.pi * k + rnd.uniform(-0.5, 0.5), rnd.uniform(0.16, 0.2), 0.06,
                            3.0, 2.2, 4, fold=fold), "drop_leaf")

    def winterberry(p, rnd) -> None:
        for end in shrub(p, rnd, WINTERBERRY):
            for _ in range(BERRIES):
                at = (end[0] + rnd.uniform(-0.05, 0.05), end[1] + rnd.uniform(-0.05, 0.05), end[2] - rnd.uniform(0.0, 0.1))
                p.add(blob(at, 0.045, rnd, 0.0, (1.0, 1.0, 1.0), 1), "berry")

    def thorn_bush(p, rnd) -> None:
        shrub(p, rnd, THORN_BUSH)

    def seed_stalks(p, rnd) -> None:
        for x, y, lean, height in SEED_STALKS:
            top = (x + lean, y, height)
            stick(p, "straw", (x, y, 0.0), top, 0.03, 0.024)
            p.add(lathe(top, SEED_HEAD, 6), "seed")
            p.add(blob((top[0], top[1], top[2] + SEED_HEAD[-1][1] - 0.01), 0.04, rnd, 0.1, (1.0, 1.0, 0.7), 1), "rime")
        whorl(p, rnd, (0.0, 0.0, 0.02), 4, 0.3, 0.06, 1.4, 3.2, "straw")

    def cacti(p, rnd, bodies: list, arm: bool) -> None:
        for x, y, radius, height, bloom in bodies:
            cactus(p, rnd, (x, y, 0.0), radius, height, bloom)
        if arm:
            x, y, _, _, _ = bodies[0]
            leaves, reach, radius, height = COLUMN_ARM
            stick(p, "cactus", (x, y, leaves), (x + reach, y, leaves + 0.02), radius, sides=8)
            cactus(p, rnd, (x + reach, y, leaves - 0.03), radius, height, False)

    def desert_flower(p, rnd) -> None:
        whorl(p, rnd, (0.0, 0.0, 0.03), 8, 0.3, 0.16, 1.4, 1.0, "succulent")
        whorl(p, rnd, (0.0, 0.0, 0.06), 5, 0.2, 0.12, 2.4, 1.2, "succulent", 0.4)
        for x, y, height in DESERT_BLOOMS:
            stick(p, "succulent", (x * 0.3, y * 0.3, 0.05), (x, y, height), 0.026)
            p.add(blob((x, y, height + 0.03), 0.085, rnd, 0.1, (1.0, 1.0, 0.7), 1), "desert_bloom")
            p.add(blob((x, y - 0.045, height + 0.055), 0.035, rnd, 0.0, (1.0, 1.0, 0.8), 1), "desert_heart")

    def fireweed(p, rnd) -> None:
        for x, y, height in FIREWEED:
            lean = rnd.uniform(-0.06, 0.06)
            stick(p, "fire_stem", (x, y, 0.0), (x + lean, y, height), 0.022, 0.016)
            for k in range(SPIKE_BEADS):
                t = k / (SPIKE_BEADS - 1)
                share = 0.58 + 0.42 * t
                p.add(blob((x + lean * share + rnd.uniform(-0.015, 0.015), y - 0.01, height * share), 0.06 * (1.0 - 0.6 * t),
                           rnd, 0.15, (1.0, 1.0, 1.1), 1), ("fireweed", "fireweed_light")[k % 2])
            for k in range(4):
                share = 0.12 + 0.12 * k
                p.add(blade((x + lean * share, y, height * share), rnd.uniform(0.0, math.tau), 0.2, 0.06, 0.6, 1.6, 3,
                            fold=fold), "fire_stem")

    def ember_mushrooms(p, rnd) -> None:
        for x, y, height, radius in SHROOMS:
            p.prism(x, y, radius * 0.3, 0.0, height, 6, "shroom_stem")
            # The glowing gills show as a rim under the dark cap.
            p.add(lathe((x, y, height - 0.03), [(radius * 0.5, 0.0), (radius, 0.005), (radius, 0.06),
                                                (radius * 0.5, 0.065)], SHROOM_SIDES), "ember")
            p.add(lathe((x, y, height + 0.03), [(radius * 0.96, 0.0), (radius * 0.9, radius * 0.4),
                                                (radius * 0.55, radius * 0.75), (0.0, radius * 0.9)], SHROOM_SIDES),
                  "shroom_cap")

    def ash_rose(p, rnd) -> None:
        for ring, (count, length, width, rise, droop, mat) in enumerate(ASH_ROSE):
            whorl(p, rnd, (0.0, 0.0, 0.02 + 0.015 * ring), count, length, width, rise, droop, mat, 0.4 * ring)
        p.add(blob((0.0, 0.0, 0.14), 0.06, rnd, 0.0, (1.0, 1.0, 0.8), 1), "ash_rose_dark")

    builders = {"houseleek": houseleek, "dwarf_heath": dwarf_heath, "snowdrop": snowdrop, "winterberry": winterberry,
                "seed_stalks": seed_stalks, "thorn_bush": thorn_bush, "desert_flower": desert_flower,
                "fireweed": fireweed, "ember_mushrooms": ember_mushrooms, "ash_rose": ash_rose,
                **{name: (lambda p, rnd, name=name: cacti(p, rnd, CACTI[name], name == "cactus_column"))
                   for name in CACTI}}
    for name, builder in builders.items():
        p = Piece(kit, f"flora_{name}")
        builder(p, rng(name))
        objects.append(p.finish())
