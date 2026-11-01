"""Blender objects of the bubble outlines (runs inside Blender; outlines.py holds the geometry).

Every element is built in output pixels in a local plane (x right, y up, z towards the viewer) under a
part empty; render.py scales that empty to metres and turns it to face the front camera.
"""
from __future__ import annotations

import math

import bmesh
import bpy

TUBE_RESOLUTION = 4      # bevel segments of a tube's round section
RIM_SEGMENTS = 2         # bevel segments of a flat shape's rounded rim (two facets: light, then highlight)
RIM_ANGLE_DEG = 30.0     # only the slab's front and back edges (90 degrees) are rounded, not its outline
CURVE_RESOLUTION = 1     # poly splines: the outline points are the shape
BEVEL_SHARE = 0.9        # a rim takes at most this share of a shape's half width (see half_width)


def _curve(name: str, dims: str) -> bpy.types.Curve:
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = dims
    data.resolution_u = CURVE_RESOLUTION
    return data


def half_width(loop: list) -> float:
    """A conservative half width of an outline: area over perimeter (exact for a long strip, half the
    radius for a disc)."""
    area = abs(sum(x0 * y1 - x1 * y0 for (x0, y0), (x1, y1) in zip(loop, loop[1:] + loop[:1]))) / 2
    perimeter = sum(((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5 for (x0, y0), (x1, y1) in zip(loop, loop[1:] + loop[:1]))
    return area / perimeter if perimeter > 0 else 0.0


def flat(name: str, loops: list, extrude: float, bevel: float, parent) -> bpy.types.Object:
    """A filled outline as a slab (front face at z = 0, `extrude` px plus room for the rim behind it) whose
    front edge is rounded by a bevel modifier of up to `bevel` px (BEVEL_SHARE of its half width at
    most). The modifier cuts into the front face and the side walls only, so the silhouette stays the
    outline exactly, sharp tips included (overlaps clamped). Flat shading: a straight edge keeps one light
    along its length (the 9-slice repeats it) and the rim's facets read as tone steps."""
    if len(loops) != 1:
        raise ValueError(f"{name}: a flat shape has one outline (no holes)")
    loop = loops[0]
    if sum(x0 * y1 - x1 * y0 for (x0, y0), (x1, y1) in zip(loop, loop[1:] + loop[:1])) < 0:
        loop = loop[::-1]   # counter-clockwise: the front face looks along +z
    bevel = min(bevel, BEVEL_SHARE * half_width(loop))
    depth = extrude + 2.0 * bevel
    bm = bmesh.new()
    front = [bm.verts.new((x, y, 0.0)) for x, y in loop]
    back = [bm.verts.new((x, y, -depth)) for x, y in loop]
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    count = len(loop)
    for i in range(count):
        j = (i + 1) % count
        bm.faces.new((front[j], front[i], back[i], back[j]))
    bm.normal_update()
    data = bpy.data.meshes.new(name)
    bm.to_mesh(data)
    bm.free()
    for poly in data.polygons:
        poly.use_smooth = False
    ob = _object(name, data, parent)
    if bevel > 0.0:
        mod = ob.modifiers.new("rim", "BEVEL")
        mod.width = bevel
        mod.segments = RIM_SEGMENTS
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(RIM_ANGLE_DEG)
        mod.use_clamp_overlap = True
    return ob


def tube(name: str, points: list, radius: float, parent) -> bpy.types.Object:
    data = _curve(name, "3D")
    data.fill_mode = "FULL"
    data.bevel_depth = radius
    data.bevel_resolution = TUBE_RESOLUTION
    data.use_fill_caps = True
    spline = data.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for point, (x, y) in zip(spline.points, points):
        point.co = (x, y, 0.0, 1.0)
    return _object(name, data, parent)


def mesh(name: str, verts: list, faces: list, parent) -> bpy.types.Object:
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    for poly in data.polygons:
        poly.use_smooth = False   # one tone per facet
    return _object(name, data, parent)


def _object(name: str, data, parent) -> bpy.types.Object:
    ob = bpy.data.objects.new(name, data)
    parent.users_collection[0].objects.link(ob)
    ob.parent = parent
    return ob


def build(elements: list, extrude: float, bevel: float, parent) -> list[tuple[bpy.types.Object, str]]:
    """Objects of a part's elements; each with the element's name (its material override after '@')."""
    made = []
    for element in elements:
        kind, name = element[0], element[1]
        if kind == "flat":
            ob = flat(name, element[2], extrude, bevel, parent)
        elif kind == "tube":
            ob = tube(name, element[2], element[3], parent)
        elif kind == "mesh":
            ob = mesh(name, element[2], element[3], parent)
        else:
            raise ValueError(f"unknown element kind {kind!r}")
        made.append((ob, name))
    return made
