"""The eight bolt cores of spells v1 (pure), Documentation/plan/spells.md §1, §5: one core per element after the
user's concept (candidate 2 of round 1, ~/Downloads/Inspo/spells/2026-10-16_codex_spells_A_r1_c2.png: flame,
frost, water, earth in the first row, nature, sun, moon, star in the second), each a stepped loop of poses as a
function of the loop's share, flying toward -Y with its middle at the origin. The trail behind it in the game
is pixel particles (ElementBolt TRAILS); the flipbook holds the core and what clings to it. Every motion closes
its loop: what turns, turns a whole symmetry sector per loop; what waves, waves whole periods. Parts that must
face the viewer from every side (a crescent, glints, highlights) are built for the view the pose is rendered
from (`view`: the unit vector toward the camera in the core's space).
"""
from __future__ import annotations

import math

import numpy as np

import effects
import geom
from geom import TAU, Mesh
from look import (DARK, GLOW, LEAF, LIT, SPARK, X, Y, around as _around, glint as _glint, lead as _lead,
                  ring as _ring, screen as _screen)



def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    radius = effect["size_px"] / 2.0 * effects.TEXEL_M
    return BUILDERS[effect["element"]](p["phase"], radius, np.asarray(view, dtype=float))


# ---------------------------------------------------------------- flame
FLAME_TONGUES = 8
FLAME_EMBERS = 4


def flame(phase: float, r: float, view: np.ndarray) -> Mesh:
    """A fireball: a lumpy hot head, hottest at its front, with a swirl of heat turning inside, and tongues of
    flame that sweep back from its rear half in S-curves, long and short by turns, flickering in length each
    pose; embers torn off behind."""
    t = TAU * phase
    m = Mesh()
    geom.blob(m, (0.0, 0.0, 0.0), (r, r * 1.1, r * 0.98), 3, GLOW,
              heat=lambda u: (0.9 + 0.12 * max(0.0, -u[1])) * (0.9 + 0.1 * math.sin(3.0 * _around(u) + 4.0 * u[1] - t)),
              view=1.0, shape=lambda u: 1.0 + 0.06 * math.sin(5.0 * _around(u) - t) * (0.5 + 0.5 * u[1]))
    for k in range(FLAME_TONGUES):
        a = TAU * (k + 0.5 * phase) / FLAME_TONGUES + 0.25 * math.sin(k * 2.3)
        radial, across = _ring(a)
        long = k % 2 == 0
        length = r * ((1.75 if long else 1.2) + 0.2 * math.sin(t + k * 1.7))
        base = radial * r * 0.45 + Y * r * 0.25
        path = []
        for i in range(12):
            s = i / 11
            wave = 0.3 * r * s * math.sin(TAU * (1.2 * s - phase) + k * 1.3)
            path.append(base + Y * length * s + radial * r * 0.3 * s + across * wave + geom.UP * 0.2 * r * s * s)
        width = 0.5 if long else 0.4
        geom.tube(m, path, lambda u, w=width: r * w * (1.0 - u) ** 0.7, 8, GLOW,
                  heat=lambda u, _a: 1.12 - 0.85 * u ** 0.8, view=0.6, flat=lambda u, _a: 0.55)
    for k in range(FLAME_EMBERS):
        s = (phase + k / FLAME_EMBERS) % 1.0
        radial, _ = _ring(TAU * (k * 0.31 + 0.12))
        at = radial * r * (0.55 + 0.35 * s) + Y * r * (1.45 + 0.6 * s) + geom.UP * 0.3 * r * s
        geom.blob(m, at, r * 0.13 * (1.0 - 0.45 * s), 1, GLOW, heat=lambda u, s=s: 0.85 - 0.35 * s, view=0.0,
                  smooth=False)
    return m


# ---------------------------------------------------------------- frost
FROST_FINS = 4


def frost(phase: float, r: float, view: np.ndarray) -> Mesh:
    """An arrowhead of ice: a broad six-sided crystal pointing ahead and two rings of crystal blades swept back
    from it like a fletching, rolling a quarter turn per loop about the flight axis; glints twinkle at its tip
    and drift off behind."""
    roll = TAU / FROST_FINS * phase
    m = Mesh()
    geom.bipyramid(m, (0.0, 0.15 * r, 0.0), -Y, 2.0 * r, 0.58 * r, 6, LIT, back=0.8, turn=roll)
    for ring_i, (at, size, out) in enumerate(((0.25 * r, 1.0, 0.9), (1.0 * r, 0.78, 0.7))):
        for k in range(FROST_FINS):
            a = roll + TAU * (k + 0.5 * ring_i) / FROST_FINS + math.pi / 4
            radial, _ = _ring(a)
            axis = radial * out + Y
            geom.bipyramid(m, radial * 0.3 * r + Y * at, axis, 1.35 * r * size, 0.3 * r * size, 4, LIT,
                           back=0.35, turn=a)
    for k in range(3):
        s = (phase + k / 3.0) % 1.0
        radial, _ = _ring(TAU * (0.2 + 0.37 * k))
        _glint(m, radial * r * (1.0 + 0.3 * s) + Y * r * (0.5 + 1.45 * s), r * 0.34 * math.sin(math.pi * s), view)
    _glint(m, -Y * 2.05 * r + view * 0.2 * r, r * (0.3 + 0.12 * math.cos(TAU * phase)), view, turn=0.0)
    return m


# ---------------------------------------------------------------- water
WATER_CRESTS = 1
WATER_BUBBLES = 5


def water(phase: float, r: float, view: np.ndarray) -> Mesh:
    """An orb of water with waves that curl round it: a glowing sphere with a glassy highlight, two crests that
    spiral from its front over its body and curl out behind it, rolling half a turn per loop, and bubbles
    peeling off behind."""
    t = TAU * phase
    m = Mesh()
    geom.blob(m, (0.0, 0.0, 0.0), r * 0.92, 3, GLOW,
              heat=lambda u: (0.62 + 0.18 * max(0.0, -u[1]))
              * (0.88 + 0.16 * math.sin(2.0 * _around(u) + 5.0 * u[1] - t)),
              view=1.0, shape=lambda u: 1.0 + 0.05 * math.sin(3.0 * _around(u) + t))
    for k in range(WATER_CRESTS):
        a0 = TAU * k / WATER_CRESTS + TAU / WATER_CRESTS * phase
        path = []
        for i in range(28):
            s = i / 27
            a = a0 + 1.2 * math.pi * s
            radial, _ = _ring(a)
            rad = r * (0.95 + 0.1 * math.sin(math.pi * s)) * (1.0 - 0.45 * max(0.0, s - 0.7) / 0.3)
            path.append(radial * rad + Y * (-0.4 * r + 2.3 * r * s))
        geom.tube(m, path, lambda u: r * 0.42 * math.sin(math.pi * min(1.0, u * 1.1 + 0.08)) ** 0.7, 7, GLOW,
                  heat=lambda u, a: (0.98 - 0.4 * u) * (0.85 + 0.15 * math.cos(a)), view=0.5,
                  flat=lambda u, a: 0.42, tip=True)
    right, up = _screen(view)
    geom.blob(m, (up * 0.5 - right * 0.38 + view * 0.75) * r, r * 0.13, 1, SPARK, view=0.0)
    for k in range(WATER_BUBBLES):
        s = (phase + k / WATER_BUBBLES) % 1.0
        radial, _ = _ring(TAU * (0.13 + 0.41 * k))
        at = radial * r * (0.95 + 0.2 * s) + Y * r * (0.7 + 1.1 * s)
        geom.blob(m, at, r * (0.18 - 0.07 * s), 1, GLOW, heat=lambda u: 0.88, view=0.9)
    return m


# ---------------------------------------------------------------- earth
EARTH_PEBBLES = 5


def earth(phase: float, r: float, view: np.ndarray) -> Mesh:
    """A faceted boulder tumbling forward a whole turn per loop, pebbles that circle it and fall behind."""
    t = TAU * phase
    m = Mesh()
    tumble = geom.rot(X, -t) @ geom.rot(geom.UP, 0.6)
    geom.rock(m, (0.0, 0.0, 0.0), r * 1.08, 7, LIT, matrix=tumble, stretch=(1.0, 1.08, 0.92), level=2, facets=10)
    for k in range(EARTH_PEBBLES):
        s = (phase + k / EARTH_PEBBLES) % 1.0
        radial, _ = _ring(TAU * (0.1 + 0.37 * k))
        at = radial * r * (1.1 + 0.2 * s) + Y * r * (0.5 + 1.4 * s) - geom.UP * 0.2 * r * s
        spin = geom.rot((0.3, 1.0, 0.5), TAU * s * 2)
        geom.rock(m, at, r * (0.26 - 0.08 * s), 30 + k, LIT, matrix=spin, level=1, facets=6)
    return m


# ---------------------------------------------------------------- nature
NATURE_LEAVES = (0.18, 0.36, 0.54, 0.7)  # where along the braid its leaves grow (share of its length)


def _braid(k: int, phase: float, r: float) -> list[np.ndarray]:
    """One of two vines growing out of the orb's back and twisting round the other into a braid that trails
    behind in a wave running back each loop."""
    path = []
    for i in range(36):
        s = i / 35
        radial, _ = _ring(math.pi * k + 2.2 * math.pi * s)
        sway = np.array((1.0, 0.0, 0.25)) * 0.24 * r * math.sin(TAU * (0.85 * s - phase)) * s
        path.append(radial * r * 0.2 * (1.0 - 0.5 * s) + sway + Y * r * (0.55 + 1.5 * s))
    return path


def _sprout(phase: float, r: float) -> list[np.ndarray]:
    """A small shoot on top of the orb curling into a spiral, nodding with the loop."""
    path = []
    nod = 0.15 * math.sin(TAU * phase)
    for i in range(16):
        s = i / 15
        a = 2.6 * math.pi * s * s
        rad = r * 0.38 * (1.0 - 0.6 * s)
        path.append(np.array((0.0, r * 0.15 + math.sin(a + nod) * rad * s, r * 0.82 + r * 0.25 * s
                              + math.cos(a + nod) * rad * s - rad * s)))
    return path


def nature(phase: float, r: float, view: np.ndarray) -> Mesh:
    """A glowing seed with a leafy tail: the bright green orb, two dark vines growing from its back and braiding
    into a tail that sways behind it, broad leaves fluttering on both sides, a curling shoot on top."""
    t = TAU * phase
    m = Mesh()
    geom.blob(m, (0.0, 0.0, 0.0), r * 0.9, 3, GLOW, heat=lambda u: 0.86 + 0.2 * max(0.0, -u[1]), view=1.0)
    braid = [_braid(k, phase, r) for k in range(2)]
    for path in braid:
        geom.tube(m, path, lambda u: r * (0.17 - 0.08 * u), 6, LIT, lit=True, tip=True)
    geom.tube(m, _sprout(phase, r), lambda u: r * (0.11 - 0.07 * u), 5, LIT, lit=True, tip=True)
    for k, s in enumerate(NATURE_LEAVES):
        path = braid[k % 2]
        i = int(s * (len(path) - 1))
        p = np.asarray(path[i])
        side = 1.0 if k % 2 == 0 else -1.0
        out = np.array((side, 0.0, 0.35)) + Y * 0.75
        geom.leaf(m, p, out, r * (1.12 - 0.12 * k), r * 0.56, LEAF, curl=0.3,
                  twist=0.35 * math.sin(t + k * 2.1) + side * 0.6, steps=7)
    radial, _ = _ring(TAU * 0.35)
    geom.leaf(m, radial * r * (0.9 + 0.25 * phase) + Y * r * (1.5 + 0.45 * phase),
              geom.rot(Y, TAU * phase) @ (radial + Y * 0.3), r * 0.42, r * 0.2, LEAF, curl=0.2, twist=TAU * phase,
              steps=5)
    return m


# ---------------------------------------------------------------- sun
def _ico_dirs() -> tuple[list, list]:
    v, f = geom.icosphere(0)
    faces = [(v[a] + v[b] + v[c]) / np.linalg.norm(v[a] + v[b] + v[c]) for a, b, c in f]
    return list(v), faces


SUN_LONG, SUN_SHORT = _ico_dirs()
SUN_HIDDEN = 0.55      # rays closer than this (cosine) to the view axis are left out


def sun(phase: float, r: float, view: np.ndarray) -> Mesh:
    """A blazing sun: a white-hot orb and a crown of rays all round it, long and short ones, that spin a fifth
    of a turn per loop about the flight axis and pulse in length."""
    t = TAU * phase
    m = Mesh()
    geom.blob(m, (0.0, 0.0, 0.0), r * 0.8, 3, GLOW, heat=lambda u: 1.0, view=1.0)
    spin = geom.rot(Y, TAU / 5.0 * phase)
    for group, dirs, (length, width, h0) in ((0, SUN_LONG, (1.6, 0.22, 0.92)), (1, SUN_SHORT, (1.1, 0.14, 0.82))):
        for k, d in enumerate(dirs):
            d = spin @ d
            if float(np.dot(d, view)) > SUN_HIDDEN:
                continue    # a ray toward the viewer would show its cool tip over the white-hot middle
            pulse = 1.0 + 0.18 * math.sin(t * 2 + k * 2.1 + group * 1.3)
            tip = d * r * length * pulse
            path = [d * r * 0.6, (d * r * 0.6 + tip) / 2.0, tip]
            geom.tube(m, path, lambda u, w=width: r * w * (1.0 - u), 5, GLOW, heat=lambda u, a, h=h0: h - 0.55 * u,
                      view=0.3)
    return m


# ---------------------------------------------------------------- moon
MOON_SPAN = 1.15       # the crescent runs this far round from its middle each way (radians): its horns wrap the orb


def _crescent(m: Mesh, r: float, view: np.ndarray, lead: float, depth: float, thick: float) -> None:
    """A pale crescent on the orb's leading side, facing the viewer: between an outer arc beyond the orb's rim
    and an inner arc, thickest in its middle, its horns wrapping round."""
    right, up = _screen(view)
    axis = math.cos(lead) * right + math.sin(lead) * up
    other = -math.sin(lead) * right + math.cos(lead) * up
    centre = view * depth
    steps = 22
    outer, inner = [], []
    for i in range(steps + 1):
        a = -MOON_SPAN + 2.0 * MOON_SPAN * i / steps
        c, s = math.cos(a), math.sin(a)
        mid = math.cos(math.pi / 2 * a / MOON_SPAN) ** 1.3
        heat = 0.78 + 0.25 * mid
        outer.append(m.vert(centre + (axis * c + other * s) * r * 1.12, heat))
        inner.append(m.vert(centre + (axis * c + other * s) * r * (1.12 - thick * mid) - axis * r * 0.05, heat))
    for i in range(steps):
        m.quad(outer[i], outer[i + 1], inner[i + 1], inner[i], GLOW, 0.0, smooth=False)
        m.quad(inner[i], inner[i + 1], outer[i + 1], outer[i], GLOW, 0.0, smooth=False)


def moon(phase: float, r: float, view: np.ndarray) -> Mesh:
    """A dark moon cradled by a pale crescent on its leading side that swells and thins with the loop, a misty
    ribbon trailing behind in a running wave, small stars twinkling in it."""
    t = TAU * phase
    m = Mesh()
    geom.blob(m, (0.0, 0.0, 0.0), r * 0.86, 3, DARK, lit=True, view=0.0)
    _crescent(m, r, view, _lead(view), r * 0.9, 0.52 + 0.06 * math.sin(t))
    for k, (width, heat) in enumerate(((0.3, 0.62), (0.18, 0.5))):
        path = []
        for i in range(18):
            s = i / 17
            radial, across = _ring(TAU * (0.25 + 0.5 * k))
            wave = 0.3 * r * math.sin(TAU * (1.0 * s - phase) + k * 2.0) * s
            path.append(radial * r * (0.5 - 0.2 * s) + across * wave + Y * r * (0.3 + 1.8 * s))
        geom.tube(m, path, lambda u, w=width: r * w * (1.0 - u) ** 0.7, 6, GLOW,
                  heat=lambda u, a, h=heat: h - 0.3 * u, view=0.4, flat=lambda u, a: 0.5)
    for k in range(3):
        s = (phase + k / 3.0) % 1.0
        radial, _ = _ring(TAU * (0.15 + 0.33 * k))
        _glint(m, radial * r * 0.9 + Y * r * (0.9 + 1.0 * s), r * 0.42 * math.sin(math.pi * s), view)
    return m


# ---------------------------------------------------------------- star
STAR_MOTES = 12


def star(phase: float, r: float, view: np.ndarray) -> Mesh:
    """A sparkling star facing the viewer: a bright core in a soft halo, long points up and down, shorter ones
    to the sides, twinkling long and short by turns, and a ring of motes orbiting it on a tilted ellipse."""
    t = TAU * phase
    m = Mesh()
    right, up = _screen(view)
    twinkle = 0.14 * math.sin(t * 2)
    geom.blob(m, -view * 0.25 * r, r * 0.62, 2, GLOW, heat=lambda u: 0.42, view=0.5)
    geom.star4(m, (0.0, 0.0, 0.0), r * (2.0 + twinkle), r * (1.45 - twinkle), r * 0.35, GLOW, heat_core=1.05,
               heat_tip=0.4, facing=view, turn=math.pi / 2, waist=0.12)
    geom.star4(m, view * 0.05 * r, r * (1.0 - twinkle), r * (1.0 - twinkle), r * 0.3, GLOW, heat_core=1.0,
               heat_tip=0.5, facing=view, turn=math.pi / 4, waist=0.14)
    for k in range(STAR_MOTES):
        a = TAU * (k + phase) / STAR_MOTES
        p = (math.cos(a) * 1.75 * right + math.sin(a) * 0.62 * up) * r + view * math.sin(a) * 0.4 * r
        geom.blob(m, p, r * (0.08 + 0.05 * (k % 3 == 0)), 1, SPARK, view=0.0)
    return m


BUILDERS = {"flame": flame, "frost": frost, "water": water, "earth": earth, "nature": nature, "sun": sun,
            "moon": moon, "star": star}
