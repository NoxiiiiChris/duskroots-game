"""Blender modelling kit for props built from primitives (furniture, ruins,
plants). Blender side only: import it inside the `--blender-*` entry of a prop
tool (`furniture_props.py`, `ruin_props.py`, `flora_props.py`).

A `Kit` owns the scene and the materials (a written pattern texture per
material, or a flat colour); a `Piece` collects the geometry of one prop in
metres (x across, y along, z up) and becomes one object with box-projected
UVs. Stone and plant parts are small bmeshes (`hexa`, `blob`, `blade`,
`lathe`, `limb`, `crystal`) shaped by a seeded `random.Random`, so
every build gives the same model; `stick` and `whorl` put a stalk and a
ring of blades straight on a piece, `tilt` leans a part, `along` walks a path. `export` writes the split GLB and its
index (size, height, triangles).
"""
from __future__ import annotations

import json
import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

# Edges sharper than this (radians) are a block's own edges (bevelled).
SHARP_ANGLE = 0.6
# The user's limit per prop (2026-10-01), counted in triangles.
MAX_TRIANGLES = 10000
# A broken limb's end (`limb` with `jag`): every third rim point spikes by
# JAG_SPIKE of the jag, the others move by JAG_REST of it.
JAG_SPIKE = 1.6
JAG_REST = 0.6
ALONG_Y = 0.9             # a limb running along y closer than this takes x as its ring's reference axis


class Kit:
    """One model session: an empty scene, the pattern folder, metres per
    pattern (default and per material) and flat colours (name -> sRGB)."""

    def __init__(self, tex_dir: Path, tex_metres: float, flat: dict | None = None, metres: dict | None = None):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.scene = bpy.context.scene
        self.tex_dir = tex_dir
        self.tex_metres = tex_metres
        self.flat = flat or {}
        self.metres = metres or {}
        self.materials: dict = {}

    def material(self, name: str):
        """A pattern texture (<tex_dir>/<name>.png) or a flat colour."""
        if name in self.materials:
            return self.materials[name]
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
        bsdf.inputs["Roughness"].default_value = 1.0
        if name in self.flat:
            bsdf.inputs["Base Color"].default_value = tuple((c / 255.0) ** 2.2 for c in self.flat[name]) + (1.0,)
        else:
            image = m.node_tree.nodes.new("ShaderNodeTexImage")
            image.image = bpy.data.images.load(str(self.tex_dir / f"{name}.png"))
            image.interpolation = "Closest"
            m.node_tree.links.new(image.outputs["Color"], bsdf.inputs["Base Color"])
        self.materials[name] = m
        return m

    def export(self, glb: Path, index_path: Path, objects: list, max_triangles: int | None = MAX_TRIANGLES) -> list[dict]:
        """The split GLB and its index; fails on a prop over `max_triangles`
        (None: no limit, the user's rule for trees, 2026-10-02)."""
        index = []
        for obj in objects:
            points = [obj.matrix_world @ v.co for v in obj.data.vertices]
            triangles = sum(len(p.vertices) - 2 for p in obj.data.polygons)
            if max_triangles is not None and triangles > max_triangles:
                raise SystemExit(f"{obj.name}: {triangles} triangles (limit {max_triangles})")
            index.append({"id": obj.name, "size": [round(max(p[i] for p in points) - min(p[i] for p in points), 3)
                                                  for i in range(3)],
                          "height": round(max(p.z for p in points), 3), "triangles": triangles})
        glb.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB")
        index_path.write_text(json.dumps({"objects": index}, indent=2) + "\n")
        return index


class Piece:
    def __init__(self, kit: Kit, name: str):
        self.kit = kit
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.slots: list[str] = []

    def _slot(self, mat: str) -> int:
        if mat not in self.slots:
            self.slots.append(mat)
        return self.slots.index(mat)

    def _faces(self, verts: list, faces: list, mat: str) -> None:
        vs = [self.bm.verts.new(v) for v in verts]
        slot = self._slot(mat)
        for f in faces:
            face = self.bm.faces.new([vs[i] for i in f])
            face.material_index = slot

    def box(self, a0, l0, h0, a1, l1, h1, mat):
        if a1 <= a0 or l1 <= l0 or h1 <= h0:
            return
        v = [(x, y, z) for z in (h0, h1) for y in (l0, l1) for x in (a0, a1)]
        self._faces(v, [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)], mat)

    def poly(self, pts, h0, h1, mat):
        n = len(pts)
        v = [(x, y, h0) for x, y in pts] + [(x, y, h1) for x, y in pts]
        f = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
        f += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        self._faces(v, f, mat)

    def prism(self, a, l, radius, h0, h1, sides, mat, top_radius=None):
        top = radius if top_radius is None else top_radius
        v = []
        for i in range(sides):
            ang = 2 * math.pi * (i + 0.5) / sides
            v.append((a + radius * math.cos(ang), l + radius * math.sin(ang), h0))
            v.append((a + top * math.cos(ang), l + top * math.sin(ang), h1))
        f = [(2 * i, 2 * ((i + 1) % sides), 2 * ((i + 1) % sides) + 1, 2 * i + 1) for i in range(sides)]
        f += [tuple(2 * i for i in reversed(range(sides))), tuple(2 * i + 1 for i in range(sides))]
        self._faces(v, f, mat)

    def octa(self, a, l, h, size, mat, stretch=1.6, spin=0.3):
        tall = size * stretch
        v = [(a, l, h + tall), (a, l, h - tall)]
        v += [(a + size * math.cos(spin + math.pi / 2 * i), l + size * math.sin(spin + math.pi / 2 * i), h)
              for i in range(4)]
        f = [(0, 2 + i, 2 + (i + 1) % 4) for i in range(4)] + [(1, 2 + (i + 1) % 4, 2 + i) for i in range(4)]
        self._faces(v, f, mat)

    def add(self, part, mat: str) -> None:
        """Takes over a part built on its own (hexa, blob, blade, lathe, limb, crystal)."""
        slot = self._slot(mat)
        made: dict = {}
        for face in part.faces:
            for v in face.verts:
                if v not in made:
                    made[v] = self.bm.verts.new(v.co)
            self.bm.faces.new([made[v] for v in face.verts]).material_index = slot
        part.free()

    def finish(self):
        # Box-projected UVs: one pattern per its metres on the face's plane.
        self.bm.normal_update()
        for face in self.bm.faces:
            n = face.normal
            axis = max(range(3), key=lambda i: abs(n[i]))
            keep = [i for i in range(3) if i != axis]
            metres = self.kit.metres.get(self.slots[face.material_index], self.kit.tex_metres)
            for loop in face.loops:
                co = loop.vert.co
                loop[self.uv].uv = (co[keep[0]] / metres, co[keep[1]] / metres)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for mat in self.slots:
            mesh.materials.append(self.kit.material(mat))
        obj = bpy.data.objects.new(self.name, mesh)
        self.kit.scene.collection.objects.link(obj)
        return obj


# --------------------------------------------------------------------------
# Parts: small bmeshes for Piece.add

def rng(*key) -> random.Random:
    """A stable random source per part (the same model on every build)."""
    return random.Random(":".join(str(k) for k in key))


def box_points(lo, hi) -> list:
    """The eight corners of a box for `hexa` (bottom ring, then top ring)."""
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    return [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
            (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]


def hexa(points, rnd: random.Random, bevel: float = 0.03, rough: float = 0.012, cuts: int = 1):
    """A hewn stone block from its eight corners (a ring of four, then the
    ring opposite it in the same order): faces subdivided, every vertex moved
    up to `rough` metres, the block's own edges bevelled."""
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in points]
    for f in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if cuts:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    bm.normal_update()
    sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > SHARP_ANGLE]
    for v in bm.verts:
        v.co += Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * rough
    if bevel > 0.0 and sharp:
        bmesh.ops.bevel(bm, geom=sharp, offset=bevel, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    return bm


def cut(bm, co, no) -> None:
    """Breaks off everything beyond the plane (point `co`, outward normal
    `no`) and closes the break with a face."""
    result = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5,
                                    plane_co=Vector(co), plane_no=Vector(no).normalized(), clear_outer=True)
    edges = [e for e in result["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
    if edges:
        bmesh.ops.edgeloop_fill(bm, edges=edges)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def arc_points(r0: float, r1: float, a0: float, a1: float, lo: float, hi: float, upright: bool,
               centre=(0.0, 0.0, 0.0)) -> list:
    """Corners for `hexa` of a ring segment between two radii and two angles
    (radians): upright in the x/z plane with y from `lo` to `hi` (an arch
    stone), or lying in the x/y plane with z from `lo` to `hi` (a rim stone)."""
    def at(radius: float, angle: float, level: float) -> tuple:
        u, w = radius * math.cos(angle), radius * math.sin(angle)
        if upright:
            return (centre[0] + u, centre[1] + level, centre[2] + w)
        return (centre[0] + u, centre[1] + w, centre[2] + level)
    return [at(r0, a0, lo), at(r1, a0, lo), at(r1, a1, lo), at(r0, a1, lo),
            at(r0, a0, hi), at(r1, a0, hi), at(r1, a1, hi), at(r0, a1, hi)]


def blob(centre, radius: float, rnd: random.Random, rough: float = 0.12, squash=(1.0, 1.0, 1.0), detail: int = 2):
    """A leaf clump, moss pad or boulder: an icosphere with uneven radii."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=radius)
    for v in bm.verts:
        v.co *= 1.0 + rnd.uniform(-rough, rough)
        v.co = Vector((v.co.x * squash[0] + centre[0], v.co.y * squash[1] + centre[1], v.co.z * squash[2] + centre[2]))
    return bm


def blade(base, yaw: float, length: float, width: float, rise: float, droop: float, segments: int = 4,
          taper: float = 0.15, teeth: float = 0.0, fold: float = 0.0, face: float | None = None):
    """A leaf or frond: a strip from `base` outward along `yaw`, starting at
    the slope `rise` (z per metre out) and bending down by `droop` over its
    length, widest in the middle, `taper` of the width at base and tip;
    `teeth` narrows every other row by that share (a fern's serrated edge),
    `fold` sinks the midrib by that share of the half width (two faces).
    `face` is the yaw its width lies along (default: across `yaw`): upright
    ribbons that all lean one way still show their width from every side."""
    bm = bmesh.new()
    out = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    side = Vector((-math.sin(yaw), math.cos(yaw), 0.0)) if face is None else Vector((math.cos(face), math.sin(face), 0.0))
    rows = []
    at = Vector(base)
    step = length / segments
    for i in range(segments + 1):
        t = i / segments
        half = width * 0.5 * (taper + (1.0 - taper) * math.sin(math.pi * min(1.0, t * 0.9 + 0.1)))
        if i % 2:
            half *= 1.0 - teeth
        along = (out + Vector((0.0, 0.0, rise - droop * t))).normalized()
        keel = at - along.cross(side) * half * fold
        rows.append((bm.verts.new(at - side * half), bm.verts.new(keel), bm.verts.new(at + side * half)))
        at = at + along * step
    for (a0, m0, b0), (a1, m1, b1) in zip(rows, rows[1:]):
        bm.faces.new((a0, m0, m1, a1))
        bm.faces.new((m0, b0, b1, m1))
    return bm


def split_end(part, faces: int):
    """Takes the last `faces` faces off a part (a blade's tip: two faces per
    segment) and returns them as a part of their own, for another material."""
    if not 0 < faces < len(part.faces):
        raise ValueError(f"split_end: {faces} of {len(part.faces)} faces")
    taken = list(part.faces)[-faces:]
    end = bmesh.new()
    made: dict = {}
    for face in taken:
        for v in face.verts:
            if v not in made:
                made[v] = end.verts.new(v.co)
        end.faces.new([made[v] for v in face.verts])
    bmesh.ops.delete(part, geom=taken, context="FACES")
    return end


def lathe(centre, profile, sides: int = 8, ribs: float = 0.0, spin: float = 0.0):
    """A body turned round the vertical through `centre`: `profile` is its
    rings (radius, height above the centre) from bottom to top, radius 0
    closes it to a point; `ribs` pulls every other column in by that share
    (a cactus's ribs)."""
    bm = bmesh.new()
    rings = []
    for radius, z in profile:
        if radius <= 0.0:
            rings.append([bm.verts.new((centre[0], centre[1], centre[2] + z))])
            continue
        ring = []
        for i in range(sides):
            r, angle = radius * (1.0 - ribs * (i % 2)), spin + math.tau * i / sides
            ring.append(bm.verts.new((centre[0] + r * math.cos(angle), centre[1] + r * math.sin(angle), centre[2] + z)))
        rings.append(ring)
    for low, high in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            if len(low) > 1 and len(high) > 1:
                bm.faces.new((low[i], low[j], high[j], high[i]))
            elif len(high) > 1:
                bm.faces.new((low[0], high[j], high[i]))
            elif len(low) > 1:
                bm.faces.new((low[i], low[j], high[0]))
    for ring, order in ((rings[0], reversed), (rings[-1], list)):
        if len(ring) > 1:
            bm.faces.new(tuple(order(ring)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def limb(points: list, radii: list[float], rnd: random.Random, sides: int = 8, rough: float = 0.06,
         groove: float = 0.0, jag: float = 0.0) -> bmesh.types.BMesh:
    """A trunk, branch or root: a tube through `points` with a radius at
    each, every radius uneven by the share `rough`; `groove` pulls every
    other side in by that share (bark ridges), `jag` (m) breaks the far end
    off unevenly round a hollow."""
    bm = bmesh.new()
    rings = []
    spin = rnd.uniform(0.0, math.pi)
    last = len(points) - 1
    for i, (point, radius) in enumerate(zip(points, radii)):
        ahead = (Vector(points[min(i + 1, last)]) - Vector(points[max(i - 1, 0)])).normalized()
        across = ahead.cross(Vector((0.0, 1.0, 0.0)) if abs(ahead.y) < ALONG_Y else Vector((1.0, 0.0, 0.0))).normalized()
        along = ahead.cross(across)
        ring = []
        for k in range(sides):
            angle = spin + 2 * math.pi * k / sides
            own = radius * (1.0 + rnd.uniform(-rough, rough)) * (1.0 - groove * (k % 2))
            at = Vector(point) + (across * math.cos(angle) + along * math.sin(angle)) * own
            if jag and i == last:
                at += ahead * rnd.uniform(-jag, jag) * (JAG_SPIKE if k % 3 == 0 else JAG_REST)
            ring.append(bm.verts.new(at))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(tuple(reversed(rings[0])))
    if jag:
        pit = bm.verts.new(Vector(points[-1]) - (Vector(points[-1]) - Vector(points[-2])).normalized() * jag)
        for k in range(sides):
            bm.faces.new((rings[-1][k], rings[-1][(k + 1) % sides], pit))
    else:
        bm.faces.new(tuple(rings[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def along(points: list, share: float) -> tuple:
    """The point at `share` (0 to 1) of a path through `points`."""
    at = share * (len(points) - 1)
    i = min(int(at), len(points) - 2)
    return tuple(a + (b - a) * (at - i) for a, b in zip(points[i], points[i + 1]))


def tilt(part: bmesh.types.BMesh, pivot: tuple, yaw: float, angle: float) -> bmesh.types.BMesh:
    """Leans a part by `angle` (radians) towards `yaw` round `pivot`."""
    axis = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
    bmesh.ops.rotate(part, verts=part.verts[:], cent=Vector(pivot), matrix=Matrix.Rotation(angle, 3, axis))
    return part


def stick(piece: Piece, mat: str, start, end, radius: float, end_radius: float | None = None, sides: int = 4) -> None:
    """A straight twig or stalk on `piece`: `limb` through two points,
    smooth; its ring's spin comes from the piece's name, so the piece's own
    random sequence stays as it is."""
    ends = [radius, radius if end_radius is None else end_radius]
    piece.add(limb([start, end], ends, rng(piece.name, "limb"), sides, 0.0), mat)


def whorl(piece: Piece, rnd: random.Random, at, count: int, length: float, width: float, rise: float, droop: float,
          mat: str, turn: float = 0.0, fold: float = 0.0) -> None:
    """A ring of blades round `at` on `piece` (a rosette's leaves, a
    blossom's petals), the first one at `turn`."""
    for i in range(count):
        yaw = turn + math.tau * i / count + rnd.uniform(-0.2, 0.2)
        piece.add(blade(at, yaw, length * rnd.uniform(0.85, 1.1), width, rise + rnd.uniform(-0.2, 0.2), droop, 4,
                        fold=fold), mat)


def slab(points, y0: float, y1: float) -> bmesh.types.BMesh:
    """An upright plate: a polygon in the x/z plane (`points` as (x, z)),
    extruded from y0 to y1 (a panel, a glyph stroke, a veil)."""
    bm = bmesh.new()
    front = [bm.verts.new((x, y0, z)) for x, z in points]
    back = [bm.verts.new((x, y1, z)) for x, z in points]
    n = len(points)
    bm.faces.new(front)
    bm.faces.new(tuple(reversed(back)))
    for i in range(n):
        bm.faces.new((front[i], back[i], back[(i + 1) % n], front[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def crystal(base, radius: float, height: float, rnd: random.Random, lean=(0.0, 0.0), sides: int = 6,
            tip: float = 0.3):
    """A crystal prism with a pointed tip; `lean` shifts the top (m)."""
    bm = bmesh.new()
    spin = rnd.uniform(0.0, math.pi)
    shaft = height * (1.0 - tip)
    low = [bm.verts.new((base[0] + radius * math.cos(spin + 2 * math.pi * i / sides),
                         base[1] + radius * math.sin(spin + 2 * math.pi * i / sides), base[2])) for i in range(sides)]
    high = [bm.verts.new((v.co.x + lean[0] * (1.0 - tip), v.co.y + lean[1] * (1.0 - tip), base[2] + shaft))
            for v in low]
    apex = bm.verts.new((base[0] + lean[0], base[1] + lean[1], base[2] + height))
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((low[i], low[j], high[j], high[i]))
        bm.faces.new((high[i], high[j], apex))
    bm.faces.new(tuple(reversed(low)))
    return bm
