"""Deterministic construction of the Fadenfuchs master scene (run inside Blender).

The saved `art/blender/creatures/fadenfuchs/fadenfuchs_master.blend` is the canonical
source of truth. The body is the user-supplied source model (character.json
"source_model"): the GLB mesh without its UniRig armature and the stray Icosphere,
scaled to the target size and centred on its ground contact. The material keeps the
baked base colour and adds flat toon light steps; the cream thread lines (missing
from the GLB texture) are projected from the user's 8-view reference onto the rest
mesh (character.json "threads") and painted in the exact thread band (the game glow
source). pixelpost snaps everything else to the palette. Scene, texture, toon material and rig helpers
are shared with the fragment mobs (master_common.py, creature_material.py, creature_rig.py); body import,
threads and weights stay here.

    Blender --background --factory-startup --python build_master.py -- --save
    Blender ... --python build_master.py -- --reshape=j_tail --no-threads --save-copy=build/variants/fadenfuchs_j_tail.blend
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent.parent))

import importlib  # noqa: E402

import actions  # noqa: E402
import blender_render_rig  # noqa: E402
import creature_material  # noqa: E402
import creature_rig  # noqa: E402
import master_common  # noqa: E402

# live MCP sessions keep modules cached between runs (master_common first: the creature modules import it)
for _module in (actions, blender_render_rig, master_common, creature_material, creature_rig):
    importlib.reload(_module)
from creature_material import build_material  # noqa: E402
from creature_rig import build_rig  # noqa: E402
from master_common import (TIMELINE_FPS, assign_weights, base_texture, drop_glb_images, luma,  # noqa: E402
                           move_to_collection, new_scene, save_blend_copy, save_png, segment_distance, smoothstep)

build_render_rig = blender_render_rig.build_render_rig
load_profile = blender_render_rig.load_profile
set_direction = blender_render_rig.set_direction

CHAR = actions.poses.CHAR
PLAN_EPS = 1.5e-3              # m the built rig may differ from rig_setup.plan (the plan is rounded to 0.1 mm)
GLIDE_EPS = 0.02               # ... and a gliding shoulder's direction (unit vector)
REACH_EPS = 1.5e-3             # m a leg's tip may stay away from its paw control in a planned pose
BLEND_PATH = REPO / CHAR["blend"]
TEX_DIR = BLEND_PATH.parent / "textures"


# ---------------------------------------------------------------- threads
def _mesh_bvh(body):
    from mathutils.bvhtree import BVHTree
    mesh = body.data
    mesh.calc_loop_triangles()
    mw = body.matrix_world
    verts = [mw @ v.co for v in mesh.vertices]
    tris = [tuple(t.vertices) for t in mesh.loop_triangles]
    return BVHTree.FromPolygons(verts, tris), verts


CHAR_PROFILE: dict = {}
THREAD_SCALE = [1.0]  # rendered height / threads "measured_at_height_px" (set by build)


def _polyline_points(pts: list[list[float]], step: float) -> list[tuple[float, float]]:
    out = []
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = max(1, int(math.hypot(x1 - x0, y1 - y0) / step))
        out += [(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n) for i in range(n)]
    out.append(tuple(pts[-1]))
    return out


def thread_lines(cfg: dict) -> dict[str, list[list[list[float]]]]:
    """Thread polylines per direction in output-frame px (character.json "threads"): the flank line is
    stored in torso-relative coordinates measured on the reference (u 0 = rump .. 1 = chest,
    v 0 = belly .. 1 = back) and placed into the model's torso box of that view; the tail lines are
    stored directly in model px (along the inner edge of the GLB's upright tail, see the note)."""
    out = {}
    for d, spec in cfg["views"].items():
        box = spec["torso_box"]  # [rump_x, chest_x, back_y, belly_y]
        flank = [[box[0] + u * (box[1] - box[0]), box[3] - v * (box[3] - box[2])] for u, v in cfg["flank_uv"]]
        # measured at the adult size: other sizes (the juvenile) scale about the frame anchor
        k = THREAD_SCALE[0]
        ax, ay = CHAR_PROFILE["frame_anchor"]
        out[d] = [[[ax + (x - ax) * k, ay + (y - ay) * k] for x, y in line] for line in [flank] + spec["tail_lines"]]
    return out


def project_reference_threads(scene, root, body, base_px: np.ndarray) -> tuple[np.ndarray, dict]:
    """Thread mask (character.json "threads"). The reference and the GLB differ in proportions
    (upright tail, shorter body), so the reference lines are transferred part-wise (thread_lines)
    instead of projecting the reference pixels: each polyline of a side view is sampled every
    `step_px`, ray-cast from the sprite camera onto the rest mesh, and every texel whose 3D surface
    position lies within radius_px of a hit is painted (paint_near_points). Only on dark fur."""
    cfg = CHAR["threads"]
    size = base_px.shape[0]
    mask = np.zeros((size, size), dtype=bool)
    body_luma = luma(base_px[..., :3])
    mesh = body.data
    uv = mesh.uv_layers[CHAR.get("uv_map", "UVMap")].data
    ow = CHAR_PROFILE["output_width"]
    cam = scene.camera
    stats = {}
    points: list[Vector] = []
    for d, lines in thread_lines(cfg).items():
        set_direction(root, CHAR_PROFILE, d)
        bpy.context.view_layer.update()
        bvh, _verts = _mesh_bvh(body)
        mw_cam = cam.matrix_world
        fwd = (mw_cam.to_3x3() @ Vector((0.0, 0.0, -1.0))).normalized()
        cd = cam.data
        to_local = body.matrix_world.inverted()
        hits = misses = 0
        for line in lines:
            for ox, oy in _polyline_points(line, cfg["step_px"]):
                lx = (ox / ow - 0.5 + cd.shift_x) * cd.ortho_scale
                ly = (0.5 - oy / ow + cd.shift_y) * cd.ortho_scale
                hit = bvh.ray_cast(mw_cam @ Vector((lx, ly, 0.0)) - fwd * 50.0, fwd)[0]
                if hit is None:
                    misses += 1
                    continue
                points.append(to_local @ hit)
                hits += 1
        stats[d] = {"hits": hits, "misses": misses}
    set_direction(root, CHAR_PROFILE, "S")
    bpy.context.view_layer.update()
    radius = cfg["radius_px"] * CHAR_PROFILE["ortho_scale"] / CHAR_PROFILE["logical_width"]
    stats["texels"] = paint_near_points(mesh, uv, points, radius, mask)
    stats["radius_m"] = round(radius, 5)
    # threads only on dark fur: the tail tip, eyes, toes and chest are in the GLB texture
    mask &= body_luma <= cfg["max_body_luma"]
    return mask, stats


def paint_near_points(mesh, uv, points: list[Vector], radius: float, mask: np.ndarray) -> int:
    """Paint every texel whose surface position (rest mesh, object space) lies within `radius` of a
    thread hit point. Working in 3D instead of painting the hit texel keeps a thread continuous
    across the GLB's overlapping fur shells (497 loose parts): every shell at that spot takes it."""
    from mathutils.kdtree import KDTree
    size = mask.shape[0]
    kd = KDTree(len(points))
    for i, p in enumerate(points):
        kd.insert(p, i)
    kd.balance()
    co = [v.co for v in mesh.vertices]
    painted = 0
    for t in mesh.loop_triangles:
        a, b, c = (co[v] for v in t.vertices)
        centre = (a + b + c) / 3.0
        reach = max((a - centre).length, (b - centre).length, (c - centre).length)
        if kd.find(centre)[2] > radius + reach:
            continue
        P = np.array([a, b, c])
        T = np.array([uv[l].uv for l in t.loops]) * size
        x0, y0 = np.floor(T.min(0)).astype(int)
        x1, y1 = np.ceil(T.max(0)).astype(int)
        xs, ys = np.meshgrid(np.arange(max(0, x0), min(size, x1 + 1)), np.arange(max(0, y0), min(size, y1 + 1)))
        q = np.stack([xs.ravel() + 0.5, ys.ravel() + 0.5], 1)
        v0, v1 = T[1] - T[0], T[2] - T[0]
        den = v0[0] * v1[1] - v1[0] * v0[1]
        if abs(den) < 1e-12:
            continue
        w = q - T[0]
        b1 = (w[:, 0] * v1[1] - v1[0] * w[:, 1]) / den
        b2 = (v0[0] * w[:, 1] - w[:, 0] * v0[1]) / den
        inside = (b1 >= -0.02) & (b2 >= -0.02) & (b1 + b2 <= 1.02)
        for (tx, ty), u, v in zip(q[inside].astype(int), b1[inside], b2[inside]):
            if mask[ty, tx]:
                continue
            pos = P[0] + (P[1] - P[0]) * u + (P[2] - P[0]) * v
            if kd.find(Vector(pos))[2] <= radius:
                mask[ty, tx] = True
                painted += 1
    return painted


def save_textures(px: np.ndarray, threads: np.ndarray, tex_dir: Path) -> tuple[bpy.types.Image, bpy.types.Image]:
    """tex_dir: the master's textures/, or a variant's own folder (variants never touch the master's)."""
    base = save_png(px, tex_dir / "fadenfuchs_base.png", non_color=False)
    mask = np.zeros(px.shape, dtype=np.float32)
    mask[..., 0] = threads
    mask[..., 3] = 1.0
    return base, save_png(mask, tex_dir / "fadenfuchs_threads.png", non_color=True)


# ---------------------------------------------------------------- geometry
def apply_reshape(body, arm, shape: dict) -> None:
    """Bake a proportion change into the rest mesh (character.json "source_model" "reshapes"): pose the
    GLB's UniRig armature (bone: [rot_x, rot_y, rot_z] degrees in bone space, optional "scale" [x, y, z]
    with inherit_scale NONE so thinning does not compound down the chain), evaluate the skinned mesh
    and keep its vertex positions. The armature is dropped afterwards; the Fadenfuchs rig is our own."""
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
    for name, spec in shape["bones"].items():
        pb = arm.pose.bones[name]
        rot = spec.get("rot", [0, 0, 0])
        pb.rotation_euler = tuple(math.radians(a) for a in rot)
        if "scale" in spec:
            arm.data.bones[name].inherit_scale = "NONE"
            pb.scale = spec["scale"]
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    m = ev.to_mesh()
    co = np.empty(len(m.vertices) * 3)
    m.vertices.foreach_get("co", co)
    ev.to_mesh_clear()
    body.data.vertices.foreach_set("co", co)
    body.data.update()


def import_body(col, profile: dict, target: dict, reshape: dict | None = None
                ) -> tuple[bpy.types.Object, bpy.types.Image, dict, dict]:
    """Returns (body, base colour image, UniRig joints in master metres, info)."""
    src = CHAR["source_model"]
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(REPO / src["file"]))
    new = [o for o in bpy.data.objects if o not in before]
    body = next(o for o in new if o.name == src["object"])
    dropped = sorted(o.name for o in new if o is not body)
    mesh = body.data
    # scale reference: the unchanged GLB (every reshape keeps the same body size)
    co0 = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", co0)
    co0 = co0.reshape(-1, 3) @ np.array(body.matrix_world.to_3x3()).T + np.array(body.matrix_world.translation)
    shape = reshape or {}
    if shape.get("bones"):
        apply_reshape(body, next(o for o in new if o.type == "ARMATURE"), shape)
    arm = next((o for o in new if o.type == "ARMATURE"), None)
    joints_src = {}
    if arm is not None:  # joint guide for our own rig (the UniRig armature itself is dropped)
        for b in arm.data.bones:
            joints_src[b.name + ".head"] = arm.matrix_world @ b.head_local
            joints_src[b.name + ".tail"] = arm.matrix_world @ b.tail_local
    mw = body.matrix_world.copy()
    body.parent = None
    for o in new:
        if o is not body:
            bpy.data.objects.remove(o)
    for m in list(body.modifiers):
        body.modifiers.remove(m)
    body.name = "FADENFUCHS_GEO_body"
    mesh.name = "FADENFUCHS_body_mesh"
    move_to_collection(body, col)
    mesh.transform(mw)
    body.matrix_world = Matrix.Identity(4)
    tex = next(n.image for m in mesh.materials if m and m.node_tree for n in m.node_tree.nodes
               if n.type == "TEX_IMAGE" and any(l.to_socket.name == "Base Color" for o in n.outputs for l in o.links))
    tex.name = "FADENFUCHS_source_base"
    mesh.materials.clear()
    for m in list(bpy.data.materials):  # BakedMaterial plus the GLB's unused extras
        if m.users == 0:
            bpy.data.materials.remove(m)

    # scale: projected South height of the unchanged GLB at the sprite camera (tail tip to front
    # paws), in logical px
    co = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    el = math.radians(profile["camera_elevation_deg"])
    screen_v = co0[:, 1] * math.sin(el) + co0[:, 2] * math.cos(el)
    px_m = profile["ortho_scale"] / profile["logical_width"]
    s = target["height_px"] * px_m / (screen_v.max() - screen_v.min())
    # centre on the ground contact (the four paws), bottom on z = 0
    z0 = co[:, 2].min()
    ground = co[co[:, 2] <= z0 + src["ground_band"] * (co[:, 2].max() - z0)]
    off = Vector(((ground[:, 0].max() + ground[:, 0].min()) / 2, (ground[:, 1].max() + ground[:, 1].min()) / 2, z0))
    to_master = Matrix.Diagonal((s, s, s, 1.0)) @ Matrix.Translation(-off)
    mesh.transform(to_master)
    joints = {k: to_master @ v for k, v in joints_src.items()}
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.update()
    info = {"scale": round(s, 5), "target": target, "reshape": reshape, "dimensions_m": [round(d, 4) for d in body.dimensions],
            "faces": len(mesh.polygons), "dropped": dropped,
            "ground_centre_source_m": [round(v, 4) for v in off]}
    return body, tex, joints, info


# ---------------------------------------------------------------- rig
def rig_weights(body, rig) -> dict[str, np.ndarray]:
    """Hybrid weights (user decision 2026-09-26, character.json "rig_setup" "weights"):
    legs take the GLB's UniRig leg weights (they swing cleanly), summed per own leg bone;
    the rest of each vertex (1 - legs) goes to the body, head, ear and tail bones by inverse
    distance to the bone segments (power `idw_power`): a smooth function of position, so the
    overlapping fur shells move together and head and ears stay nearly rigid."""
    W = CHAR["rig_setup"]["weights"]
    mesh = body.data
    n = len(mesh.vertices)
    co = np.empty(n * 3)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    groups = {g.index: g.name for g in body.vertex_groups}
    uni: dict[str, np.ndarray] = {}
    for v in mesh.vertices:
        for g in v.groups:
            uni.setdefault(groups[g.group], np.zeros(n))[v.index] = g.weight
    total = np.maximum(sum(uni.values()), 1e-9)
    out: dict[str, np.ndarray] = {}
    raw = {bone: sum(uni.get(src, np.zeros(n)) for src in sources) / total for bone, sources in W["legs"].items()}
    # the UniRig weights are diffuse (a paw vertex often holds only ~50 % on its leg): the leg share
    # of each leg is sharpened (smoothstep over leg_share), the split inside the leg stays UniRig's
    for leg in CHAR["rig_setup"]["legs"]:
        bones = leg["chain"] + [leg["foot"]]
        share = sum(raw[b] for b in bones)
        sharp = smoothstep(*W["leg_share"], share)
        for b in bones:
            out[b] = sharp * raw[b] / np.maximum(share, 1e-9)
    legs = np.clip(sum(out.values()), 0.0, 1.0)
    out = {b: w / np.maximum(sum(out.values()), 1.0) for b, w in out.items()}
    bones = {b.name: b for b in rig.data.bones}
    inv = {}
    for name in W["idw_bones"]:
        b = bones[name]
        d = segment_distance(co, b.head_local, b.tail_local)
        inv[name] = 1.0 / np.maximum(d, 1e-4) ** W["idw_power"]
    isum = sum(inv.values())
    for name, v in inv.items():
        out[name] = (1.0 - legs) * v / isum
    return out


def check_plan(rig, scale: float) -> None:
    """The rig points the planned locomotion works with (character.json rig_setup.plan, measured on the adult)
    against the rig as built (`scale` times the adult's size)."""
    plan, bones = CHAR["rig_setup"]["plan"], rig.data.bones
    faults = []

    def differs(what: str, built, planned, eps: float = PLAN_EPS) -> None:
        if (Vector(built) - Vector(planned)).length > eps:
            faults.append(f"{what}: built {[round(v, 4) for v in built]}, plan {[round(v, 4) for v in planned]}")

    for limb, leg in zip(plan["limbs"], CHAR["rig_setup"]["legs"]):
        differs(f"{limb['name']} paw", bones[leg["ik"]].head_local, Vector(limb["paw"]) * scale)
        differs(f"{limb['name']} root", bones[leg["chain"][0]].head_local, Vector(limb["root"]) * scale)
        # a pole stands its (unscaled) offset beside the leg's middle joint
        offset = Vector(leg["pole_offset"])
        differs(f"{limb['name']} pole", bones[leg["pole"]].head_local, (Vector(limb["pole"]) - offset) * scale + offset)
        length = sum(bones[b].length for b in leg["chain"])
        if abs(length - limb["length"] * scale) > PLAN_EPS:
            faults.append(f"{limb['name']} length: built {length:.4f}, plan {limb['length'] * scale:.4f}")
        if "glide" in limb:
            differs(f"{limb['name']} glide", bones[limb["root_bone"]].matrix_local.to_3x3().col[2], limb["glide"],
                    GLIDE_EPS)
    differs("pivot", bones["SPINE"].head_local, Vector(plan["pivot"]) * scale)
    differs("cog", bones["COG"].head_local, Vector(plan["cog"]) * scale)
    tail = [b.name for b in bones if b.name.startswith("TAIL.")]
    if len(tail) != len(plan["tail"]) or any(abs(bones[n].length - l * scale) > PLAN_EPS
                                             for n, l in zip(sorted(tail), plan["tail"])):
        faults.append(f"tail: built {[round(bones[n].length, 4) for n in sorted(tail)]}, plan {plan['tail']}")
    if faults:
        raise ValueError("rig_setup.plan does not match the built rig:\n" + "\n".join(faults))


# ---------------------------------------------------------------- main
def build(save: bool = False, save_copy: Path | None = None, target: str | dict | None = None,
          threads: bool = True, reshape: str | None = None, pose_style: dict | None = None) -> dict:
    """target: a name of source_model "targets" (e.g. "juvenile") or a dict ({"height_px": ..}); default
    source_model "target" (the adult).
    reshape: a name of source_model "reshapes"; default source_model "reshape" (none when absent)."""
    scene, geo_col, rig_col, root = new_scene(CHAR)
    profile = load_profile(CHAR["profile"])
    CHAR_PROFILE.clear()
    CHAR_PROFILE.update(profile)
    src = CHAR["source_model"]
    if isinstance(target, str):
        target = src["targets"][target]
    shape_name = reshape or src.get("reshape")
    shape = src["reshapes"][shape_name] if shape_name else None
    target = target or src["target"]
    THREAD_SCALE[0] = target["height_px"] / CHAR["threads"]["measured_at_height_px"]
    body, source_tex, joints, body_info = import_body(geo_col, profile, target, shape)
    body_info["reshape"] = shape_name
    body.parent = root
    build_render_rig(scene, profile, target=root)
    scene.render.fps = TIMELINE_FPS

    px = base_texture(CHAR, source_tex)
    if threads:
        mask, body_info["threads"] = project_reference_threads(scene, root, body, px)
    else:
        mask = np.zeros(px.shape[:2], dtype=bool)
    body_info["thread_texels"] = int(mask.sum())
    tex_dir = TEX_DIR if save_copy is None else Path(save_copy).with_suffix("") / "textures"
    base, thread_img = save_textures(px, mask, tex_dir)
    body.data.materials.append(build_material(CHAR, base, thread_img))
    drop_glb_images(source_tex)

    rig = build_rig(CHAR, joints, rig_col, root)
    # the UniRig groups were only the leg-weight source
    body_info["weights"] = assign_weights(body, rig, rig_weights(body, rig))
    body_info["bones"] = [b.name for b in rig.data.bones]
    scale = target["height_px"] / src["target"]["height_px"]
    check_plan(rig, scale)
    info_actions = actions.build_all(rig, pose_style, scale)
    misses = creature_rig.ik_misses(rig, CHAR["rig_setup"]["legs"], actions.planned_frames(), REACH_EPS * scale)
    if misses:
        raise ValueError("planned poses out of a leg's reach:\n" + "\n".join(misses[:20]))

    info = {"objects": sorted(o.name for o in bpy.data.objects), "body": body_info, "actions": info_actions}
    if save_copy is not None:
        save_blend_copy(Path(save_copy), [base, thread_img])
        info["saved_copy"] = str(save_copy)
    if save:
        BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH), relative_remap=True, compress=True)
        info["saved"] = str(BLEND_PATH)
    return info


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    copy = next((a.split("=", 1)[1] for a in argv if a.startswith("--save-copy=")), None)
    tgt = next((a.split("=", 1)[1] for a in argv if a.startswith("--target=")), None)
    shp = next((a.split("=", 1)[1] for a in argv if a.startswith("--reshape=")), None)
    style = next((json.loads(a.split("=", 1)[1]) for a in argv if a.startswith("--style=")), None)
    if tgt and tgt.startswith("{"):
        tgt = json.loads(tgt)
    print("FADENFUCHS_BUILD", json.dumps(build(save="--save" in argv, save_copy=Path(copy) if copy else None,
                                               target=tgt, threads="--no-threads" not in argv,
                                               reshape=shp, pose_style=style)))
