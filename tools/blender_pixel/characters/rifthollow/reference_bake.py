"""Project the approved reference sprites onto the 3D master (runs inside Blender).

Energy lines, eyes and mouth are taken from the reference views: every bright
reference pixel is mapped into our identical sprite camera, a ray is cast onto
the rest-pose mesh, and the hit UV texel is painted. The result is a surface
texture anchored in 3D, so every direction and every animation frame shows the
same, reference-placed markings (brief sections 19, 46; no per-sprite painting).

Texture channels (Non-Color data, Closest):
    R = energy lines (later glow via Godot shader)
    G = eyes and mouth
"""
from __future__ import annotations

from pathlib import Path

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

# 256x256 = four 128x128 sides (~0.0075 x 0.011 m per texel): about one texel per
# supersampled render pixel. Line width is normalised later in screen space
# (pixelpost.pixelize thins to 1 px), so the texture only has to be complete.
TEX_W, TEX_H = 256, 256
FACE_RGB = (238, 233, 238)  # reference eye colour; never an energy line
ENERGY_DILATE = 0           # texels; texel ~ logical pixel, so no widening is needed
# character side facing the camera in each reference view (root rotates, camera fixed)
QUADRANT_FOR_VIEW = {"S": "front", "N": "back", "E": "neg_x", "W": "pos_x"}
PRIMARY_VIEW = "S"
FACING_PRIMARY = 0.50    # cos 60 deg
FACING_SECONDARY = 0.87  # cos 30 deg: secondary views only paint what they see nearly head-on
BRIGHT_MIN = 450       # r+g+b; line cores only (excludes grey sheen and soft line fringes)
_OUTPUT_W = 256  # set from the profile in bake()


def _load_pixels(path: Path):
    img = bpy.data.images.load(str(path), check_existing=False)
    w, h = img.size
    px = list(img.pixels)
    bpy.data.images.remove(img)

    def get(x, y):  # y down, 0-255 ints
        i = ((h - 1 - y) * w + x) * 4
        return tuple(round(c * 255) for c in px[i:i + 4])
    return w, h, get


def _screen_bbox(scene, cam, objs):
    """Top (min y) of the character in output pixels, via exact vertex projection."""
    ow = _OUTPUT_W
    dg = bpy.context.evaluated_depsgraph_get()
    top = 1e9
    xs = []
    for o in objs:
        ev = o.evaluated_get(dg)
        m = ev.to_mesh()
        for v in m.vertices:
            p = world_to_camera_view(scene, cam, ev.matrix_world @ v.co)
            top = min(top, (1.0 - p.y) * ow)
            xs.append(p.x * ow)
        ev.to_mesh_clear()
    return top, min(xs), max(xs)


def _ray_setup(scene, cam, objs):
    dg = bpy.context.evaluated_depsgraph_get()
    trees = []
    for o in objs:
        ev = o.evaluated_get(dg)
        m = ev.to_mesh()
        m.calc_loop_triangles()
        verts = [ev.matrix_world @ v.co for v in m.vertices]
        uv = m.uv_layers.active.data
        tris, tri_uv = [], []
        for t in m.loop_triangles:
            tris.append(tuple(t.vertices))
            tri_uv.append(tuple(Vector((*uv[li].uv, 0.0)) for li in t.loops))
        trees.append((BVHTree.FromPolygons(verts, tris), verts, tris, tri_uv))
        ev.to_mesh_clear()
    return trees


def _cast(scene, cam, trees, px, py):
    ow = _OUTPUT_W
    cd = cam.data
    s = cd.ortho_scale
    lx = ((px + 0.5) / ow - 0.5 + cd.shift_x) * s
    ly = (0.5 - (py + 0.5) / ow + cd.shift_y) * s
    mw = cam.matrix_world
    origin = mw @ Vector((lx, ly, 0.0))
    direction = (mw.to_3x3() @ Vector((0.0, 0.0, -1.0))).normalized()
    best = None
    for tree, verts, tris, tri_uv in trees:
        loc, _n, idx, dist = tree.ray_cast(origin, direction)
        if loc is not None and (best is None or dist < best[0]):
            a, b, c = (verts[i] for i in tris[idx])
            uvp = barycentric_transform(loc, a, b, c, *tri_uv[idx])
            best = (dist, uvp, -_n.normalized().dot(direction))
    return None if best is None else (best[1], best[2])


def bake(scene, cam, root, objs, profile, views: dict[str, Path], face_box: dict, out_path: Path,
         set_direction, quadrants: dict, face_offset_px: float = 0.0) -> dict:
    """views: {direction: reference png}. face_box: {direction: (x0, y0, x1, y1)} in reference pixels.

    face_offset_px moves eyes and mouth down on the model by that many reference pixels.
    """
    global _OUTPUT_W
    _OUTPUT_W = profile["output_width"]
    tex = [[[0, 0, 0, 0] for _ in range(TEX_W)] for _ in range(TEX_H)]
    stats = {}
    anchor_y = profile["frame_anchor"][1]
    order = sorted(views, key=lambda d: d != PRIMARY_VIEW)
    for direction in order:
        ref_path = views[direction]
        set_direction(root, profile, direction)
        bpy.context.view_layer.update()
        w, h, get = _load_pixels(ref_path)
        # reference silhouette extents
        rys = [y for y in range(h) for x in range(w) if get(x, y)[3]]
        rxs = [x for y in range(h) for x in range(w) if get(x, y)[3]]
        r_top, r_bottom = min(rys), max(rys) + 1
        r_cx = (min(rxs) + max(rxs) + 1) / 2
        o_top, o_x0, o_x1 = _screen_bbox(scene, cam, objs)
        scale = (anchor_y - o_top) / (r_bottom - r_top)
        o_cx = (o_x0 + o_x1) / 2
        trees = _ray_setup(scene, cam, objs)
        box = face_box.get(direction)
        hits = misses = foreign = 0
        for y in range(h):
            for x in range(w):
                r, g, b, a = get(x, y)
                if not a or r + g + b < BRIGHT_MIN:
                    continue
                face = box is not None and box[0] <= x < box[2] and box[1] <= y < box[3]
                if not face and (r, g, b) == FACE_RGB:
                    continue  # profile eyes etc. of secondary views are not energy lines
                # sub-sample each reference pixel so texels are covered without gaps
                for sx in (0.25, 0.75):
                    for sy in (0.25, 0.75):
                        px = o_cx + (x + sx - 0.5 - r_cx) * scale
                        py = anchor_y - (r_bottom - (y + sy - 0.5 + (face_offset_px if face else 0.0))) * scale
                        res = _cast(scene, cam, trees, px, py)
                        if res is None:
                            misses += 1
                            continue
                        uv, facing = res
                        # South wins: it may paint anything it sees reasonably head-on; secondary
                        # views only paint the core of their own side (no double lines, no smears)
                        if facing < (FACING_PRIMARY if direction == PRIMARY_VIEW else FACING_SECONDARY):
                            foreign += 1
                            continue
                        hits += 1
                        tx = min(TEX_W - 1, max(0, int(uv.x * TEX_W)))
                        ty = min(TEX_H - 1, max(0, int((1.0 - uv.y) * TEX_H)))
                        cell = tex[ty][tx]
                        if face:
                            cell[1] = 255
                        else:
                            cell[0] = 255
                        cell[3] = 255
        stats[direction] = {"hits": hits, "misses": misses, "foreign": foreign, "scale": round(scale, 4)}
    set_direction(root, profile, "S")
    _dilate_red(tex, ENERGY_DILATE)
    _write_png(out_path, tex)
    return stats


def _dilate_red(tex, radius: int) -> None:
    src = [[c[0] for c in row] for row in tex]
    for y in range(TEX_H):
        for x in range(TEX_W):
            if src[y][x]:
                continue
            if any(src[yy][xx] for yy in range(max(0, y - radius), min(TEX_H, y + radius + 1))
                   for xx in range(max(0, x - radius), min(TEX_W, x + radius + 1))):
                tex[y][x][0] = 255
                tex[y][x][3] = 255


def _write_png(path: Path, rows) -> None:
    import struct
    import zlib
    raw = b"".join(b"\x00" + bytes(c for px in row for c in px) for row in rows)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)
