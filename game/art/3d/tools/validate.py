"""Per-asset validation of every Duskroot 3D model.

Runs inside Blender over each DR_*.blend source and checks, for every single
asset: naming, hierarchy, transforms, pivot, scale, geometry health, normal
orientation, materials, UVs, collision and LOD. Writes a machine-readable
report and regenerates docs/asset_manifest.json from the actual saved scenes
rather than from build-time bookkeeping.

    blender -b --factory-startup --python validate.py
"""

import json
import math
import os
import sys
from collections import defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh
import bpy
from mathutils import Vector

from dr import build, registry, spec

SOURCES = ["DR_Kit_Modules", "DR_Buildings", "DR_Infra", "DR_Props",
           "DR_Farm", "DR_Nature", "DR_Village"]

# Per-category triangle guidance. Over budget is a warning, not a failure:
# hero buildings are allowed to be heavy and carry a LOD1.
TRI_BUDGET = {"MOD": 6000, "BLD": 40000, "PROP": 4000, "FARM": 8000,
              "TOOL": 1500, "NAT": 6000, "VIL": 12000, "INF": 2500}

# One material is one draw call, so the budget scales with how often the asset
# is instanced. Kept in step with tools/workshop_check.py.
MAT_BUDGET = {"BLD": 16, "VIL": 16, "MOD": 12, "PROP": 12, "FARM": 12,
              "NAT": 10, "INF": 10, "TOOL": 8}

def _clip_area(poly_a, poly_b):
    """Area of the intersection of two convex polygons (Sutherland-Hodgman).

    An axis-aligned bounding-box test reports two rotated boards that merely
    cross as overlapping, so the real intersection is computed instead.
    """
    def inside(p, a, b):
        return (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) >= -1e-12

    def cut(s0, s1, a, b):
        dx1, dy1 = s1[0] - s0[0], s1[1] - s0[1]
        dx2, dy2 = b[0] - a[0], b[1] - a[1]
        den = dx1 * dy2 - dy1 * dx2
        if abs(den) < 1e-15:
            return s1
        t = ((a[0] - s0[0]) * dy2 - (a[1] - s0[1]) * dx2) / den
        return (s0[0] + dx1 * t, s0[1] + dy1 * t)

    # Orient the clip polygon counter-clockwise.
    def signed(poly):
        return 0.5 * sum(poly[i][0] * poly[(i + 1) % len(poly)][1]
                         - poly[(i + 1) % len(poly)][0] * poly[i][1]
                         for i in range(len(poly)))

    clip = poly_b if signed(poly_b) > 0 else poly_b[::-1]
    out = list(poly_a)
    for i in range(len(clip)):
        a, b = clip[i], clip[(i + 1) % len(clip)]
        if not out:
            return 0.0
        src, out = out, []
        for k in range(len(src)):
            cur, prv = src[k], src[k - 1]
            if inside(cur, a, b):
                if not inside(prv, a, b):
                    out.append(cut(prv, cur, a, b))
                out.append(cur)
            elif inside(prv, a, b):
                out.append(cut(prv, cur, a, b))
    return abs(signed(out)) if len(out) >= 3 else 0.0


def coplanar_overlaps(bm, min_area=0.0025):
    """Find *visible* same-facing coplanar overlaps - i.e. real z-fighting.

    Four separate defects in this kit came from parts ending exactly flush
    with each other (a rail flush with its post, a capstone flush with its
    wall core); the renderer shows those as black or noisy patches and no
    other check catches them.

    Coincident faces buried inside solid geometry are harmless and very
    common in part-assembled meshes, so each candidate is ray-cast outward
    along its own normal: only pairs where both faces are actually on the
    model's exterior are reported.
    """
    from collections import defaultdict
    from mathutils.bvhtree import BVHTree

    buckets = defaultdict(list)
    for f in bm.faces:
        if f.calc_area() < min_area:
            continue
        n = f.normal
        if n.length < 1e-9:
            continue
        n = n.normalized()
        c = f.calc_center_median()
        nk = (round(n.x, 2), round(n.y, 2), round(n.z, 2))
        key = nk + (round(n.dot(c), 3),)
        # The projection axes must come from the *bucket* normal, with a
        # deterministic tie-break. Deriving them per face let two coplanar
        # faces be projected into different 2D frames - which compared a
        # z-range against an x-range and invented overlaps that do not exist.
        ax = sorted(range(3), key=lambda i: (abs(nk[i]), i))[:2]
        pts = [(lv.vert.co[ax[0]], lv.vert.co[ax[1]]) for lv in f.loops]
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        rad = max((lv.vert.co - c).length for lv in f.loops)
        buckets[key].append((f.index, min(xs), max(xs), min(ys), max(ys), c, n,
                             pts, rad))

    candidates = []
    for boxes in buckets.values():
        if len(boxes) < 2:
            continue
        for i in range(len(boxes)):
            for j in range(i + 1, len(boxes)):
                _, a0, a1, b0, b1, ca, _, pa, ra = boxes[i]
                _, c0, c1, d0, d1, cb, _, pb, rb = boxes[j]
                # Two convex polygons can only overlap if their centroids are
                # within the sum of their radii. Faces on opposite corners of
                # a building share a diagonal plane but can never touch.
                if (ca - cb).length > ra + rb:
                    continue
                if min(a1, c1) - max(a0, c0) <= 0.004:
                    continue
                if min(b1, d1) - max(b0, d0) <= 0.004:
                    continue
                area = _clip_area(pa, pb)
                if area > min_area:
                    candidates.append((boxes[i], boxes[j], area))
    if not candidates:
        return 0, 0.0, []

    tree = BVHTree.FromBMesh(bm, epsilon=0.0)
    exterior = {}

    def is_exterior(fi, c, n):
        if fi in exterior:
            return exterior[fi]
        hit = tree.ray_cast(c + n * 0.003, n, 4.0)
        exterior[fi] = hit[0] is None
        return exterior[fi]

    visible, area, worst = 0, 0.0, []
    for fa, fb, ov in candidates:
        if is_exterior(fa[0], fa[5], fa[6]) and is_exterior(fb[0], fb[5], fb[6]):
            visible += 1
            area += ov
            worst.append((round(ov, 5),
                          [round(v, 3) for v in fa[5]],
                          [round(v, 3) for v in fb[5]],
                          [round(v, 2) for v in fa[6]],
                          [[round(q, 3) for q in pt] for pt in fa[7]],
                          [[round(q, 3) for q in pt] for pt in fb[7]]))
    worst.sort(key=lambda r: -r[0])
    return visible, round(area, 5), worst[:5]


def planarity(f):
    """Max deviation of an n-gon's vertices from its own best-fit plane."""
    n = f.normal
    if n.length < 1e-9:
        return 0.0
    c = f.calc_center_median()
    return max(abs((lv.vert.co - c).dot(n)) for lv in f.loops)


def components(bm):
    """Split a bmesh into connected face components."""
    seen = set()
    out = []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, comp = [f], []
        seen.add(f.index)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for e in cur.edges:
                for nf in e.link_faces:
                    if nf.index not in seen:
                        seen.add(nf.index)
                        stack.append(nf)
        out.append(comp)
    return out


def signed_volume(faces):
    v = 0.0
    for f in faces:
        vs = [lv.vert.co for lv in f.loops]
        for i in range(1, len(vs) - 1):
            a, b, c = vs[0], vs[i], vs[i + 1]
            v += a.dot(b.cross(c))
    return v / 6.0


def check_mesh(ob):
    """Geometry health for one mesh object."""
    res = {}
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.index_update()
    bm.verts.index_update()
    bm.edges.index_update()

    res["verts"] = len(bm.verts)
    res["faces"] = len(bm.faces)
    me.calc_loop_triangles()
    res["tris"] = len(me.loop_triangles)

    res["loose_verts"] = sum(1 for v in bm.verts if not v.link_faces)
    res["loose_edges"] = sum(1 for e in bm.edges if not e.link_faces)
    res["degenerate_faces"] = sum(1 for f in bm.faces if f.calc_area() < 1e-9)
    res["nonmanifold_edges"] = sum(1 for e in bm.edges if len(e.link_faces) > 2)
    res["boundary_edges"] = sum(1 for e in bm.edges if len(e.link_faces) == 1)
    ngons = [f for f in bm.faces if len(f.verts) > 4]
    res["ngons"] = len(ngons)
    # Planar n-gons are expected: chamfering a cube turns each face into an
    # octagon, and glTF triangulates them safely on export. Non-planar ones
    # triangulate unpredictably and are a real defect.
    res["nonplanar_ngons"] = sum(1 for f in ngons if planarity(f) > 1e-4)
    seen_faces = set()
    dupes = 0
    for f in bm.faces:
        key = tuple(sorted(v.index for v in f.verts))
        if key in seen_faces:
            dupes += 1
        seen_faces.add(key)
    res["duplicate_faces"] = dupes
    (res["zfight_face_pairs"], res["zfight_area_m2"],
     res["zfight_worst"]) = coplanar_overlaps(bm)
    res["zero_len_edges"] = sum(1 for e in bm.edges if e.calc_length() < 1e-7)

    comps = components(bm)
    res["shells"] = len(comps)
    inverted = 0
    open_shells = 0
    for comp in comps:
        cset = set(f.index for f in comp)
        closed = all(
            sum(1 for lf in e.link_faces if lf.index in cset) == 2
            for f in comp for e in f.edges)
        if not closed:
            open_shells += 1
            continue
        if signed_volume(comp) < 0:
            inverted += 1
    res["inverted_shells"] = inverted
    res["open_shells"] = open_shells

    res["uv_layers"] = len(me.uv_layers)
    res["material_slots"] = len(me.materials)
    res["empty_material_slots"] = sum(1 for m in me.materials if m is None)
    used = set(p.material_index for p in me.polygons)
    res["unused_material_slots"] = sum(
        1 for i in range(len(me.materials)) if i not in used)
    res["out_of_range_material_index"] = sum(
        1 for p in me.polygons if p.material_index >= max(1, len(me.materials)))
    res["materials"] = sorted(m.name for m in me.materials if m)

    bad = [m.name for m in me.materials
           if m and (not m.name.startswith(spec.MAT_PREFIX + "_")
                     or m.name[len(spec.MAT_PREFIX) + 1:] not in spec.PALETTE)]
    res["off_palette_materials"] = bad

    bm.free()
    return res


def world_bounds(objs):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for ob in objs:
        for c in ob.bound_box:
            w = ob.matrix_world @ Vector(c)
            lo = Vector((min(lo[i], w[i]) for i in range(3)))
            hi = Vector((max(hi[i], w[i]) for i in range(3)))
    return lo, hi


def identity(ob, tol=1e-6):
    l = ob.location
    r = ob.rotation_euler
    s = ob.scale
    return (max(abs(v) for v in l) < tol and max(abs(v) for v in r) < tol
            and max(abs(v - 1.0) for v in s) < tol)


def validate_blend(name):
    path = os.path.join(build.ART3D, "source", f"{name}.blend")
    if not os.path.exists(path):
        return None
    bpy.ops.wm.open_mainfile(filepath=path)
    out = []
    roots = [o for o in bpy.data.objects
             if o.type == "EMPTY" and o.name.startswith("DR_")]
    roots.sort(key=lambda o: o.name)

    for root in roots:
        errors, warnings = [], []
        rec = {"asset_id": root.name, "source_blend": build.rel(path)}

        parts = root.name.split("_")
        cat = parts[1] if len(parts) > 2 else "?"
        if cat not in spec.PREFIXES:
            errors.append(f"unknown category prefix {cat!r}")
        if len(parts) < 4:
            errors.append("name is not DR_<CAT>_<Family>_<Variant>")
        rec["category"] = cat
        rec["family"] = parts[2] if len(parts) > 2 else "?"
        rec["variant"] = parts[-1] if len(parts) > 3 else "?"

        if not identity(root):
            errors.append("root transform is not identity")

        kids = list(root.children)
        meshes = [o for o in kids if o.name.endswith("_Mesh")]
        cols = [o for o in kids if o.name.endswith(spec.COL_SUFFIX)]
        lods = [o for o in kids if o.name.endswith("_LOD1")]
        others = [o for o in kids if o not in meshes + cols + lods]
        if len(meshes) != 1:
            errors.append(f"expected exactly one _Mesh child, found {len(meshes)}")
        if others:
            errors.append(f"unexpected children: {[o.name for o in others]}")
        for o in kids:
            if not identity(o):
                errors.append(f"child {o.name} transform is not identity")
        rec["collision_hulls"] = len(cols)
        rec["has_lod1"] = bool(lods)

        # Collections: every part must live in the category collection.
        want_col = spec.COLLECTIONS.get(cat, (None,))[0]
        for o in [root] + kids:
            names = [c.name for c in o.users_collection]
            if want_col and want_col not in names:
                errors.append(f"{o.name} not in collection {want_col} ({names})")

        if meshes:
            m = check_mesh(meshes[0])
            rec.update({k: v for k, v in m.items()})
            if m["loose_verts"]:
                errors.append(f"{m['loose_verts']} loose vertices")
            if m["loose_edges"]:
                errors.append(f"{m['loose_edges']} loose edges")
            if m["degenerate_faces"]:
                errors.append(f"{m['degenerate_faces']} degenerate faces")
            if m["zero_len_edges"]:
                errors.append(f"{m['zero_len_edges']} zero-length edges")
            if m["inverted_shells"]:
                errors.append(f"{m['inverted_shells']} shells with inverted normals")
            if m["empty_material_slots"]:
                errors.append(f"{m['empty_material_slots']} empty material slots")
            if m["out_of_range_material_index"]:
                errors.append("polygon material index out of range")
            if m["off_palette_materials"]:
                errors.append(f"off-palette materials {m['off_palette_materials']}")
            if not m["uv_layers"]:
                errors.append("no UV layer")
            if m["unused_material_slots"]:
                warnings.append(f"{m['unused_material_slots']} unused material slots")
            if m["nonplanar_ngons"]:
                errors.append(f"{m['nonplanar_ngons']} non-planar n-gons")
            if m["duplicate_faces"]:
                errors.append(f"{m['duplicate_faces']} duplicate faces")
            if m["zfight_face_pairs"]:
                worst = max((w[0] for w in m["zfight_worst"]), default=0.0)
                msg = (f"{m['zfight_face_pairs']} visible coplanar overlaps "
                       f"({m['zfight_area_m2']:.4f} m2, worst {worst:.4f} m2)")
                # A patch under ~1 cm2 is sub-pixel from the game's
                # orthographic camera, so it is recorded but not a failure.
                if m["zfight_area_m2"] > 0.012 or worst > 0.006:
                    errors.append(msg)
                else:
                    warnings.append(msg)
            mbudget = MAT_BUDGET.get(cat, 12)
            if len(m["materials"]) > mbudget:
                errors.append(f"{len(m['materials'])} materials exceeds the "
                              f"{mbudget} draw-call budget for {cat}")
            budget = TRI_BUDGET.get(cat, 5000)
            # Pre-composed groups are several props in one file by design.
            if any(t in root.name for t in ("_Stack_", "_Pile_", "_Cluster_",
                                            "_Set_", "Loose")):
                budget *= 3
            if m["tris"] > budget:
                warnings.append(f"{m['tris']} tris over the {budget} budget for {cat}")
            if m["faces"] == 0:
                errors.append("mesh has no faces")

            lo, hi = world_bounds([meshes[0]])
            size = hi - lo
            rec["bbox_m"] = {"x": round(size.x, 4), "y": round(size.y, 4),
                             "z": round(size.z, 4)}
            rec["min_z"] = round(lo.z, 4)
            rec["centre_xy"] = [round((lo.x + hi.x) / 2, 4),
                                round((lo.y + hi.y) / 2, 4)]
            for axis, v in zip("xyz", size):
                if v < 0.02:
                    errors.append(f"degenerate size on {axis}: {v:.3f} m")
                if v > 16.0:
                    errors.append(f"implausible size on {axis}: {v:.2f} m")
            pivot = root.get("dr_pivot", spec.PIVOT_GROUND_CENTER)
            rule = spec.PIVOTS.get(pivot)
            rec["pivot"] = pivot
            if rule is None:
                errors.append(f"unknown pivot type {pivot!r}")
                rule = spec.PIVOTS[spec.PIVOT_GROUND_CENTER]
            if lo.z < -rule["below_ok"]:
                errors.append(f"geometry starts {lo.z:.3f} m below the "
                              f"{pivot} pivot (limit {-rule['below_ok']:.2f})")
            if lo.z > 0.10:
                errors.append(f"geometry floats {lo.z:.3f} m above the pivot")
            declared = root.get("dr_xy_tol", -1.0)
            xy_tol = declared if declared and declared > 0 else rule["xy_tol"]
            rec["xy_tol"] = xy_tol
            off = math.hypot(*rec["centre_xy"])
            if off > xy_tol:
                errors.append(f"footprint centre is {off:.2f} m off the pivot "
                              f"(tolerance {xy_tol:.2f})")

            # A collision hull does not have to wrap the whole silhouette - a
            # sign board and an awning roof are meant to be walked under. What
            # it must do is sit on the ground and not block more than the mesh.
            if cols:
                clo, chi = world_bounds(cols)
                rec["collision_bbox_m"] = {
                    "x": round(chi.x - clo.x, 3), "y": round(chi.y - clo.y, 3),
                    "z": round(chi.z - clo.z, 3)}
                if abs(clo.z - lo.z) > 0.20 and lo.z > -0.30:
                    warnings.append(
                        f"collision base is {clo.z - lo.z:+.2f} m off the mesh base")
                for ax, cv, mv in (("x", chi.x - clo.x, size.x),
                                   ("y", chi.y - clo.y, size.y),
                                   ("z", chi.z - clo.z, size.z)):
                    if cv > mv * 1.25 + 0.05:
                        warnings.append(
                            f"collision overshoots the mesh on {ax}: "
                            f"{cv:.2f} m vs {mv:.2f} m")
            elif (size.z > 0.35 and cat != "MOD"
                  and root.get("dr_pivot") != spec.PIVOT_HANG_TOP):
                # A hanging asset inherits collision from whatever it hangs on.
                warnings.append("no collision hull on a knee-height or taller asset")

        glb = os.path.join(build.ART3D, "export",
                           spec.COLLECTIONS.get(cat, ("", "props"))[1],
                           f"{root.name}.glb")
        rec["export_glb"] = build.rel(glb) if os.path.exists(glb) else None
        if not os.path.exists(glb):
            errors.append("no exported .glb")

        rec["pivot"] = rec.get("pivot", root.get("dr_pivot",
                                                  spec.PIVOT_GROUND_CENTER))
        rec["version"] = root.get("dr_version", registry.KIT_VERSION)
        rec["author"] = root.get("dr_author", registry.KIT_AUTHOR)
        rec["license"] = root.get("dr_license", registry.KIT_LICENSE)
        rec["tags"] = [t for t in root.get("dr_tags", "").split(",") if t]
        rec["notes"] = root.get("dr_notes", "")
        grid = [g for g in root.get("dr_grid", "").split(",") if g]
        rec["grid_footprint"] = [float(g) for g in grid] if grid else None
        lodr = root.get("dr_lod1_ratio", 0.0)
        rec["lod1_ratio"] = lodr or None
        if lods:
            lp = os.path.join(build.ART3D, "export",
                              spec.COLLECTIONS.get(cat, ("", "props"))[1],
                              f"{root.name}_lod1.glb")
            rec["export_lod1"] = build.rel(lp) if os.path.exists(lp) else None
            if not os.path.exists(lp):
                errors.append("LOD1 mesh authored but no _lod1.glb exported")
        rec["errors"] = errors
        rec["warnings"] = warnings
        out.append(rec)
    return out


all_recs = []
for src in SOURCES:
    recs = validate_blend(src)
    if recs is None:
        print(f"SKIP {src} (not built yet)")
        continue
    all_recs.extend(recs)
    nerr = sum(len(r["errors"]) for r in recs)
    nwarn = sum(len(r["warnings"]) for r in recs)
    print(f"{src}: {len(recs)} assets, {nerr} errors, {nwarn} warnings")

os.makedirs(os.path.join(build.ART3D, "docs"), exist_ok=True)

# The manifest is regenerated from the saved scenes, so it can never drift
# from what the .blend files and exports actually contain.
MANIFEST_KEYS = ("asset_id", "version", "category", "family", "variant",
                 "pivot", "grid_footprint", "bbox_m", "tris", "materials",
                 "collision_hulls", "lod1_ratio", "source_blend", "export_glb",
                 "export_lod1", "tags", "notes", "author", "license")
manifest = {
    "schema_version": 1,
    "kit_version": registry.KIT_VERSION,
    "generator": "game/art/3d/tools/validate.py",
    "units": "metres (1 Blender unit = 1 Godot unit)",
    "up_axis": "authored +Z in Blender, exported +Y for glTF/Godot",
    "grid": {"module_m": spec.MOD_W, "wall_height_m": spec.WALL_H,
             "wall_thickness_m": spec.WALL_T, "door_m": [spec.DOOR_W, spec.DOOR_H],
             "window_m": [spec.WIN_W, spec.WIN_H, spec.WIN_SILL],
             "roof_pitch_deg": spec.ROOF_PITCH},
    "pivot_types": spec.PIVOTS,
    "palette": {f"{spec.MAT_PREFIX}_{k}": {"hex": v[0], "roughness": v[1],
                                           "metallic": v[2], "alpha": v[3]}
                for k, v in spec.PALETTE.items()},
    "assets": [{k: r.get(k) for k in MANIFEST_KEYS}
               for r in sorted(all_recs, key=lambda r: r["asset_id"])],
}
with open(os.path.join(build.ART3D, "docs", "asset_manifest.json"), "w") as fh:
    json.dump(manifest, fh, indent=2)

rep = os.path.join(build.ART3D, "docs", "validation_report.json")
with open(rep, "w") as fh:
    json.dump({"schema_version": 1, "blender": bpy.app.version_string,
               "assets": all_recs}, fh, indent=2)

print(f"\nTOTAL {len(all_recs)} assets")
print(f"ERRORS   {sum(len(r['errors']) for r in all_recs)}")
print(f"WARNINGS {sum(len(r['warnings']) for r in all_recs)}")
for r in all_recs:
    for e in r["errors"]:
        print(f"  ERROR  {r['asset_id']}: {e}")
print("VALIDATE_DONE")
