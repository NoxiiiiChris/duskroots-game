"""Shared look of the spell effects (pure), Documentation/plan/spells.md §5: the post classes and their bands in the
element's approved ramp (tools/ability_icons/ramps.json), and the small helpers every effect module models with.
"""
from __future__ import annotations

import math

import numpy as np

import effects
import geom
from geom import Mesh

# post classes (post.py): GLOW bands the heat into the element's ramp with a dark rim, LIT bands the toon light,
# SPARK is the ramp's glint, DARK the ramp's deep tones by light (a body that does not glow)
GLOW, LIT, SPARK, DARK, LEAF, DUST, HALO, SMOKE, MIST, ASH = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
# feel pass 2 (2026-10-18): FIRE bands a billow's heat like GLOW but draws a line where a nearer lobe overlaps, so
# its lobes read apart (the reference fire breath's sub-shapes); FUME is a warm smoke lit from above in the
# element's dark ground tones (dark red for the flame, dark teal for the rift); CLOUD a dust cloud lit from above
# in the element's middle tones with a soft edge; the THIN ones are the same drawn as a checkerboard (smoke and dust
# going thin, see-through without blending)
FIRE, FUME, FUME_THIN, CLOUD, CLOUD_THIN = 11, 12, 13, 14, 15
# ROCK: solid stone lit like LIT, but its shadow side reaches into the element's dark ground tone (the reference
# flame's colour variation, carried over to stone) and a nearer part is parted by a dark line; its texels darken by
# the mesh's shade (dirt at a spike's foot, strata)
ROCK = 16
Y = np.array((0.0, 1.0, 0.0))
X = np.array((1.0, 0.0, 0.0))
TAU = geom.TAU
# per element: class -> (first tone, last tone + 1 of the ramp, cuts, rim tone, line tone); None: the default
LOOKS = {
    "frost": {LIT: (1, 7, [0.2, 0.42, 0.62, 0.82, 0.97], 0, 1)},
    "earth": {LIT: (1, 6, [0.28, 0.52, 0.78, 0.97], 0, 1)},
    "nature": {LIT: (1, 4, [0.4, 0.75], 0, 0), LEAF: (2, 7, [0.12, 0.3, 0.55, 0.85], 0, 1)},
    "moon": {DARK: (0, 4, [0.45, 0.8, 0.98], 0, 0), GLOW: (3, 7, [0.45, 0.7, 0.88], 2, None)},
    "star": {GLOW: (2, 7, [0.3, 0.55, 0.75, 0.9], 1, None)},
}
DEFAULTS = {
    GLOW: (1, 7, [0.2, 0.38, 0.58, 0.78, 0.92], 1, None),
    LIT: (1, 6, [0.25, 0.5, 0.75, 0.93], 0, 1),
    DARK: (0, 4, [0.3, 0.6, 0.9], 0, 0),
    LEAF: (2, 6, [0.3, 0.55, 0.85], 0, 1),
    DUST: (2, 6, [0.3, 0.55, 0.85], 1, None),
    HALO: (2, 6, [0.4, 0.55, 0.7], None, None),
    MIST: (2, 6, [0.4, 0.55, 0.7], None, None),
}
# classes whose thin parts are drawn as a checkerboard (mist and smoke read see-through without blending): the
# value below which a texel is thinned (smoke: all of it)
DITHER = {MIST: 0.58, SMOKE: 2.0, FUME_THIN: 2.0, CLOUD_THIN: 2.0}


def classes(element: str) -> dict:
    """Post rules per class: the tones from dark to light (hex), the cuts between them (heat or light, one
    fewer than the tones), the rim tone drawn on the silhouette's edge, the line tone where a nearer part
    overlaps (depth jump)."""
    r = effects.ramp(element)
    out = {SPARK: {"tones": [r[6]], "cuts": [], "rim": None, "line": None},
           # smoke in the approved neutral ramp, see-through (dithered) and without an edge; ash the same tones,
           # solid, edged with the element's outline (a warm edge round a scorch)
           SMOKE: {"tones": ["#" + t for t in effects.RAMPS["neutral"]], "cuts": [0.62, 0.92], "rim": None,
                   "line": None, "dither": DITHER.get(SMOKE)},
           ASH: {"tones": ["#" + t for t in effects.RAMPS["neutral"]], "cuts": [0.62, 0.92], "rim": r[0],
                 "line": None}}
    for cls, default in DEFAULTS.items():
        first, last, cuts, rim, line = LOOKS.get(element, {}).get(cls, default)
        out[cls] = {"tones": r[first:last], "cuts": cuts, "rim": r[rim] if rim is not None else None,
                    "line": r[line] if line is not None else None, "dither": DITHER.get(cls)}
    ground = ["#" + t for t in effects.RAMPS["elements"][element]["ground"]]
    out[FIRE] = {"tones": r[1:7], "cuts": [0.2, 0.38, 0.58, 0.78, 0.92], "rim": r[1], "line": r[3], "dither": None}
    # a thin cloud has no edge: its checkerboard alone shows it, so it reads as haze, not as a dotted ball
    for cls in (FUME, FUME_THIN):
        edge = ground[0] if cls == FUME else None
        out[cls] = {"tones": [*ground, r[1]], "cuts": [0.5, 0.86], "rim": edge, "line": edge,
                    "dither": DITHER.get(cls)}
    out[ROCK] = {"tones": [ground[1], *r[1:6]], "cuts": [0.22, 0.42, 0.64, 0.86, 0.97], "rim": r[0], "line": ground[0],
                 "dither": None}
    for cls in (CLOUD, CLOUD_THIN):
        edge = cls == CLOUD
        out[cls] = {"tones": r[2:5], "cuts": [0.55, 0.86], "rim": r[1] if edge else None, "line": r[2] if edge else None,
                    "dither": DITHER.get(cls)}
    return out


def around(u) -> float:
    """The angle of a point about the flight axis (Y)."""
    return math.atan2(u[2], u[0])


def ring(a: float) -> tuple[np.ndarray, np.ndarray]:
    """The unit vector at angle `a` about the flight axis and the one a quarter turn on."""
    return np.array((math.cos(a), 0.0, math.sin(a))), np.array((-math.sin(a), 0.0, math.cos(a)))


def screen(view: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Screen right and screen up in the core's space for this view."""
    right = np.cross(geom.UP, view)
    right /= max(np.linalg.norm(right), 1e-9)
    up = np.cross(view, right)
    return right, up / max(np.linalg.norm(up), 1e-9)


def glint(m: Mesh, at, size: float, view: np.ndarray, turn: float = 0.0, cls: int = SPARK) -> None:
    """A four-pointed glint facing the viewer."""
    if size > 1e-4:
        geom.star4(m, at, size, size * 0.62, size * 0.16, cls, turn=turn, facing=view)


def lead(view: np.ndarray) -> float:
    """The screen angle the core flies toward in this view (0 = right, counter-clockwise)."""
    right, up = screen(view)
    f = -Y
    return math.atan2(float(np.dot(f, up)), float(np.dot(f, right)))




def burst(m, r: float, s: float, count: int, maker, seed: int, cone: float = 0.9, reach=(0.3, 1.25),
          shrink: float = 0.55, axis=(0.0, -1.0, 0.0)) -> None:
    """`count` pieces flung from the middle within `cone` radians round `axis`: at share `s` of the clip each is
    `reach` (from, to; radii) out along its own direction and shrunk by `shrink` * s; maker(mesh, at, direction,
    scale, share, index) models one."""
    g = geom.rng(seed)
    ax, n, b = geom.basis(axis)
    for i in range(count):
        tilt = cone * math.sqrt(g.random())
        spin = TAU * (i + 0.35 * g.random()) / count
        d = ax * math.cos(tilt) + math.sin(tilt) * (math.cos(spin) * n + math.sin(spin) * b)
        far = reach[0] + (reach[1] - reach[0]) * (1.0 - (1.0 - s) ** 2) * (0.8 + 0.4 * g.random())
        maker(m, d * far * r, d, 1.0 - shrink * s, s, i)


def hash01(*values: float) -> float:
    """A stable pseudo-random number in 0..1 of its arguments (no state, the same on every run)."""
    x = math.sin(sum(v * k for v, k in zip(values, (12.9898, 78.233, 37.719, 4.581)))) * 43758.5453
    return x - math.floor(x)


def mist(m, at, radius: float, seed: float, heat: float, count: int = 4, cls: int = None) -> None:
    """Thin mist: a few small soft lumps round `at` without a dark edge (HALO: the element's middle tones), so it
    reads as wisps, not as a solid cloud."""
    for k in range(count):
        a = TAU * (k + 0.6 * hash01(seed, k, 9.0)) / count
        off = np.array((math.cos(a) * 1.3, 0.8 * (hash01(seed, k, 8.0) - 0.5), math.sin(a) * 0.7)) * radius
        size = np.array((1.4, 1.0, 0.7)) * radius * (0.2 + 0.16 * hash01(seed, k, 7.0))
        geom.blob(m, np.asarray(at, dtype=float) + off, size, 2, MIST if cls is None else cls, heat=lambda u: heat,
                  view=1.0, smooth=True,
                  shape=lambda u, k=k: 1.0 + 0.28 * math.sin(3.1 * u[0] + 2.3 * u[2] + seed + k))


def crescent2d(m, at, radius: float, thick: float, angle: float, view: np.ndarray, heat: float, cls: int = GLOW,
               span: float = 1.1) -> None:
    """A small crescent facing the viewer at `at`, its middle toward screen angle `angle`."""
    right, up = screen(view)
    axis = math.cos(angle) * right + math.sin(angle) * up
    other = -math.sin(angle) * right + math.cos(angle) * up
    c = np.asarray(at, dtype=float)
    outer, inner = [], []
    for i in range(13):
        a = -span + 2.0 * span * i / 12
        mid = math.cos(math.pi / 2 * a / span)
        d = axis * math.cos(a) + other * math.sin(a)
        outer.append(m.vert(c + d * radius, heat))
        inner.append(m.vert(c + d * radius * (1.0 - thick * mid), heat))
    for i in range(12):
        m.quad(outer[i], outer[i + 1], inner[i + 1], inner[i], cls, 0.0, smooth=False)
        m.quad(inner[i], inner[i + 1], outer[i + 1], outer[i], cls, 0.0, smooth=False)


def snowflake(m, at, size: float, view: np.ndarray, turn: float, heat: float = 1.0, cls: int = GLOW) -> None:
    """A six-armed snowflake facing the viewer: three crossed bars with a pair of branches on each arm."""
    right, up = screen(view)
    c = np.asarray(at, dtype=float)
    for k in range(3):
        a = turn + math.pi * k / 3
        d = math.cos(a) * right + math.sin(a) * up
        geom.tube(m, [c - d * size, c + d * size], lambda u: size * 0.14, 4, cls, heat=lambda u, b: heat,
                  view=0.0, tip=False)
        for sign in (-1.0, 1.0):
            for b in (-0.5, 0.5):
                base = c + d * size * 0.55 * sign
                e = math.cos(a + b * 2.0) * right + math.sin(a + b * 2.0) * up
                geom.tube(m, [base, base + e * sign * size * 0.35], lambda u: size * 0.1, 4, cls,
                          heat=lambda u, b2: heat, view=0.0, tip=False)


def bubble(m, at, radius: float, view: np.ndarray, heat: float, cls: int = GLOW) -> None:
    """A hollow ring facing the viewer (a bubble or a spray ring)."""
    right, up = screen(view)
    c = np.asarray(at, dtype=float)
    path = [c + (math.cos(TAU * i / 16) * right + math.sin(TAU * i / 16) * up) * radius for i in range(17)]
    geom.tube(m, path, lambda u: radius * 0.22, 4, cls, heat=lambda u, a: heat, view=0.0, tip=False, cap=False)


def streak(m, at, d, length: float, width: float, heat: float, cls: int = GLOW) -> None:
    """A spark smeared along its way `d` (a motion streak): thick and hot at its head, thin behind."""
    a = np.asarray(at, dtype=float)
    dd = np.asarray(d, dtype=float)
    dd = dd / max(np.linalg.norm(dd), 1e-9)
    geom.tube(m, [a - dd * length, a - dd * length * 0.4, a], lambda u: width * (0.35 + 0.65 * u), 5, cls,
              heat=lambda u, b: heat * (0.6 + 0.4 * u), view=0.3, tip=False)


def lump(m, at, radius: float, cls: int, seed: float, lit: bool = True, heat: float = 0.5,
         stretch=(1.0, 1.0, 1.0)) -> None:
    """A soft lumpy blob (smoke, mist, dust): its surface bulges by a stable pattern of `seed`."""
    geom.blob(m, at, np.asarray(stretch) * radius, 2, cls, lit=lit, view=0.0 if lit else 0.6, smooth=False,
              heat=lambda u: heat, shape=lambda u: 1.0 + 0.28 * math.sin(3.1 * u[0] + 2.3 * u[2] + seed)
              * math.cos(2.7 * u[1] - seed))
