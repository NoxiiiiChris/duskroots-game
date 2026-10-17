"""The trail puffs of the bolt cores (pure), Documentation/plan/spells.md §5. User 2026-10-17: trails are puffs
plus the game's particles, with plenty of variation at high-end indie quality while staying cheap at runtime.

What a core sheds as it flies: the game sets one down every 0.35 m of the bolt's way and leaves it to play its
five poses there (clips `trail_a`, `trail_b`, `trail_c`, played once, set down in turn so no two neighbours are
alike). Each element's puff is layered matter that cools as it goes: a flame wisp with sparks spitting off and
smoke curling up at its end; ice flakes, a snowflake, cold mist and a glint; a water streak breaking into drops
with spray and a bubble; a dust streak with pebbles and sand; leaves of three shapes with pollen; cubes and
shards of sunlight with rays; moon mist with star dust and small crescents; sparkles of every size in a dust
trail. Modelled about the spot it is set down, the core's flight toward -Y (a puff lies along the way it was
shed on). The three forms differ by their own stable seeds, never by a random draw.
"""
from __future__ import annotations

import math

import numpy as np

import effects
import geom
from geom import TAU, Mesh
from look import (DUST, GLOW, LEAF, LIT, SMOKE, Y, bubble, crescent2d, glint, hash01, lump, mist, ring, snowflake,
                  streak)

UP = geom.UP
X = np.array((1.0, 0.0, 0.0))
# a puff's scale against the core's radius: big enough to read as a piece of the core's matter
SCALE = 1.7
# the share of the clip a pose shows at most (its last pose keeps some remains, then it is gone)
LAST = 0.8


def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    radius = effect["size_px"] / 2.0 * effects.TEXEL_M * SCALE
    form = effect["clips"][p["clip"]].get("form", 0)
    return BUILDERS[effect["element"]](p["phase"] / LAST, radius, np.asarray(view, dtype=float), form)


def _h(form: int, k: int, salt: float) -> float:
    return hash01(form + 1.0, k + 1.0, salt)


def _wisp(m: Mesh, r: float, s: float, length: float, width: float, heat: float, form: int, cls: int = GLOW,
          lift: float = 0.0, wave: float = 0.25, flat: float = 0.55, side: float = 0.0) -> None:
    """A tongue lying along the way (from ahead to behind), thinning toward its tail, waving across."""
    path = []
    ph = form * 1.7
    for i in range(10):
        u = i / 9
        path.append(np.array((side * r + wave * r * math.sin(math.pi * 1.5 * u + s * 3.0 + ph) * u,
                              r * length * (u - 0.4), lift * r + 0.15 * r * u * u)))
    geom.tube(m, path, lambda u: r * width * math.sin(math.pi * min(1.0, 0.15 + u * 0.95)) ** 0.6, 7, cls,
              heat=lambda u, a: heat * (1.0 - 0.5 * u), view=0.6, flat=lambda u, a: flat)


def _sparks(m: Mesh, r: float, s: float, form: int, count: int, heat: float, reach: float = 0.9,
            up: float = 0.6, cls: int = GLOW) -> None:
    """Sparks spitting off sideways and up, smeared along their way, cooling and shortening."""
    if s >= 1.0:
        return
    for k in range(count):
        a = TAU * _h(form, k, 1.0)
        d = np.array((math.cos(a), 0.4 * (_h(form, k, 2.0) - 0.5), up * (0.4 + _h(form, k, 3.0))))
        d /= np.linalg.norm(d)
        at = d * r * (0.25 + reach * s) + Y * r * (_h(form, k, 4.0) - 0.5) * 0.6 - UP * 0.25 * r * s * s
        streak(m, at, d - UP * 0.4 * s, r * 0.28 * (1.0 - 0.5 * s), r * 0.07, heat * (1.0 - 0.45 * s), cls)


def _smoke(m: Mesh, r: float, s: float, form: int, start: float, count: int = 3, size: float = 0.32) -> None:
    """Smoke that rises where the matter has burnt out: lumps swelling, drifting up, thinning to wisps."""
    if s < start:
        return
    w = (s - start) / max(1.0 - start, 1e-6)
    for k in range(count):
        grow = size * (0.45 + 0.75 * w) * (1.0 - 0.55 * max(0.0, w - 0.6) / 0.4) * (1.0 - 0.15 * k)
        at = np.array(((_h(form, k, 5.0) - 0.5) * 0.6 * r, (k - 1) * 0.35 * r, r * (0.35 + 0.9 * w + 0.15 * k)))
        lump(m, at, r * grow, SMOKE, seed=form * 3.0 + k, lit=True)


def _motes(m: Mesh, r: float, s: float, form: int, count: int, heat: float, size: float = 0.09,
           rise: float = 0.5) -> None:
    for k in range(count):
        a = TAU * _h(form, k, 6.0)
        radial, _ = ring(a)
        at = radial * r * (0.3 + 0.45 * s) + UP * r * (0.15 + rise * s) + Y * r * (_h(form, k, 7.0) - 0.5) * 0.8
        k_size = size * (1.0 - s) * (0.7 + 0.6 * _h(form, k, 8.0))
        if k_size > 0.02:
            geom.blob(m, at, r * k_size, 0, GLOW, heat=lambda u: heat, view=0.0, smooth=False)


# ---------------------------------------------------------------- elements
def flame(s: float, r: float, view: np.ndarray, form: int) -> Mesh:
    """A flame wisp torn off the fireball: hot, then cooling from yellow to red as it shrinks and rises and
    splits into licks; sparks spit off it, embers drift up and smoke curls up where it burns out."""
    m = Mesh()
    size = 1.0 - 0.55 * s
    if s < 0.55:
        _wisp(m, r, s, (1.45 + 0.2 * form) * size, (0.4 + 0.05 * form) * size, 1.05 - 0.75 * s, form,
              lift=0.35 * s, wave=0.2 + 0.08 * form)
    elif s < 0.95:
        for k in (-1.0, 1.0):
            geom.blob(m, (k * 0.25 * r, k * 0.2 * r, 0.45 * r * s), r * 0.2 * size, 1, GLOW,
                      heat=lambda u: 0.5 - 0.3 * s, view=0.5, smooth=False)
    _sparks(m, r, s, form, 3 + form % 2, 1.05)
    _motes(m, r, s, form, 2, 0.9, size=0.1, rise=0.8)
    _smoke(m, r, s, form, 0.45)
    return m


def frost(s: float, r: float, view: np.ndarray, form: int) -> Mesh:
    """Ice shed by the arrowhead: crystal flakes tumbling and sinking as they shrink, a snowflake turning, a puff
    of cold mist spreading thin, a glint flashing."""
    m = Mesh()
    for k in range(2 + form % 2):
        a = TAU * _h(form, k, 1.0)
        radial, _ = ring(a)
        at = radial * r * (0.3 + 0.35 * s) + Y * r * (k - 1) * 0.4 - UP * 0.35 * r * s
        size = 0.34 * (1.0 - 0.6 * s) * (0.75 + 0.4 * _h(form, k, 2.0))
        if s < 1.0:
            geom.bipyramid(m, at, geom.rot((0.4, 1.0, 0.2), math.pi * s + k + form) @ np.array((0.0, -1.0, 0.3)),
                           r * size, r * size * 0.4, 4, GLOW, heat=0.95 - 0.4 * s, back=0.6, turn=k + s,
                           view=0.3, lit=False, tip_heat=0.7)
    if s < 0.95:
        snowflake(m, np.array((0.25 - 0.5 * (form % 2), 0.15, 0.3 + 0.2 * s)) * r, r * 0.32 * (1.0 - 0.4 * s), view,
                  turn=0.5 * s + form, heat=1.0 - 0.3 * s)
    if 0.2 <= s < 1.0:
        w = (s - 0.2) / 0.8
        mist(m, np.array((0.0, 0.0, 0.1 * r)), r * (0.32 + 0.15 * w) * (1.0 - 0.5 * w), form * 5.0, 0.6 - 0.2 * w,
             count=3)
    glint(m, np.array((0.3, -0.2, 0.25)) * r, r * 0.45 * max(0.0, 1.0 - abs(s - 0.15 * form) * 2.4), view)
    return m


def water(s: float, r: float, view: np.ndarray, form: int) -> Mesh:
    """A streak of water flung off the orb breaking into drops that fall and shrink, fine spray drifting out, a
    bubble floating up and bursting."""
    m = Mesh()
    if s < 0.3:
        _wisp(m, r, s, 1.3 + 0.15 * form, 0.24, 0.95, form, wave=0.15, flat=0.7)
    for k in range(4):
        if s < 0.2 or s >= 1.0:
            continue
        at = ((_h(form, k, 1.0) - 0.5) * 0.4 * r, (k - 1.5) * 0.38 * r, 0.1 * r - 0.7 * r * s * s)
        geom.blob(m, at, r * 0.16 * (1.0 - 0.55 * s) * (0.7 + 0.6 * _h(form, k, 2.0)), 1, GLOW,
                  heat=lambda u: 0.92 - 0.25 * s, view=0.9)
    for k in range(5):
        if 0.15 <= s < 1.0:
            a = TAU * _h(form, k, 3.0)
            radial, _ = ring(a)
            geom.blob(m, radial * r * (0.35 + 0.6 * s) + UP * r * 0.2 * s, r * 0.06, 0, GLOW, heat=lambda u: 0.98,
                      view=0.0, smooth=False)
    if 0.1 <= s < 0.85:
        bubble(m, np.array((0.3 - 0.6 * (form % 2), 0.1, 0.2 + 0.6 * s)) * r, r * (0.16 + 0.06 * s), view, 0.95)
    return m


def earth(s: float, r: float, view: np.ndarray, form: int) -> Mesh:
    """A streak of loose dust that swells a little, drifts apart and thins out; pebbles of three sizes and grains
    of sand dropping out of it."""
    m = Mesh()
    if s < 1.0:
        for k in range(5):
            swell = (0.16 + 0.12 * math.sin(math.pi * min(1.0, s * 1.4))) * (1.0 - 0.6 * s) * (1.0 - 0.1 * abs(k - 2))
            at = np.array(((_h(form, k, 3.0) - 0.5) * 0.4 * r * (1.0 + s), (k - 2) * 0.32 * r * (1.0 + 0.4 * s),
                           0.1 * r + 0.3 * r * s * _h(form, k, 4.0)))
            lump(m, at, r * swell, DUST, seed=form * 2.0 + k)
    for k, size in enumerate((0.2, 0.14, 0.09)[: 2 + form % 2]):
        if s < 1.0:
            at = ((_h(form, k, 5.0) - 0.5) * 0.6 * r, (k - 1) * 0.3 * r, -0.15 * r - 0.95 * r * s * s)
            geom.rock(m, at, r * size, 40 + k + 7 * form, LIT, matrix=geom.rot((1.0, 0.3, 0.2), TAU * s + k),
                      facets=5)
    for k in range(4):
        if 0.1 <= s < 1.0:
            at = ((_h(form, k, 6.0) - 0.5) * 0.9 * r, (_h(form, k, 7.0) - 0.5) * 0.9 * r, -0.6 * r * s * s)
            geom.box(m, at, r * 0.07, LIT, lit=True, matrix=geom.rot(UP, k))
    return m


def nature(s: float, r: float, view: np.ndarray, form: int) -> Mesh:
    """Leaves shed by the tail (a long one, a broad one or two small ones by form) tumbling down and away,
    pollen drifting up and fading."""
    m = Mesh()
    shapes = ((0.92, 0.32), (0.66, 0.44), (0.5, 0.26))
    count = 2 if form == 2 else 1
    for k in range(count):
        length, width = shapes[form]
        spin = geom.rot((0.3 + 0.2 * k, 0.2, 1.0), TAU * (0.75 + 0.2 * form) * s + k)
        base = np.array((0.15 * r - 0.4 * r * k, 0.2 * r * s + 0.3 * r * k, 0.1 * r - 0.45 * r * s))
        if s < 1.0:
            geom.leaf(m, base, spin @ np.array((0.6, 0.8, 0.2)), r * length * (1.0 - 0.3 * s), r * width, LEAF,
                      curl=0.3, twist=TAU * 0.5 * s + form, steps=6)
    _motes(m, r, s, form, 4, 1.0, size=0.1, rise=0.7)
    return m


def sun(s: float, r: float, view: np.ndarray, form: int) -> Mesh:
    """Cubes and shards of sunlight dropping off the sun, spreading and turning as they cool, two short rays
    flashing out from their middle, sparks."""
    m = Mesh()
    for k in range(3 + form % 2):
        a = TAU * (_h(form, k, 1.0))
        radial, _ = ring(a)
        at = radial * r * (0.2 + 0.55 * s) + Y * r * (k - 1.5) * 0.3
        size = 0.32 * (1.0 - 0.65 * s) * (0.7 + 0.5 * _h(form, k, 2.0))
        if s < 1.0:
            geom.box(m, at, r * size, GLOW, heat=1.0 - 0.55 * s, matrix=geom.rot((0.2, 1.0, 0.4), 0.5 * k + s * 2.0))
    if s < 0.5:
        for k in range(2):
            a = TAU * _h(form, k, 3.0)
            d = np.array((math.cos(a), 0.0, math.sin(a)))
            streak(m, d * r * (0.5 + 0.6 * s), d, r * 0.55 * (1.0 - s), r * 0.08, 1.0 - 0.4 * s)
    _sparks(m, r, s, form, 2, 1.0, reach=1.0, up=0.3)
    glint(m, (0.0, 0.0, 0.0), r * 0.5 * max(0.0, 1.0 - 2.2 * s), view, cls=GLOW)
    return m


def moon(s: float, r: float, view: np.ndarray, form: int) -> Mesh:
    """A ribbon of moon mist curling and thinning out, star dust twinkling in it, a small crescent tumbling."""
    m = Mesh()
    if s < 1.0:
        _wisp(m, r, s, 1.6 * (1.0 - 0.3 * s), 0.3 * (1.0 - 0.6 * s), 0.7 - 0.35 * s, form,
              wave=0.35 + 0.2 * s, flat=0.45)
    for k in range(3):
        glow = max(0.0, math.sin(math.pi * min(1.0, max(0.0, s * 1.4 - 0.25 * k + 0.1 * form))))
        at = np.array(((_h(form, k, 1.0) - 0.5) * 0.9, (k - 1) * 0.45, 0.2 + 0.3 * _h(form, k, 2.0))) * r
        glint(m, at, r * (0.24 + 0.16 * (k == form)) * glow, view)
    if s < 0.9:
        crescent2d(m, np.array((0.35 - 0.7 * (form % 2), 0.2, 0.35 + 0.3 * s)) * r, r * 0.22, 0.5,
                   TAU * (0.6 * s + 0.3 * form), view, 0.9 - 0.2 * s)
    return m


def star(s: float, r: float, view: np.ndarray, form: int) -> Mesh:
    """Sparkles of every size flashing up one after another and going out over a trail of fine star dust."""
    m = Mesh()
    spots = ((0.0, -0.3, 0.1), (0.35, 0.25, -0.1), (-0.3, 0.45, 0.3), (0.2, 0.6, 0.4))
    for k, at in enumerate(spots[: 3 + form % 2]):
        glow = max(0.0, math.sin(math.pi * min(1.0, max(0.0, s * 1.3 - k * 0.2 + 0.18 - 0.08 * form))))
        big = 0.55 if k == form else 0.38
        if glow > 0.05:
            geom.star4(m, np.asarray(at) * r, r * big * glow, r * big * 0.68 * glow, r * 0.1, GLOW, heat_core=1.05,
                       heat_tip=0.55, facing=view, turn=0.0, waist=0.14)
    for k in range(6):
        if s < 1.0:
            at = ((_h(form, k, 3.0) - 0.5) * 0.6 * r, (k - 2.5) * 0.25 * r, (_h(form, k, 4.0) - 0.3) * 0.4 * r)
            size = 0.06 * (1.0 - s) * (0.6 + 0.8 * _h(form, k, 5.0))
            if size > 0.02:
                geom.blob(m, at, r * size, 0, GLOW, heat=lambda u: 0.85, view=0.0, smooth=False)
    return m


BUILDERS = {"flame": flame, "frost": frost, "water": water, "earth": earth, "nature": nature, "sun": sun,
            "moon": moon, "star": star}
