"""Parts and looks shared by the elementals' source models (runs inside Blender).

The elementals (user 2026-10-09, Documentation/domains/entities/cave-creatures-brief.md "Elementals") are
floating figures after the user's reference image: a heavy torso that tapers to a point, no legs, no
arms, and body parts that float free beside it (two hands, fragments). Their lower body stands in a
whirl of their element (`whirl.py`). One per element, each a self-modelled creature
(`creature_source.py`) with its own `characters/elemental_<element>/source_model.py`. The blockout and
the rig all of them share are in `layout.py` (every part on a bone of its own); what is an element's
own is in its module beside this one (`earth.py`); here are the tools they build with:

- `bones` (the layout's guide bones) and `raised` (the body to its hover height);
- parts: `hewn` (a broken boulder), `claw` (a curled claw), `marks` (a mirrored pair of flat marks), `shard` and `bipyramid` (crystals whose faces wear their own
  tones), `gem` (a cut gem set in a surface), `slab` (a flat mark set on a surface), `posed` (turn and
  place a part);
- looks: `stone` (layered rock: plates, joints with a lit edge, strata, pores, glowing veins),
  `crystal_looks`, `flat`.

Source metres, facing -Y, .L = +X. A figure's tables give its body at the layout's rest spots (the
tail's lowest point on z = 0); `raised` lifts it to the hover height, and the whirl stands on z = 0
under it.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bmesh
from mathutils import Euler, Matrix, Vector

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
import creature_source as cs  # noqa: E402
from elementals import layout  # noqa: E402

mk = cs.model_kit

# A crystal's faces wear three tones by where they face (a fixed light from the front left above, so
# every crystal shows a light, a middle and a dark side from all round); its point is one tone lighter.
FACET_LIGHT = Vector((-0.55, -0.7, 0.45)).normalized()
FACET_STEPS = (0.35, -0.3)      # cosine to that light above which a face is light, middle
MARK_LIFT = 0.004               # a flat mark (eye, crack) stands this far before its surface
EDGE_LIFT = 0.002               # a crystal's lit edge strip stands this far outside its corner
CUT_TRIES = 8                   # random directions tried for one cut of a boulder
CLAW_FLAT = 0.75                # a claw's depth as a share of its width


# ---------------------------------------------------------------- rig
def bones(src: cs.Source) -> None:
    """The layout's guide bones: one per part, the fingers, the whirl and its tiers."""
    for name, (head, tail, parent) in layout.guide_bones().items():
        src.bone(name, head, tail, parent)


def raised(src: cs.Source, lift: float = layout.HOVER) -> None:
    """Lifts every part the source holds so far by `lift` metres (the body to its hover height, before
    the whirl is built under it)."""
    for v in src.bm.verts:
        v.co.z += lift


# ---------------------------------------------------------------- parts
def euler(turn) -> Matrix:
    """The turn by the Euler angles `turn` (degrees)."""
    return Euler([math.radians(a) for a in turn]).to_matrix()


def posed(part: bmesh.types.BMesh, at=(0.0, 0.0, 0.0), turn=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0)) -> bmesh.types.BMesh:
    """Scales a part built round the origin, turns it by the Euler angles `turn` (degrees) and sets it on `at`."""
    matrix = euler(turn) @ Matrix.Diagonal(scale)
    return cs.shape(part, lambda p: matrix @ p + Vector(at))


def hewn(centre, radii, rnd, cuts: int = 7, keep: tuple = (0.6, 0.9), turn=(0.0, 0.0, 0.0), detail: int = 3,
         flat: list | None = None) -> bmesh.types.BMesh:
    """A broken boulder: a ball cut by `cuts` random planes that stand between the `keep` shares of its
    radius from its middle (flat broken faces, the rounded stone left between them), then scaled to
    `radii`, turned by `turn` (degrees) and set on `centre`. `flat` adds chosen cuts before the random
    ones: (direction, share of the radius), in the ball's own axes (a flat front for a face, a level
    top for a stump)."""
    part = cs.ellipsoid((0.0, 0.0, 0.0), (1.0, 1.0, 1.0), detail)
    for way, share in flat or []:
        normal = Vector(way).normalized()
        mk.cut(part, normal * share, normal)
    for _ in range(cuts):
        for _ in range(CUT_TRIES):
            normal = Vector((rnd.uniform(-1.0, 1.0), rnd.uniform(-1.0, 1.0), rnd.uniform(-1.0, 1.0)))
            if 0.2 < normal.length <= 1.0:
                break
        normal.normalize()
        mk.cut(part, normal * rnd.uniform(*keep), normal)
    return cs.facet(posed(part, centre, turn, radii))


def shard(foot, tip, radius: float, rnd, look: str, tones: tuple, sides: int = 6, point: float = 0.3,
          foot_share: float = 1.0, root: float = 0.0, edge: float = 0.0) -> list[tuple[bmesh.types.BMesh, str]]:
    """A crystal from `foot` to `tip` as its faces with their looks: a prism of `sides` whose last
    `point` share narrows to the tip; at its foot it is `foot_share` of `radius` wide. Each face is a
    part of its own (flat under smooth shading) and wears `<look>_<index>` with the index from `tones`:
    (away from the kit's facet light, between, toward it, the point's offset from its side). The first
    `root` share of the prism is one tone darker (where it grows out of the body), and every edge
    carries a lit strip `edge` metres wide in `<look>_edge`."""
    foot, tip = Vector(foot), Vector(tip)
    axis = (tip - foot).normalized()
    across = axis.cross(Vector((0.0, 1.0, 0.0)) if abs(axis.y) < 0.9 else Vector((1.0, 0.0, 0.0))).normalized()
    other = axis.cross(across)
    spin = rnd.uniform(0.0, math.pi)
    top = foot + (tip - foot) * (1.0 - point)
    knee = foot + (top - foot) * root

    def ring(r: float) -> list[Vector]:
        return [(across * math.cos(spin + math.tau * i / sides) + other * math.sin(spin + math.tau * i / sides)) * r
                for i in range(sides)]
    low, high = ring(radius * foot_share), ring(radius)
    mid = [a.lerp(b, root) for a, b in zip(low, high)]
    faces = []

    def face(corners, name: str) -> None:
        part = bmesh.new()
        part.faces.new([part.verts.new(corner) for corner in corners])
        faces.append((part, f"{look}_{name}"))
    for i in range(sides):
        j = (i + 1) % sides
        index = tones[sum((low[i] + low[j]).normalized().dot(FACET_LIGHT) > step for step in FACET_STEPS)]
        if root > 0.0:
            face((foot + low[j], foot + low[i], knee + mid[i], knee + mid[j]), str(index - 1))
        face((knee + mid[j], knee + mid[i], top + high[i], top + high[j]), str(index))
        face((top + high[j], top + high[i], tip), str(index + tones[3]))
        if edge > 0.0:      # a strip along this corner of the prism and on to the tip, just outside it
            out = high[i].normalized()
            side = axis.cross(out) * (edge * 0.5)
            lift = out * EDGE_LIFT
            face((foot + low[i] + lift - side, foot + low[i] + lift + side, top + high[i] + lift + side, top + high[i] + lift - side), "edge")
            face((top + high[i] + lift - side, top + high[i] + lift + side, tip + lift), "edge")
    face([foot + corner for corner in low], str(tones[0] - (1 if root > 0.0 else 0)))
    return faces


def shard_looks(look: str, tones: tuple) -> list[str]:
    """Every look name `shard` can hand out for `look` and `tones`."""
    indices = {index + more for index in tones[:3] for more in (-1, 0, tones[3])}
    return sorted(f"{look}_{index}" for index in indices) + [f"{look}_edge"]


def bipyramid(centre, radius: float, up: float, down: float, rnd, look: str, tones: tuple, sides: int = 6,
              edge: float = 0.0) -> list[tuple[bmesh.types.BMesh, str]]:
    """A free crystal with two points (a focus, a floating splinter): a level girdle of `sides` corners
    round `centre`, its points `up` and `down` metres away. Faces and looks as `shard` hands them out
    (the upper faces take the point's offset, the lower ones their side's tone)."""
    at = Vector(centre)
    spin = rnd.uniform(0.0, math.pi)
    girdle = [Vector((math.cos(spin + math.tau * i / sides), math.sin(spin + math.tau * i / sides), 0.0)) * radius
              for i in range(sides)]
    faces = []

    def face(corners, name: str) -> None:
        part = bmesh.new()
        part.faces.new([part.verts.new(corner) for corner in corners])
        bmesh.ops.recalc_face_normals(part, faces=part.faces[:])
        faces.append((part, f"{look}_{name}"))
    for i in range(sides):
        j = (i + 1) % sides
        index = tones[sum((girdle[i] + girdle[j]).normalized().dot(FACET_LIGHT) > step for step in FACET_STEPS)]
        for apex, tone in ((at + Vector((0.0, 0.0, up)), index + tones[3]), (at - Vector((0.0, 0.0, down)), index)):
            face((at + girdle[i], at + girdle[j], apex), str(tone))
            if edge > 0.0:
                out = girdle[i].normalized()
                side = Vector((0.0, 0.0, 1.0)).cross(out) * (edge * 0.5)
                face((at + girdle[i] + out * EDGE_LIFT - side, at + girdle[i] + out * EDGE_LIFT + side, apex + out * EDGE_LIFT), "edge")
    return faces


def gem(centre, outline: list[tuple[float, float]], depth: float) -> tuple[list[bmesh.types.BMesh], list[bmesh.types.BMesh]]:
    """A cut gem that faces forward (-Y): its girdle is the polygon `outline` (x, z round `centre`) and
    it comes to a point `depth` metres before and behind it. Returns (front faces, back faces), each
    face a part of its own in the outline's order, so the facets can wear their own tones."""
    at = Vector(centre)
    girdle = [at + Vector((x, 0.0, z)) for x, z in outline]
    sides = []
    for apex in (at + Vector((0.0, -depth, 0.0)), at + Vector((0.0, depth, 0.0))):
        faces = []
        for i, corner in enumerate(girdle):
            part = bmesh.new()
            part.faces.new([part.verts.new(p) for p in (corner, girdle[(i + 1) % len(girdle)], apex)])
            bmesh.ops.recalc_face_normals(part, faces=part.faces[:])
            faces.append(part)
        sides.append(faces)
    return sides[0], sides[1]


def slab(outline: list[tuple[float, float]], y: float, thickness: float = 0.006) -> bmesh.types.BMesh:
    """A flat mark that faces forward (-Y): the polygon `outline` (x, z corners, counter-clockwise seen
    from the front) with its front at `y`, `thickness` deep."""
    part = bmesh.new()
    front = [part.verts.new((x, y, z)) for x, z in outline]
    back = [part.verts.new((x, y + thickness, z)) for x, z in outline]
    part.faces.new(front)
    part.faces.new(list(reversed(back)))
    count = len(outline)
    for i in range(count):
        j = (i + 1) % count
        part.faces.new((front[j], front[i], back[i], back[j]))
    bmesh.ops.recalc_face_normals(part, faces=part.faces[:])
    return part


def claw(root: Vector, length: float, radii: list, rnd, lean: tuple, curl: float, up: bool = False):
    """A claw from `root`: it runs `length` down (or `up`), its middle curls `curl` metres forward and
    `lean` (across, forward) moves its tip; flattened front to back."""
    way = 1.0 if up else -1.0
    path = [root, root + Vector((lean[0] * 0.4, curl + lean[1] * 0.4, way * length * 0.5)),
            root + Vector((lean[0], curl * 0.5 + lean[1], way * length))]
    part = mk.limb([tuple(p) for p in path], radii, rnd, 6, 0.0)
    return cs.facet(cs.shape(part, lambda p: Vector((p.x, root.y + (p.y - root.y) * CLAW_FLAT, p.z))))


def marks(src: cs.Source, outline: list, y: float, depth: int, look: str, bone: str) -> None:
    """A flat mark on a face's front and its mirror image (eye sockets, eyes): `outline` is the left
    one's x and z corners, `depth` how many mark layers it stands before the front at `y`."""
    for side in (1.0, -1.0):
        corners = [(side * x, z) for x, z in (outline if side > 0 else reversed(outline))]
        src.add(slab(corners, y - MARK_LIFT * depth), look, bone)


# ---------------------------------------------------------------- looks
def stone(ramp: list, tone: int, plates: float, joint: float, edge: float, dark_share: float = 0.4,
          strata: list | None = None, pores: tuple | None = None, veins: tuple | None = None) -> cs.Look:
    """Layered rock in flat tones of `ramp`: plates of about 1 / `plates` metres in the tones `tone` and
    one below (a `dark_share` of them), joints `joint` metres wide three tones down, each plate's upper
    edge lit one tone up over `edge` metres. `strata`: layers across the rock, each (way, per metre,
    share, colour, shift): bands along the direction `way`, `shift` metres on. `pores`: (cells per
    metre, size, share) of flecks one tone down. `veins`: (centre, radii, colour, width): the joints
    inside that ellipsoid carry this colour, `width` metres wide, instead of shadow (ore, a glow)."""
    def look(nt, at):
        joints = cs.seams(nt, at, plates, joint)
        lit = cs.both_of(nt, cs.seams(nt, cs.moved(nt, at, (0.0, 0.0, edge)), plates, joint), cs.invert(nt, joints))
        rock = cs.pick(nt, cs.cell_pick(nt, at, plates, dark_share), ramp[tone], ramp[tone - 1])
        for way, per_metre, share, colour, shift in strata or []:
            layer = cs.stripes(nt, cs.along(nt, cs.moved(nt, at, tuple(Vector(way).normalized() * shift)), way), per_metre, share)
            rock = cs.pick(nt, layer, rock, colour)
        if pores:
            rock = cs.pick(nt, cs.dots(nt, at, *pores), rock, ramp[tone - 1])
        rock = cs.pick(nt, joints, cs.pick(nt, lit, rock, ramp[tone + 1]), ramp[tone - 3])
        if veins:
            centre, radii, colour, width = veins
            lode = cs.both_of(nt, cs.seams(nt, at, plates, width), cs.oval(nt, at, centre, radii))
            rock = cs.pick(nt, lode, rock, colour)
        return rock
    return look


def crystal_face(ramp: list, index: int, glints: tuple) -> cs.Look:
    """A crystal face: its tone and a scatter of glints (cells per metre, size, share) two tones up."""
    return lambda nt, at: cs.pick(nt, cs.dots(nt, at, *glints), ramp[index], ramp[min(index + 2, len(ramp) - 1)])


def crystal_looks(ramp: list, look: str, tones: tuple, glints: tuple) -> dict[str, cs.Look]:
    """The looks of every face `shard` hands out for `look` and `tones`; the edges wear the ramp's top."""
    names = shard_looks(look, tones)
    return {name: flat(ramp[-1]) if name.endswith("_edge") else crystal_face(ramp, int(name.rsplit("_", 1)[1]), glints)
            for name in names}


def flat(tone) -> cs.Look:
    return lambda nt, at: cs.tone(nt, tuple(tone))
