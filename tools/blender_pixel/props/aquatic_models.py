"""The water plants' models (Blender side of `aquatic_props.py`) at real
metric size from `model_kit.py`, after the user's references of 2026-10-08
(`art/references/inspo/props_rocks_foliage/2026-10-08_*.jpg`; shapes only,
nothing traced): the small pixel plants give the bank plants (reed stalks,
head spikes, blossom spikes, broad leaves), the shrub sheet gives the
plants under water (finger tubes, forked branches, stems with caps, bells
on stalks, long fronds). The flora set builds its ember shrub and bell
shrub from `finger_coral` and `bell_anemone` (other colours).

Three habitats, each with its own zero level: a bank plant stands on the
bed of shallow water or on the wet bank (z = 0: the ground), a floating
plant lies on the water (z = 0: the surface), a submerged plant stands on
the bed and stays under the surface (z = 0: the bed). Every model stands on
its pivot (0, 0), front towards -y. Submerged plants lean with the flow
towards CURRENT. The constants are a plant's dimensions; the coordinates
inside a builder are that one plant's shape (its model data).
"""
from __future__ import annotations

import math
import random
from typing import Callable

import bmesh
from mathutils import Vector

import model_kit as mk
import prop_sets
import tree_models

# A clump's spread along the view is this share of its width.
DEPTH_SHARE = 0.7
LEAF_FOLD = 0.5
STALK = 0.024             # a stalk's radius (m): one sprite pixel wide
BLADE_SEGMENTS = 6
CURRENT = 0.0             # the yaw submerged plants lean towards
# Winter stands at frozen water (user 2026-10-08: frosted stalks): dry blades
# in these two colours, their last RIME_SEGMENTS segments in rime, a cap of
# snow (radius, m) on a cattail's head. Their ids end in FROST.
FROST = "_frost"
FROST_MATS = ("frost_blade", "frost_blade_dark")
RIME_SEGMENTS = 2
SNOW_CAP = 0.055

# Cattail: leaf blades (count, length, spread) and stalks (x, y, height of
# the head's foot, lean of the top); the head's profile and its spike.
CATTAIL_BLADES = (9, (0.95, 1.45), 0.2)
CATTAIL_STALKS = [(-0.12, 0.02, 1.25, -0.05), (0.03, -0.04, 1.5, 0.03), (0.16, 0.05, 1.1, 0.09)]
CATTAIL_HEAD = [(0.0, 0.0), (0.05, 0.02), (0.055, 0.1), (0.05, 0.2), (0.0, 0.22)]
CATTAIL_SPIKE = 0.14
# Reed: a tuft of long blades (count, length, spread) and stalks (x, y,
# height) whose tops lean REED_LEAN the same way, each under a nodding plume
# (radius, squash, tilt in radians).
REED_BLADES = (11, (1.1, 1.6), 0.24)
REED_STALKS = [(-0.2, 0.03, 1.75), (-0.04, -0.05, 2.0), (0.12, 0.05, 1.6), (0.24, -0.02, 1.85)]
REED_LEAN = 0.14
REED_PLUME = (0.075, (0.75, 0.75, 2.3), 0.6)
# Rush: stiff round stalks (count, length, width), every RUSH_SEED_EVERY-th
# with a seed tuft.
RUSH = (18, (0.5, 0.78), 0.05)
RUSH_SPREAD = 0.12
RUSH_SEED_EVERY = 3
# Loosestrife: stems (x, y, height); the upper SPIKE_SHARE of a stem blooms
# in SPIKE_BEADS beads.
LOOSESTRIFE = [(-0.2, 0.03, 0.95), (-0.06, -0.06, 1.15), (0.1, 0.05, 1.0), (0.22, -0.02, 0.8), (0.0, 0.13, 0.7)]
SPIKE_SHARE = 0.5
SPIKE_BEADS = 7
# Water iris: sword leaves (count, length, spread), blossoms (x, y, height).
IRIS_LEAVES = (8, (0.6, 0.95), 0.14)
IRIS_BLOOMS = [(-0.08, 0.0, 0.82), (0.1, -0.04, 0.95)]
# Arrowhead: leaves (x, y, height of the leaf's foot), the blossom stalk.
ARROW_LEAVES = [(-0.3, 0.03, 0.4), (-0.06, -0.12, 0.62), (0.26, 0.02, 0.48), (0.04, 0.16, 0.3)]
ARROW_BLOOM = (0.05, 0.02, 0.8)

# Floating leaves: a disc of PAD_SIDES with a notch (radians) to its middle,
# its top PAD_LIFT over the water; leaves lying over each other rise by
# PAD_STACK each.
PAD_SIDES = 10
PAD_NOTCH = 0.5
PAD_ROUGH = 0.06
PAD_LIFT = 0.012
PAD_STACK = 0.002
# Water lilies: pads (x, y, radius), blossoms (x, y, petal colour; None: a bud).
LILIES = {
    "lily_pads_a": ([(-0.34, 0.06, 0.26), (0.08, -0.14, 0.3), (0.42, 0.1, 0.22), (0.02, 0.26, 0.2), (-0.2, -0.3, 0.16)],
                    [(0.1, 0.08, "lily_pink")]),
    "lily_pads_b": ([(-0.26, -0.04, 0.28), (0.2, 0.1, 0.24), (0.14, -0.26, 0.18)],
                    [(-0.04, 0.12, "lily_white"), (0.38, -0.12, None)]),
}
# Lotus: the raised leaf's profile (a shallow bowl: its underside from the
# middle out to the rim, then its top back in), its stalk's top and tilt.
LOTUS_LEAF = [(0.0, 0.0), (0.3, 0.02), (0.36, 0.09), (0.33, 0.085), (0.2, 0.045), (0.0, 0.06)]
LOTUS_LEAF_AT = (-0.16, 0.08, 0.34)
LOTUS_TILT = (-0.6, 0.25)
LOTUS_BLOOM_AT = (0.16, -0.04, 0.5)
# Duckweed: mats (x, y, radius) of small leaves (count per mat, leaf radius).
DUCKWEED_MATS = [(-0.3, 0.02, 0.26), (0.12, -0.1, 0.32), (0.4, 0.12, 0.2)]
DUCKWEED_LEAVES = (16, (0.06, 0.1))

# Seagrass: ribbons (count, length, spread); the low variant's share of it.
SEAGRASS = (14, (0.45, 0.95), 0.24)
SEAGRASS_LOW = 0.55
# Pondweed: stems (x, y, height) swaying PONDWEED_SWAY, a leaf pair every
# PONDWEED_LEAF_EVERY metres.
PONDWEED = [(-0.18, 0.03, 1.05), (0.02, -0.06, 1.35), (0.22, 0.04, 0.8)]
PONDWEED_SWAY = 0.14
PONDWEED_LEAF_EVERY = 0.27
PONDWEED_LEAF = (0.27, 0.14)
# Kelp: stipes (x, y, height, side of the first bend) swaying KELP_SWAY,
# their radii from foot to tip, a frond with its float every KELP_FROND_EVERY.
KELP = [(-0.22, 0.03, 2.5, 1.0), (0.05, -0.05, 2.0, -1.0), (0.26, 0.06, 1.5, 1.0)]
KELP_SWAY = 0.2
KELP_RADII = [0.035, 0.032, 0.028, 0.024, 0.018]
KELP_FROND_EVERY = 0.24
KELP_TURN = 2.4           # a frond's turn from the one below (radians)
KELP_LOW = 0.6            # the low variant's share of the stipes' height
# Finger coral: tubes (count, height, foot spread), their radii from foot to
# tip, how far a tube swings out before it turns up.
FINGERS = (15, (0.4, 0.9), 0.17)
FINGER_RADII = [0.04, 0.04, 0.037, 0.034]
FINGER_BULGE = 0.24
FINGER_TIP = 1.5          # a tip's radius, in tube radii
# Antler coral: main limbs (count, length, radius, forks).
ANTLER = (5, (0.34, 0.5), 0.05, 2)
# Cap coral: stems (x, y, height, cap radius); a cap's profile for radius 1.
CAP_STEMS = [(-0.26, 0.03, 0.5, 0.17), (-0.05, -0.08, 0.85, 0.2), (0.16, 0.06, 0.62, 0.16), (0.3, -0.04, 0.34, 0.13),
             (0.02, 0.14, 0.4, 0.12)]
CAP_PROFILE = [(0.15, 0.0), (0.95, 0.12), (1.0, 0.3), (0.4, 0.42), (0.0, 0.42)]
# Bell anemone: stalks (x, y, height, lean yaw, lean in radians); the bell's
# profile and its mouth (a shallow cone inside the rim).
BELLS = [(-0.24, 0.02, 0.5, 2.9, 0.5), (-0.08, -0.08, 0.8, 4.2, 0.25), (0.1, 0.06, 0.66, 0.6, 0.35),
         (0.26, -0.03, 0.42, 0.1, 0.55), (0.02, 0.14, 0.34, 1.6, 0.45)]
BELL_PROFILE = [(0.03, 0.0), (0.045, 0.08), (0.08, 0.16), (0.11, 0.2)]
BELL_MOUTH = [(0.0, 0.14), (0.095, 0.202)]
BELL_SIDES = 8


def ring_spot(rnd: random.Random, i: int, count: int, spread: float, inner: float = 0.4) -> tuple[float, float, float]:
    """Spot `i` of `count` round the pivot: (x, y, yaw outward)."""
    yaw = math.tau * i / count + rnd.uniform(-0.3, 0.3)
    reach = spread * rnd.uniform(inner, 1.0)
    return math.cos(yaw) * reach, math.sin(yaw) * reach * DEPTH_SHARE, yaw


def pad(centre: tuple, radius: float, rnd: random.Random, notch_yaw: float, sides: int = PAD_SIDES,
        notch: float = PAD_NOTCH) -> bmesh.types.BMesh:
    """A floating leaf: a flat disc, its face up, with a notch to its middle."""
    bm = bmesh.new()
    middle = bm.verts.new(centre)
    rim = []
    for i in range(sides + 1):
        angle = notch_yaw + notch / 2 + (math.tau - notch) * i / sides
        reach = radius * (1.0 + rnd.uniform(-PAD_ROUGH, PAD_ROUGH))
        rim.append(bm.verts.new((centre[0] + reach * math.cos(angle), centre[1] + reach * math.sin(angle), centre[2])))
    for a, b in zip(rim, rim[1:]):
        bm.faces.new((middle, a, b))
    return bm


def blossom(piece: mk.Piece, rnd: random.Random, at: tuple, size: float, petal: str, inner: str, heart: str) -> None:
    """An open cup of two petal rings round a heart (water lily, lotus);
    a closed cup under the petals keeps the leaf below from showing between
    them."""
    cup = [(0.0, 0.0), (size * 0.7, size * 0.25), (size * 0.55, size * 0.5), (0.0, size * 0.45)]
    piece.add(mk.lathe(at, cup, 8), petal)
    mk.whorl(piece, rnd, at, 7, size, size * 0.62, 0.5, -1.2, petal, 0.0, LEAF_FOLD)
    mk.whorl(piece, rnd, (at[0], at[1], at[2] + size * 0.1), 5, size * 0.75, size * 0.55, 1.7, -1.0, inner, 0.4, LEAF_FOLD)
    piece.add(mk.blob((at[0], at[1], at[2] + size * 0.4), size * 0.28, rnd, 0.0, (1.0, 1.0, 0.8), 1), heart)


def leaf(piece: mk.Piece, part: bmesh.types.BMesh, mat: str, frost: bool) -> None:
    """Adds a blade; frosted, its last RIME_SEGMENTS in rime."""
    if frost:
        piece.add(mk.split_end(part, 2 * RIME_SEGMENTS), "rime")
    piece.add(part, mat)


def cattail(piece: mk.Piece, rnd: random.Random, frost: bool = False) -> None:
    """`frost`: its winter stand at frozen water (dry blades, rime, snow on the heads)."""
    count, length, spread = CATTAIL_BLADES
    mats = FROST_MATS if frost else ("reed", "reed_dark")
    for i in range(count):
        x, y, yaw = ring_spot(rnd, i, count, spread)
        leaf(piece, mk.blade((x, y, 0.0), yaw, rnd.uniform(*length), 0.075, 7.0, 3.0, BLADE_SEGMENTS, fold=LEAF_FOLD),
             mats[i % 2], frost)
    for x, y, height, lean in CATTAIL_STALKS:
        top = (x + lean, y, height)
        tip = height + CATTAIL_HEAD[-1][1]
        mk.stick(piece, mats[1], (x, y, 0.0), top, STALK)
        piece.add(mk.lathe(top, CATTAIL_HEAD, 6), "cattail")
        mk.stick(piece, "rime" if frost else "cattail_tip", (top[0], top[1], tip), (top[0], top[1], tip + CATTAIL_SPIKE),
                 STALK * 0.6)
        if frost:
            piece.add(mk.blob((top[0], top[1], tip), SNOW_CAP, rnd, 0.1, (1.0, 1.0, 0.7), 1), "rime")


def reed(piece: mk.Piece, rnd: random.Random, frost: bool = False) -> None:
    """`frost`: its winter stand at frozen water (dry blades, rime, frosted plumes)."""
    count, length, spread = REED_BLADES
    radius, squash, nod = REED_PLUME
    mats = FROST_MATS if frost else ("reed_leaf", "reed_leaf_dark")
    plumes = ("plume_light", "rime") if frost else ("plume", "plume_light")
    for i in range(count):
        x, y, yaw = ring_spot(rnd, i, count, spread)
        leaf(piece, mk.blade((x, y, 0.0), yaw, rnd.uniform(*length), 0.065, 6.0, 3.4, BLADE_SEGMENTS, fold=LEAF_FOLD),
             mats[i % 2], frost)
    for k, (x, y, height) in enumerate(REED_STALKS):
        top = (x + REED_LEAN * height, y, height)
        mk.stick(piece, "straw", (x, y, 0.0), top, STALK, STALK * 0.8)
        at = (top[0] + radius, top[1], top[2] + radius * squash[2] * 0.5)
        piece.add(mk.tilt(mk.blob(at, radius, rnd, 0.2, squash, 1), top, 0.0, nod), plumes[k % 2])


def rush(piece: mk.Piece, rnd: random.Random, frost: bool = False) -> None:
    """`frost`: its winter stand at frozen water (dry stalks, rime, snow on the seed tufts)."""
    count, length, width = RUSH
    mats = FROST_MATS if frost else ("rush", "rush_dark")
    for i in range(count):
        x, y, yaw = ring_spot(rnd, i, count, RUSH_SPREAD)
        reach = rnd.uniform(*length)
        leaf(piece, mk.blade((x, y, 0.0), yaw, reach, width, 6.0, 2.0, BLADE_SEGMENTS, taper=0.5), mats[i % 2], frost)
        if i % RUSH_SEED_EVERY == 0:
            top = (x + math.cos(yaw) * 0.1, y + math.sin(yaw) * 0.1 * DEPTH_SHARE, reach * 0.9)
            mk.stick(piece, mats[1], (x, y, 0.0), top, STALK * 0.8)
            piece.add(mk.blob(top, 0.042, rnd, 0.2, (1.0, 1.0, 0.8), 1), "rime" if frost else "rush_seed")


def loosestrife(piece: mk.Piece, rnd: random.Random) -> None:
    for x, y, height in LOOSESTRIFE:
        lean = rnd.uniform(-0.07, 0.07)
        mk.stick(piece, "stem", (x, y, 0.0), (x + lean, y, height), STALK, STALK * 0.7)
        for k in range(SPIKE_BEADS):
            t = k / (SPIKE_BEADS - 1)
            share = 1.0 - SPIKE_SHARE + SPIKE_SHARE * t
            piece.add(mk.blob((x + lean * share + rnd.uniform(-0.015, 0.015), y - 0.01, height * share),
                              0.065 * (1.0 - 0.6 * t), rnd, 0.15, (1.0, 1.0, 1.1), 1),
                      ("loosestrife", "loosestrife_light")[k % 2])
        for k in range(4):
            share = 0.1 + 0.1 * k
            piece.add(mk.blade((x + lean * share, y, height * share), rnd.uniform(0.0, math.tau), 0.22, 0.07, 0.7, 1.6, 3,
                               fold=LEAF_FOLD), "leaf")


def water_iris(piece: mk.Piece, rnd: random.Random) -> None:
    count, length, spread = IRIS_LEAVES
    for i in range(count):
        x, y, yaw = ring_spot(rnd, i, count, spread)
        piece.add(mk.blade((x, y, 0.0), yaw, rnd.uniform(*length), 0.1, 6.0, 2.5, BLADE_SEGMENTS, fold=LEAF_FOLD),
                  ("iris_leaf", "iris_leaf_dark")[i % 2])
    for x, y, height in IRIS_BLOOMS:
        mk.stick(piece, "iris_leaf_dark", (x * 0.3, y * 0.3, 0.0), (x, y, height), STALK)
        # Three falls hanging out of the blossom, the standards above them.
        mk.whorl(piece, rnd, (x, y, height), 3, 0.14, 0.11, 0.6, 3.0, "iris_bloom", rnd.uniform(0.0, math.tau), LEAF_FOLD)
        piece.add(mk.blob((x, y, height + 0.06), 0.06, rnd, 0.1, (1.0, 1.0, 1.25), 1), "iris_bloom")
        piece.add(mk.blob((x, y - 0.045, height + 0.01), 0.03, rnd, 0.0, (1.0, 1.0, 0.8), 1), "iris_heart")


def arrowhead(piece: mk.Piece, rnd: random.Random) -> None:
    for x, y, height in ARROW_LEAVES:
        yaw = math.atan2(y, x) + rnd.uniform(-0.3, 0.3)
        top = (x, y, height)
        mk.stick(piece, "stem", (x * 0.25, y * 0.25, 0.0), top, STALK)
        piece.add(mk.blade(top, yaw, 0.36, 0.26, 0.5, 1.4, 4, taper=0.05, fold=LEAF_FOLD), "arrow_leaf")
        for side in (-1.0, 1.0):
            # The leaf's two barbs point back past the stalk.
            piece.add(mk.blade(top, yaw + math.pi + side * 0.5, 0.2, 0.12, 0.2, 1.0, 3, taper=0.05, fold=LEAF_FOLD),
                      "arrow_leaf_dark")
    x, y, height = ARROW_BLOOM
    mk.stick(piece, "stem", (0.0, 0.0, 0.0), (x, y, height), STALK)
    for k in range(3):
        z, side = height - 0.15 * k, (k % 2 * 2 - 1) * 0.07
        piece.add(mk.blob((x + side, y - 0.02, z), 0.07, rnd, 0.1, (1.0, 1.0, 0.7), 1), "arrow_bloom")
        piece.add(mk.blob((x + side, y - 0.06, z + 0.01), 0.026, rnd, 0.0, (1.0, 1.0, 0.8), 1), "arrow_heart")


def lily_pads(piece: mk.Piece, rnd: random.Random, pads: list, blooms: list) -> None:
    for i, (x, y, radius) in enumerate(pads):
        piece.add(pad((x, y, PAD_LIFT + PAD_STACK * i), radius, rnd, rnd.uniform(0.0, math.tau)), ("pad", "pad_dark")[i % 2])
    for x, y, petal in blooms:
        if petal:
            blossom(piece, rnd, (x, y, PAD_LIFT * 2), 0.15, petal, petal, "lily_heart")
        else:
            piece.add(mk.blob((x, y, 0.05), 0.045, rnd, 0.0, (0.8, 0.8, 1.4), 1), "lily_pink")


def lotus(piece: mk.Piece, rnd: random.Random) -> None:
    mk.stick(piece, "lotus_stem", (-0.1, 0.05, 0.0), LOTUS_LEAF_AT, STALK)
    piece.add(mk.tilt(mk.lathe(LOTUS_LEAF_AT, LOTUS_LEAF, 10), LOTUS_LEAF_AT, *LOTUS_TILT), "lotus_leaf")
    piece.add(pad((0.3, -0.12, PAD_LIFT), 0.24, rnd, 1.0), "pad")
    piece.add(pad((0.18, 0.3, PAD_LIFT + PAD_STACK), 0.18, rnd, 4.0), "pad_dark")
    mk.stick(piece, "lotus_stem", (0.12, -0.02, 0.0), LOTUS_BLOOM_AT, STALK)
    blossom(piece, rnd, LOTUS_BLOOM_AT, 0.19, "lotus_bloom", "lotus_bloom_light", "lily_heart")


def duckweed(piece: mk.Piece, rnd: random.Random) -> None:
    count, size = DUCKWEED_LEAVES
    for x, y, reach in DUCKWEED_MATS:
        for i in range(count):
            yaw, out = rnd.uniform(0.0, math.tau), reach * math.sqrt(rnd.random())
            at = (x + math.cos(yaw) * out, y + math.sin(yaw) * out * DEPTH_SHARE, PAD_LIFT + PAD_STACK * i)
            piece.add(pad(at, rnd.uniform(*size), rnd, 0.0, 6, 0.0), ("duckweed", "duckweed_dark")[i % 2])


def seagrass(piece: mk.Piece, rnd: random.Random, share: float = 1.0) -> None:
    """Ribbons leaning with the flow; `share` of the full length (a low meadow)."""
    count, length, spread = SEAGRASS
    for i in range(count):
        x, y, _ = ring_spot(rnd, i, count, spread, 0.2)
        piece.add(mk.blade((x, y, 0.0), CURRENT + rnd.uniform(-0.9, 0.9), rnd.uniform(*length) * share, 0.07, 5.0, 3.6,
                           BLADE_SEGMENTS, taper=0.45, face=rnd.uniform(0.0, math.pi)),
                  ("seagrass", "seagrass_dark")[i % 2])


def pondweed(piece: mk.Piece, rnd: random.Random) -> None:
    length, width = PONDWEED_LEAF
    for x, y, height in PONDWEED:
        bend = PONDWEED_SWAY * rnd.uniform(0.5, 1.0)
        path = [(x, y, 0.0), (x + bend, y, height * 0.35), (x - bend * 0.4, y, height * 0.7), (x + bend * 0.8, y, height)]
        piece.add(mk.limb(path, [STALK * 1.3, STALK * 1.3, STALK * 1.1, STALK], rnd, 5, 0.0), "pondweed_stem")
        pairs = int(height / PONDWEED_LEAF_EVERY)
        for k in range(1, pairs + 1):
            for side in (0.0, math.pi):
                piece.add(mk.blade(mk.along(path, k / pairs), side + rnd.uniform(-0.5, 0.5), length, width, 0.5, 0.6, 3,
                                   taper=0.1, fold=LEAF_FOLD), ("pondweed", "pondweed_dark")[k % 2])


def kelp(piece: mk.Piece, rnd: random.Random, share: float = 1.0) -> None:
    """Swaying stipes with fronds; `share` of the full height (shallower water)."""
    for x, y, full, side in KELP:
        height = full * share
        sway = side * KELP_SWAY
        deep = sway * DEPTH_SHARE
        path = [(x, y, 0.0), (x + sway, y + deep * 0.5, height * 0.25), (x - sway * 0.6, y - deep, height * 0.5),
                (x + sway * 0.8, y + deep * 0.7, height * 0.75), (x + sway * 0.2, y, height)]
        piece.add(mk.limb(path, KELP_RADII, rnd, 6, 0.0), "kelp_stem")
        fronds = int(height / KELP_FROND_EVERY)
        for k in range(1, fronds + 1):
            t = k / fronds
            at = mk.along(path, t)
            yaw = KELP_TURN * k + rnd.uniform(-0.4, 0.4)
            piece.add(mk.blob(at, 0.04, rnd, 0.0, (1.0, 1.0, 1.2), 1), "kelp_float")
            piece.add(mk.blade(at, yaw, rnd.uniform(0.38, 0.55) * (1.15 - 0.4 * t), 0.15, 0.9, 2.4, 5, taper=0.25,
                               teeth=0.25, fold=0.3), ("kelp", "kelp_dark")[k % 2])


def finger_coral(piece: mk.Piece, rnd: random.Random, mats: tuple) -> None:
    """Tubes swinging out of a low foot and turning up; `mats`: two tube
    colours and the tips'."""
    count, height, spread = FINGERS
    piece.add(mk.blob((0.0, 0.0, 0.03), spread * 1.3, rnd, 0.15, (1.0, DEPTH_SHARE, 0.3), 2), mats[1])
    for i in range(count):
        x, y, yaw = ring_spot(rnd, i, count, spread, 0.15)
        # The tubes in the middle stand tallest.
        tall = rnd.uniform(*height) * (1.0 - 0.35 * math.hypot(x, y / DEPTH_SHARE) / spread)
        out = FINGER_BULGE * rnd.uniform(0.6, 1.2)
        reach = (math.cos(yaw) * out, math.sin(yaw) * out * DEPTH_SHARE)
        top = (x + reach[0] * 1.1, y + reach[1] * 1.1, tall)
        path = [(x, y, 0.0), (x + reach[0] * 0.7, y + reach[1] * 0.7, tall * 0.25),
                (x + reach[0] * 1.1, y + reach[1] * 1.1, tall * 0.62), top]
        piece.add(mk.limb(path, FINGER_RADII, rnd, 6, 0.04), mats[i % 2])
        piece.add(mk.blob(top, FINGER_RADII[-1] * FINGER_TIP, rnd, 0.05, (1.0, 1.0, 1.0), 1), mats[2])


def antler_coral(piece: mk.Piece, rnd: random.Random) -> None:
    count, length, radius, forks = ANTLER
    piece.add(mk.blob((0.0, 0.0, 0.03), 0.2, rnd, 0.15, (1.0, DEPTH_SHARE, 0.4), 2), "antler_dark")
    for i in range(count):
        x, y, yaw = ring_spot(rnd, i, count, 0.1, 0.3)
        lean = rnd.uniform(0.35, 0.75)
        direction = Vector((math.cos(yaw) * lean, math.sin(yaw) * lean * DEPTH_SHARE, 1.0)).normalized()
        tree_models.fork(piece, rnd, (x, y, 0.0), direction, rnd.uniform(*length), radius, forks, "antler")


def cap_coral(piece: mk.Piece, rnd: random.Random) -> None:
    for x, y, height, radius in CAP_STEMS:
        lean = rnd.uniform(-0.08, 0.08)
        path = [(x, y, 0.0), (x + lean, y, height * 0.5), (x + lean * 0.4, y, height)]
        piece.add(mk.limb(path, [0.05, 0.04, 0.035], rnd, 6, 0.05), "cap_stem")
        for share, scale in ((1.0, 1.0), (0.55, 0.6)):
            at = mk.along(path, share)
            # A stem's second, smaller cap grows out of its side.
            at = (at[0] + (0.0 if share == 1.0 else radius * 0.5), at[1] - (0.0 if share == 1.0 else 0.03), at[2])
            profile = [(r * radius * scale, z * radius * scale) for r, z in CAP_PROFILE]
            piece.add(mk.lathe(at, profile, 10, spin=rnd.uniform(0.0, math.pi)), "cap")


def bell_anemone(piece: mk.Piece, rnd: random.Random, mats: tuple, scale: float = 1.0) -> None:
    """Bells on leaning stalks; `mats`: stalk, bell and the mouth's colour."""
    for x, y, height, yaw, lean in BELLS:
        tall = height * scale
        reach = math.tan(lean) * tall * 0.35
        neck = (x + math.cos(yaw) * reach, y + math.sin(yaw) * reach * DEPTH_SHARE, tall)
        piece.add(mk.limb([(x, y, 0.0), (x, y, tall * 0.5), neck], [0.04 * scale, 0.034 * scale, 0.03 * scale], rnd, 6,
                          0.04), mats[0])
        for profile, mat in ((BELL_PROFILE, mats[1]), (BELL_MOUTH, mats[2])):
            sized = [(r * scale, z * scale) for r, z in profile]
            piece.add(mk.tilt(mk.lathe(neck, sized, BELL_SIDES), neck, yaw, lean), mat)


# The water plants: id -> (builder, further arguments).
MODELS: dict[str, tuple[Callable[..., None], tuple]] = {
    "cattail": (cattail, ()), "reed": (reed, ()), "rush": (rush, ()), "loosestrife": (loosestrife, ()),
    **{name + FROST: (builder, (True,)) for name, builder in (("cattail", cattail), ("reed", reed), ("rush", rush))},
    "water_iris": (water_iris, ()), "arrowhead": (arrowhead, ()),
    **{name: (lily_pads, spec) for name, spec in LILIES.items()},
    "lotus": (lotus, ()), "duckweed": (duckweed, ()),
    "seagrass_a": (seagrass, ()), "seagrass_b": (seagrass, (SEAGRASS_LOW,)), "pondweed": (pondweed, ()),
    "kelp_a": (kelp, ()), "kelp_b": (kelp, (KELP_LOW,)),
    "finger_coral": (finger_coral, (("coral", "coral_dark", "coral_tip"),)),
    "antler_coral": (antler_coral, ()), "cap_coral": (cap_coral, ()),
    "bell_anemone": (bell_anemone, (("bell_stalk", "bell", "bell_mouth"),)),
}


def build(pset: prop_sets.PropSet, tex_metres: float, flat: dict) -> None:
    kit = mk.Kit(pset.source / "tex", tex_metres, flat)
    objects = []
    for name, (builder, args) in MODELS.items():
        piece = mk.Piece(kit, f"{pset.name}_{name}")
        builder(piece, mk.rng(name), *args)
        objects.append(piece.finish())
    index = kit.export(pset.glb, pset.source / f"{pset.name}_split.json", objects)
    print("exported", pset.glb, {e["id"]: e["triangles"] for e in index})
