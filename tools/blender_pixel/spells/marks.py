"""The ground marks of the bolts' impacts (pure), Documentation/plan/spells.md §5 (user 2026-10-17): what an
impact leaves on the ground for a while, like the slag puddle, then fades in steps (clip `mark`, five poses
played once: the first held 1.2 s, then four steps of 0.3 s as it shrinks and breaks up). Flat on the ground
about the impact's ground centre: a scorch of ash with glowing embers, rime with tiny crystals, a puddle with
a gleam and a ripple, pebbles and cracks, moss with sprouts, a sun-burnt glow, moon dust, star dust with
crystals. The game may hold the first pose longer; nothing of it stands taller than a few centimetres.
"""
from __future__ import annotations

import math

import numpy as np

import effects
import geom
from geom import TAU, Mesh
from look import ASH, DARK, DUST, GLOW, HALO, LEAF, LIT, SMOKE, SPARK, glint, hash01, lump

UP = geom.UP
G = effects.TEXEL_M / 0.0079          # master metres per game metre
LIFT = 0.006 * G                     # a mark lies this far over the ground (above the ground's holdout)
RADIUS = 0.38 * G                    # its full radius
FADE = (1.0, 0.85, 0.66, 0.46, 0.26)  # its size per pose
KEEP = (1.0, 0.85, 0.65, 0.45, 0.25)  # the share of its scattered bits per pose


def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    m = Mesh()
    BUILDERS[effect["element"]](m, p["index"], np.asarray(view, dtype=float))
    return m


def _h(k: int, salt: float) -> float:
    return hash01(k + 1.0, salt)


def patch(m: Mesh, radius: float, cls: int, seed: float, heat: float = 0.6, lit: bool = False,
          jag: float = 0.25, holes: float = 0.0, stretch: float = 1.15, z: float = LIFT) -> None:
    """A flat patch on the ground with a ragged edge (stretched along the way the bolt flew); `holes` leaves out
    a share of its outer cells, so a fading mark breaks up."""
    rings, segs = 4, 28
    edge = [1.0 + jag * (math.sin(5.0 * TAU * k / segs + seed) * 0.6 + (hash01(seed, k, 1.0) - 0.5))
            for k in range(segs)]
    centre = m.vert((0.0, 0.0, z), heat)
    grid = []
    for r in range(1, rings + 1):
        row = []
        for k in range(segs):
            a = TAU * k / segs
            rr = radius * r / rings * (edge[k] if r == rings else 1.0 + (edge[k] - 1.0) * r / rings)
            row.append(m.vert((math.cos(a) * rr, math.sin(a) * rr * stretch, z), heat))
        grid.append(row)
    for k in range(segs):
        m.tri(centre, grid[0][k], grid[0][(k + 1) % segs], cls, 0.0, lit, smooth=False)
    for r in range(rings - 1):
        for k in range(segs):
            if r >= rings - 3 and hash01(seed, r, k) < holes:
                continue
            k2 = (k + 1) % segs
            m.quad(grid[r][k], grid[r + 1][k], grid[r + 1][k2], grid[r][k2], cls, 0.0, lit, smooth=False)


def _scatter(m: Mesh, i: int, count: int, radius: float, maker, salt: float) -> None:
    """Bits strewn over the mark; fewer of them stay at each fading step."""
    for k in range(count):
        if _h(k, salt + 9.0) > KEEP[i]:
            continue
        a = TAU * _h(k, salt)
        d = math.sqrt(_h(k, salt + 1.0)) * radius
        maker(m, np.array((math.cos(a) * d, math.sin(a) * d * 1.15, LIFT)), k)


FLAME_BURN = 10        # the flame mark's burning poses (flickering low flames), then
FLAME_DIE = 3          # poses of dying flames, embers and smoke, then the ash fades in the five usual steps


def flame(m: Mesh, i: int, view: np.ndarray) -> None:
    """A burning patch: low flames flickering on a scorch of ash, licking and lowering pose by pose as they burn
    down; then they die into embers and curls of smoke, and the ash with its last embers fades like the other
    marks. The flames wear the flame's heat tones (effects.fire_heats), so the game draws them as its living,
    see-through fire."""
    if i < FLAME_BURN + FLAME_DIE:
        burn = 1.0 - 0.45 * i / FLAME_BURN if i < FLAME_BURN else 0.35 * (1.0 - (i - FLAME_BURN) / FLAME_DIE)
        patch(m, RADIUS, ASH, 1.0, heat=0.3)
        patch(m, RADIUS * 0.6, DARK, 2.0, heat=0.0, lit=False, jag=0.3, z=LIFT * 1.5)
        _licks(m, i, burn)
        if i >= FLAME_BURN - 2:
            for k in range(3):
                a = TAU * (k / 3.0 + 0.2)
                w = (i - FLAME_BURN + 2) / (FLAME_DIE + 2)
                at = np.array((math.cos(a) * 0.15, math.sin(a) * 0.12, 0.0)) * G + UP * G * (0.18 + 0.3 * w)
                lump(m, at, 0.05 * G * (0.8 + 0.6 * w), SMOKE, seed=k + i, stretch=(1.3, 1.0, 0.8))
        _scatter(m, 0, 9, RADIUS * 0.8, lambda m, at, k: geom.blob(m, at + UP * 0.01 * G, 0.022 * G, 0, GLOW,
                                                                   heat=lambda u: 0.95, view=0.0, smooth=False), 3.0)
        return
    i -= FLAME_BURN + FLAME_DIE - 1
    i = min(i, len(FADE) - 1)
    r = RADIUS * FADE[i]
    patch(m, r, ASH, 1.0, heat=0.3, holes=0.15 * i)
    patch(m, r * 0.55, DARK, 2.0, heat=0.0, lit=False, jag=0.3, z=LIFT * 1.5)
    _scatter(m, i, 9, r * 0.8, lambda m, at, k: geom.blob(m, at + UP * 0.01 * G, 0.022 * G, 0, GLOW,
                                                          heat=lambda u: 0.95 - 0.12 * i, view=0.0, smooth=False), 3.0)


def _licks(m: Mesh, i: int, burn: float) -> None:
    """Low flames over the scorch: each its own height and sway, flickering by a stable per-pose pattern."""
    for k in range(9):
        a = TAU * _h(k, 30.0)
        d = (0.25 + 0.75 * math.sqrt(_h(k, 31.0))) * RADIUS * 0.85
        base = np.array((math.cos(a) * d, math.sin(a) * d * 1.15, 0.0))
        edge = 1.0 - 0.55 * d / RADIUS
        flick = 0.6 + 0.4 * hash01(k + 1.0, i + 1.0, 32.0)
        tall = 0.5 * G * burn * edge * flick
        if tall < 0.03 * G:
            continue
        lick = hash01(k + 1.0, i + 1.0, 33.0) * TAU
        path = []
        for u in np.linspace(0.0, 1.0, 9):
            wave = np.array((math.sin(TAU * 0.9 * u + lick), math.cos(TAU * 0.7 * u + lick), 0.0)) * 0.05 * G * u
            path.append(base + UP * tall * u + wave)
        geom.tube(m, path, lambda u, w=0.055 * G * (0.6 + 0.6 * edge): w * math.sin(math.pi * min(1.0, 0.3 + 0.75 * u)),
                  7, GLOW, heat=lambda u, b: (0.98 + 0.15 * burn) * (1.0 - 0.72 * u ** 0.85), view=0.6,
                  flat=lambda u, b: 0.6, cap=False)


def frost(m: Mesh, i: int, view: np.ndarray) -> None:
    """Rime on the ground with tiny ice crystals standing in it and a glint, melting away from its edge."""
    r = RADIUS * FADE[i]
    patch(m, r, HALO, 4.0, heat=0.62, holes=0.2 * i)
    _scatter(m, i, 10, r * 0.85, lambda m, at, k: geom.bipyramid(
        m, at, UP + np.array((_h(k, 1.0) - 0.5, _h(k, 2.0) - 0.5, 0.0)), 0.06 * G * (0.6 + 0.6 * _h(k, 3.0)),
        0.02 * G, 4, LIT, back=0.1, turn=k), 5.0)
    if i <= 2:
        glint(m, np.array((0.1, -0.05, 0.05)) * G + view * 0.05 * G, 0.06 * G * (1.0 - 0.3 * i), view)


def water(m: Mesh, i: int, view: np.ndarray) -> None:
    """A puddle with a gleam on it and a ripple running out, drying from its edge."""
    r = RADIUS * FADE[i]
    patch(m, r, GLOW, 6.0, heat=0.55, jag=0.15, holes=0.1 * i)
    patch(m, r * 0.5, GLOW, 7.0, heat=0.7, jag=0.2, z=LIFT * 1.5)
    if i <= 3:
        path = [np.array((math.cos(TAU * k / 20) * r * (0.55 + 0.12 * i), math.sin(TAU * k / 20) * r * (0.55 + 0.12 * i)
                          * 1.15, LIFT * 2.0)) for k in range(21)]
        geom.tube(m, path, lambda u: 0.012 * G, 4, GLOW, heat=lambda u, a: 0.9, view=0.0, cap=False)
    geom.blob(m, np.array((-0.08, -0.1, 0.0)) * G * FADE[i] + UP * LIFT * 2.0,
              (0.05 * G * FADE[i], 0.03 * G * FADE[i], 0.004 * G), 1, SPARK, view=0.0)


def earth(m: Mesh, i: int, view: np.ndarray) -> None:
    """Loose earth with cracks running out of it and pebbles strewn over it; the cracks close, the dust settles,
    the pebbles stay longest."""
    r = RADIUS * FADE[i]
    patch(m, r * 0.7, DUST, 8.0, lit=True, holes=0.2 * i)
    if i <= 3:
        for k in range(6):
            a = TAU * k / 6 + 0.4 * _h(k, 1.0)
            pts = [np.array((math.cos(a + 0.25 * math.sin(j)) * r * (0.2 + 0.85 * j / 4),
                             math.sin(a + 0.25 * math.sin(j)) * r * (0.2 + 0.85 * j / 4) * 1.15, LIFT * 2.0))
                   for j in range(5)]
            geom.tube(m, pts, lambda u: 0.012 * G * (1.0 - u), 4, DARK, heat=lambda u, b: 0.0, view=0.0, lit=True,
                      cap=False)
    for k in range(8):
        if _h(k, 19.0) > (1.0, 0.95, 0.85, 0.7, 0.5)[i]:
            continue
        a = TAU * _h(k, 11.0)
        d = math.sqrt(_h(k, 12.0)) * RADIUS * 0.9
        geom.rock(m, np.array((math.cos(a) * d, math.sin(a) * d * 1.15, 0.02 * G)),
                  0.035 * G * (0.6 + 0.6 * _h(k, 13.0)), 90 + k, LIT, facets=5)


def nature(m: Mesh, i: int, view: np.ndarray) -> None:
    """A patch of moss with sprouts and a few pale flowers standing in it, wilting back into the ground."""
    r = RADIUS * FADE[i]
    patch(m, r, LEAF, 14.0, heat=0.2, holes=0.18 * i)
    sprout = 1.0 - 0.18 * i
    _scatter(m, i, 9, r * 0.8, lambda m, at, k: geom.leaf(
        m, at, UP + np.array((_h(k, 1.0) - 0.5, _h(k, 2.0) - 0.5, 0.0)) * (0.8 + 0.4 * i),
        0.07 * G * sprout, 0.03 * G, LEAF, curl=0.4 + 0.2 * i, twist=k, steps=4), 15.0)
    _scatter(m, i, 4, r * 0.7, lambda m, at, k: geom.blob(m, at + UP * 0.03 * G * sprout, 0.018 * G, 0, GLOW,
                                                          heat=lambda u: 1.0, view=0.0, smooth=False), 16.0)


def sun(m: Mesh, i: int, view: np.ndarray) -> None:
    """A sun-burnt glow on the ground, white-gold at its heart, sparkles rising from it, cooling to amber."""
    r = RADIUS * FADE[i] * 0.85
    patch(m, r, GLOW, 17.0, heat=0.62 - 0.06 * i, holes=0.15 * i)
    patch(m, r * 0.45, GLOW, 18.0, heat=0.95 - 0.1 * i, z=LIFT * 1.5)
    _scatter(m, i, 6, r, lambda m, at, k: glint(m, at + UP * (0.04 + 0.08 * _h(k, 1.0)) * G, 0.04 * G, view,
                                                cls=GLOW), 19.0)


def moon(m: Mesh, i: int, view: np.ndarray) -> None:
    """Pale moon dust strewn over the ground with tiny glints, thinning out."""
    r = RADIUS * FADE[i]
    patch(m, r, HALO, 20.0, heat=0.5, holes=0.25 + 0.15 * i)
    _scatter(m, i, 7, r * 0.85, lambda m, at, k: glint(m, at + UP * 0.02 * G, 0.03 * G * (0.6 + 0.6 * _h(k, 1.0)),
                                                       view), 21.0)


def star(m: Mesh, i: int, view: np.ndarray) -> None:
    """Glittering star dust with small violet crystals in it, twinkling out."""
    r = RADIUS * FADE[i]
    patch(m, r, HALO, 22.0, heat=0.52, holes=0.25 + 0.15 * i)
    _scatter(m, i, 6, r * 0.8, lambda m, at, k: geom.bipyramid(
        m, at, UP + np.array((_h(k, 1.0) - 0.5, _h(k, 2.0) - 0.5, 0.0)), 0.06 * G * (0.6 + 0.6 * _h(k, 3.0)),
        0.02 * G, 4, LIT, back=0.1, turn=k), 23.0)
    _scatter(m, i, 6, r, lambda m, at, k: glint(m, at + UP * 0.03 * G, 0.035 * G, view), 24.0)


BUILDERS = {"flame": flame, "frost": frost, "water": water, "earth": earth, "nature": nature, "sun": sun,
            "moon": moon, "star": star}
