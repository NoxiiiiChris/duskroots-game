"""The whirl an elemental's lower body stands in (user 2026-10-09; runs inside Blender).

A funnel of swept bands that stands on the ground under the floating body, carries the element's
debris and turns round its own axis. It is part of the figure: modelled with it, on bones of the same
rig (`layout.py`: one bone per tier, so a clip turns each tier at its own pace) and rendered into the
same frames, so body, hands and whirl cover each other correctly from every side and in every pose.

Everything is built once for one sector and set `FOLD` times round the axis, and a whirl's looks do
not depend on the place (flat tones), so a turn by one sector shows the same picture: the spin loops
after `1 / FOLD` of a turn.

Angles in degrees round +Z from +X; the whirl turns counter-clockwise seen from above, so a band's
head (its blunt leading end) lies at the larger angle and its tail thins out behind it.
"""
from __future__ import annotations

import math
from dataclasses import dataclass
from typing import Callable

import bmesh
from mathutils import Matrix, Vector

from elementals import kit as ek, layout

cs = ek.cs

FOLD = layout.FOLD          # sectors round the axis
STEP = 9.0                  # a band's segments are at most this many degrees long
MIN_HALF = 0.022            # a band's half height at its ends (m): a blunt end of three pixels, never a hairline
                            # (a thinner tail on the funnel's far side read as a dark line under the outline)
STRIP_LIFT = 0.003          # a band's rim, shade and streak strips stand this far outside its face
STREAK_ENDS = 0.25          # a streak thins out over this share of its length at either end
PUFF_PARTS = ((0.0, 0.0, 0.0, 1.0), (0.75, 0.3, 0.12, 0.7), (-0.7, -0.2, 0.05, 0.62))   # x, y, z, size of a puff's lumps

Part = tuple[bmesh.types.BMesh, str, str]      # mesh, look, bone
Along = Callable[[float], float]


def polar(angle: float, reach: float, z: float) -> Vector:
    """The point `reach` metres from the axis at `angle`, at the height `z`."""
    return Vector((reach * math.cos(math.radians(angle)), reach * math.sin(math.radians(angle)), z))


@dataclass(frozen=True)
class Funnel:
    """The whirl's outline: `foot` metres wide on the ground, `mouth` at `height`; a `flare` above 1
    keeps it slim below and opens it late."""
    height: float
    foot: float
    mouth: float
    flare: float

    def radius(self, z: float) -> float:
        return self.foot + (self.mouth - self.foot) * max(z / self.height, 0.0) ** self.flare

    def spot(self, angle: float, z: float, out: float = 0.0) -> Vector:
        """The point at `angle` and height `z`, `out` metres outside the funnel."""
        return polar(angle, self.radius(z) + out, z)


def taper(width: float, head: float = 0.14, tail: float = 0.3, sharp: float = 0.6) -> Along:
    """A band's half height along its length (0 = tail, 1 = head): it grows over the first `tail`
    share and rounds off over the last `head` share."""
    return lambda s: width * 0.5 * min(1.0, s / tail) ** sharp * min(1.0, (1.0 - s) / head) ** 0.5


def ribbon(funnel: Funnel, start: float, sweep: float, centre: Along, half: Along, thickness: float,
           out: float = 0.0, lean: float = 0.0, shift: Along | None = None) -> dict[str, bmesh.types.BMesh]:
    """A band swept round the funnel from `start` over `sweep` degrees: at the share s of its length
    its middle stands at the height centre(s) on the funnel (`out` metres outside it) and it is
    2 * half(s) high and `thickness` deep. `lean` tips its upper edge inward by that share of its
    height, so its outer face looks up into the light (the funnel itself opens upward and would face
    the ground). Its sides as parts of their own: "out", "in", "top", "bottom" (a side keeps its own
    smooth shading and can wear its own look). `shift(s)` moves it in or out along its length (a strip
    that lies on another band's leaning face)."""
    steps = max(2, math.ceil(sweep / STEP))
    rings = []
    for i in range(steps + 1):
        s = i / steps
        angle, z, h = start + sweep * s, centre(s), max(half(s), MIN_HALF)
        reach = funnel.radius(z) + out + (shift(s) if shift else 0.0)
        rings.append((polar(angle, reach - lean * h, z + h), polar(angle, reach + lean * h, z - h),
                      polar(angle, reach + lean * h - thickness, z - h), polar(angle, reach - lean * h - thickness, z + h)))
    sides = {name: bmesh.new() for name in ("out", "in", "top", "bottom")}

    def strip(name: str, pick: Callable[[tuple, tuple], tuple]) -> None:
        part, made = sides[name], {}
        for a, b in zip(rings, rings[1:]):
            for p in pick(a, b):
                if tuple(p) not in made:
                    made[tuple(p)] = part.verts.new(p)
            part.faces.new([made[tuple(p)] for p in pick(a, b)])
    strip("out", lambda a, b: (a[1], b[1], b[0], a[0]))
    strip("in", lambda a, b: (b[2], a[2], a[3], b[3]))
    strip("top", lambda a, b: (a[3], a[0], b[0], b[3]))
    strip("bottom", lambda a, b: (a[1], a[2], b[2], b[1]))
    first, last = rings[0], rings[-1]
    for corners in ((first[1], first[0], first[3], first[2]), (last[0], last[1], last[2], last[3])):
        sides["out"].faces.new([sides["out"].verts.new(p) for p in corners])
    return sides


def band(funnel: Funnel, bone: str, start: float, sweep: float, low: float, high: float, width: float,
         looks: dict[str, str], thickness: float = 0.016, out: float = 0.0, lean: float = 0.0, rim: float = 0.0,
         shade: float = 0.0, streaks: tuple = (), head: float = 0.14, tail: float = 0.3) -> list[Part]:
    """A band of the whirl: it climbs from `low` (its tail's middle) to `high` (its head's) and is
    `width` high at its fullest. `looks` names the look of each side ("out", "in", "top", "bottom")
    and of the strips on its outer face: "rim" along its upper edge (`rim` metres high, the lit edge),
    "shade" along its lower edge (`shade` metres, the dark line that sets it off) and "streak" for
    the `streaks` drawn along it: (where across it from -1, its lower edge, to 1; height in metres;
    from and to which share of its length), the lines the wind draws into the dust."""
    half = taper(width, head, tail)
    centre = lambda s: low + (high - low) * s
    parts = [(part, looks[side], bone) for side, part in ribbon(funnel, start, sweep, centre, half, thickness, out, lean).items()]
    for name, size, way in (("rim", rim, 1.0), ("shade", shade, -1.0)):
        if size <= 0.0:
            continue
        strip_half = lambda s, size=size: min(size * 0.5, half(s) * 0.5)
        strip_centre = lambda s, way=way, strip_half=strip_half: centre(s) + way * (max(half(s), MIN_HALF) - strip_half(s))
        reach = lambda s, way=way, strip_half=strip_half: -way * lean * (max(half(s), MIN_HALF) - strip_half(s))
        sides = ribbon(funnel, start, sweep, strip_centre, strip_half, thickness, out + STRIP_LIFT, lean, reach)
        parts.append((sides.pop("out"), looks[name], bone))
        for spare in sides.values():
            spare.free()
    for at, size, begin, end in streaks:
        span = lambda u, begin=begin, end=end: begin + (end - begin) * u
        thin = lambda u, size=size, span=span: (min(size * 0.5, half(span(u)) * 0.3)
                                                 * min(1.0, u / STREAK_ENDS, (1.0 - u) / STREAK_ENDS) ** 0.7)
        line = lambda u, at=at, span=span: centre(span(u)) + at * half(span(u))
        reach = lambda u, at=at, span=span: -at * lean * half(span(u))
        sides = ribbon(funnel, start + sweep * begin, sweep * (end - begin), line, thin, thickness, out + STRIP_LIFT, lean, reach)
        parts.append((sides.pop("out"), looks["streak"], bone))
        for spare in sides.values():
            spare.free()
    return parts


def tilted(part: bmesh.types.BMesh, pivot, turn: tuple) -> bmesh.types.BMesh:
    """The part turned round `pivot` by the Euler angles `turn` (degrees)."""
    pivot = Vector(pivot)
    matrix = ek.euler(turn)
    return cs.shape(part, lambda p: matrix @ (p - pivot) + pivot)


def puff(centre, radius: float, squash: tuple = (1.0, 0.8, 0.62)) -> bmesh.types.BMesh:
    """A dust puff: three round lumps grown into one cloud."""
    cloud = bmesh.new()
    for x, y, z, size in PUFF_PARTS:
        at = Vector(centre) + Vector((x * radius, y * radius, z * radius))
        lump = cs.ellipsoid(at, tuple(radius * size * share for share in squash), 2)
        for face in lump.faces:
            cloud.faces.new([cloud.verts.new(v.co) for v in face.verts])
        lump.free()
    bmesh.ops.remove_doubles(cloud, verts=cloud.verts[:], dist=1e-6)
    return cloud


def around(parts: list[Part], fold: int = FOLD) -> list[Part]:
    """Every part with its copies turned round the axis, one per sector."""
    out = []
    for part, look, bone in parts:
        for index in range(1, fold):
            turn = Matrix.Rotation(math.tau * index / fold, 3, "Z")
            out.append((cs.shape(part.copy(), lambda p, turn=turn: turn @ p), look, bone))
        out.append((part, look, bone))
    return out


def build(src: cs.Source, parts: list[Part]) -> None:
    """Sets one sector's parts round the axis and hands them to the source, each tier on its own
    axis (the part's bone)."""
    guide = layout.guide_bones()
    for part, look, bone in around(parts):
        axis = Vector(guide[bone][0])
        src.add(cs.shape(part, lambda p, axis=axis: p + Vector((axis.x, axis.y, 0.0))), look, bone)
