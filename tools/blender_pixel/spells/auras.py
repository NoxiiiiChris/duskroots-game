"""The flight auras of the bolt cores (pure), Documentation/plan/spells.md §5 (user 2026-10-17): its own clip
(`aura`, a loop as long as `fly`) for a sprite the game draws just behind the core: arcs of the element's light
circling the core, facing the viewer, a third of a turn per loop, with the element's own motes in them (embers,
ice glints, droplets, sand grains, spores, sparks of sunlight, moon dust, sparkles). Nothing of it lies over the
core's middle, so the core covers nothing of it that matters.
"""
from __future__ import annotations

import math

import numpy as np

import effects
import geom
from geom import TAU, Mesh
from look import DUST, GLOW, HALO, glint, lead, screen

RADIUS = 1.32          # the arcs' middle line, in core radii
ARCS = 3


def pose(p: dict, effect: dict, view=(0.0, -1.0, 0.0)) -> Mesh:
    radius = effect["size_px"] / 2.0 * effects.TEXEL_M
    m = Mesh()
    look = LOOKS[effect["element"]]
    v = np.asarray(view, dtype=float)
    _arcs(m, radius, v, p["phase"], *look["arc"])
    look["motes"](m, radius, v, p["phase"])
    return m


def _arcs(m: Mesh, r: float, view: np.ndarray, t: float, span: float, thick: float, heat: float, jag: float,
          trail: float) -> None:
    """ARCS arcs round the core facing the viewer, each `span` radians long and `thick` core radii thick at its
    middle, tapering to points; `jag` notches the outer edge (flame licks, a corona), `trail` pulls the arcs
    toward the core's back on screen."""
    right, up = screen(view)
    back = lead(view) + math.pi
    for k in range(ARCS):
        a0 = TAU * (k + t) / ARCS
        outer, inner = [], []
        steps = 12
        for i in range(steps + 1):
            u = i / steps
            a = a0 + span * (u - 0.5)
            pull = trail * math.cos(a - back)
            mid = math.sin(math.pi * u)
            notch = 1.0 + jag * (0.5 + 0.5 * math.cos(9.0 * a + TAU * t * 3)) * mid
            d = math.cos(a) * right + math.sin(a) * up
            base = r * (RADIUS + 0.25 * max(0.0, pull))
            outer.append(m.vert(d * (base + r * thick * mid * notch), heat))
            inner.append(m.vert(d * base, heat * 0.85))
        for i in range(steps):
            m.quad(outer[i], outer[i + 1], inner[i + 1], inner[i], HALO, 0.0, smooth=False)
            m.quad(inner[i], inner[i + 1], outer[i + 1], outer[i], HALO, 0.0, smooth=False)


def _orbit(m: Mesh, r: float, view: np.ndarray, t: float, count: int, maker, radius: float = 1.55) -> None:
    right, up = screen(view)
    for k in range(count):
        a = TAU * (k + t) / count + 0.4
        maker(m, (math.cos(a) * right + math.sin(a) * up) * radius * r, k)


def _embers(m, r, view, t):
    _orbit(m, r, view, t, 4, lambda m, at, k: geom.blob(m, at, r * 0.1, 0, GLOW, heat=lambda u: 0.9, view=0.0,
                                                         smooth=False))


def _glints(m, r, view, t):
    _orbit(m, r, view, t, 3, lambda m, at, k: glint(m, at, r * 0.32 * (0.6 + 0.4 * math.sin(TAU * t + k * 2.1)),
                                                    view))


def _drops(m, r, view, t):
    _orbit(m, r, view, t, 4, lambda m, at, k: geom.blob(m, at, r * 0.11, 1, GLOW, heat=lambda u: 0.9, view=0.8))


def _grains(m, r, view, t):
    _orbit(m, r, view, t, 8, lambda m, at, k: geom.blob(m, at, r * (0.08 + 0.04 * (k % 3 == 0)), 0, DUST, lit=True,
                                                         view=0.0, smooth=False), radius=1.45)


def _spores(m, r, view, t):
    _orbit(m, r, view, t, 5, lambda m, at, k: geom.blob(m, at, r * 0.08, 0, GLOW, heat=lambda u: 1.0, view=0.0,
                                                         smooth=False))


def _sparks(m, r, view, t):
    _orbit(m, r, view, t, 4, lambda m, at, k: geom.box(m, at, r * 0.16, GLOW, heat=1.0,
                                                        matrix=geom.rot(view, 0.785)))


def _dust(m, r, view, t):
    _orbit(m, r, view, t, 3, lambda m, at, k: glint(m, at, r * 0.26, view))


def _sparkles(m, r, view, t):
    _orbit(m, r, view, t, 4, lambda m, at, k: glint(m, at, r * 0.34 * (0.5 + 0.5 * math.sin(TAU * t * 2 + k * 1.7)),
                                                    view))


# per element: arc (span, thickness, heat, notches, pull toward the back) and the motes in it
LOOKS = {
    "flame": {"arc": (1.5, 0.3, 0.62, 0.8, 0.8), "motes": _embers},
    "frost": {"arc": (1.1, 0.18, 0.66, 0.0, 0.0), "motes": _glints},
    "water": {"arc": (1.6, 0.2, 0.6, 0.25, 0.3), "motes": _drops},
    "earth": {"arc": (0.0, 0.0, 0.0, 0.0, 0.0), "motes": _grains},
    "nature": {"arc": (1.2, 0.14, 0.58, 0.0, 0.2), "motes": _spores},
    "sun": {"arc": (1.9, 0.32, 0.7, 1.0, 0.0), "motes": _sparks},
    "moon": {"arc": (1.4, 0.2, 0.55, 0.0, 0.4), "motes": _dust},
    "star": {"arc": (0.9, 0.12, 0.6, 0.0, 0.0), "motes": _sparkles},
}
