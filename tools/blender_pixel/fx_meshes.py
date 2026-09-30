"""Procedural effect meshes built from triangles (pure geometry: numpy, no bpy), used by creature_fx.py.

User decisions 2026-09-30: effect models are designed in detail from triangles, 5-10k triangles per effect
group (e.g. all five root spikes together), rigged where the motion needs it. Design cues from stylized game
VFX: braided root spikes with a sharp tip, side rootlets and a glowing tip; a slam ring of upturned soil slabs
around glowing radial cracks; faceted, chunky rocks; serrated, folded leaves; slash blades with a sharp
leading edge, a feathered trailing edge and a glowing core layer.

Every generator appends to a Geo (vertices, triangles, per-triangle material and shading, per-vertex part id
for rig weights) in object space, +Z up, the facing -Y. Sizes in master metres. Open sheets are wound so their
normals face up (the ground material's top/side split reads them). The segment and ring counts below set the
triangle budgets.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field

import numpy as np

UP = np.array((0.0, 0.0, 1.0))
FLAT, SMOOTH = False, True
TAU = 2.0 * math.pi
SPIKE_RINGS = 22                 # spine samples of a root spike (core and strands)
ROOTLET_RINGS = 6
SHOCK_SEGMENTS, SHOCK_ROWS = 64, 4
SHOCK_CRACKS, CRACK_STEPS = 16, 7
PULSE_SEGMENTS = 104
PULSE_SHARDS = 24
MOUND_SEGMENTS, MOUND_ROWS = 48, 13
MOUND_CLUMPS = 10
ROOT_RINGS = 16
THORN_RINGS = 22
BARB_RINGS = 6
LEAF_ALONG, LEAF_ACROSS = 22, 10
BLADE_SEGMENTS = 80


@dataclass
class Geo:
    verts: list = field(default_factory=list)
    tris: list = field(default_factory=list)
    mats: list = field(default_factory=list)
    smooth: list = field(default_factory=list)
    parts: list = field(default_factory=list)

    def vert(self, co, part: int = 0) -> int:
        self.verts.append(tuple(float(c) for c in co))
        self.parts.append(part)
        return len(self.verts) - 1

    def tri(self, a: int, b: int, c: int, mat: int = 0, smooth: bool = SMOOTH) -> None:
        self.tris.append((a, b, c))
        self.mats.append(mat)
        self.smooth.append(smooth)

    def quad(self, a: int, b: int, c: int, d: int, mat: int = 0, smooth: bool = SMOOTH) -> None:
        self.tri(a, b, c, mat, smooth)
        self.tri(a, c, d, mat, smooth)

    def mesh_part(self, verts: np.ndarray, tris, mat: int, smooth: bool, part: int) -> None:
        """Append a finished vertex array and triangle list in one material."""
        base = len(self.verts)
        for v in verts:
            self.vert(v, part)
        for a, b, c in tris:
            self.tri(base + a, base + b, base + c, mat, smooth)

    @property
    def triangles(self) -> int:
        return len(self.tris)


# ---------------------------------------------------------------- helpers
def _rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def _rotate(v: np.ndarray, axis: np.ndarray, angle: float) -> np.ndarray:
    axis = axis / max(np.linalg.norm(axis), 1e-12)
    return (v * math.cos(angle) + np.cross(axis, v) * math.sin(angle)
            + axis * np.dot(axis, v) * (1.0 - math.cos(angle)))


def frames(path) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Points, normals and binormals along a polyline (parallel transport, no flips)."""
    p = np.asarray(path, dtype=float)
    t = np.gradient(p, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-12)
    ref = UP if abs(t[0][2]) < 0.9 else np.array((1.0, 0.0, 0.0))
    n = [np.cross(t[0], ref) / max(np.linalg.norm(np.cross(t[0], ref)), 1e-12)]
    for i in range(1, len(p)):
        v = np.cross(t[i - 1], t[i])
        s, c = np.linalg.norm(v), float(np.dot(t[i - 1], t[i]))
        n.append(n[-1] if s < 1e-9 else _rotate(n[-1], v, math.atan2(s, c)))
    n = np.array(n)
    return p, n, np.cross(t, n)


def tube(geo: Geo, path, radius, sides: int, part: int = 0, mat=lambda u, a: 0, ridges: int = 0,
         ridge_depth: float = 0.0, twist: float = 0.0, jitter: float = 0.0, seed: int = 0, apex: bool = True,
         cap: bool = True, closed: bool = False, smooth: bool = SMOOTH) -> None:
    """A swept tube along `path`: radius(u) per ring, bark ridges (count, depth, twist in degrees over the
    length), random jitter; apex = a sharp tip, cap = a closed base, closed = a loop (rings, no ends)."""
    p, n, b = frames(path)
    count = len(p)
    rng = _rng(seed)
    last = count - 1 if apex and not closed else count
    rings = []
    for i in range(last):
        u = i / max(count - 1, 1)
        r = radius(u)
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            rr = r * (1.0 + ridge_depth * math.cos(ridges * a + math.radians(twist) * u))
            if jitter:
                rr *= 1.0 + jitter * (rng.random() - 0.5)
            ring.append(geo.vert(p[i] + rr * (math.cos(a) * n[i] + math.sin(a) * b[i]), part))
        rings.append(ring)
    pairs = [(i, i + 1) for i in range(len(rings) - 1)] + ([(len(rings) - 1, 0)] if closed else [])
    for i, j in pairs:
        u = (i + 0.5) / max(count - 1, 1)
        for k in range(sides):
            k2 = (k + 1) % sides
            geo.quad(rings[i][k], rings[i][k2], rings[j][k2], rings[j][k], mat(u, TAU * k / sides), smooth)
    if closed:
        return
    if apex:
        tip = geo.vert(p[-1], part)
        for k in range(sides):
            geo.tri(rings[-1][k], rings[-1][(k + 1) % sides], tip, mat(1.0, TAU * k / sides), smooth)
    if cap:
        centre = geo.vert(p[0], part)
        for k in range(sides):
            geo.tri(rings[0][(k + 1) % sides], rings[0][k], centre, mat(0.0, 0.0), smooth)


def annulus(geo: Geo, inner: float, outer: float, segments: int, rows: int, height, mat, part: int = 0,
            jag: float = 0.0, seed: int = 0) -> None:
    """A radial grid from `inner` to `outer` wound face-up: height(r, angle) lifts each vertex, mat(row,
    segment) picks the material, jag roughens the outer edge (m)."""
    rng = _rng(seed)
    grid = []
    for r in range(rows + 1):
        rr = inner + (outer - inner) * r / rows
        ring = []
        for k in range(segments):
            a = TAU * k / segments
            j = jag * (rng.random() - 0.5) if r == rows else 0.0
            ring.append(geo.vert(((rr + j) * math.cos(a), (rr + j) * math.sin(a), height(rr, a)), part))
        grid.append(ring)
    for r in range(rows):
        for k in range(segments):
            k2 = (k + 1) % segments
            geo.quad(grid[r][k], grid[r + 1][k], grid[r + 1][k2], grid[r][k2], mat(r, k), FLAT)


def icosphere(level: int) -> tuple[np.ndarray, list]:
    """Unit icosphere: 20 * 4^level triangles, wound outward."""
    t = (1.0 + 5 ** 0.5) / 2.0
    v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t),
         (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    v = [np.array(x, dtype=float) / np.linalg.norm(x) for x in v]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2),
         (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11),
         (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(level):
        cache, nf = {}, []

        def mid(a, b):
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


def faceted_rock(size: float, level: int, seed: int, stretch=(1.0, 1.0, 1.0), facets: int = 7,
                 lumps: float = 0.16, flat_base: float | None = None) -> tuple[np.ndarray, list]:
    """A chunky stylized rock: an icosphere with low-frequency lumps, cut flat by `facets` random planes
    (the faceted look), optionally flattened at the bottom."""
    v, f = icosphere(level)
    rng = _rng(seed)
    for _ in range(3):
        d = rng.normal(size=3)
        d /= np.linalg.norm(d)
        v = v * (1.0 + lumps * np.cos(rng.uniform(2.0, 4.0) * (v @ d) + rng.uniform(0, TAU)))[:, None]
    for _ in range(facets):
        nrm = rng.normal(size=3)
        nrm /= np.linalg.norm(nrm)
        off = rng.uniform(0.62, 0.86)
        over = np.maximum(v @ nrm - off, 0.0)
        v = v - over[:, None] * nrm
    if flat_base is not None:
        v[:, 2] = np.maximum(v[:, 2], -flat_base)
    return v * size * np.asarray(stretch), f


def rock_part(geo: Geo, size: float, level: int, seed: int, at, mat: int, part: int = 0, stretch=(1.0, 1.0, 1.0),
              facets: int = 7, flat_base: float | None = None, lean: float = 0.0, turn: float = 0.0) -> None:
    """A faceted rock appended to geo: leaned `lean` radians toward its -Y side (about X), turned `turn`
    radians about Z, placed at `at`."""
    v, f = faceted_rock(size, level, seed, stretch, facets, flat_base=flat_base)
    cl, sl = math.cos(lean), math.sin(lean)
    v = np.stack([v[:, 0], v[:, 1] * cl - v[:, 2] * sl, v[:, 1] * sl + v[:, 2] * cl], 1)
    ct, st = math.cos(turn), math.sin(turn)
    v = np.stack([v[:, 0] * ct - v[:, 1] * st, v[:, 0] * st + v[:, 1] * ct, v[:, 2]], 1)
    geo.mesh_part(v + np.asarray(at, dtype=float), f, mat, FLAT, part)


# ---------------------------------------------------------------- effect models
def root_spike(geo: Geo, height: float, radius: float, seed: int, part: int = 0, strands: int = 3,
               glow_from: float = 0.8) -> np.ndarray:
    """A braided root spike: `strands` twisted roots around a core, converging to a sharp tip, with side
    rootlets and ground clumps at the foot. Materials: 0 bark, 1 glowing tip, 2 ground. Returns the spine
    points (for the rig)."""
    rng = _rng(seed)
    lean = rng.uniform(-0.12, 0.12, size=2) * height
    spine = np.array([(lean[0] * u * u + 0.04 * height * math.sin(3 * u), lean[1] * u * u, height * u)
                      for u in np.linspace(0.0, 1.0, SPIKE_RINGS)])
    tip_mat = lambda u, a: 1 if u > glow_from else 0  # noqa: E731
    tube(geo, spine, lambda u: radius * 0.5 * (1.0 - u) ** 1.2 + 0.004, 8, part, tip_mat, ridges=5,
         ridge_depth=0.12, twist=200, seed=seed, cap=True)
    turns = rng.uniform(0.6, 0.9)
    for j in range(strands):
        phase = TAU * j / strands
        path = [spine[i] + radius * 0.7 * (1.0 - u) ** 0.9 * np.array((math.cos(phase + TAU * turns * u),
                                                                      math.sin(phase + TAU * turns * u), 0.0))
                for i, u in enumerate(np.linspace(0.0, 1.0, SPIKE_RINGS))]
        tube(geo, path, lambda u: radius * 0.36 * (1.0 - u) ** 1.1 + 0.003, 7, part, tip_mat, ridges=3,
             ridge_depth=0.18, twist=320, jitter=0.08, seed=seed + j + 1, cap=True)
    for j in range(3):  # side rootlets curling out and up
        base = spine[int((0.25 + 0.15 * j) * (SPIKE_RINGS - 1))]
        ang = rng.uniform(0, TAU)
        out = np.array((math.cos(ang), math.sin(ang), 0.0))
        length = height * rng.uniform(0.18, 0.26)
        path = [base + out * length * s + UP * length * (0.5 * s * s) for s in np.linspace(0.0, 1.0, ROOTLET_RINGS)]
        tube(geo, path, lambda u: radius * 0.16 * (1.0 - u) + 0.002, 6, part, lambda u, a: 1 if u > 0.75 else 0,
             cap=False)
    for j in range(2):  # ground clumps torn up at the foot
        ang = TAU * j / 2 + rng.uniform(0, 1.0)
        rock_part(geo, radius * 0.45, 1, seed * 7 + j, (math.cos(ang) * radius * 0.8, math.sin(ang) * radius * 0.8,
                                                         0.02), 2, part, stretch=(1.2, 1.0, 0.6), facets=5)
    return spine


def shock_ring(geo: Geo, radius: float, slabs: int, seed: int) -> list[tuple[float, float]]:
    """A slam shockwave: a jagged ground annulus with glowing zigzag cracks (part 0) and `slabs` upturned
    ground slabs around it (parts 1..slabs), leaning outward. Materials: 0 ground, 1 glow. Returns each slab's
    (angle, radius) for its rig bone."""
    rng = _rng(seed)
    annulus(geo, radius * 0.72, radius * 1.12, SHOCK_SEGMENTS, SHOCK_ROWS,
            lambda r, a: 0.012 * math.sin(math.pi * (r / radius - 0.72) / 0.4), lambda r, k: 0, 0,
            jag=0.06 * radius, seed=seed)
    for c in range(SHOCK_CRACKS):
        a0 = TAU * (c + rng.random() * 0.5) / SHOCK_CRACKS
        pts = [np.array((radius * (0.7 + 0.08 * s) * math.cos(a0 + 0.05 * (1 if s % 2 else -1)),
                         radius * (0.7 + 0.08 * s) * math.sin(a0 + 0.05 * (1 if s % 2 else -1)), 0.03))
               for s in range(CRACK_STEPS)]
        w = 0.018 * radius
        for s in range(len(pts) - 1):
            side = np.cross(pts[s + 1] - pts[s], UP)
            side = side / max(np.linalg.norm(side), 1e-12) * w * (1.0 - s / len(pts))
            geo.tri(geo.vert(pts[s] + side, 0), geo.vert(pts[s] - side, 0), geo.vert(pts[s + 1], 0), 1, FLAT)
    placed = []
    for s in range(slabs):
        ang = TAU * (s + 0.3 * rng.random()) / slabs
        rr = radius * rng.uniform(0.92, 1.02)
        # lean outward (the slab's -Y side), turned so -Y faces the radial direction, placed on the ring
        rock_part(geo, radius * 0.19, 2, seed * 31 + s, (rr * math.cos(ang), rr * math.sin(ang), radius * 0.1), 0,
                  s + 1, stretch=(1.5, 0.75, 1.4), facets=6, flat_base=0.55,
                  lean=math.radians(rng.uniform(20, 38)), turn=ang + math.pi / 2)
        placed.append((ang, rr))
    return placed


def energy_ring(geo: Geo, radius: float) -> None:
    """The resonance pulse: a bright core band (material 1 glow) between two finer bands (0 leaf), the inner
    one waved, with crystal shards pointing outward."""
    def circle(r: float, z: float = 0.0, wave: float = 0.0, waves: int = 0) -> list:
        return [(r * (1 + wave * math.sin(waves * TAU * i / PULSE_SEGMENTS)) * math.cos(TAU * i / PULSE_SEGMENTS),
                 r * (1 + wave * math.sin(waves * TAU * i / PULSE_SEGMENTS)) * math.sin(TAU * i / PULSE_SEGMENTS), z)
                for i in range(PULSE_SEGMENTS)]
    tube(geo, circle(radius), lambda u: 0.055 * radius, 10, 0, lambda u, a: 1, closed=True)
    tube(geo, circle(radius * 0.88, 0.02, 0.03, 12), lambda u: 0.03 * radius, 8, 0, lambda u, a: 0, closed=True)
    tube(geo, circle(radius * 1.12, -0.02), lambda u: 0.025 * radius, 6, 0, lambda u, a: 0, closed=True)
    v0, f0 = icosphere(0)
    for s in range(PULSE_SHARDS):
        a = TAU * (s + 0.5) / PULSE_SHARDS
        v = v0 * np.array((0.035, 0.035, 0.12)) * radius
        v = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)  # long axis along -Y
        c, s_ = math.cos(a + math.pi / 2), math.sin(a + math.pi / 2)
        v = np.stack([v[:, 0] * c - v[:, 1] * s_, v[:, 0] * s_ + v[:, 1] * c, v[:, 2]], 1)
        geo.mesh_part(v + np.array((radius * 1.24 * math.cos(a), radius * 1.24 * math.sin(a), 0.0)), f0, 1, FLAT, 0)


def earth_mound(geo: Geo, radius: float, height: float, seed: int, roots: int = 4) -> list[np.ndarray]:
    """Heaved forest floor around a hole with ground clumps on it (part 0, material 0 ground) and `roots` root
    tubes arching out of it (parts 1..roots, bark 2, glowing tips 1). Returns each root's path."""
    rng = _rng(seed)

    def heap(r: float, a: float) -> float:
        prof = height * math.exp(-((r - 0.55 * radius) / (0.24 * radius)) ** 2)
        return max(prof * (1.0 + 0.25 * math.sin(5 * a + r * MOUND_ROWS / radius)) + 0.01 * (rng.random() - 0.5), 0.0)
    annulus(geo, radius * 0.3, radius, MOUND_SEGMENTS, MOUND_ROWS, heap, lambda r, k: 0, 0, seed=seed)
    for c in range(MOUND_CLUMPS):
        a = TAU * (c + rng.random() * 0.6) / MOUND_CLUMPS
        rr = radius * rng.uniform(0.45, 0.7)
        rock_part(geo, radius * rng.uniform(0.07, 0.11), 2, seed * 13 + c,
                  (rr * math.cos(a), rr * math.sin(a), height * 0.8), 0, 0, stretch=(1.2, 1.0, 0.8))
    paths = []
    for j in range(roots):
        a = TAU * (j + 0.25) / roots
        out = np.array((math.cos(a), math.sin(a), 0.0))
        path = np.array([out * radius * (0.4 + 0.6 * s) + UP * height * (0.8 + 3.6 * s * (1 - s))
                         for s in np.linspace(0, 1, ROOT_RINGS)])
        tube(geo, path, lambda u: 0.08 * radius * (1 - u) + 0.004, 7, j + 1, lambda u, a_: 1 if u > 0.85 else 2,
             ridges=3, ridge_depth=0.15, twist=260, seed=seed + j, cap=True)
        paths.append(path)
    return paths


def thorn(geo: Geo, length: float, radius: float, seed: int, part: int = 0) -> None:
    """A curved horn-like thorn along +Z with spiral ridges, three barbs and a glowing tip (bark 0, glow 1)."""
    rng = _rng(seed)
    bend = rng.uniform(0.12, 0.2) * length
    path = [(bend * u * u, 0.0, length * u) for u in np.linspace(0.0, 1.0, THORN_RINGS)]
    tube(geo, path, lambda u: radius * (1.0 - u) ** 0.9 + 0.001, 12, part, lambda u, a: 1 if u > 0.7 else 0,
         ridges=4, ridge_depth=0.14, twist=180, seed=seed)
    for j, u0 in enumerate((0.3, 0.48, 0.64)):
        base = np.array(path[int(u0 * (THORN_RINGS - 1))])
        ang = 2.1 * j + rng.uniform(0, 0.6)
        out = np.array((math.cos(ang), math.sin(ang), 0.0))
        barb = [base + out * radius * 0.8 * s - UP * length * 0.12 * s for s in np.linspace(0, 1, BARB_RINGS)]
        tube(geo, barb, lambda u: radius * 0.35 * (1 - u) + 0.001, 6, part, lambda u, a: 0, cap=False)


def spore(geo: Geo, radius: float, seed: int, part: int = 0) -> None:
    """A spore puff: a glowing core (material 1), three soft lobes (0) and four tiny glowing motes."""
    rng = _rng(seed)
    v, f = icosphere(2)
    geo.mesh_part(v * radius, f, 1, SMOOTH, part)
    v1, f1 = icosphere(1)
    for _ in range(3):
        d = rng.normal(size=3)
        geo.mesh_part(v1 * radius * 0.55 + d / np.linalg.norm(d) * radius * 0.7, f1, 0, SMOOTH, part)
    v0, f0 = icosphere(0)
    for _ in range(4):
        d = rng.normal(size=3)
        geo.mesh_part(v0 * radius * 0.18 + d / np.linalg.norm(d) * radius * 1.5, f0, 1, FLAT, part)


def leaf(geo: Geo, length: float, width: float, seed: int, part: int = 0) -> np.ndarray:
    """A serrated leaf along +Y folded along its midrib and curled up at the tip, with a short stem. Returns its
    midrib (base, middle, tip) for the rig."""
    rng = _rng(seed)
    teeth = rng.integers(5, 8)

    def lift(u: float, v: float, half: float) -> float:
        return (0.12 * length * abs(v) * (half / max(width, 1e-6)) + 0.18 * length * u * u
                + 0.01 * length * math.cos(3 * math.pi * v))
    rows = []
    for i in range(LEAF_ALONG + 1):
        u = i / LEAF_ALONG
        half = 0.5 * width * math.sin(math.pi * min(u * 1.05, 1.0)) ** 0.75 * (1.0 - 0.2 * u)
        half *= 1.0 + 0.12 * abs(math.sin(teeth * math.pi * u))
        rows.append([geo.vert(((-1.0 + 2.0 * j / LEAF_ACROSS) * half, length * u,
                               lift(u, -1.0 + 2.0 * j / LEAF_ACROSS, half)), part) for j in range(LEAF_ACROSS + 1)])
    for i in range(LEAF_ALONG):
        for j in range(LEAF_ACROSS):
            geo.quad(rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j], 0, SMOOTH)
    stem = [(0.0, -0.18 * length * (1 - s), 0.0) for s in np.linspace(0, 1, 4)]
    tube(geo, stem, lambda u: 0.012 * length, 4, part, lambda u, a: 0, apex=False, cap=False)
    return np.array([(0.0, length * u, lift(u, 0.0, 0.0)) for u in (0.0, 0.5, 1.0)])


def slash_blade(geo: Geo, radius: float, arc_deg: float, width: float, thickness: float, seed: int,
                part: int = 0) -> np.ndarray:
    """A swipe trail in the XY plane around the origin, centred on the facing (-Y): a lens-thick blade with a
    sharp outer leading edge and a feathered inner trailing edge (material 0), and a glowing core layer (1)
    along the outer edge. Returns the blade's centre line (tail to head, one point per segment, for the rig)."""
    rng = _rng(seed)
    feathers = rng.integers(8, 12)
    grid = np.linspace(0.0, 1.0, 201)
    peak = float(np.max(grid ** 0.55 * (1.0 - grid) ** 0.3))  # the width profile peaks at 1

    def angle(u: float) -> float:
        return math.radians(-90.0 - arc_deg / 2 + arc_deg * u)

    def blade_width(u: float, scale: float, feather: float) -> float:
        w = width * scale * (u ** 0.55) * ((1.0 - u) ** 0.3) / peak
        return w * (1.0 - feather * abs(math.sin(feathers * math.pi * u)) ** 3)

    def layer(w_scale: float, lift: float, nv: int, mat: int, feather: float) -> None:
        top, bottom = [], []
        for i in range(BLADE_SEGMENTS + 1):
            u = i / BLADE_SEGMENTS
            a, w = angle(u), blade_width(u, w_scale, feather)
            t_row, b_row = [], []
            for j in range(nv + 1):
                v = j / nv
                r = radius - w * v
                z = thickness * (w / max(width, 1e-6)) * math.sin(math.pi * v) ** 0.7
                t_row.append(geo.vert((r * math.cos(a), r * math.sin(a), lift + z), part))
                b_row.append(geo.vert((r * math.cos(a), r * math.sin(a), lift - z), part) if 0 < j < nv else t_row[-1])
            top.append(t_row)
            bottom.append(b_row)
        for i in range(BLADE_SEGMENTS):
            for j in range(nv):
                geo.quad(top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1], mat, SMOOTH)
                geo.quad(bottom[i][j], bottom[i][j + 1], bottom[i + 1][j + 1], bottom[i + 1][j], mat, SMOOTH)

    layer(1.0, 0.0, 6, 0, 0.35)
    layer(0.45, 0.012, 4, 1, 0.0)
    return np.array([((radius - 0.5 * blade_width(u, 1.0, 0.0)) * math.cos(angle(u)),
                      (radius - 0.5 * blade_width(u, 1.0, 0.0)) * math.sin(angle(u)), 0.0)
                     for u in np.linspace(0.0, 1.0, BLADE_SEGMENTS + 1)])
