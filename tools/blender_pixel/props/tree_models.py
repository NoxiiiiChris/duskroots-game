"""The self-modelled trees' models (Blender side of `tree_props.py`): real
metric size from `model_kit.py`, after the user's tree references
(`art/references/inspo/props_rocks_foliage/2026-10-02_*`; shapes only,
nothing traced). Each tree stands on its pivot (0, 0).

A crown is a dark core covered with leaf tufts: fans of pointed, folded
blades that rise on top of the crown and hang at its sides, the leaf
shingles of the reference. A conifer is a stack of tiers of boughs, each a
serrated body with a needle spray to both sides; its trunk shows under the
lowest tier (user 2026-10-02). A bare tree is a forking limb, a charred
stump a broken one. The tables hold each model's dimensions; the numbers
inside a builder are that plant's shape (its model data, like vertices in a
model file).
"""
from __future__ import annotations

import math
import random

from typing import Callable, Iterator

from mathutils import Vector

import model_kit as mk
import prop_sets

GOLDEN = math.pi * (3.0 - math.sqrt(5.0))
SUNK_M = 0.02             # trunks and roots start this far under the ground
# A crown mass: the share of its radii its core fills and its tufts root at,
# the tufts' spacing, a leaf's (length, width) and the lowest tuft (-1 the
# mass's bottom, 1 its top).
CORE_SHARE = 0.84
TUFT_ROOT = 0.9
TUFT_BLADES = 6
LEAF = {"spacing": 0.34, "leaf": (0.46, 0.28), "low": -0.6}
# Leaf materials of a crown are (main, dark, light): the light one's share
# and what it gains towards the top of a mass, the dark one's share.
LIGHT_SHARE = 0.12
LIGHT_TOP = 0.2
DARK_SHARE = 0.3
MIN_TWIG_M = 0.03         # thinner twigs fall through the sprite's pixels
# Conifers: height, crown radius, tiers, height of the lowest bough (m).
CONIFERS = {"conifer_slim_a": (7.8, 1.2, 14, 2.6), "conifer_slim_b": (6.2, 1.0, 11, 2.1),
            "conifer_young": (3.4, 0.6, 6, 1.6)}
BOUGH_STEP_M = 0.22       # a needle spray to both sides every this far along a bough
BOUGH_ARC_M = 0.62        # boughs of a tier stand this far apart on its rim
# Bare trees: height, limb forks, trunk radius. Charred stumps: height, radius, broken branch stubs.
BARE = {"bare_a": (5.2, 4, 0.24), "bare_b": (4.2, 3, 0.2)}
STUMPS = {"charred_a": (2.6, 0.34, 2), "charred_b": (1.2, 0.3, 1), "charred_c": (0.7, 0.36, 0)}
# Berry bushes: lobes (x, y, radius in m).
BERRY_BUSHES = {"berry_bush_a": [(0.0, 0.0, 0.68)],
                "berry_bush_b": [(-0.64, 0.05, 0.64), (0.27, -0.1, 0.78), (1.02, 0.15, 0.54)]}
BERRY_M = (0.07, 0.09)    # berry radius
BERRY_OUT_M = (0.15, 0.22)  # how far a berry sits outside its lobe, among the leaf tips


class Mass:
    """An ellipsoid of leaves; `egg` narrows it towards the top (0: none)."""

    def __init__(self, centre: tuple, radii: tuple, egg: float = 0.0) -> None:
        self.centre, self.radii, self.egg = Vector(centre), Vector(radii), egg

    def _narrow(self, z: float) -> float:
        return 1.0 - self.egg * ((z + 1.0) / 2.0) ** 1.5

    def at(self, n: tuple, share: float = 1.0) -> Vector:
        """The point in direction `n` (unit) at `share` of the radii."""
        narrow = self._narrow(n[2])
        return self.centre + Vector((n[0] * self.radii.x * narrow, n[1] * self.radii.y * narrow,
                                     n[2] * self.radii.z)) * share

    def holds(self, point: Vector, share: float = 0.8) -> bool:
        d = Vector(point) - self.centre
        narrow = self._narrow(max(-1.0, min(1.0, d.z / self.radii.z)))
        return ((d.x / (self.radii.x * narrow)) ** 2 + (d.y / (self.radii.y * narrow)) ** 2
                + (d.z / self.radii.z) ** 2) < share ** 2

    def area(self) -> float:
        a, b, c = self.radii
        return 4 * math.pi * (((a * b) ** 1.6 + (a * c) ** 1.6 + (b * c) ** 1.6) / 3.0) ** (1 / 1.6)

    def spots(self, count: int, rnd: random.Random, low: float = -1.0) -> Iterator[tuple[tuple, float]]:
        """`count` directions spread evenly over the mass (a golden spiral),
        none below `low`: (unit direction, its yaw)."""
        for i in range(count):
            z = 1.0 - 2.0 * (i + 0.5) / count
            if z < low:
                continue
            ring = math.sqrt(1.0 - z * z)
            yaw = GOLDEN * i + rnd.uniform(-0.15, 0.15)
            yield (ring * math.cos(yaw), ring * math.sin(yaw), z), yaw


def leaf_mat(rnd: random.Random, mats: tuple, tilt: float) -> str:
    roll = rnd.random()
    if roll < LIGHT_SHARE + LIGHT_TOP * max(tilt, 0.0):
        return mats[2]
    return mats[1] if roll > 1.0 - DARK_SHARE else mats[0]


def roots(piece: mk.Piece, rnd: random.Random, girth: float, count: int, bark: str, reach: float = 2.3) -> None:
    for k in range(count):
        yaw = k * 2 * math.pi / count + rnd.uniform(-0.3, 0.3)
        far = girth * reach * rnd.uniform(0.85, 1.15)
        piece.add(mk.limb([(0, 0, girth * 1.3), (math.cos(yaw) * far * 0.5, math.sin(yaw) * far * 0.5, girth * 0.45),
                           (math.cos(yaw) * far, math.sin(yaw) * far, -SUNK_M)],
                          [girth * 0.55, girth * 0.34, girth * 0.14], rnd, sides=6), bark)


def trunk(piece: mk.Piece, rnd: random.Random, height: float, girth: float, bark: str,
          burls: int = 2) -> tuple[float, float, float]:
    """A bent, ridged trunk with burls; returns its top."""
    bend = rnd.uniform(-0.12, 0.12)
    path = [(0, 0, -SUNK_M), (bend, 0.02, height * 0.35), (-bend * 0.6, -0.03, height * 0.7), (bend * 0.3, 0.0, height)]
    piece.add(mk.limb(path, [girth * 1.3, girth * 0.95, girth * 0.8, girth * 0.62], rnd, sides=12, groove=0.2), bark)
    for _ in range(burls):
        t = rnd.uniform(0.25, 0.85)
        yaw = rnd.uniform(0.0, 2 * math.pi)
        at = Vector(path[1]) * (1.0 - t) + Vector(path[2]) * t + Vector((math.cos(yaw), math.sin(yaw), 0.0)) * girth * 0.8
        piece.add(mk.blob(at, girth * rnd.uniform(0.3, 0.42), rnd, rough=0.15, detail=1), bark)
    return path[-1]


def tuft(piece: mk.Piece, rnd: random.Random, base: Vector, out_yaw: float, tilt: float, leaf: tuple, mats: tuple) -> None:
    """A fan of pointed leaves at `base`: a full rosette on top of the crown
    (`tilt` 1), a fan turned outward at its side (0), hanging below (-1)."""
    fan = math.pi * (1.0 if tilt > 0.75 else 0.62)
    for b in range(TUFT_BLADES):
        yaw = out_yaw + (b / (TUFT_BLADES - 1) * 2.0 - 1.0) * fan + rnd.uniform(-0.2, 0.2)
        piece.add(mk.blade(base, yaw, leaf[0] * rnd.uniform(0.75, 1.2), leaf[1] * rnd.uniform(0.85, 1.15),
                           0.25 + 0.55 * tilt + rnd.uniform(-0.15, 0.15), 1.25, segments=3, taper=0.1, fold=0.5),
                  leaf_mat(rnd, mats, tilt))


def leaves(piece: mk.Piece, rnd: random.Random, masses: list, mats: tuple, spacing: float, leaf: tuple, low: float,
           strands: tuple | None = None) -> None:
    """Cores and tufts of a crown's masses; a tuft inside another mass is
    left out. `strands` (length range in m) hangs long leaves from each
    mass's lower rim (the weeping tree)."""
    for mass in masses:
        core = mk.blob((0.0, 0.0, 0.0), 1.0, rnd, rough=0.04, detail=3)
        for v in core.verts:
            v.co = mass.at(v.co.normalized(), CORE_SHARE * v.co.length)
        piece.add(core, mats[1])
        for n, yaw in mass.spots(int(mass.area() / spacing ** 2), rnd, low):
            base = mass.at(n, TUFT_ROOT * rnd.uniform(0.94, 1.06))
            if any(other is not mass and other.holds(base) for other in masses):
                continue
            tuft(piece, rnd, base, yaw, n[2], leaf, mats)
            if strands and -0.45 < n[2] < 0.25:
                ring = math.sqrt(1.0 - n[2] * n[2])
                for _ in range(3):
                    turn = yaw + rnd.uniform(-0.6, 0.6)
                    start = mass.at((ring * math.cos(turn), ring * math.sin(turn), n[2]), rnd.uniform(0.8, 1.0))
                    piece.add(mk.blade(start, turn, rnd.uniform(*strands), leaf[1] * 0.7, -1.0, 6.0, segments=6, taper=0.2,
                                       teeth=0.25, fold=0.4), leaf_mat(rnd, mats, -1.0))


def limbs(piece: mk.Piece, rnd: random.Random, fork_at: tuple, masses: list, girth: float, bark: str) -> None:
    """A branch from the trunk's fork into every mass."""
    for mass in masses:
        mid = (Vector(fork_at) + mass.centre) / 2 + Vector((rnd.uniform(-0.1, 0.1), rnd.uniform(-0.1, 0.1), -0.15))
        piece.add(mk.limb([fork_at, mid, mass.centre], [girth * 0.55, girth * 0.38, girth * 0.2], rnd, sides=6), bark)


def lobed(rnd: random.Random, centre: tuple, radii: tuple, lobes: int, share: float, reach: float) -> list[Mass]:
    """A main mass with `lobes` smaller ones standing out of its upper part."""
    masses = [Mass(centre, radii)]
    for k in range(lobes):
        z = rnd.uniform(-0.15, 0.75)
        ring = math.sqrt(1.0 - z * z)
        yaw = k * 2 * math.pi / lobes + rnd.uniform(-0.35, 0.35)
        size = share * rnd.uniform(0.85, 1.15)
        masses.append(Mass(masses[0].at((ring * math.cos(yaw), ring * math.sin(yaw), z), reach),
                           (radii[0] * size, radii[1] * size, radii[2] * size * 0.9)))
    return masses


def broadleaf(piece: mk.Piece, rnd: random.Random, trunk_h: float, girth: float, masses: list, mats: tuple,
              bark: str = "bark", root_count: int = 4, strands: tuple | None = None, **crown) -> None:
    top = trunk(piece, rnd, trunk_h, girth, bark)
    roots(piece, rnd, girth, root_count, bark)
    limbs(piece, rnd, top, masses, girth, bark)
    leaves(piece, rnd, masses, mats, strands=strands, **{**LEAF, **crown})


def birch(piece: mk.Piece, rnd: random.Random, height: float, mats: tuple) -> None:
    """A slender pale trunk through an airy crown of small masses."""
    girth = 0.17
    bend = rnd.uniform(-0.2, 0.2)
    path = [(0, 0, -SUNK_M), (bend, 0.02, height * 0.22), (-bend * 0.4, -0.02, height * 0.44), (bend * 0.5, 0.0, height * 0.8)]
    piece.add(mk.limb(path, [girth * 1.25, girth, girth * 0.8, girth * 0.35], rnd, sides=10, rough=0.03), "bark_pale")
    roots(piece, rnd, girth, 3, "bark_pale", reach=1.8)
    masses = [Mass((0.1, 0.0, height * 0.86), (0.8, 0.78, 0.85), egg=0.3),
              Mass((-0.8, 0.15, height * 0.7), (0.72, 0.68, 0.6)), Mass((0.9, -0.1, height * 0.66), (0.7, 0.66, 0.58)),
              Mass((-0.35, -0.5, height * 0.56), (0.62, 0.6, 0.5)), Mass((1.05, 0.3, height * 0.47), (0.55, 0.52, 0.42)),
              Mass((-1.1, 0.2, height * 0.45), (0.5, 0.5, 0.4))]
    limbs(piece, rnd, path[2], masses[1:], girth * 0.8, "bark_pale")
    leaves(piece, rnd, masses, mats, 0.3, (0.36, 0.22), -0.75)


def bough(piece: mk.Piece, rnd: random.Random, base: tuple, yaw: float, length: float, rise: float, droop: float,
          mats: tuple) -> None:
    """A conifer bough: a serrated body with a needle spray to each side at every step."""
    steps = max(3, round(length / BOUGH_STEP_M))
    out = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    at = Vector(base)
    piece.add(mk.blade(base, yaw, length * 1.03, 0.36 * length + 0.14, rise, droop, segments=steps, taper=0.12, teeth=0.3,
                       fold=0.45), mats[1])
    for i in range(steps):
        t = i / steps
        along = (out + Vector((0.0, 0.0, rise - droop * t))).normalized()
        at = at + along * (length / steps)
        spray = 0.16 + 0.3 * math.sin(math.pi * min(1.0, t * 0.85 + 0.15))
        for side in (-1.0, 1.0):
            piece.add(mk.blade(at + Vector((0.0, 0.0, 0.03)), yaw + side * rnd.uniform(0.6, 0.95),
                               spray * rnd.uniform(0.85, 1.15), 0.17, along.z * 0.6 - 0.1, 0.9, segments=2, taper=0.2,
                               fold=0.4), leaf_mat(rnd, mats, 0.3))


def conifer(piece: mk.Piece, rnd: random.Random, height: float, radius: float, tiers: int, first: float,
            mats: tuple) -> None:
    girth = radius * 0.12 + 0.1
    piece.add(mk.limb([(0, 0, -SUNK_M), (0.03, 0.0, height * 0.5), (0, 0, height * 0.97)], [girth * 1.3, girth * 0.7, 0.03],
                      rnd, sides=10, groove=0.18), "bark_dark")
    roots(piece, rnd, girth, 3, "bark_dark", reach=2.0)
    span = height - first
    # The dark inside of the boughs.
    piece.add(mk.limb([(0, 0, first + 0.25), (0, 0, first + span * 0.5), (0, 0, height * 0.99)],
                      [radius * 0.45, radius * 0.28, 0.03], rnd, sides=9, rough=0.12), mats[1])
    for k in range(tiers):
        t = k / (tiers - 1)
        z = first + span * t ** 0.92 * 0.93
        reach = radius * (1.0 - t) ** 0.85 + 0.16
        count = max(5, round(2 * math.pi * reach / BOUGH_ARC_M))
        spin = rnd.uniform(0.0, 2 * math.pi)
        for b in range(count):
            yaw = spin + 2 * math.pi * b / count + rnd.uniform(-0.12, 0.12)
            bough(piece, rnd, (math.cos(yaw) * 0.05, math.sin(yaw) * 0.05, z + rnd.uniform(-0.06, 0.06)), yaw,
                  reach * rnd.uniform(0.8, 1.18), 0.05 - 0.25 * (1.0 - t), 0.75, mats)
    piece.add(mk.limb([(0, 0, height * 0.86), (0, 0, height * 0.94), (0, 0, height * 1.03)], [0.2, 0.11, 0.015], rnd,
                      sides=6, rough=0.1), mats[0])


def fork(piece: mk.Piece, rnd: random.Random, base: tuple | Vector, direction: Vector, length: float, radius: float, depth: int,
         bark: str) -> None:
    """A limb that forks `depth` more times, every child thinner, shorter and turned away."""
    base = Vector(base)
    sway = Vector((rnd.uniform(-0.12, 0.12), rnd.uniform(-0.12, 0.12), 0.0)) * length
    tip = base + direction * length
    end = max(MIN_TWIG_M, radius * 0.7)
    thick = radius > 0.1
    piece.add(mk.limb([base, base + direction * length * 0.5 + sway, tip], [radius, (radius + end) / 2, end], rnd,
                      sides=8 if thick else 5, rough=0.08, groove=0.16 if thick else 0.0), bark)
    if depth == 0:
        return
    children = 3 if depth > 2 and rnd.random() < 0.4 else 2
    yaw = rnd.uniform(0.0, 2 * math.pi)
    for k in range(children):
        turn = yaw + k * 2 * math.pi / children + rnd.uniform(-0.4, 0.4)
        tilt = rnd.uniform(0.38, 0.72)
        turned = (direction * math.cos(tilt) + Vector((math.cos(turn), math.sin(turn), 0.0)) * math.sin(tilt)).normalized()
        turned.z = max(turned.z, 0.35)
        fork(piece, rnd, tip, turned.normalized(), length * rnd.uniform(0.66, 0.82), end, depth - 1, bark)


def bare(piece: mk.Piece, rnd: random.Random, height: float, depth: int, girth: float) -> None:
    roots(piece, rnd, girth, 4, "bark", reach=2.0)
    piece.add(mk.limb([(0, 0, -SUNK_M), (0, 0, girth * 2)], [girth * 1.35, girth], rnd, sides=10, groove=0.18), "bark")
    fork(piece, rnd, (0.0, 0.0, girth * 1.8), Vector((rnd.uniform(-0.1, 0.1), rnd.uniform(-0.1, 0.1), 1.0)).normalized(),
         height * 0.32, girth, depth, "bark")


def stump(piece: mk.Piece, rnd: random.Random, height: float, girth: float, snags: int) -> None:
    """A charred trunk broken off at `height`, with `snags` broken branch stubs."""
    lean = rnd.uniform(-0.12, 0.12)
    piece.add(mk.limb([(0, 0, -SUNK_M), (lean * 0.3, 0, height * 0.3), (lean * 0.7, 0.02, height * 0.65), (lean, 0.0, height)],
                      [girth * 1.45, girth, girth * 0.82, girth * 0.6], rnd, sides=12, rough=0.1, groove=0.24,
                      jag=height * 0.16), "bark_char")
    roots(piece, rnd, girth, 4, "bark_char", reach=2.1)
    for _ in range(snags):
        yaw = rnd.uniform(0.0, 2 * math.pi)
        at = Vector((lean * 0.6, 0.0, height * rnd.uniform(0.45, 0.7)))
        out = Vector((math.cos(yaw), math.sin(yaw), 0.55)).normalized()
        piece.add(mk.limb([at, at + out * girth * 2.4], [girth * 0.42, girth * 0.24], rnd, sides=6, jag=0.06), "bark_char")


def berry_bush(piece: mk.Piece, rnd: random.Random, lobes: list, mats: tuple) -> None:
    """A dense low bush with berries among its leaf tips."""
    # Low enough that the lowest leaves' tips reach the ground (the seat check).
    masses = [Mass((x, y, r * 0.44), (r, r * 0.95, r * 0.8)) for x, y, r in lobes]
    leaves(piece, rnd, masses, mats, 0.22, (0.28, 0.2), -0.6)
    for mass in masses:
        for n, _ in mass.spots(int(mass.area() / 0.11), rnd, -0.2):
            at = mass.at(n, 1.0 + rnd.uniform(*BERRY_OUT_M) / min(mass.radii))
            if rnd.random() < 0.35 or any(other is not mass and other.holds(at, 1.25) for other in masses):
                continue
            piece.add(mk.blob(at, rnd.uniform(*BERRY_M), rnd, rough=0.03, detail=1), "berry")


def frond(piece: mk.Piece, rnd: random.Random, base: tuple, yaw: float, length: float, rise: float, droop: float,
          mats: tuple, pairs: int = 10) -> None:
    """A palm frond: a bent rib with a leaflet to each side at every step."""
    out = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    at = Vector(base)
    rib = [tuple(at)]
    for i in range(pairs):
        t = i / pairs
        along = (out + Vector((0.0, 0.0, rise - droop * t))).normalized()
        at = at + along * (length / pairs)
        rib.append(tuple(at))
        size = math.sin(math.pi * min(1.0, t * 0.8 + 0.2))
        for side in (-1.0, 1.0):
            piece.add(mk.blade(at, yaw + side * rnd.uniform(0.85, 1.15), 0.6 * size + 0.14, 0.17, along.z * 0.5 - 0.15, 1.2,
                               segments=2, taper=0.2, fold=0.3), mats[0] if rnd.random() < 0.7 else mats[1])
    spine = rib[::2]
    piece.add(mk.limb(spine, [0.04 - 0.004 * k for k in range(len(spine))], rnd, sides=4), mats[1])


def palm(piece: mk.Piece, rnd: random.Random, height: float, mats: tuple) -> None:
    lean = 0.9
    path = [(0.0, 0.0, -SUNK_M)] + [(lean * t ** 1.7, 0.05 * math.sin(t * 3), height * t) for t in (0.2, 0.4, 0.6, 0.8, 1.0)]
    piece.add(mk.limb(path, [0.27, 0.2, 0.17, 0.15, 0.14, 0.16], rnd, sides=10, rough=0.05), "bark_palm")
    fronds = 12
    for k in range(fronds):
        yaw = k * 2 * math.pi / fronds + rnd.uniform(-0.15, 0.15)
        upper = k % 2 == 0
        frond(piece, rnd, path[-1], yaw, rnd.uniform(2.0, 2.5), 1.25 if upper else 0.45, 2.5 if upper else 2.1,
              mats if upper else mats[::-1])
    piece.add(mk.blob(path[-1], 0.22, rnd, rough=0.05), "bark_palm")


def build(pset: prop_sets.PropSet, tex_metres: float, flat: dict, metres: dict) -> None:
    kit = mk.Kit(pset.source / "tex", tex_metres, flat, metres)
    objects = []

    def model(name: str, builder: Callable[..., None], *args, **kwargs) -> None:
        piece = mk.Piece(kit, f"{pset.name}_{name}")
        builder(piece, mk.rng(name), *args, **kwargs)
        objects.append(piece.finish())

    def mats(kind: str) -> tuple[str, ...]:
        return tuple(f"{kind}{suffix}" for suffix in ("", "_b", "_c"))

    for name, dims in CONIFERS.items():
        model(name, conifer, *dims, mats("needle"))
    model("broadleaf_round_a", broadleaf, 2.3, 0.36, [Mass((0.0, 0.0, 4.2), (2.25, 2.15, 1.9))], mats("leaf"))
    model("broadleaf_oak_a", broadleaf, 2.2, 0.38, lobed(mk.rng("oak crown"), (0.0, 0.0, 3.7), (1.35, 1.3, 1.05), 6, 0.62, 0.95),
          mats("leaf_oak"))
    model("broadleaf_young", broadleaf, 1.3, 0.12, [Mass((0.0, 0.0, 2.2), (0.95, 0.9, 0.95), egg=0.2)], mats("leaf"),
          root_count=3, spacing=0.28, leaf=(0.36, 0.23))
    model("egg_tree", broadleaf, 1.1, 0.26, [Mass((0.0, 0.0, 3.3), (1.75, 1.7, 2.5), egg=0.5)], mats("leaf_teal"), low=-0.8)
    model("weeping_a", broadleaf, 2.6, 0.26,
          [Mass((0.0, 0.0, 4.3), (1.4, 1.35, 1.2)), Mass((-1.4, 0.2, 3.7), (0.95, 0.9, 0.8)),
           Mass((1.35, -0.1, 3.5), (0.9, 0.85, 0.78)), Mass((0.3, -0.95, 3.9), (0.8, 0.8, 0.7))],
          mats("leaf_pink"), bark="bark_lilac", strands=(0.7, 1.7), low=-0.3)
    model("birch_a", birch, 6.5, mats("leaf_birch"))
    model("palm_a", palm, 4.6, ("leaf_palm", "leaf_palm_b"))
    for name, dims in BARE.items():
        model(name, bare, *dims)
    for name, dims in STUMPS.items():
        model(name, stump, *dims)
    for name, lobes in BERRY_BUSHES.items():
        model(name, berry_bush, lobes, mats("leaf_bush"))
    index = kit.export(pset.glb, pset.source / f"{pset.name}_split.json", objects, max_triangles=None)
    print("exported", pset.glb, {e["id"]: e["triangles"] for e in index})
