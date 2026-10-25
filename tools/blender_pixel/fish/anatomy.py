"""Fish anatomy as geometry (plain Python, no Blender): body, fins, eyes, barbels and scutes of one species.

The fish palette (user 2026-10-23: 13 real species in fresh water, caves and the magic biome, each with
colour morphs from real variants) is built from one anatomy table per species (`species.py`): the body is a
loft of superellipse sections along a straight axis, its outline given by the dorsal height, the ventral
depth and the half width as curves over the standard length; fins are built from their rays, the way real
fins are: each ray grows from a root on the body in a direction and to a length that vary along the fin's
base, so a forked, a rounded or a sail fin is the same code with other numbers. Markings are not painted:
every face asks the morph's look (`looks.py`) for its tone from where it sits on the fish.

Frame: real metres, the fish faces -Y (the snout at the lowest y), .L = +X, up = +Z. Body position `s` runs
from the snout (0) to the caudal base (1); `theta` runs round a section from the left flank (0) over the back
(90) and the right flank (180) to the belly (270), in degrees.
"""
from __future__ import annotations

import bisect
import math
from dataclasses import dataclass, field
from typing import Callable

Vec = tuple[float, float, float]
Curve = list[tuple[float, float]]

RING = 40            # vertices round a body section
STATIONS = 96        # sections from snout to caudal base
SNOUT_BUNCH = 1.6    # sections bunch toward the snout (s = u ** SNOUT_BUNCH): the head carries the detail
FIN_ROWS = 10        # grid of a fin: along its base,
FIN_COLUMNS = 6      # and out along its rays
EYE_RINGS, EYE_SEGMENTS = 8, 14
EYE_BULGE = 0.45     # share of an eye's radius that stands out of the head
BARBEL_SIDES, BARBEL_SEGMENTS = 5, 7
SCUTE_HEIGHT = 0.55  # a scute's height as a share of its radius
SAG_DOWN = (0.0, 0.3, -1.0)   # where a long median fin droops: down and a little back
NORMAL_STEP_DEG, NORMAL_STEP_S = 0.5, 0.002   # finite steps round and along the body for a surface normal
CONTOUR_STEP_S = 0.004        # step along the contour for a median fin's base direction
CAUDAL_ROOT_INSET = 0.05      # the caudal fin's root sits this share of its fin's inset ahead of the base
PAIRED_ROOT_INSET = 0.2       # a paired fin's root sinks this share of its fin's inset into the flank
FAN_STEP = 0.05               # the next root along a paired fin's base that sets its fan plane
BARBEL_SINK = 0.97            # a barbel starts this share of the way out from the axis (just inside the skin)
BARBEL_TAPER = 0.8            # a barbel's tip is this much thinner than its root
SCUTE_LONG, SCUTE_WIDE = 1.3, 0.8   # a growth's base: half length along the body and half width, in radii
SIDE_NORMAL = 0.2             # a growth whose normal leans less than this to its side keeps it as it is


# ---------------------------------------------------------------- curves
def _slopes(xs: list[float], ys: list[float]) -> list[float]:
    """Fritsch-Carlson slopes: a cubic through the points that never overshoots them."""
    n = len(xs)
    d = [(ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]) for i in range(n - 1)]
    m = [d[0]] + [0.0 if d[i - 1] * d[i] <= 0 else (d[i - 1] + d[i]) / 2 for i in range(1, n - 1)] + [d[-1]]
    for i in range(n - 1):
        if d[i] == 0:
            m[i] = m[i + 1] = 0.0
            continue
        a, b = m[i] / d[i], m[i + 1] / d[i]
        h = a * a + b * b
        if h > 9.0:
            t = 3.0 / math.sqrt(h)
            m[i], m[i + 1] = t * a * d[i], t * b * d[i]
    return m


def curve(points: Curve) -> Callable[[float], float]:
    """The monotone cubic through (x, y) points as a function; constant beyond the ends."""
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    if len(xs) == 1:
        return lambda x: ys[0]
    m = _slopes(xs, ys)

    def at(x: float) -> float:
        if x <= xs[0]:
            return ys[0]
        if x >= xs[-1]:
            return ys[-1]
        i = bisect.bisect_right(xs, x) - 1
        h = xs[i + 1] - xs[i]
        t = (x - xs[i]) / h
        t2, t3 = t * t, t * t * t
        return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h * m[i]
                + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h * m[i + 1])
    return at


def _norm(v: Vec) -> Vec:
    n = math.sqrt(sum(c * c for c in v)) or 1.0
    return (v[0] / n, v[1] / n, v[2] / n)


def _add(a: Vec, b: Vec, k: float = 1.0) -> Vec:
    return (a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k)


def _cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _rotate(v: Vec, axis: Vec, angle: float) -> Vec:
    """Rodrigues: v turned by `angle` (radians) about the unit `axis`."""
    c, s = math.cos(angle), math.sin(angle)
    k = axis
    dot = sum(a * b for a, b in zip(k, v))
    cr = _cross(k, v)
    return tuple(v[i] * c + cr[i] * s + k[i] * dot * (1 - c) for i in range(3))


# ---------------------------------------------------------------- species tables
@dataclass
class Fin:
    """A fin from its rays. kind: "dorsal" / "anal" (median, on the back or belly contour from s0 to s1),
    "caudal" (median, on the caudal base from the peduncle's foot to its top), "paired" (both sides: the
    root runs on the flank from (s0, theta0) to (s1, theta1)). Rays: length (share of SL) and angle along
    the base (r = 0 at the fin's front or foot, 1 at its back or top). For median fins the angle is in the
    body's plane, from straight back (0) toward the contour's outside (90; the caudal: from straight back
    toward down (-) or up (+)). For paired fins `yaw` and `pitch` (degrees) turn the main ray from straight
    back out from the flank (yaw) and down (pitch), the ray angles fan in the fin's plane."""
    name: str
    kind: str
    s0: float
    s1: float
    length: Curve
    angle: Curve
    theta0: float = 0.0
    theta1: float = 0.0
    yaw: float = 0.0
    pitch: float = 0.0
    rays: int = 10                 # ray count (the look draws them, notch cuts the membrane between)
    notch: float = 0.0             # share of a ray's length the membrane is cut back between two rays
    sag: float = 0.0               # share of SL the outer rays droop (long veil fins)
    inset: float = 0.15            # share of the local contour height the root sits inside the body
    rows: int = FIN_ROWS
    columns: int = FIN_COLUMNS


@dataclass
class Barbel:
    """A whisker: a tapered tube from a point on the head (s, theta, the share `sink` inside the surface)
    along the bends (a direction per segment as (back, out, down) shares)."""
    name: str
    s: float
    theta: float
    length: float                  # share of SL
    radius: float                  # share of SL at the root
    bends: list[Vec]
    paired: bool = True


@dataclass
class Scutes:
    """A row of growths on the body from s0 to s1 at theta, `count` of them, radius as a share of SL: bony
    plates (the sturgeon's scutes), crystals (tall: `height` several radii, `lean` back) or moss cushions
    (low and wide). Its faces carry the row's name, so a morph colours each row on its own."""
    name: str
    s0: float
    s1: float
    theta: float
    count: int
    radius: float
    paired: bool = True
    height: float = SCUTE_HEIGHT   # apex height as a share of the radius
    lean: float = 0.0              # the apex moves back by this share of the height
    taper: float = 0.4             # the growths at both ends of the row are this share smaller


@dataclass
class Anatomy:
    """One species' shape. Lengths are shares of the standard length SL unless they end in _m."""
    name: str
    length_m: float                # total length (snout to caudal tip), the size the user decided
    top: Curve                     # dorsal contour above the axis
    bottom: Curve                  # ventral contour below the axis
    width: Curve                   # half width
    upper_round: float = 2.0       # superellipse exponent of the upper half (2 = ellipse, more = boxier)
    lower_round: float = 2.0       # ... of the lower half (below 2: a keel; above: a flat belly)
    fins: list[Fin] = field(default_factory=list)
    eye_s: float = 0.08
    eye_theta: float = 30.0
    eye_radius: float = 0.03       # 0: no eye (the blind cave tetra's skin-covered orbit)
    barbels: list[Barbel] = field(default_factory=list)
    scutes: list[Scutes] = field(default_factory=list)
    head: float = 0.25             # head length: the gill cover's rim
    mouth: tuple[float, float] = (0.05, -0.1)   # the mouth corner (s, v: share of the contour, - = below)


# ---------------------------------------------------------------- geometry
@dataclass
class Face:
    verts: tuple[int, ...]
    part: str                      # body, a fin's name, eye, a barbel's name, scute
    at: dict                       # where it sits, for the look: s, theta, v, side, y, z (body) or r, q (fin)


@dataclass
class Model:
    anatomy: Anatomy
    sl: float
    verts: list[Vec] = field(default_factory=list)
    faces: list[Face] = field(default_factory=list)
    vert_s: list[float] = field(default_factory=list)   # body position of every vertex (the swim rig's weights)
    vert_root: list[int] = field(default_factory=list)  # a fin vertex: the vertex at its ray's root; else -1
    snout_y: float = 0.0                                 # y of the snout tip after centring (swim.py: s from y)
    axis_z: float = 0.0                                  # height of the body's axis after lifting (the export's pivot)

    def vert(self, p: Vec, s: float, root: int = -1) -> int:
        self.verts.append(p)
        self.vert_s.append(s)
        self.vert_root.append(root)
        return len(self.verts) - 1


class Body:
    """The body's outline functions of one species, in metres."""

    def __init__(self, a: Anatomy) -> None:
        self.a = a
        tail = next((f for f in a.fins if f.kind == "caudal"), None)
        # the caudal fin's reach behind its base sets SL from the total length
        reach = max(curve(tail.length)(r) * math.cos(math.radians(curve(tail.angle)(r)))
                    for r in (i / 20 for i in range(21))) if tail else 0.0
        self.sl = a.length_m / (1.0 + reach)
        self.top_f, self.bottom_f, self.width_f = curve(a.top), curve(a.bottom), curve(a.width)

    def top(self, s: float) -> float:
        return max(0.0, self.top_f(s)) * self.sl

    def bottom(self, s: float) -> float:
        return max(0.0, self.bottom_f(s)) * self.sl

    def width(self, s: float) -> float:
        return max(0.0, self.width_f(s)) * self.sl

    def y(self, s: float) -> float:
        return (s - 0.5) * self.sl

    def point(self, s: float, theta: float, grow: float = 1.0) -> Vec:
        """The surface point at (s, theta); grow > 1 lies outside it."""
        t = math.radians(theta)
        c, sn = math.cos(t), math.sin(t)
        up = sn >= 0
        n = self.a.upper_round if up else self.a.lower_round
        x = self.width(s) * math.copysign(abs(c) ** (2.0 / n), c) * grow
        z = (self.top(s) if up else self.bottom(s)) * math.copysign(abs(sn) ** (2.0 / n), sn) * grow
        return (x, self.y(s), z)

    def normal(self, s: float, theta: float) -> Vec:
        d, ds = NORMAL_STEP_DEG, NORMAL_STEP_S
        a, b = self.point(s, theta - d), self.point(s, theta + d)
        c, e = self.point(max(0.0, s - ds), theta), self.point(min(1.0, s + ds), theta)
        n = _cross(_add(e, c, -1.0), _add(b, a, -1.0))
        return _norm(n)


def _station(i: int) -> float:
    return (i / STATIONS) ** SNOUT_BUNCH


def _body(model: Model, body: Body) -> None:
    a = body.a
    rings = []
    for j in range(1, STATIONS + 1):
        s = _station(j)
        rings.append([model.vert(body.point(s, 360.0 * i / RING), s) for i in range(RING)])
    tip = model.vert((0.0, body.y(0.0), 0.0), 0.0)
    end = model.vert((0.0, body.y(1.0), 0.0), 1.0)

    def at(s: float, theta: float) -> dict:
        p = body.point(s, theta)
        up = math.sin(math.radians(theta)) >= 0
        depth = body.top(s) if up else body.bottom(s)
        return {"s": s, "theta": theta % 360.0, "v": p[2] / depth if depth > 0 else 0.0,
                "side": 1 if math.cos(math.radians(theta)) >= 0 else -1, "y": p[1], "z": p[2], "sl": body.sl,
                "head": a.head, "mouth": a.mouth}

    for i in range(RING):
        k = (i + 1) % RING
        th = 360.0 * (i + 0.5) / RING
        model.faces.append(Face((tip, rings[0][i], rings[0][k]), "body", at(_station(1) / 2, th)))
        for j in range(STATIONS - 1):
            sm = (_station(j + 1) + _station(j + 2)) / 2
            quad = (rings[j][i], rings[j + 1][i], rings[j + 1][k], rings[j][k])   # wound outward
            model.faces.append(Face(quad, "body", at(sm, th)))
        model.faces.append(Face((rings[-1][k], rings[-1][i], end), "body", at(1.0, th)))


def _median_root(body: Body, fin: Fin, r: float) -> tuple[Vec, Vec, Vec]:
    """Root point, the base's direction and the contour's outward direction of a median fin at r."""
    if fin.kind == "caudal":
        s = 1.0 - fin.inset * CAUDAL_ROOT_INSET
        h_top, h_bot = body.top(s), body.bottom(s)
        z = -h_bot + r * (h_top + h_bot)
        return (0.0, body.y(s), z), (0.0, 0.0, 1.0), (0.0, 1.0, 0.0)
    s = fin.s0 + r * (fin.s1 - fin.s0)
    up = fin.kind == "dorsal"
    h = body.top(s) if up else -body.bottom(s)
    ds = CONTOUR_STEP_S
    h2 = body.top(s + ds) if up else -body.bottom(s + ds)
    base = _norm((0.0, ds * body.sl, h2 - h))
    out = (0.0, -base[2], base[1]) if up else (0.0, base[2], -base[1])
    return (0.0, body.y(s), h * (1.0 - fin.inset)), base, out


def _fin_grid(model: Model, fin: Fin, roots: list[Vec], dirs: list[Vec], lengths: list[float],
              sag_dir: Vec, sl: float, side: int, s_of_root: list[float]) -> None:
    rows, cols = len(roots), fin.columns
    rays = max(1, fin.rays)
    grid = []
    for ri in range(rows):
        r = ri / (rows - 1)
        # the membrane is cut back between two rays
        cut = 1.0 - fin.notch * (0.5 - 0.5 * math.cos(2.0 * math.pi * r * (rays - 1))) if fin.notch else 1.0
        line = []
        for qi in range(cols):
            q = qi / (cols - 1)
            p = _add(roots[ri], dirs[ri], q * lengths[ri] * cut)
            p = _add(p, sag_dir, fin.sag * sl * q * q)
            line.append(model.vert(p, s_of_root[ri], line[0] if line else -1))
        grid.append(line)
    for ri in range(rows - 1):
        for qi in range(cols - 1):
            quad = (grid[ri][qi], grid[ri + 1][qi], grid[ri + 1][qi + 1], grid[ri][qi + 1])
            if side < 0:
                quad = quad[::-1]
            r, q = (ri + 0.5) / (rows - 1), (qi + 0.5) / (cols - 1)
            model.faces.append(Face(quad, fin.name, {"r": r, "q": q, "rays": rays, "side": side,
                                                     "fin": fin.kind}))


def _fin(model: Model, body: Body, fin: Fin) -> None:
    length_f, angle_f = curve(fin.length), curve(fin.angle)
    rows = fin.rows
    rs = [i / (rows - 1) for i in range(rows)]
    if fin.kind in ("dorsal", "anal", "caudal"):
        roots, dirs, lengths, ss = [], [], [], []
        for r in rs:
            p, base, out = _median_root(body, fin, r)
            ang = math.radians(angle_f(r))
            if fin.kind == "caudal":
                d = (0.0, math.cos(ang), math.sin(ang))
                s = 1.0
            else:
                back = (0.0, 1.0, 0.0)
                d = _norm(_add((0.0, math.cos(ang) * back[1], 0.0), out, math.sin(ang)))
                s = fin.s0 + r * (fin.s1 - fin.s0)
            roots.append(p)
            dirs.append(d)
            lengths.append(length_f(r) * body.sl)
            ss.append(s)
        _fin_grid(model, fin, roots, dirs, lengths, _norm(SAG_DOWN), body.sl, 1, ss)
        return
    for side in (1, -1):
        roots, dirs, lengths, ss = [], [], [], []
        for r in rs:
            s = fin.s0 + r * (fin.s1 - fin.s0)
            theta = fin.theta0 + r * (fin.theta1 - fin.theta0)
            th = theta if side > 0 else 180.0 - theta
            p = body.point(s, th, 1.0 - fin.inset * PAIRED_ROOT_INSET)
            # the main ray: straight back, turned out from the flank by yaw and down by pitch
            main = (0.0, 1.0, 0.0)
            main = _rotate(main, (0.0, 0.0, 1.0), -side * math.radians(fin.yaw))
            out_axis = _norm(_cross(main, (0.0, 0.0, 1.0)))
            main = _rotate(main, out_axis, -math.radians(fin.pitch))
            # the fin's plane holds the main ray and the root's line; rays fan in it
            r2 = min(1.0, r + FAN_STEP)
            s2, t2 = fin.s0 + r2 * (fin.s1 - fin.s0), fin.theta0 + r2 * (fin.theta1 - fin.theta0)
            q = body.point(s2, t2 if side > 0 else 180.0 - t2)
            root_dir = _norm(_add(q, p, -1.0)) if r2 > r else (0.0, 0.0, -1.0)
            plane_n = _norm(_cross(main, root_dir))
            d = _rotate(main, plane_n, math.radians(angle_f(r)))
            roots.append(p)
            dirs.append(_norm(d))
            lengths.append(length_f(r) * body.sl)
            ss.append(s)
        _fin_grid(model, fin, roots, dirs, lengths, (0.0, 0.0, -1.0), body.sl, side, ss)


def _eyes(model: Model, body: Body) -> None:
    a = body.a
    if a.eye_radius <= 0:
        return
    radius = a.eye_radius * body.sl
    for side in (1, -1):
        th = a.eye_theta if side > 0 else 180.0 - a.eye_theta
        n = body.normal(a.eye_s, th)
        n = n if n[0] * side > 0 else (-n[0], -n[1], -n[2])
        centre = _add(body.point(a.eye_s, th), n, -radius * (1.0 - EYE_BULGE))
        up = (0.0, 0.0, 1.0)
        u = _norm(_cross(up, n))
        w = _cross(n, u)
        rings = []
        for i in range(1, EYE_RINGS + 1):
            phi = math.pi * i / (EYE_RINGS + 1)
            ring = []
            for k in range(EYE_SEGMENTS):
                psi = 2.0 * math.pi * k / EYE_SEGMENTS
                d = tuple(n[c] * math.cos(phi) + math.sin(phi) * (u[c] * math.cos(psi) + w[c] * math.sin(psi))
                          for c in range(3))
                ring.append(model.vert(_add(centre, d, radius), a.eye_s))
            rings.append(ring)
        front = model.vert(_add(centre, n, radius), a.eye_s)
        back = model.vert(_add(centre, n, -radius), a.eye_s)
        for k in range(EYE_SEGMENTS):
            k2 = (k + 1) % EYE_SEGMENTS
            # each eye is built in its own right-handed frame round its outward normal: no mirroring
            faces = [((front, rings[0][k], rings[0][k2]), 0.0)]
            for i in range(EYE_RINGS - 1):
                quad = (rings[i][k], rings[i + 1][k], rings[i + 1][k2], rings[i][k2])
                faces.append((quad, (i + 1.5) / (EYE_RINGS + 1)))
            faces.append(((rings[-1][k], back, rings[-1][k2]), 1.0))
            for verts, phi_share in faces:
                model.faces.append(Face(verts, "eye", {"phi": phi_share, "side": side}))


def _tube(model: Model, points: list[Vec], radii: list[float], part: str, s: float, at: dict) -> None:
    rings = []
    for i, p in enumerate(points):
        nxt = points[min(i + 1, len(points) - 1)]
        prv = points[max(i - 1, 0)]
        t = _norm(_add(nxt, prv, -1.0))
        ref = (0.0, 0.0, 1.0) if abs(t[2]) < 0.9 else (1.0, 0.0, 0.0)
        u = _norm(_cross(t, ref))
        w = _cross(t, u)
        ring = []
        for k in range(BARBEL_SIDES):
            ang = 2.0 * math.pi * k / BARBEL_SIDES
            off = _add(_add((0.0, 0.0, 0.0), u, math.cos(ang) * radii[i]), w, math.sin(ang) * radii[i])
            ring.append(model.vert(_add(p, off), s))
        rings.append(ring)
    tip = model.vert(points[-1], s)
    for i in range(len(rings) - 1):
        for k in range(BARBEL_SIDES):
            k2 = (k + 1) % BARBEL_SIDES
            model.faces.append(Face((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]), part,
                                    {**at, "q": i / (len(rings) - 1)}))
    for k in range(BARBEL_SIDES):
        model.faces.append(Face((rings[-1][k], rings[-1][(k + 1) % BARBEL_SIDES], tip), part, {**at, "q": 1.0}))


def _barbels(model: Model, body: Body) -> None:
    for b in body.a.barbels:
        for side in ((1, -1) if b.paired else (1,)):
            th = b.theta if side > 0 else 180.0 - b.theta
            start = body.point(b.s, th, BARBEL_SINK)
            seg = b.length * body.sl / len(b.bends)
            pts, p = [start], start
            for back, out, down in b.bends:
                p = _add(p, _norm((out * side, back, -down)), seg)
                pts.append(p)
            radii = [b.radius * body.sl * (1.0 - BARBEL_TAPER * i / len(b.bends)) for i in range(len(pts))]
            _tube(model, pts, radii, b.name, b.s, {"side": side})


def _scutes(model: Model, body: Body) -> None:
    for row in body.a.scutes:
        for side in ((1, -1) if row.paired else (1,)):
            th = row.theta if side > 0 else 180.0 - row.theta
            for i in range(row.count):
                s = row.s0 + (row.s1 - row.s0) * (i + 0.5) / row.count
                c = body.point(s, th)
                n = body.normal(s, th)
                if (n[0] * side < 0 and abs(n[0]) > SIDE_NORMAL) or (row.theta == 90 and n[2] < 0):
                    n = (-n[0], -n[1], -n[2])
                rad = row.radius * body.sl * (1.0 - row.taper * abs(2 * (i + 0.5) / row.count - 1))
                along = (0.0, 1.0, 0.0)
                across = _norm(_cross(n, along))
                apex = model.vert(_add(_add(c, n, rad * row.height), along, rad * row.height * row.lean), s)
                corners = [model.vert(_add(c, along, -rad * SCUTE_LONG), s),
                           model.vert(_add(c, across, rad * SCUTE_WIDE), s),
                           model.vert(_add(c, along, rad * SCUTE_LONG), s),
                           model.vert(_add(c, across, -rad * SCUTE_WIDE), s)]
                for k in range(4):
                    tri = (corners[(k + 1) % 4], corners[k], apex)
                    model.faces.append(Face(tri, row.name, {"s": s, "k": k, "side": side}))


def build(a: Anatomy) -> Model:
    """The whole fish: body, fins, eyes, barbels and scutes, lifted so its lowest point is at z = 0 and
    centred on its length."""
    body = Body(a)
    model = Model(a, body.sl)
    _body(model, body)
    for fin in a.fins:
        _fin(model, body, fin)
    _eyes(model, body)
    _barbels(model, body)
    _scutes(model, body)
    zs, ys = [p[2] for p in model.verts], [p[1] for p in model.verts]
    dz, dy = -min(zs), -(min(ys) + max(ys)) / 2
    model.verts = [(x, y + dy, z + dz) for x, y, z in model.verts]
    model.snout_y = body.y(0.0) + dy
    model.axis_z = dz
    return model
