"""Spell effect geometry built from triangles (pure numpy, no bpy), Documentation/plan/spells.md §5.

Every spell effect (bolt cores, impacts, earth spikes) is modelled per pose as a function of time: the effect's
module returns a fresh `Mesh` for each pose, so a stepped clip is its poses rendered one by one (no rig, no
interpolation). A mesh carries what the data render (render.py) writes and the post (post.py) reads:

- per vertex `heat` (0..1): how hot a glowing part is there (the post bands it into the element's ramp);
- per triangle `cls`: the post class (which ramp and rule the pixel follows, the effect's classes);
- per triangle `view`: how much the heat falls off toward the silhouette (0: none, 1: heat times facing), so a
  round glowing body reads hot in its middle from every side;
- per triangle `lit`: 1 = the pixel takes the toon light of the render rig instead of its heat (solid matter:
  ice faces, rock, leaves);
- per vertex `shade` (0..1): how much darker a lit part is there than its light alone (dirt at a rock's foot,
  strata, a darker stone); 0 everywhere leaves the toon light as it is.

Object space: +Z up, flight (and facing) toward -Y, master metres, the effect's middle at the origin (a bolt) or
its ground centre at the origin (an impact). The render rig's 25 degree camera and eight directions turn it.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field

import numpy as np

TAU = 2.0 * math.pi
EPS = 1e-12
UP = np.array((0.0, 0.0, 1.0))
FORWARD = np.array((0.0, -1.0, 0.0))


@dataclass
class Mesh:
    verts: list = field(default_factory=list)
    heat: list = field(default_factory=list)
    tris: list = field(default_factory=list)
    cls: list = field(default_factory=list)
    view: list = field(default_factory=list)
    lit: list = field(default_factory=list)
    smooth: list = field(default_factory=list)
    shade: list = field(default_factory=list)

    def vert(self, co, heat: float = 0.0, shade: float = 0.0) -> int:
        self.verts.append(tuple(float(c) for c in co))
        self.heat.append(float(heat))
        self.shade.append(float(shade))
        return len(self.verts) - 1

    def tri(self, a: int, b: int, c: int, cls: int, view: float = 0.0, lit: bool = False,
            smooth: bool = True) -> None:
        self.tris.append((a, b, c))
        self.cls.append(int(cls))
        self.view.append(float(view))
        self.lit.append(1.0 if lit else 0.0)
        self.smooth.append(bool(smooth))

    def quad(self, a: int, b: int, c: int, d: int, cls: int, view: float = 0.0, lit: bool = False,
             smooth: bool = True) -> None:
        self.tri(a, b, c, cls, view, lit, smooth)
        self.tri(a, c, d, cls, view, lit, smooth)

    def extend(self, other: "Mesh") -> None:
        base = len(self.verts)
        self.verts += other.verts
        self.heat += other.heat
        self.tris += [(a + base, b + base, c + base) for a, b, c in other.tris]
        self.cls += other.cls
        self.view += other.view
        self.lit += other.lit
        self.smooth += other.smooth
        self.shade += other.shade

    def transformed(self, matrix, offset=(0.0, 0.0, 0.0)) -> "Mesh":
        out = Mesh(heat=list(self.heat), tris=list(self.tris), cls=list(self.cls), view=list(self.view),
                   lit=list(self.lit), smooth=list(self.smooth), shade=list(self.shade))
        v = np.asarray(self.verts, dtype=float).reshape(-1, 3) @ np.asarray(matrix, dtype=float).T
        out.verts = [tuple(p) for p in v + np.asarray(offset, dtype=float)]
        return out


# ---------------------------------------------------------------- transforms
def rot(axis, angle: float) -> np.ndarray:
    """Rotation matrix about `axis` by `angle` radians (right-handed)."""
    a = np.asarray(axis, dtype=float)
    a = a / max(np.linalg.norm(a), EPS)
    x, y, z = a
    c, s, t = math.cos(angle), math.sin(angle), 1.0 - math.cos(angle)
    return np.array([[t * x * x + c, t * x * y - s * z, t * x * z + s * y],
                     [t * x * y + s * z, t * y * y + c, t * y * z - s * x],
                     [t * x * z - s * y, t * y * z + s * x, t * z * z + c]])


def rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def smoothstep(e0: float, e1: float, x: float) -> float:
    t = min(max((x - e0) / max(e1 - e0, EPS), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def basis(axis) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """A unit axis and two unit vectors across it."""
    ax = np.asarray(axis, dtype=float)
    ax = ax / max(np.linalg.norm(ax), EPS)
    ref = UP if abs(float(np.dot(ax, UP))) < 0.9 else np.array((1.0, 0.0, 0.0))
    n = np.cross(ax, ref)
    n /= max(np.linalg.norm(n), EPS)
    return ax, n, np.cross(ax, n)


# ---------------------------------------------------------------- primitives
def icosphere(level: int) -> tuple[np.ndarray, list]:
    """Unit icosphere, 20 * 4^level triangles wound outward."""
    t = (1.0 + 5 ** 0.5) / 2.0
    v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t),
         (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    v = [np.array(p, dtype=float) / np.linalg.norm(p) for p in v]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2),
         (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11),
         (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(level):
        cache: dict = {}
        nf = []

        def mid(a: int, b: int) -> int:
            key = (min(a, b), max(a, b))
            if key not in cache:
                m = v[a] + v[b]
                v.append(m / np.linalg.norm(m))
                cache[key] = len(v) - 1
            return cache[key]
        for a, b, c in f:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            nf += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        f = nf
    return np.array(v), f


def blob(mesh: Mesh, centre, radius, level: int, cls: int, heat=lambda p: 1.0, view: float = 1.0,
         lit: bool = False, shape=lambda p: 1.0, matrix=None, smooth: bool = True) -> None:
    """A sphere-like body: `radius` (scalar or per axis), `shape(unit point)` bulges its surface, `heat(unit
    point)` sets each vertex's heat, `matrix` turns it about its centre."""
    v, f = icosphere(level)
    r = np.asarray(radius, dtype=float) * np.ones(3)
    m = np.eye(3) if matrix is None else np.asarray(matrix, dtype=float)
    base = len(mesh.verts)
    for p in v:
        mesh.vert(np.asarray(centre) + m @ (p * r * shape(p)), heat(p))
    for a, b, c in f:
        mesh.tri(base + a, base + b, base + c, cls, view, lit, smooth)


def frames(path: np.ndarray, up_hint=UP) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Tangents, normals and binormals along a polyline (parallel transport)."""
    t = np.gradient(path, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), EPS)
    ref = np.asarray(up_hint, dtype=float)
    if abs(float(np.dot(t[0], ref))) > 0.9:
        ref = np.array((1.0, 0.0, 0.0))
    n = [np.cross(t[0], ref) / max(np.linalg.norm(np.cross(t[0], ref)), EPS)]
    for i in range(1, len(path)):
        axis = np.cross(t[i - 1], t[i])
        s, c = np.linalg.norm(axis), float(np.dot(t[i - 1], t[i]))
        n.append(n[-1] if s < 1e-9 else rot(axis, math.atan2(s, c)) @ n[-1])
    n = np.array(n)
    return t, n, np.cross(t, n)


def tube(mesh: Mesh, path, radius, sides: int, cls: int, heat=lambda u, a: 1.0, view: float = 1.0,
         lit: bool = False, flat=lambda u, a: 1.0, tip: bool = True, cap: bool = True, up_hint=UP,
         smooth: bool = True) -> None:
    """A swept tube along `path`: radius(u), heat(u, angle), flat(u, angle) squashes the cross section (a
    ribbon or a tongue), tip = a sharp end at the last point, cap = a closed start."""
    p = np.asarray(path, dtype=float)
    _, n, b = frames(p, up_hint)
    count = len(p)
    last = count - 1 if tip else count
    rings = []
    for i in range(last):
        u = i / max(count - 1, 1)
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            r = radius(u)
            ring.append(mesh.vert(p[i] + r * (math.cos(a) * n[i] + flat(u, a) * math.sin(a) * b[i]), heat(u, a)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            mesh.quad(rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k], cls, view, lit, smooth)
    if tip:
        apex = mesh.vert(p[-1], heat(1.0, 0.0))
        for k in range(sides):
            mesh.tri(rings[-1][k], rings[-1][(k + 1) % sides], apex, cls, view, lit, smooth)
    if cap:
        centre = mesh.vert(p[0], heat(0.0, 0.0))
        for k in range(sides):
            mesh.tri(rings[0][(k + 1) % sides], rings[0][k], centre, cls, view, lit, smooth)


def bipyramid(mesh: Mesh, base, axis, length: float, radius: float, sides: int, cls: int, heat: float = 1.0,
              back: float = 0.35, turn: float = 0.0, view: float = 0.0, lit: bool = True,
              tip_heat: float | None = None) -> None:
    """A crystal: a ring of `sides` corners at `base`, a long point `length` along `axis` and a short one
    `back` times as long behind; flat faces (each face its own tone under the light)."""
    ax, n, b = basis(axis)
    c = np.asarray(base, dtype=float)
    ring = [mesh.vert(c + radius * (math.cos(TAU * k / sides + turn) * n + math.sin(TAU * k / sides + turn) * b),
                      heat) for k in range(sides)]
    front = mesh.vert(c + ax * length, heat if tip_heat is None else tip_heat)
    rear = mesh.vert(c - ax * length * back, heat)
    for k in range(sides):
        k2 = (k + 1) % sides
        mesh.tri(ring[k], ring[k2], front, cls, view, lit, smooth=False)
        mesh.tri(ring[k2], ring[k], rear, cls, view, lit, smooth=False)


def star4(mesh: Mesh, centre, long: float, short: float, thick: float, cls: int, heat_core: float = 1.0,
          heat_tip: float = 0.4, turn: float = 0.0, facing=FORWARD, view: float = 0.0, waist: float = 0.09) -> None:
    """A four-pointed star (two long points, two shorter ones) facing `facing`, thick in the middle: heat runs
    from its core to its tips."""
    f, a, b = basis(facing)
    m = rot(f, turn)
    a, b = m @ a, m @ b
    c = np.asarray(centre, dtype=float)
    front = mesh.vert(c - f * thick, heat_core)
    rear = mesh.vert(c + f * thick, heat_core)
    pts = []
    for k in range(8):
        ang = TAU * k / 8
        r = (long if k in (0, 4) else short) if k % 2 == 0 else (long + short) * waist
        pts.append(mesh.vert(c + r * (math.cos(ang) * a + math.sin(ang) * b), heat_tip if k % 2 == 0 else heat_core))
    for k in range(8):
        k2 = (k + 1) % 8
        mesh.tri(pts[k], pts[k2], front, cls, view, smooth=False)
        mesh.tri(pts[k2], pts[k], rear, cls, view, smooth=False)


def leaf(mesh: Mesh, base, direction, length: float, width: float, cls: int, curl: float = 0.25,
         twist: float = 0.0, steps: int = 8, lit: bool = True, heat: float = 0.6) -> None:
    """A pointed leaf: a curved two-sided blade from `base` along `direction`, `curl` bends it, `twist` turns
    it about its spine; a raised midrib so the light shows its two halves."""
    d, side, normal = basis(direction)
    side = rot(d, twist) @ side
    normal = np.cross(side, d)
    c = np.asarray(base, dtype=float)
    spine, left, right = [], [], []
    for i in range(steps + 1):
        u = i / steps
        bend = normal * curl * length * u * u
        w = width * math.sin(math.pi * min(u * 1.15, 1.0)) * (1.0 - 0.25 * u)
        p = c + d * length * u + bend
        spine.append(mesh.vert(p + normal * width * 0.12 * math.sin(math.pi * u), heat))
        left.append(mesh.vert(p - side * w, heat))
        right.append(mesh.vert(p + side * w, heat))
    for i in range(steps):
        mesh.quad(left[i], left[i + 1], spine[i + 1], spine[i], cls, 0.0, lit, smooth=False)
        mesh.quad(spine[i], spine[i + 1], right[i + 1], right[i], cls, 0.0, lit, smooth=False)
        mesh.quad(spine[i], spine[i + 1], left[i + 1], left[i], cls, 0.0, lit, smooth=False)
        mesh.quad(right[i], right[i + 1], spine[i + 1], spine[i], cls, 0.0, lit, smooth=False)


def faceted_rock(size: float, level: int, seed: int, stretch=(1.0, 1.0, 1.0), facets: int = 7,
                 lumps: float = 0.16) -> tuple[np.ndarray, list]:
    """A chunky stylized rock: an icosphere with low-frequency lumps, cut flat by `facets` random planes."""
    v, f = icosphere(level)
    g = rng(seed)
    for _ in range(3):
        d = g.normal(size=3)
        d /= np.linalg.norm(d)
        v = v * (1.0 + lumps * np.cos(g.uniform(2.0, 4.0) * (v @ d) + g.uniform(0, TAU)))[:, None]
    for _ in range(facets):
        nrm = g.normal(size=3)
        nrm /= np.linalg.norm(nrm)
        over = np.maximum(v @ nrm - g.uniform(0.62, 0.86), 0.0)
        v = v - over[:, None] * nrm
    return v * size * np.asarray(stretch), f


def rock(mesh: Mesh, centre, size: float, seed: int, cls: int, matrix=None, stretch=(1.0, 1.0, 1.0),
         level: int = 1, facets: int = 8, heat: float = 0.0, lit: bool = True) -> None:
    """A faceted rock (flat faces, toon-lit) at `centre`, turned by `matrix`."""
    v, f = faceted_rock(size, level, seed, stretch, facets)
    if matrix is not None:
        v = v @ np.asarray(matrix).T
    base = len(mesh.verts)
    for p in v:
        mesh.vert(np.asarray(centre) + p, heat)
    for a, b, c in f:
        mesh.tri(base + a, base + b, base + c, cls, 0.0, lit, smooth=False)


def box(mesh: Mesh, centre, size: float, cls: int, heat: float = 1.0, matrix=None, view: float = 0.0,
        lit: bool = False) -> None:
    """A cube of edge `size` (flat faces), turned by `matrix`."""
    m = np.eye(3) if matrix is None else np.asarray(matrix, dtype=float)
    h = size / 2.0
    c = np.asarray(centre, dtype=float)
    corners = [mesh.vert(c + m @ np.array((x, y, z)) * h, heat) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    for a, b, d, e in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        mesh.quad(corners[a], corners[b], corners[d], corners[e], cls, view, lit, smooth=False)


def rock_spike(mesh: Mesh, base, axis, height: float, radius: float, sides: int, seed: int, cls: int,
               rings: int = 5, lit: bool = True) -> None:
    """A faceted spike of rock: a ring of `sides` corners narrowing upward in uneven steps to a jagged point
    leaning along `axis`; flat faces (each face its own tone under the light)."""
    ax, n, b = basis(axis)
    g = rng(seed)
    c = np.asarray(base, dtype=float)
    turn = g.uniform(0.0, TAU)
    rows = []
    for r in range(rings):
        u = r / rings
        rr = radius * (1.0 - u) ** 0.75 * (0.9 + 0.2 * g.random())
        row = []
        for k in range(sides):
            a = turn + TAU * k / sides + 0.25 * (g.random() - 0.5)
            row.append(mesh.vert(c + ax * height * u + rr * (math.cos(a) * n + math.sin(a) * b), 0.0))
        rows.append(row)
    tip = mesh.vert(c + ax * height + (n * (g.random() - 0.5) + b * (g.random() - 0.5)) * radius * 0.3, 0.0)
    for r in range(rings - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            mesh.quad(rows[r][k], rows[r][k2], rows[r + 1][k2], rows[r + 1][k], cls, 0.0, lit, smooth=False)
    for k in range(sides):
        mesh.tri(rows[-1][k], rows[-1][(k + 1) % sides], tip, cls, 0.0, lit, smooth=False)
