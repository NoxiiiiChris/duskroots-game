"""The launch bursts of the bolts (pure), Documentation/plan/spells.md §5 (user 2026-10-17: stronger): what
bursts at the caster's hand as the bolt leaves it, five poses played once (clip `launch`). Pose 0 is the flash
in the element's own shape (a bloom of fire petals, a six-pointed ice star, a crown of spray, a burst of rock
and dust, a whirl of leaves, a radiant sun star, a crescent flash, a great sparkle), white-hot at its heart;
then the element's pieces fly out in a cone ahead, smeared along their way, cooling and shrinking, and what
the element leaves (smoke, mist, dust, pollen, light, star dust) hangs on and thins out. Modelled about the
hand, the bolt's flight toward -Y.
"""
from __future__ import annotations

import math

import numpy as np

import effects
import geom
from geom import TAU, Mesh
from look import (DUST, GLOW, LEAF, LIT, SMOKE, Y, bubble, burst, crescent2d, glint, lead, lump, mist, screen,
                  snowflake, streak)

UP = geom.UP
# the pieces' and the flash's scale against the core's radius
SCALE = 1.5
# how far the pieces fly against the shared burst reach (the burst stays inside the bolt's 96 x 128 frame)
REACH = 0.8
FLASH = (1.0, 0.62, 0.3, 0.0, 0.0)      # the flash's size per pose


def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    r = effect["size_px"] / 2.0 * effects.TEXEL_M * SCALE
    v = np.asarray(view, dtype=float)
    i = p["index"]
    m = Mesh()
    look = BUILDERS[effect["element"]]
    if FLASH[i] > 0.0:
        look["flash"](m, r * FLASH[i], v, i)
        geom.blob(m, (0.0, 0.0, 0.0), r * 0.3 * FLASH[i], 2, GLOW, heat=lambda u: 1.15, view=0.3)
    if i > 0:
        look["pieces"](m, (i - 1) / (p["count"] - 2), r * REACH, v)
    return m


def _petals(m: Mesh, r: float, view: np.ndarray, count: int, length: float, width: float, heat: float,
            turn: float, cls: int = GLOW) -> None:
    """A flash of `count` tapering petals facing the viewer round the middle."""
    right, up = screen(view)
    for k in range(count):
        a = turn + TAU * k / count
        d = math.cos(a) * right + math.sin(a) * up
        geom.tube(m, [d * r * 0.15, d * r * length * 0.55, d * r * length], lambda u: r * width * (1.0 - u) ** 0.8,
                  6, cls, heat=lambda u, b: heat * (1.0 - 0.45 * u), view=0.2, flat=lambda u, b: 0.5)


def _smoke(m: Mesh, r: float, s: float, seed: float, thin: bool = False, heat: float = 0.55) -> None:
    """What the burst leaves hanging ahead of the hand: smoke rising (fire), or thin mist (ice, moon)."""
    if s <= 0.25:
        return
    w = (s - 0.25) / 0.75
    for k in range(3):
        at = np.array(((k - 1) * 0.35 * r, -r * (0.5 + 0.5 * w) - 0.2 * r * k, r * (0.2 + 0.6 * w)))
        size = r * (0.22 + 0.18 * w) * (1.0 - 0.5 * max(0.0, w - 0.6) / 0.4)
        if thin:
            mist(m, at, size * 1.2, seed + k, heat, count=3)
        else:
            lump(m, at, size, SMOKE, seed=seed + k, lit=True)


# ---------------------------------------------------------------- flashes
def _flash_flame(m, r, view, i):
    _petals(m, r, view, 7, 1.1, 0.26, 1.05, 0.3 + 0.4 * i)


def _flash_frost(m, r, view, i):
    right, up = screen(view)
    for k in range(6):
        a = TAU * k / 6 + 0.26
        geom.bipyramid(m, (0.0, 0.0, 0.0), math.cos(a) * right + math.sin(a) * up, r * (1.05 if k % 2 else 0.75),
                       r * 0.16, 4, GLOW, heat=1.0, back=0.0, view=0.3, lit=False, tip_heat=0.7, turn=0.4)
    snowflake(m, view * 0.1 * r, r * 0.55, view, 0.0, heat=1.0)


def _flash_water(m, r, view, i):
    bubble(m, (0.0, 0.0, 0.0), r * 0.75, view, 0.95)
    burst(m, r, 0.15, 9, lambda m, at, d, k, s, j: geom.blob(m, at, r * 0.13, 1, GLOW, heat=lambda u: 0.95,
                                                             view=0.8), seed=21, cone=math.pi, reach=(0.9, 1.0))


def _flash_earth(m, r, view, i):
    _petals(m, r, view, 6, 0.9, 0.22, 1.0, 0.2, cls=GLOW)
    burst(m, r, 0.2, 6, lambda m, at, d, k, s, j: geom.rock(m, at, r * 0.18, 60 + j, LIT, facets=5), seed=22,
          cone=math.pi, reach=(0.7, 0.8))


def _flash_nature(m, r, view, i):
    right, up = screen(view)
    for k in range(6):
        a = TAU * k / 6 + 0.3 * i
        d = math.cos(a) * right + math.sin(a) * up
        geom.leaf(m, d * r * 0.2, d + view * 0.2, r * 0.8, r * 0.3, LEAF, curl=0.4, twist=0.5, steps=6)


def _flash_sun(m, r, view, i):
    _petals(m, r, view, 8, 1.25, 0.16, 1.1, 0.0)
    _petals(m, r, view, 8, 0.7, 0.14, 1.0, math.pi / 8)


def _flash_moon(m, r, view, i):
    crescent2d(m, (0.0, 0.0, 0.0), r * 0.95, 0.55, lead(view), view, 1.0, span=1.25)
    glint(m, view * 0.1 * r, r * 0.6, view, cls=GLOW)


def _flash_star(m, r, view, i):
    geom.star4(m, (0.0, 0.0, 0.0), r * 1.35, r * 0.95, r * 0.25, GLOW, heat_core=1.15, heat_tip=0.6, facing=view,
               turn=math.pi / 2, waist=0.12)
    right, up = screen(view)
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        glint(m, (math.cos(a) * right + math.sin(a) * up) * r * 0.95, r * 0.32, view, cls=GLOW)


# ---------------------------------------------------------------- pieces (s: 0..1 over the poses after the flash)
def _tongue(m: Mesh, at, d, size: float, r: float, heat: float) -> None:
    streak(m, at, d, r * 0.55 * size, r * 0.2 * size, heat)


def _pieces_flame(m, s, r, view):
    burst(m, r, s, 9, lambda m, at, d, k, s2, j: _tongue(m, at, d, k, r, 1.05 - 0.55 * s), seed=11, cone=0.95)
    burst(m, r, s, 4, lambda m, at, d, k, s2, j: geom.blob(m, at, r * 0.07, 0, GLOW, heat=lambda u: 1.0, view=0.0,
                                                            smooth=False), seed=31, cone=1.3, reach=(0.5, 1.4))
    _smoke(m, r, s, 1.0)


def _pieces_frost(m, s, r, view):
    burst(m, r, s, 8, lambda m, at, d, k, s2, j: geom.bipyramid(m, at, d, r * 0.5 * k, r * 0.15 * k, 4, GLOW,
                                                                 heat=0.95 - 0.3 * s, back=0.4, turn=j, view=0.3,
                                                                 lit=False, tip_heat=0.7), seed=12, cone=0.9)
    if s < 0.9:
        snowflake(m, -Y * r * (0.5 + 0.6 * s) + UP * 0.3 * r, r * 0.3 * (1.0 - 0.5 * s), view, s * 2.0, 0.95)
    _smoke(m, r, s, 2.0, thin=True)


def _pieces_water(m, s, r, view):
    burst(m, r, s, 10, lambda m, at, d, k, s2, j: geom.blob(m, at - UP * 0.5 * r * s * s, r * 0.15 * k, 1, GLOW,
                                                             heat=lambda u: 0.92 - 0.25 * s, view=0.9),
          seed=13, cone=1.0)
    burst(m, r, s, 3, lambda m, at, d, k, s2, j: streak(m, at, d, r * 0.5 * k, r * 0.12, 0.95), seed=33, cone=0.6)
    if s < 0.8:
        bubble(m, -Y * r * 0.6 + UP * r * (0.3 + 0.5 * s), r * 0.18, view, 0.95)


def _pieces_earth(m, s, r, view):
    burst(m, r, s, 8, lambda m, at, d, k, s2, j: geom.rock(m, at - UP * 0.6 * r * s * s, r * 0.2 * k, 50 + j, LIT,
                                                            facets=5, matrix=geom.rot(d, TAU * s)), seed=14, cone=0.9)
    burst(m, r, s, 4, lambda m, at, d, k, s2, j: lump(m, at, r * 0.3 * (0.6 + 0.6 * s), DUST, seed=j * 1.3),
          seed=15, cone=0.7, reach=(0.2, 1.0), shrink=0.0)


def _pieces_nature(m, s, r, view):
    burst(m, r, s, 7, lambda m, at, d, k, s2, j: geom.leaf(m, at, d + UP * 0.2, r * 0.6 * k, r * 0.28 * k, LEAF,
                                                            curl=0.3, twist=j + TAU * s * 0.5, steps=5),
          seed=16, cone=0.95)
    burst(m, r, s, 6, lambda m, at, d, k, s2, j: geom.blob(m, at + UP * 0.4 * r * s, r * 0.09 * k, 0, GLOW,
                                                            heat=lambda u: 1.0, view=0.0, smooth=False),
          seed=17, cone=1.2)


def _pieces_sun(m, s, r, view):
    burst(m, r, s, 10, lambda m, at, d, k, s2, j: _tongue(m, at, d, k * 1.1, r, 1.08 - 0.45 * s), seed=18, cone=1.1)
    burst(m, r, s, 4, lambda m, at, d, k, s2, j: geom.box(m, at, r * 0.18 * k, GLOW, heat=1.0 - 0.4 * s,
                                                           matrix=geom.rot(d, TAU * s)), seed=38, cone=0.8)


def _pieces_moon(m, s, r, view):
    right, up = screen(view)
    a0 = lead(view)
    axis = math.cos(a0) * right + math.sin(a0) * up
    reach = 0.5 + 0.55 * s
    crescent2d(m, (0.0, 0.0, 0.0), r * reach, 0.45 * (1.0 - 0.6 * s), a0, view, 0.95 - 0.3 * s, span=1.1)
    for k in range(3):
        glow = max(0.0, 1.0 - abs(s - 0.3 * k) * 2.5)
        glint(m, axis * r * (0.4 + 0.5 * s) + (-math.sin(a0) * right + math.cos(a0) * up) * r * (k - 1) * 0.6,
              r * 0.35 * glow, view)
    _smoke(m, r, s, 3.0, thin=True)


def _pieces_star(m, s, r, view):
    burst(m, r, s, 7, lambda m, at, d, k, s2, j: geom.star4(m, at, r * 0.42 * k, r * 0.3 * k, r * 0.08, GLOW,
                                                             heat_core=1.05, heat_tip=0.5, facing=view),
          seed=19, cone=1.0)
    burst(m, r, s, 8, lambda m, at, d, k, s2, j: geom.blob(m, at, r * 0.06, 0, GLOW, heat=lambda u: 0.9, view=0.0,
                                                            smooth=False), seed=39, cone=1.4, reach=(0.5, 1.4))


BUILDERS = {
    "flame": {"flash": _flash_flame, "pieces": _pieces_flame},
    "frost": {"flash": _flash_frost, "pieces": _pieces_frost},
    "water": {"flash": _flash_water, "pieces": _pieces_water},
    "earth": {"flash": _flash_earth, "pieces": _pieces_earth},
    "nature": {"flash": _flash_nature, "pieces": _pieces_nature},
    "sun": {"flash": _flash_sun, "pieces": _pieces_sun},
    "moon": {"flash": _flash_moon, "pieces": _pieces_moon},
    "star": {"flash": _flash_star, "pieces": _pieces_star},
}
