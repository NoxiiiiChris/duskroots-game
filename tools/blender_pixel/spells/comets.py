"""The bolt cores with a comet tail, and the loose sparks they shed (pure), Documentation/plan/spells.md §5 (feel
pass 2, user 2026-10-18: the trail puffs set every 0.35 m "look like snakes, not real pixel-art VFX of indie
classics").

After the user's references (Rappenem's comets with flame tails, the projectile trail sheet): the trail is drawn
with the core in its fly clip, a tapered tail of the element's matter streaming back from it, layered from its
hot middle out, waving and flickering by whole periods of the loop, its end breaking into bits that fall behind;
what flies loose of it is a few sparks the game scatters now and then (clips `spark_a`, `spark_b`, played once
where they were set), never a chain. The user's pick of 2026-10-18 between a short tail with sparks and a long one
breaking up alone: the short tail with the sparks.

Modelled about the core's middle, flight toward -Y (the tail along +Y); the core itself is package 3's (cores.py).
"""
from __future__ import annotations

import math

import numpy as np

import billow
import cores
import effects
import geom
from geom import TAU, Mesh
from look import (CLOUD, CLOUD_THIN, GLOW, LEAF, LIT, ROCK, SPARK, Y, crescent2d, glint, hash01, ring,
                  snowflake)

UP = geom.UP
BACK = Y
# the tail's length behind the core's middle, in core radii
TAIL = 3.2


def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    r = effect["size_px"] / 2.0 * effects.TEXEL_M
    v = np.asarray(view, dtype=float)
    element = effect["element"]
    spec = effect["clips"][p["clip"]]
    if p["clip"].startswith("spark_"):
        return SPARKS[element](p["index"], r, v, spec.get("form", 0))
    m = cores.BUILDERS[element](p["phase"], r, v)
    TAILS[element](m, p["phase"], r, v, TAIL * r)
    return m


def _h(k: float, salt: float) -> float:
    return hash01(k + 1.0, salt)


def _bits(m: Mesh, phase: float, r: float, length: float, count: int, maker, start: float = 0.78) -> None:
    """Bits breaking off the tail's end: each rides back from `start` of the tail to past its end over the loop,
    in turn (whole shares of the loop, so it closes), and is handed its share of the way."""
    for j in range(count):
        s = (phase + j / count) % 1.0
        maker(m, BACK * length * (start + (1.15 - start) * s), s, j)


# ---------------------------------------------------------------- tails
def flame_tail(m: Mesh, phase: float, r: float, view: np.ndarray, length: float) -> None:
    """Layers of flame streaming back from the fireball: outer tongues that converge and wave, a hot inner tongue
    along the axis, licks tearing off the end and embers falling behind."""
    t = TAU * phase
    for k in range(6):
        a = TAU * k / 6 + 0.35 * math.sin(k * 1.7)
        radial, across = ring(a)
        reach = length * (0.6 + 0.4 * _h(k, 1.0)) * (0.9 + 0.1 * math.sin(t + k * 1.3))
        path = []
        for i in range(12):
            s = i / 11
            wave = 0.18 * r * s * math.sin(TAU * (1.5 * s - phase) + k * 1.3)
            path.append(BACK * (0.3 * r + reach * s) + radial * r * 0.62 * (1.0 - 0.7 * s) + across * wave
                        + UP * 0.12 * r * s)
        geom.tube(m, path, lambda u, k=k: r * (0.42 + 0.06 * (k % 2)) * (1.0 - u) ** 0.8, 7, GLOW,
                  heat=lambda u, _a: 1.0 - 0.82 * u ** 0.75, view=0.6, flat=lambda u, _a: 0.6)
    inner = [BACK * (0.2 * r + 0.7 * length * s) + UP * 0.05 * r * math.sin(TAU * (s - phase)) for s in
             np.linspace(0.0, 1.0, 10)]
    geom.tube(m, inner, lambda u: r * 0.5 * (1.0 - u) ** 0.7, 8, GLOW, heat=lambda u, _a: 1.15 - 0.6 * u, view=0.8)

    def lick(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 2.0))
        billow.tongue(mm, at + radial * r * 0.25 * s, BACK + radial * 0.3 + UP * 0.2, r * (0.9 - 0.5 * s),
                      r * (0.3 - 0.15 * s), 0.8 - 0.45 * s, j, phase, wave=0.2, curl=0.3, cool=0.7)
    _bits(m, phase, r, length, 2, lick)

    def ember(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 3.0))
        billow.ember(mm, at + radial * r * (0.4 + 0.5 * s) - UP * r * 0.4 * s, BACK, r * 0.07, 1.0 - 0.45 * s,
                     smear=0.0)
    _bits(m, phase, r, length, 4, ember, start=0.5)


def water_tail(m: Mesh, phase: float, r: float, view: np.ndarray, length: float) -> None:
    """A tapering stream of water pulled back off the orb, rippling along its length, two curls peeling off its
    sides, drops breaking off its end and falling, small bubbles."""
    path = [BACK * (0.2 * r + length * s) + UP * 0.08 * r * math.sin(TAU * (1.5 * s - phase)) - UP * 0.12 * r * s * s
            for s in np.linspace(0.0, 1.0, 12)]
    geom.tube(m, path, lambda u: r * 0.62 * (1.0 - u) ** 0.75 * (1.0 + 0.1 * math.sin(TAU * (2.0 * u - phase))), 9,
              GLOW, heat=lambda u, a: 0.9 - 0.3 * u, view=0.8, flat=lambda u, a: 0.75)
    for k in (-1.0, 1.0):
        radial, _ = ring(math.pi / 2 - k * 1.2)
        root = BACK * length * (0.35 + 0.1 * k) + radial * r * 0.3
        billow.tongue(m, root, BACK + radial * 0.6 + UP * 0.15, length * 0.35, r * 0.2, 0.92, 2.0 + k, phase,
                      wave=0.3, curl=0.2, cool=0.35, waves=1.0)

    def drop(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 4.0))
        geom.blob(mm, at + radial * r * 0.35 * (1.0 + s) - UP * r * 0.7 * s * s, r * (0.16 - 0.07 * s), 1, GLOW,
                  heat=lambda u: 0.9 - 0.2 * s, view=0.9)
    _bits(m, phase, r, length, 3, drop, start=0.7)

    def bubble(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 5.0))
        geom.blob(mm, at + radial * r * 0.7 + UP * r * 0.3 * s, r * 0.07, 0, GLOW, heat=lambda u: 1.0, view=0.0,
                  smooth=False)
    _bits(m, phase, r, length, 3, bubble, start=0.35)


def star_tail(m: Mesh, phase: float, r: float, view: np.ndarray, length: float) -> None:
    """A tapered streak of starlight with two thin streaks fanning off it, sparkles of every size riding back
    along it and twinkling out, star dust scattered wide."""
    streak = [BACK * (0.2 * r + length * s) for s in np.linspace(0.0, 1.0, 8)]
    geom.tube(m, streak, lambda u: r * 0.55 * (1.0 - u) ** 0.9, 8, GLOW, heat=lambda u, a: 0.95 - 0.5 * u, view=0.85)
    for k in (-1.0, 1.0):
        radial, _ = ring(math.pi / 2 + k * 1.3)
        side = [BACK * (0.4 * r + 0.75 * length * s) + radial * r * 0.9 * s for s in np.linspace(0.0, 1.0, 6)]
        geom.tube(m, side, lambda u: r * 0.16 * (1.0 - u), 5, GLOW, heat=lambda u, a: 0.85 - 0.3 * u, view=0.0)

    def sparkle(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 6.0))
        size = r * (0.8 if j % 3 == 0 else 0.5) * math.sin(math.pi * s)
        if size > 0.06 * r:
            geom.star4(mm, at + radial * r * 0.6 * s, size, size * 0.66, r * 0.1, GLOW, heat_core=1.05,
                       heat_tip=0.55, facing=view, waist=0.14)
    _bits(m, phase, r, length, 5, sparkle, start=0.1)

    def dust(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 7.0))
        geom.blob(mm, at + radial * r * (0.4 + 0.9 * s), r * 0.08, 0, SPARK, view=0.0, smooth=False)
    _bits(m, phase, r, length, 8, dust, start=0.3)


def frost_tail(m: Mesh, phase: float, r: float, view: np.ndarray, length: float) -> None:
    """A streak of cold light trailing the arrowhead, ice splinters breaking off and tumbling back, a snowflake
    and glints twinkling out."""
    streak = [BACK * (0.9 * r + length * s) for s in np.linspace(0.0, 1.0, 8)]
    geom.tube(m, streak, lambda u: r * 0.36 * (1.0 - u) ** 0.85, 7, GLOW, heat=lambda u, a: 0.92 - 0.45 * u, view=0.8)

    def splinter(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 11.0))
        size = r * (0.4 - 0.2 * s)
        geom.bipyramid(mm, at + radial * r * 0.4 * (0.5 + s), geom.rot((0.4, 1.0, 0.2), TAU * 0.5 * s + j)
                       @ np.array((0.0, 1.0, 0.3)), size, size * 0.35, 4, LIT, back=0.5, turn=j + s)
    _bits(m, phase, r, length, 3, splinter, start=0.35)

    def flake(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 12.0))
        if j == 0:
            snowflake(mm, at + radial * r * 0.5, r * 0.3 * math.sin(math.pi * s), view, TAU * s / 3, heat=0.95)
        else:
            glint(mm, at + radial * r * 0.6, r * 0.35 * math.sin(math.pi * s), view)
    _bits(m, phase, r, length, 3, flake, start=0.2)


def earth_tail(m: Mesh, phase: float, r: float, view: np.ndarray, length: float) -> None:
    """A stream of dust kicked up behind the boulder, puffs swelling and thinning as they fall behind, pebbles
    dropping out of it."""
    def puff(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 19.0))
        size = r * (0.3 + 0.22 * s)
        thin = s > 0.35
        for k, (u, dist, share) in enumerate(billow_lobes(j)):
            billow_lobe(mm, at + radial * r * 0.3 * s + u * dist * size - UP * r * 0.2 * s, size * share * 1.3,
                        CLOUD_THIN if thin else CLOUD, j * 2.0 + k)
    _bits(m, phase, r, length, 4, puff, start=0.3)

    def pebble(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 13.0))
        geom.rock(mm, at + radial * r * 0.5 - UP * r * 0.9 * s * s, r * (0.17 - 0.06 * s), 60 + j, ROCK,
                  matrix=geom.rot((1.0, 0.3, 0.2), TAU * s + j), facets=5)
    _bits(m, phase, r, length, 3, pebble, start=0.4)


def billow_lobes(j: int):
    return billow.lobes(j * 3.7 + 1.0, 4, rise=0.25)


def billow_lobe(mm: Mesh, at, radius, cls: int, seed: float) -> None:
    billow.lobe(mm, at, radius, cls, 0.5, seed, view=0.0, lit=True, noise=0.0, level=1)


def nature_tail(m: Mesh, phase: float, r: float, view: np.ndarray, length: float) -> None:
    """A ribbon of green life light twisting back from the seed, leaves torn off it tumbling behind, pollen
    drifting up."""
    path = []
    for i in range(14):
        s = i / 13
        radial, _ = ring(TAU * (0.9 * s - phase))
        path.append(BACK * (0.5 * r + length * s) + radial * r * 0.3 * s)
    geom.tube(m, path, lambda u: r * 0.38 * (1.0 - u) ** 0.8, 7, GLOW, heat=lambda u, a: 1.02 - 0.4 * u, view=0.6,
              flat=lambda u, a: 0.55)

    def leaf(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 14.0))
        spin = geom.rot((0.3, 0.2, 1.0), TAU * 0.8 * s + j)
        geom.leaf(mm, at + radial * r * 0.45 * (0.6 + s) - UP * r * 0.4 * s, spin @ np.array((0.6, 0.8, 0.2)),
                  r * (0.8 - 0.25 * s), r * 0.34, LEAF, curl=0.3, twist=TAU * 0.5 * s + j, steps=6)
    _bits(m, phase, r, length, 3, leaf, start=0.3)

    def pollen(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 15.0))
        geom.blob(mm, at + radial * r * (0.4 + 0.5 * s) + UP * r * 0.5 * s, r * 0.08, 0, GLOW, heat=lambda u: 1.0,
                  view=0.0, smooth=False)
    _bits(m, phase, r, length, 4, pollen, start=0.2)


def sun_tail(m: Mesh, phase: float, r: float, view: np.ndarray, length: float) -> None:
    """A beam of sunlight trailing the sun with two rays fanning off it, cubes of light breaking off and
    turning as they fall behind and cool."""
    beam = [BACK * (0.6 * r + length * s) for s in np.linspace(0.0, 1.0, 8)]
    geom.tube(m, beam, lambda u: r * 0.5 * (1.0 - u) ** 0.9, 8, GLOW, heat=lambda u, a: 1.0 - 0.5 * u, view=0.85)
    for k in (-1.0, 1.0):
        radial, _ = ring(math.pi / 2 + k * 1.2)
        side = [BACK * (0.8 * r + 0.7 * length * s) + radial * r * 0.8 * s for s in np.linspace(0.0, 1.0, 6)]
        geom.tube(m, side, lambda u: r * 0.14 * (1.0 - u), 5, GLOW, heat=lambda u, a: 0.9 - 0.35 * u, view=0.0)

    def cube(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 16.0))
        geom.box(mm, at + radial * r * 0.45 * (0.5 + s), r * (0.3 - 0.15 * s), GLOW, heat=0.98 - 0.45 * s,
                 matrix=geom.rot((0.2, 1.0, 0.4), 0.5 * j + 2.0 * s))
    _bits(m, phase, r, length, 3, cube, start=0.3)


def moon_tail(m: Mesh, phase: float, r: float, view: np.ndarray, length: float) -> None:
    """The moon's misty ribbon drawn out into a long scarf waving behind it, small crescents and star dust
    riding back in it and twinkling out."""
    path = []
    for i in range(16):
        s = i / 15
        radial, across = ring(TAU * 0.25)
        wave = 0.35 * r * math.sin(TAU * (1.0 * s - phase)) * s
        path.append(BACK * (1.6 * r + (length - 1.0 * r) * s) + across * wave + radial * r * 0.2 * (1.0 - s))
    geom.tube(m, path, lambda u: r * 0.36 * (1.0 - u) ** 0.7, 6, GLOW, heat=lambda u, a: 0.72 - 0.25 * u, view=0.4,
              flat=lambda u, a: 0.5)

    def crescent(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 17.0))
        crescent2d(mm, at + radial * r * 0.5, r * (0.3 - 0.12 * s), 0.5, TAU * (0.6 * s + 0.3 * j), view,
                   0.9 - 0.25 * s)
    _bits(m, phase, r, length, 2, crescent, start=0.4)

    def dust(mm, at, s, j):
        radial, _ = ring(TAU * _h(j, 18.0))
        glint(mm, at + radial * r * (0.4 + 0.6 * s), r * 0.28 * math.sin(math.pi * s), view)
    _bits(m, phase, r, length, 4, dust, start=0.3)


TAILS = {"flame": flame_tail, "frost": frost_tail, "water": water_tail, "earth": earth_tail, "nature": nature_tail,
         "sun": sun_tail, "moon": moon_tail, "star": star_tail}


# ---------------------------------------------------------------- sparks
# a spark's poses (played once where the game set it): its share of its life per pose; a spark is a few texels big
# (a quarter to a half of the core), so it reads at the default zoom beside the game's pixel particles
SPARK_LIFE = (0.0, 0.25, 0.5, 0.75, 1.0)


def _flash(s: float) -> float:
    """How big a flashing bit is at share `s` of its life: up at once, out by the end."""
    return math.sin(math.pi * min(1.0, s * 1.2 + 0.15))


def flame_spark(i: int, r: float, view: np.ndarray, form: int) -> Mesh:
    """Embers flicked off the fireball: hot streaks drifting out and up, cooling to dots and going out."""
    m = Mesh()
    s = SPARK_LIFE[i]
    for k in range(1 + form):
        a = TAU * _h(k + 3 * form, 8.0)
        d = np.array((math.cos(a) * 0.8, 0.5, 0.5 + 0.5 * _h(k + form, 9.0)))
        d /= np.linalg.norm(d)
        if s < 1.0:
            billow.ember(m, d * r * (0.2 + 1.1 * s) - UP * 0.3 * r * s * s, d, r * 0.17 * (1.0 - 0.45 * s),
                         1.1 - 0.6 * s, smear=2.2 * (1.0 - s))
    return m


def frost_spark(i: int, r: float, view: np.ndarray, form: int) -> Mesh:
    """An ice splinter flicked off the arrowhead, tumbling and sinking as it shrinks, a glint flashing on it."""
    m = Mesh()
    s = SPARK_LIFE[i]
    if s < 1.0:
        size = r * (0.55 - 0.25 * s)
        geom.bipyramid(m, np.array((0.3, 0.2, 0.2)) * r * (1.0 + s) - UP * r * 0.6 * s * s,
                       geom.rot((0.4, 1.0, 0.2), TAU * 0.6 * s + form) @ np.array((0.0, 1.0, 0.3)), size, size * 0.38,
                       4, LIT, back=0.5, turn=form + s)
    glint(m, np.array((-0.3, 0.0, 0.45)) * r, r * (0.55 + 0.15 * form) * _flash(s), view)
    return m


def water_spark(i: int, r: float, view: np.ndarray, form: int) -> Mesh:
    """Drops flung off the orb: they fly out, fall and shrink."""
    m = Mesh()
    s = SPARK_LIFE[i]
    for k in range(1 + form):
        a = TAU * _h(k + 3 * form, 10.0)
        d = np.array((math.cos(a), 0.4, math.sin(a) * 0.5 + 0.3))
        if s < 1.0:
            geom.blob(m, d * r * (0.2 + 0.9 * s) - UP * r * 0.9 * s * s, r * (0.24 - 0.1 * s), 1, GLOW,
                      heat=lambda u: 0.92 - 0.2 * s, view=0.9)
    return m


def earth_spark(i: int, r: float, view: np.ndarray, form: int) -> Mesh:
    """Pebbles dropping out of the dust, a small puff thinning beside them."""
    m = Mesh()
    s = SPARK_LIFE[i]
    if s < 1.0:
        for k in range(1 + form):
            geom.rock(m, np.array((0.35 - 0.6 * k, 0.1, 0.1)) * r - UP * r * 0.9 * s * s, r * (0.26 - 0.08 * s),
                      70 + k, ROCK, matrix=geom.rot((1.0, 0.3, 0.2), TAU * s + k), facets=5)
        billow_lobe(m, np.array((-0.2, 0.2, 0.3 + 0.3 * s)) * r, r * (0.35 + 0.2 * s), CLOUD_THIN if s > 0.3 else CLOUD,
                    3.0 + form)
    return m


def nature_spark(i: int, r: float, view: np.ndarray, form: int) -> Mesh:
    """A leaf flicked off the tail, tumbling down, pollen drifting up beside it."""
    m = Mesh()
    s = SPARK_LIFE[i]
    if s < 1.0:
        spin = geom.rot((0.3, 0.2, 1.0), TAU * 0.8 * s + form)
        geom.leaf(m, np.array((0.2, 0.1, 0.2 - 0.5 * s)) * r, spin @ np.array((0.6, 0.8, 0.2)), r * (0.8 - 0.2 * s),
                  r * 0.34, LEAF, curl=0.3, twist=TAU * 0.5 * s + form, steps=6)
        geom.blob(m, np.array((-0.35, 0.0, 0.35 + 0.5 * s)) * r, r * 0.12, 0, GLOW, heat=lambda u: 1.0, view=0.0,
                  smooth=False)
    return m


def sun_spark(i: int, r: float, view: np.ndarray, form: int) -> Mesh:
    """A cube of sunlight turning as it falls and cools, a glint flashing off it."""
    m = Mesh()
    s = SPARK_LIFE[i]
    if s < 1.0:
        geom.box(m, np.array((0.2, 0.1, 0.2)) * r - UP * r * 0.5 * s * s, r * (0.4 - 0.15 * s), GLOW,
                 heat=0.98 - 0.45 * s, matrix=geom.rot((0.2, 1.0, 0.4), form + 2.0 * s))
    glint(m, np.array((-0.35, 0.0, 0.4)) * r, r * 0.6 * _flash(s), view, cls=GLOW)
    return m


def moon_spark(i: int, r: float, view: np.ndarray, form: int) -> Mesh:
    """A small crescent tumbling away and fading, star dust twinkling beside it."""
    m = Mesh()
    s = SPARK_LIFE[i]
    if s < 1.0:
        crescent2d(m, np.array((0.2, 0.1, 0.2 + 0.2 * s)) * r, r * (0.45 - 0.15 * s), 0.5, TAU * (0.5 * s + 0.3 * form),
                   view, 0.9 - 0.25 * s)
    glint(m, np.array((-0.4, 0.0, 0.45)) * r, r * 0.45 * _flash(s), view)
    return m


def star_spark(i: int, r: float, view: np.ndarray, form: int) -> Mesh:
    """A sparkle flashing up and twinkling out, a grain of star dust drifting off."""
    m = Mesh()
    s = SPARK_LIFE[i]
    size = r * (0.8 + 0.2 * form) * _flash(s)
    if size > 0.06 * r:
        geom.star4(m, (0.0, 0.0, 0.1 * r * s), size, size * 0.66, r * 0.12, GLOW, heat_core=1.05, heat_tip=0.55,
                   facing=view, waist=0.14)
    if s < 1.0:
        geom.blob(m, np.array((0.5, 0.3, 0.3 + 0.4 * s)) * r, r * 0.1, 0, SPARK, view=0.0, smooth=False)
    return m


SPARKS = {"flame": flame_spark, "frost": frost_spark, "water": water_spark, "earth": earth_spark,
          "nature": nature_spark, "sun": sun_spark, "moon": moon_spark, "star": star_spark}
