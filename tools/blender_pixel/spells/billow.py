"""Shared shapes of the feel pass 2 flipbooks (pure), Documentation/plan/spells.md §5 (user 2026-10-18).

After the user's references (Rappenem's pixel flame and spell sheets, ~/Downloads, 2026-10-18): a billow is a
cauliflower of lobes, each hottest in its own middle, so the post bands every lobe into its own layers and draws
a line where a nearer one overlaps (look.FIRE): the sub-shapes of a fire ball, a smoke cloud or a dust cloud.
A tongue is a tapering flame lick that waves across its way and curls up, hot at its root and cooling to its
tip; embers are small hot bits smeared along their way. Every shape is a function of its arguments and stable
seeds, never of a random draw.
"""
from __future__ import annotations

import math

import numpy as np

import geom
from geom import TAU, Mesh
from look import GLOW, hash01, streak

UP = geom.UP


def lobes(seed: float, count: int, rise: float = 0.35) -> list[tuple[np.ndarray, float, float]]:
    """A cauliflower's lobes round its middle: (unit offset, distance share, size share) per lobe, the first the
    big middle one; the others lie on a shell biased upward by `rise` (a fire or a smoke cloud billows up)."""
    out = [(np.zeros(3), 0.0, 0.62)]
    for k in range(count - 1):
        a = TAU * (k + 0.55 * hash01(seed, k, 1.0)) / (count - 1)
        z = (hash01(seed, k, 2.0) - 0.5) * 1.4 + rise
        d = np.array((math.cos(a), math.sin(a), z))
        d /= np.linalg.norm(d)
        out.append((d, 0.48 + 0.14 * hash01(seed, k, 3.0), 0.34 + 0.14 * hash01(seed, k, 4.0)))
    return out


def lobe(m: Mesh, at, radius, cls: int, heat: float, seed: float, view: float = 0.9, lit: bool = False,
         noise: float = 0.14, level: int = 2) -> None:
    """One lobe: a lumpy ball hottest in its middle (heat times its facing, `view`), its heat rippled by a stable
    pattern so the bands between its layers run ragged, not round."""
    geom.blob(m, at, radius, level, cls, lit=lit, view=view, smooth=True,
              heat=lambda u: heat * (1.0 + noise * math.sin(3.7 * u[0] + 2.9 * u[2] + seed)
                                     * math.cos(3.1 * u[1] - 1.3 * seed)),
              shape=lambda u: 1.0 + 0.16 * math.sin(2.6 * u[0] + 3.3 * u[2] + seed) * math.cos(2.2 * u[1] + seed))


def tongue(m: Mesh, root, direction, length: float, width: float, heat: float, seed: float, phase: float,
           cls: int = GLOW, wave: float = 0.22, curl: float = 0.18, flat: float = 0.6, cool: float = 0.85,
           waves: float = 1.5) -> None:
    """A flame lick from `root` along `direction`: it tapers to a point, waves across its way (whole periods of
    `phase`, so a loop closes), curls up toward its tip and cools from `heat` at its root by `cool` to its tip."""
    d, n, b = geom.basis(direction)
    side = n if abs(float(np.dot(n, UP))) < 0.7 else b
    r0 = np.asarray(root, dtype=float)
    path = []
    for i in range(12):
        s = i / 11
        across = wave * length * s * math.sin(TAU * (waves * s - phase) + seed)
        path.append(r0 + d * length * s + side * across + UP * curl * length * s * s)
    geom.tube(m, path, lambda u: width * math.sin(math.pi * min(1.0, 0.18 + u * 0.92)) ** 0.55 * (1.0 - u) ** 0.35,
              7, cls, heat=lambda u, a: heat * (1.0 - cool * u ** 0.8), view=0.55, flat=lambda u, a: flat)


def ember(m: Mesh, at, direction, size: float, heat: float, smear: float = 2.6) -> None:
    """A hot bit flying along `direction`: smeared into a short streak while it is fast, a dot when `smear` is 0."""
    if smear > 0.3:
        streak(m, at, direction, size * smear, size, heat)
    else:
        geom.blob(m, at, size, 0, GLOW, heat=lambda u: heat, view=0.0, smooth=False)


def spray(m: Mesh, count: int, seed: float, s: float, origin, reach: float, size: float, heat: float,
          axis=(0.0, 0.0, 1.0), cone: float = 1.1, fall: float = 0.6, cool: float = 0.5) -> None:
    """`count` embers flung from `origin` within `cone` radians round `axis`: at share `s` of their flight each is
    `reach` * s out, dropping by `fall` * s * s, cooling by `cool` * s and shrinking; gone at s = 1."""
    if s <= 0.0 or s >= 1.0:
        return
    ax, n, b = geom.basis(axis)
    o = np.asarray(origin, dtype=float)
    for k in range(count):
        tilt = cone * math.sqrt(hash01(seed, k, 11.0))
        spin = TAU * (k + 0.5 * hash01(seed, k, 12.0)) / count
        d = ax * math.cos(tilt) + math.sin(tilt) * (math.cos(spin) * n + math.sin(spin) * b)
        far = reach * (1.0 - (1.0 - s) ** 1.6) * (0.7 + 0.6 * hash01(seed, k, 13.0))
        at = o + d * far - UP * fall * reach * s * s
        ember(m, at, d - UP * 1.2 * fall * s, size * (1.0 - 0.45 * s), heat * (1.0 - cool * s),
              smear=2.6 * (1.0 - s))
