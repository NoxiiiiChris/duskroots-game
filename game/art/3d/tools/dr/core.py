"""Blender-side mesh construction toolkit for the Duskroot 3D kit.

Design: every asset is assembled from independently beveled *parts*. Each part
is built in its own bmesh, chamfered, then merged into the asset bmesh with a
transform and a material index. Independent bevels are what keep planks, beams
and boards reading as separate crafted pieces instead of one fused blockout.

Nothing here uses bpy.ops for geometry, so builds are deterministic and safe to
run headless. Geometry is authored directly in final local space, which means
every object transform stays identity and the pivot rule in spec.py holds
without any origin operator.
"""

from __future__ import annotations

import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

from . import spec

TAU = math.tau


# ============================================================ scene setup ===

def reset_scene():
    """Wipe the file back to an empty scene, keeping no orphan data."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0
    sc.unit_settings.length_unit = "METERS"
    return sc


def purge():
    for _ in range(4):
        bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True,
                                       do_recursive=True)


def hex_to_linear(h):
    """sRGB hex -> linear RGB, matching Blender's colour management."""
    def chan(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return tuple(chan(int(h[i:i + 2], 16)) for i in (0, 2, 4))


def ensure_material(key):
    """Create (once) and return the palette material named DR_MAT_<key>."""
    name = f"{spec.MAT_PREFIX}_{key}"
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    if key not in spec.PALETTE:
        raise KeyError(f"palette has no entry {key!r}")
    hexv, rough, metal, alpha = spec.PALETTE[key]
    r, g, b = hex_to_linear(hexv)

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Alpha"].default_value = alpha
    if key in spec.EMISSIVE:
        bsdf.inputs["Emission Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Emission Strength"].default_value = spec.EMISSIVE[key]
    if alpha < 1.0:
        mat.blend_method = "BLEND" if hasattr(mat, "blend_method") else mat.blend_method
    # Viewport colour so the solid-mode previews read correctly too.
    mat.diffuse_color = (r, g, b, alpha)
    mat.roughness = rough
    mat.metallic = metal
    return mat


def ensure_collection(name, parent=None):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
    target = parent or bpy.context.scene.collection
    if col.name not in [c.name for c in target.children]:
        try:
            target.children.link(col)
        except RuntimeError:
            pass
    return col


# ============================================================ bmesh parts ===

def safe_bevel(offset, *dims):
    """Largest chamfer that cannot collapse the stock it is cut from.

    clamp_overlap silently produces zero-area faces when the offset exceeds
    ~half the smallest dimension, so every part clamps to 30% of it.
    """
    if offset <= 0 or not dims:
        return 0.0
    limit = 0.30 * min(abs(d) for d in dims if d)
    return max(0.0, min(offset, limit))


def _bevel(bm, offset, segments=1, profile=0.5):
    if offset <= 0:
        return
    geom = list(bm.verts) + list(bm.edges)
    bmesh.ops.bevel(bm, geom=geom, offset=offset, offset_type="OFFSET",
                    segments=segments, profile=profile, affect="EDGES",
                    clamp_overlap=True, loop_slide=True,
                    miter_outer="SHARP", miter_inner="SHARP")


def _set_smooth(bm, smooth):
    for f in bm.faces:
        f.smooth = smooth


def box(sx, sy, sz, bevel=spec.BEVEL_STD, segments=1, smooth=False):
    """Axis-aligned box centred on the origin."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((sx, sy, sz)), verts=bm.verts)
    _bevel(bm, safe_bevel(bevel, sx, sy, sz), segments)
    _set_smooth(bm, smooth)
    return bm


def prism(profile, length, bevel=spec.BEVEL_STD, segments=1, smooth=False,
          axis="Z"):
    """Extrude a closed 2D polygon into a prism, centred on the extrusion axis.

    The profile is read in the plane perpendicular to `axis`, so no corrective
    rotation is ever needed:
        axis="Z"  profile is (x, z is length)  -> points are (x, y)
        axis="X"  profile is (y, z)            -> extruded along X
        axis="Y"  profile is (x, z)            -> extruded along Y
    """
    bm = bmesh.new()
    h = length / 2.0
    if axis == "Z":
        pts = [(px, py, -h) for px, py in profile]
        push = Vector((0, 0, length))
    elif axis == "X":
        pts = [(-h, px, py) for px, py in profile]
        push = Vector((length, 0, 0))
    else:
        pts = [(px, -h, py) for px, py in profile]
        push = Vector((0, length, 0))
    verts = [bm.verts.new(p) for p in pts]
    bm.verts.ensure_lookup_table()
    face = bm.faces.new(verts)
    res = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [e for e in res["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=push, verts=moved)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _bevel(bm, bevel, segments)
    _set_smooth(bm, smooth)
    return bm


def cyl(radius, height, segments=16, bevel=spec.BEVEL_FINE, smooth=True,
        radius_top=None, cap=True):
    """Cylinder / truncated cone along +Z, centred on the origin."""
    bm = bmesh.new()
    rt = radius if radius_top is None else radius_top
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=segments,
                          radius1=radius, radius2=rt, depth=height)
    if bevel > 0:
        # Only chamfer the cap rims; the barrel stays a clean smooth ring.
        rim = [e for e in bm.edges
               if abs(abs(e.verts[0].co.z) - height / 2) < 1e-5
               and abs(abs(e.verts[1].co.z) - height / 2) < 1e-5]
        if rim:
            bmesh.ops.bevel(bm, geom=rim, offset=bevel, offset_type="OFFSET",
                            segments=1, profile=0.5, affect="EDGES",
                            clamp_overlap=True)
    for f in bm.faces:
        # Smooth around the barrel, flat on the caps.
        f.smooth = smooth and abs(f.normal.z) < 0.7
    return bm


def sphere(radius, segments=16, rings=8, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings,
                              radius=radius)
    _set_smooth(bm, smooth)
    return bm


def icosphere(radius, subdiv=2, smooth=False):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    _set_smooth(bm, smooth)
    return bm


def wedge(sx, sy, sz, bevel=spec.BEVEL_STD, smooth=False):
    """Right-angle wedge: full height at -Y, zero height at +Y, span sx on X."""
    return prism([(-sy / 2, 0.0), (sy / 2, 0.0), (-sy / 2, sz)], sx,
                 bevel=bevel, smooth=smooth, axis="X")


def plank(length, width=spec.PLANK_W, thickness=spec.PLANK_T,
          bevel=spec.BEVEL_FINE, smooth=False):
    """A single board: length along X, width along Y, thickness along Z."""
    return box(length, width, thickness, bevel=bevel, smooth=smooth)


def tube(radius, height, thickness, segments=16, smooth=True):
    """Open-ended ring wall (barrel bands, buckets, pots)."""
    bm = bmesh.new()
    inner = radius - thickness
    for i in range(segments):
        a0 = TAU * i / segments
        a1 = TAU * (i + 1) / segments
        p = [
            (math.cos(a0) * radius, math.sin(a0) * radius),
            (math.cos(a1) * radius, math.sin(a1) * radius),
            (math.cos(a1) * inner, math.sin(a1) * inner),
            (math.cos(a0) * inner, math.sin(a0) * inner),
        ]
        top = [bm.verts.new((x, y, height / 2)) for x, y in p]
        bot = [bm.verts.new((x, y, -height / 2)) for x, y in p]
        bm.faces.new(top)
        bm.faces.new(list(reversed(bot)))
        for k in range(4):
            a, b = k, (k + 1) % 4
            bm.faces.new((top[a], top[b], bot[b], bot[a]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = smooth and abs(f.normal.z) < 0.7
    return bm


def taper_box(sx0, sy0, sx1, sy1, sz, bevel=spec.BEVEL_STD, smooth=False):
    """Box whose XY footprint changes from bottom (sx0,sy0) to top (sx1,sy1)."""
    bm = bmesh.new()
    h = sz / 2.0
    b = [(-sx0 / 2, -sy0 / 2), (sx0 / 2, -sy0 / 2), (sx0 / 2, sy0 / 2), (-sx0 / 2, sy0 / 2)]
    t = [(-sx1 / 2, -sy1 / 2), (sx1 / 2, -sy1 / 2), (sx1 / 2, sy1 / 2), (-sx1 / 2, sy1 / 2)]
    bv = [bm.verts.new((x, y, -h)) for x, y in b]
    tv = [bm.verts.new((x, y, h)) for x, y in t]
    bm.faces.new(list(reversed(bv)))
    bm.faces.new(tv)
    for k in range(4):
        a, c = k, (k + 1) % 4
        bm.faces.new((bv[a], bv[c], tv[c], tv[a]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _bevel(bm, safe_bevel(bevel, sx0, sy0, sx1, sy1, sz), 1)
    _set_smooth(bm, smooth)
    return bm


def lathe(profile, segments=16, smooth=True, close_bottom=True,
          close_top=False, jitter=0.0, rng=None):
    """Revolve a 2D (radius, z) profile around Z. Profile runs bottom to top.

    `jitter` perturbs each ring vertex radially, which is what stops soft
    goods (sacks, thatch bundles) from reading as machined surfaces of
    revolution. It is driven by the caller's seeded rng so rebuilds match.
    """
    bm = bmesh.new()
    rings = []
    for ri, (r, z) in enumerate(profile):
        ring = []
        for i in range(segments):
            a = TAU * i / segments
            rr = r
            if jitter and rng and 0 < ri < len(profile) - 1:
                rr = r * (1.0 + rng.uniform(-jitter, jitter))
            ring.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        lo, hi = rings[k], rings[k + 1]
        for i in range(segments):
            j = (i + 1) % segments
            try:
                bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
            except ValueError:
                pass
    if close_bottom and profile[0][0] > 1e-6:
        bm.faces.new(list(reversed(rings[0])))
    if close_top and profile[-1][0] > 1e-6:
        bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = smooth and abs(f.normal.z) < 0.85
    return bm


# =========================================================== the builder ====

class Asset:
    """Accumulates parts into one asset mesh plus optional collision volumes."""

    def __init__(self, asset_id, seed=None):
        self.id = asset_id
        self.bm = bmesh.new()
        self.mats = []
        self.rng = random.Random(seed if seed is not None else
                                 sum(ord(c) * (i + 7) for i, c in enumerate(asset_id)))
        self.collisions = []      # list of (kind, params) -> built at finish
        self._lod_skip = []       # parts flagged as fine detail (dropped in LOD1)

    # -- materials ---------------------------------------------------------
    def _mat_index(self, key):
        if key not in self.mats:
            self.mats.append(key)
        return self.mats.index(key)

    # -- geometry ----------------------------------------------------------
    def add(self, part_bm, mat, loc=(0, 0, 0), rot=(0, 0, 0), scale=None,
            detail=False):
        """Merge `part_bm` into the asset under a TRS transform.

        rot is (rx, ry, rz) in radians, applied X then Y then Z.
        `detail` marks the part as droppable when a LOD1 mesh is generated.
        """
        m = Matrix.Translation(Vector(loc))
        if rot != (0, 0, 0):
            m = m @ (Matrix.Rotation(rot[2], 4, "Z")
                     @ Matrix.Rotation(rot[1], 4, "Y")
                     @ Matrix.Rotation(rot[0], 4, "X"))
        if scale:
            m = m @ Matrix.Diagonal(Vector(scale).to_4d())

        idx = self._mat_index(mat)
        normal_m = m.to_3x3().inverted_safe().transposed()
        flip = m.to_3x3().determinant() < 0

        vmap = {}
        for v in part_bm.verts:
            vmap[v] = self.bm.verts.new(m @ v.co)
        self.bm.verts.ensure_lookup_table()
        new_faces = []
        for f in part_bm.faces:
            vs = [vmap[v] for v in f.verts]
            if flip:
                vs = list(reversed(vs))
            try:
                nf = self.bm.faces.new(vs)
            except ValueError:
                continue
            nf.material_index = idx
            nf.smooth = f.smooth
            new_faces.append(nf)
        if detail:
            self._lod_skip.extend(new_faces)
        part_bm.free()
        return new_faces

    def merge(self, sub, loc=(0, 0, 0), rot=(0, 0, 0), scale=None,
              detail=False, mat_override=None):
        """Merge another Asset into this one, preserving its per-face materials.

        This is what lets a building be assembled from the same module objects
        that ship as standalone kit pieces, instead of a parallel second
        implementation of every wall.
        """
        m = Matrix.Translation(Vector(loc))
        if rot != (0, 0, 0):
            m = m @ (Matrix.Rotation(rot[2], 4, "Z")
                     @ Matrix.Rotation(rot[1], 4, "Y")
                     @ Matrix.Rotation(rot[0], 4, "X"))
        if scale:
            m = m @ Matrix.Diagonal(Vector(scale).to_4d())
        flip = m.to_3x3().determinant() < 0

        remap = [self._mat_index(mat_override or k) for k in sub.mats]
        vmap = {}
        for v in sub.bm.verts:
            vmap[v] = self.bm.verts.new(m @ v.co)
        self.bm.verts.ensure_lookup_table()
        new_faces = []
        for f in sub.bm.faces:
            vs = [vmap[v] for v in f.verts]
            if flip:
                vs = list(reversed(vs))
            try:
                nf = self.bm.faces.new(vs)
            except ValueError:
                continue
            nf.material_index = remap[f.material_index]
            nf.smooth = f.smooth
            new_faces.append(nf)
        if detail:
            self._lod_skip.extend(new_faces)
        return new_faces

    # convenience wrappers -------------------------------------------------
    def box(self, size, mat, loc=(0, 0, 0), rot=(0, 0, 0),
            bevel=spec.BEVEL_STD, smooth=False, detail=False, segments=1):
        return self.add(box(*size, bevel=bevel, segments=segments,
                            smooth=smooth), mat, loc, rot, detail=detail)

    def cyl(self, radius, height, mat, loc=(0, 0, 0), rot=(0, 0, 0),
            segments=16, bevel=spec.BEVEL_FINE, radius_top=None, smooth=True,
            detail=False, cap=True):
        return self.add(cyl(radius, height, segments, bevel, smooth,
                            radius_top, cap), mat, loc, rot, detail=detail)

    def prism(self, profile, length, mat, loc=(0, 0, 0), rot=(0, 0, 0),
              bevel=spec.BEVEL_STD, smooth=False, axis="Z", detail=False):
        return self.add(prism(profile, length, bevel=bevel, smooth=smooth,
                              axis=axis), mat, loc, rot, detail=detail)

    def lathe(self, profile, mat, loc=(0, 0, 0), rot=(0, 0, 0), segments=16,
              smooth=True, close_bottom=True, close_top=False, detail=False,
              jitter=0.0):
        return self.add(lathe(profile, segments, smooth, close_bottom,
                              close_top, jitter, self.rng), mat, loc, rot,
                        detail=detail)

    def sphere(self, radius, mat, loc=(0, 0, 0), rot=(0, 0, 0), segments=16,
               rings=8, smooth=True, scale=None, detail=False):
        return self.add(sphere(radius, segments, rings, smooth), mat, loc, rot,
                        scale=scale, detail=detail)

    def ico(self, radius, mat, loc=(0, 0, 0), rot=(0, 0, 0), subdiv=1,
            smooth=False, scale=None, detail=False):
        return self.add(icosphere(radius, subdiv, smooth), mat, loc, rot,
                        scale=scale, detail=detail)

    def plank(self, length, mat, loc=(0, 0, 0), rot=(0, 0, 0),
              width=spec.PLANK_W, thickness=spec.PLANK_T,
              bevel=spec.BEVEL_FINE, detail=False):
        return self.add(plank(length, width, thickness, bevel), mat, loc, rot,
                        detail=detail)

    def taper(self, sx0, sy0, sx1, sy1, sz, mat, loc=(0, 0, 0), rot=(0, 0, 0),
              bevel=spec.BEVEL_STD, smooth=False, detail=False):
        return self.add(taper_box(sx0, sy0, sx1, sy1, sz, bevel, smooth), mat,
                        loc, rot, detail=detail)

    def tube(self, radius, height, thickness, mat, loc=(0, 0, 0), rot=(0, 0, 0),
             segments=16, smooth=True, detail=False):
        return self.add(tube(radius, height, thickness, segments, smooth), mat,
                        loc, rot, detail=detail)

    # -- collision ---------------------------------------------------------
    def collide_box(self, size, loc=(0, 0, 0), rot=(0, 0, 0)):
        self.collisions.append(("box", size, loc, rot))

    def collide_cyl(self, radius, height, loc=(0, 0, 0), segments=10):
        self.collisions.append(("cyl", (radius, height, segments), loc, (0, 0, 0)))

    # -- jitter helper -----------------------------------------------------
    def j(self, amount):
        """Seeded symmetric jitter, for hand-made irregularity."""
        return self.rng.uniform(-amount, amount)


def _build_object(name, bm, mat_keys, collection):
    me = bpy.data.meshes.new(name)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges)
    dead = [f for f in bm.faces if f.calc_area() < 1e-9]
    if dead:
        bmesh.ops.delete(bm, geom=dead, context="FACES")
    stray = [v for v in bm.verts if not v.link_faces]
    if stray:
        bmesh.ops.delete(bm, geom=stray, context="VERTS")
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for key in mat_keys:
        me.materials.append(ensure_material(key))
    ob = bpy.data.objects.new(name, me)
    collection.objects.link(ob)
    return ob


def uv_unwrap(ob, angle=66.0, margin=0.02):
    """Smart-project UVs so the kit stays texturable and lightmap-ready."""
    if not ob.data.polygons:
        return
    prev = bpy.context.view_layer.objects.active
    for o in bpy.context.selected_objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    try:
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(angle),
                                 island_margin=margin, correct_aspect=True,
                                 scale_to_bounds=False)
        bpy.ops.object.mode_set(mode="OBJECT")
    except Exception:
        try:
            bpy.ops.object.mode_set(mode="OBJECT")
        except Exception:
            pass
        if not ob.data.uv_layers:
            ob.data.uv_layers.new(name="UVMap")
    ob.select_set(False)
    if prev:
        bpy.context.view_layer.objects.active = prev


def finish(asset, collection, lod1_ratio=None, unwrap=True):
    """Realise the asset as a Blender object hierarchy.

    Returns the root Empty. Hierarchy:
        <id>                    Empty  (glTF root node, ground pivot)
          <id>_Mesh             visual mesh
          <id>_Col-colonly      collision hull(s), Godot import suffix
          <id>_LOD1             optional reduced mesh (kept out of the
                                default export, written to *_lod1.glb)
    """
    root = bpy.data.objects.new(asset.id, None)
    root.empty_display_type = "PLAIN_AXES"
    root.empty_display_size = 0.25
    collection.objects.link(root)

    tris_bm = asset.bm
    mesh_ob = _build_object(f"{asset.id}_Mesh", tris_bm, asset.mats, collection)
    mesh_ob.parent = root
    if unwrap:
        uv_unwrap(mesh_ob)

    for i, (kind, size, loc, rot) in enumerate(asset.collisions):
        suffix = "" if len(asset.collisions) == 1 else f"{i + 1}"
        cname = f"{asset.id}_Col{suffix}{spec.COL_SUFFIX}"
        if kind == "box":
            cbm = box(*size, bevel=0.0)
        else:
            r, h, seg = size
            cbm = cyl(r, h, seg, bevel=0.0, smooth=False)
        if rot != (0, 0, 0):
            m = (Matrix.Rotation(rot[2], 4, "Z")
                 @ Matrix.Rotation(rot[1], 4, "Y")
                 @ Matrix.Rotation(rot[0], 4, "X"))
            bmesh.ops.transform(cbm, matrix=m, verts=cbm.verts)
        bmesh.ops.translate(cbm, vec=Vector(loc), verts=cbm.verts)
        cob = _build_object(cname, cbm, [], collection)
        cob.parent = root
        cob.display_type = "WIRE"
        cob.hide_render = True

    if lod1_ratio:
        lod = mesh_ob.copy()
        lod.data = mesh_ob.data.copy()
        lod.name = f"{asset.id}_LOD1"
        lod.data.name = f"{asset.id}_LOD1"
        collection.objects.link(lod)
        lod.parent = root
        mod = lod.modifiers.new("DR_LOD", "DECIMATE")
        mod.ratio = lod1_ratio
        lod.hide_render = True

    return root
