"""The flame elemental's effect objects (runs inside Blender; geometry in fx_meshes.py, objects and keys
in creature_fx.py, materials in fx_materials.py, names and sizes in fx_flame_motion.py).

Modelled from triangles (user 2026-09-30). Everything is fire: smooth shapes in the fire marker tone,
which the post layers like the figure's own flames (a red rim, orange, a glowing heart), sparks in the
glow band, and where a blow meets the ground the ground's own cracks with a glowing seam. The slag
puddle an ember leaves is molten matter with islands of dark crust.
"""
from __future__ import annotations

import math

import bpy
import numpy as np

import creature_fx as cf
import fx_materials as fxm
import fx_meshes as fm
from creature_fx import FxModel
from elementals import fx_flame_motion as fx

FIRE, GLOW, SLAG = range(3)
SEEDS = {"ember": 7, "flare": 31, "scorch": 53, "ball": 71, "puddle": 97, "trail": 113}
SCORCH_RAYS = 7
# A lick of flame: its width along its length as shares of its radius (foot, belly, neck), how far its
# belly sways off its line (share of its height), its rings and sides.
LICK_WIDTHS = ((0.0, 0.7), (0.3, 1.0), (0.65, 0.45), (1.0, 0.0))
LICK_SWAY, LICK_RINGS, LICK_SIDES = 0.14, 7, 8
# A flare (a burst of flame): lumps crowding together, each a lick.
FLARE_LICKS = ((0.0, 0.0, 1.0, 1.0), (0.55, 0.9, 0.6, 0.7), (0.5, 3.0, 0.55, 0.62), (0.6, 5.0, 0.5, 0.8))     # out, angle, width, height
# The fireball: its head's stretch along its way and its tail's length and sway (shares of its radius).
BALL_STRETCH, BALL_TAIL, BALL_TAIL_SWAY = 1.25, 3.2, 0.5
# The slag puddle: its rim's unevenness (share of its radius), the crust islands (count, size as a share
# of the radius), the low flames on it (count, height in radii).
PUDDLE_JAG, PUDDLE_SEGMENTS, PUDDLE_HEIGHT = 0.3, 14, 0.012
CRUST, CRUST_SIZE = 5, 0.22
PUDDLE_LICKS, PUDDLE_LICK_HEIGHT = 4, 0.42
# The burning trail: licks along a stretch of ground (count, how far they stand off its middle line
# and how much their height varies, as shares).
TRAIL_LICKS, TRAIL_OFF, TRAIL_VARY = 6, 0.45, 0.45
MARK_BAND = 0.07                # the marked spot's ring: its band's width as a share of its radius


def _width(u: float) -> float:
    """A lick's width at the share `u` of its length."""
    for (u0, w0), (u1, w1) in zip(LICK_WIDTHS, LICK_WIDTHS[1:]):
        if u <= u1:
            return w0 + (w1 - w0) * (u - u0) / (u1 - u0)
    return 0.0


def lick(geo: fm.Geo, foot: tuple, height: float, radius: float, rng, mat: int = FIRE, lean: tuple = (0.0, 0.0)) -> None:
    """A lick of flame standing on `foot`: a belly low down, a thin neck and a point that sways aside."""
    sway = rng.uniform(0.0, fm.TAU)
    off = np.array((math.cos(sway), math.sin(sway), 0.0)) * height * LICK_SWAY
    path = []
    for i in range(LICK_RINGS):
        u = i / (LICK_RINGS - 1)
        bend = math.sin(u * math.pi) - 0.6 * u * u
        path.append(np.asarray(foot) + np.array((lean[0] * u, lean[1] * u, height * u)) + off * bend)
    fm.tube(geo, path, lambda u: radius * max(_width(u), 0.02), LICK_SIDES, 0, lambda u, a: mat)


def flare(geo: fm.Geo, radius: float, seed: int) -> None:
    """A burst of flame round the origin: a few licks crowding together."""
    rng = np.random.default_rng(seed)
    for out, angle, wide, high in FLARE_LICKS:
        at = (radius * out * math.cos(angle), radius * out * math.sin(angle), -radius * 0.5)
        lick(geo, at, radius * 2.2 * high * rng.uniform(0.85, 1.15), radius * 0.62 * wide, rng)


def fireball(geo: fm.Geo, radius: float, seed: int) -> None:
    """A ball of fire flying along -Y: a round head with a glowing heart and a tail of flame behind it."""
    rng = np.random.default_rng(seed)
    verts, tris = fm.icosphere(2)
    geo.mesh_part(verts * np.array((radius, radius * BALL_STRETCH, radius)), tris, FIRE, True, 0)
    geo.mesh_part(verts * radius * 0.42 + np.array((0.0, -radius * BALL_STRETCH * 0.72, 0.0)), tris, GLOW, True, 0)
    for k, (out, long) in enumerate(((0.0, 1.0), (0.45, 0.62), (0.45, 0.7))):
        angle = fm.TAU * k / 3.0 + rng.uniform(0.0, 1.0)
        start = np.array((radius * out * math.cos(angle), radius * 0.2, radius * out * math.sin(angle)))
        side = np.array((math.cos(angle + 1.6), 0.0, math.sin(angle + 1.6))) * radius * BALL_TAIL_SWAY
        path = [start + np.array((0.0, radius * BALL_TAIL * long * u, 0.0)) + side * math.sin(u * math.pi * 1.5) * u
                for u in np.linspace(0.0, 1.0, LICK_RINGS)]
        fm.tube(geo, path, lambda u, wide=(1.0 if out == 0.0 else 0.6): radius * 0.9 * wide * (1.0 - u) ** 0.8 + 0.004, LICK_SIDES, 0,
                lambda u, a: FIRE)


def puddle(geo: fm.Geo, radius: float, seed: int) -> None:
    """A puddle of molten slag: a glowing pool with an uneven rim of fire, islands of dark crust and a
    few low flames."""
    rng = np.random.default_rng(seed)
    reach = [radius * (1.0 + PUDDLE_JAG * (rng.random() - 0.5)) for _ in range(PUDDLE_SEGMENTS)]
    centre = geo.vert((0.0, 0.0, PUDDLE_HEIGHT))
    inner, outer = [], []
    for k, r in enumerate(reach):
        a = fm.TAU * k / PUDDLE_SEGMENTS
        inner.append(geo.vert((r * 0.72 * math.cos(a), r * 0.72 * math.sin(a), PUDDLE_HEIGHT)))
        outer.append(geo.vert((r * math.cos(a), r * math.sin(a), PUDDLE_HEIGHT * 0.5)))
    for k in range(PUDDLE_SEGMENTS):
        k2 = (k + 1) % PUDDLE_SEGMENTS
        geo.tri(centre, inner[k], inner[k2], GLOW, fm.FLAT)
        geo.quad(inner[k], outer[k], outer[k2], inner[k2], FIRE, fm.FLAT)
    for j in range(CRUST):
        a = fm.TAU * (j + rng.random() * 0.6) / CRUST
        d = radius * rng.uniform(0.15, 0.5)
        fm.rock_part(geo, radius * CRUST_SIZE * rng.uniform(0.7, 1.1), 1, seed * 13 + j, (d * math.cos(a), d * math.sin(a), PUDDLE_HEIGHT),
                     SLAG, 0, stretch=(1.2, 1.0, 0.18), facets=5)
    for j in range(PUDDLE_LICKS):
        a = fm.TAU * (j + rng.random() * 0.5) / PUDDLE_LICKS
        d = radius * rng.uniform(0.45, 0.8)
        lick(geo, (d * math.cos(a), d * math.sin(a), 0.0), radius * PUDDLE_LICK_HEIGHT * rng.uniform(0.6, 1.0), radius * 0.13, rng)


def trail(geo: fm.Geo, length: float, height: float, seed: int) -> None:
    """A stretch of burning ground along x: a row of licks of unequal height over a glowing foot."""
    rng = np.random.default_rng(seed)
    half = length * 0.5
    for j in range(TRAIL_LICKS):
        x = -half + length * (j + 0.5) / TRAIL_LICKS + rng.uniform(-0.04, 0.04)
        y = rng.uniform(-1.0, 1.0) * length * 0.5 * TRAIL_OFF / TRAIL_LICKS * 2.0
        tall = height * (1.0 - TRAIL_VARY * rng.random())
        lick(geo, (x, y, 0.0), tall, length / TRAIL_LICKS * 0.75, rng)
    corners = [geo.vert(v) for v in ((-half, -0.07, 0.01), (half, -0.07, 0.01), (half, 0.07, 0.01), (-half, 0.07, 0.01))]
    geo.quad(*corners, GLOW, fm.FLAT)


def build(char: dict, root: bpy.types.Object, metres: float) -> dict[str, int]:
    """Every effect object and the ground mask (`metres` master metres per source metre); returns the
    triangles per group."""
    fire, slag = (fxm.flat_material(char, band) for band in ("fire", "slag"))
    glow = fxm.glow_material(char)
    ground = fxm.ground_material(char)
    own = [fire, glow, slag]
    groups: dict[str, list[FxModel]] = {}

    def add(group: str, name: str, model: FxModel) -> None:
        cf.add_object(char, name, model, root)
        groups.setdefault(group, []).append(model)

    for i, name in enumerate(fx.EMBERS):
        geo = fm.Geo()
        verts, tris = fm.icosphere(0)
        size = fx.EMBER_SIZE[0 if i < fx.EMBERS_LARGE else 1] * metres
        geo.mesh_part(verts * np.array((size, size, size * 1.5)), tris, GLOW if i % 2 else FIRE, fm.FLAT, 0)
        add("embers", name, FxModel(geo, own))

    for i, name in enumerate(fx.FLARES):
        geo = fm.Geo()
        flare(geo, fx.FLARE_RADIUS * metres, SEEDS["flare"] + i)
        add("flares", name, FxModel(geo, own))

    for i, name in enumerate(fx.SCORCHES):
        geo = fm.Geo()
        fm.crack_star(geo, fx.SCORCH_RADIUS * metres, SCORCH_RAYS, seed=SEEDS["scorch"] + i)
        add("scorch marks", name, FxModel(geo, [ground, glow], live_parts=frozenset({0})))

    for name, seed in ((fx.BALL, SEEDS["ball"]), (fx.DROP, SEEDS["ball"] + 1)):
        geo = fm.Geo()
        fireball(geo, (fx.BALL_RADIUS if name == fx.BALL else fx.DROP_RADIUS) * metres, seed)
        add("fireballs", name, FxModel(geo, own))

    geo = fm.Geo()
    fm.annulus(geo, fx.MARK_RADIUS * (1.0 - MARK_BAND) * metres, fx.MARK_RADIUS * metres, 24, 1, lambda r, a: 0.012, lambda r, k: GLOW)
    fm.annulus(geo, 0.0, fx.MARK_RADIUS * 0.12 * metres, 8, 1, lambda r, a: 0.012, lambda r, k: GLOW)
    add("mark", fx.MARK, FxModel(geo, own))

    geo = fm.Geo()
    puddle(geo, fx.PUDDLE_RADIUS * metres, SEEDS["puddle"])
    add("puddle", fx.PUDDLE, FxModel(geo, own))

    for i, name in enumerate(fx.TRAILS):
        geo = fm.Geo()
        trail(geo, fx.TRAIL_LENGTH * metres, fx.TRAIL_HEIGHT * metres, SEEDS["trail"] + i)
        add("trail", name, FxModel(geo, own))

    cf.add_ground_mask(char)
    counts = cf.check_budget(char, groups)
    print("FX_TRIANGLES", counts, "total", sum(counts.values()))
    return counts
