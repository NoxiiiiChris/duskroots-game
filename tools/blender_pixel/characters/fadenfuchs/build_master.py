"""Deterministic construction of the Fadenfuchs master scene (run inside Blender).

The saved `art/blender/creatures/fadenfuchs/fadenfuchs_master.blend` is the canonical
source of truth. The body is the user-supplied source model (character.json
"source_model"): the GLB mesh without its UniRig armature and the stray Icosphere,
scaled to the target size and centred on its ground contact. The material keeps the
baked base colour and adds flat toon light steps; the cream thread lines (missing
from the GLB texture) are projected from the user's 8-view reference onto the rest
mesh (character.json "threads") and painted in the exact thread band (the game glow
source). pixelpost snaps everything else to the palette.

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

importlib.reload(actions)
importlib.reload(blender_render_rig)  # live MCP sessions keep modules cached between runs
build_render_rig = blender_render_rig.build_render_rig
load_profile = blender_render_rig.load_profile
set_direction = blender_render_rig.set_direction

CHAR = json.loads((HERE / "character.json").read_text())
BLEND_PATH = REPO / CHAR["blend"]
TEX_DIR = BLEND_PATH.parent / "textures"
BANDS = {k: tuple(v) for k, v in CHAR["bands"].items()}
NAMES = {"N": "north", "NE": "northeast", "E": "east", "SE": "southeast",
         "S": "south", "SW": "southwest", "W": "west", "NW": "northwest"}


# ---------------------------------------------------------------- scene helpers
def _collection(name: str, parent=None) -> bpy.types.Collection:
    col = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    parent = parent or bpy.context.scene.collection
    if col.name not in parent.children:
        parent.children.link(col)
    return col


def _link(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def reset_scene() -> None:
    """Remove all scene content so the build is reproducible in a live session too."""
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.cameras,
                 bpy.data.lights, bpy.data.actions, bpy.data.images, bpy.data.worlds):
        for block in list(coll):
            coll.remove(block)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)


# ---------------------------------------------------------------- textures
def _luma(rgb: np.ndarray) -> np.ndarray:
    return rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114


def _save_png(pixels: np.ndarray, path: Path, non_color: bool) -> bpy.types.Image:
    h, w = pixels.shape[:2]
    img = bpy.data.images.new(path.stem, w, h, alpha=True)
    img.pixels.foreach_set(pixels.astype(np.float32).ravel())
    path.parent.mkdir(parents=True, exist_ok=True)
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    out = bpy.data.images.load(str(path), check_existing=False)
    out.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return out


def _pixels(img: bpy.types.Image) -> np.ndarray:
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)  # stored (sRGB-encoded) values, rows bottom-up
    return px.reshape(h, w, 4)


def base_texture(src: bpy.types.Image) -> np.ndarray:
    size = CHAR["source_model"]["texture_size"]
    img = src.copy()
    img.scale(size, size)
    px = _pixels(img)
    bpy.data.images.remove(img)
    px[..., 3] = 1.0
    return px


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
    body_luma = _luma(base_px[..., :3])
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
    base = _save_png(px, tex_dir / "fadenfuchs_base.png", non_color=False)
    mask = np.zeros(px.shape, dtype=np.float32)
    mask[..., 0] = threads
    mask[..., 3] = 1.0
    return base, _save_png(mask, tex_dir / "fadenfuchs_threads.png", non_color=True)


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


JOINTS: dict[str, Vector] = {}  # UniRig bone heads/tails in master metres (set by import_body)


def import_body(col, profile: dict, target: dict, reshape: dict | None = None
                ) -> tuple[bpy.types.Object, bpy.types.Image, dict]:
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
    _link(body, col)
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
    JOINTS.clear()
    JOINTS.update({k: to_master @ v for k, v in joints_src.items()})
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.update()
    info = {"scale": round(s, 5), "target": target, "reshape": reshape, "dimensions_m": [round(d, 4) for d in body.dimensions],
            "faces": len(mesh.polygons), "dropped": dropped,
            "ground_centre_source_m": [round(v, 4) for v in off]}
    return body, tex, info


# ---------------------------------------------------------------- material
def _srgb_to_linear(c: float) -> float:
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _rgba(key: str):
    r, g, b = BANDS[key]
    return (_srgb_to_linear(r), _srgb_to_linear(g), _srgb_to_linear(b), 1.0)


LIGHT_MAX = 1.25  # ramp colours hold multiplier / LIGHT_MAX (a ramp stop cannot exceed 1)


def build_material(base: bpy.types.Image, threads: bpy.types.Image) -> bpy.types.Material:
    mat = bpy.data.materials.new("FADENFUCHS_MAT_toon")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    L = nt.links.new
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (1200, 0)

    uv = nt.nodes.new("ShaderNodeUVMap"); uv.location = (-900, 200)
    uv.uv_map = CHAR.get("uv_map", "UVMap")
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-650, 250)
    tex.image = base; tex.interpolation = "Linear"; tex.name = "FADENFUCHS_base"
    L(uv.outputs[0], tex.inputs["Vector"])

    diff = nt.nodes.new("ShaderNodeBsdfDiffuse"); diff.location = (-900, -100)
    d2rgb = nt.nodes.new("ShaderNodeShaderToRGB"); d2rgb.location = (-700, -100)
    L(diff.outputs[0], d2rgb.inputs[0])
    bw = nt.nodes.new("ShaderNodeRGBToBW"); bw.location = (-520, -100)
    L(d2rgb.outputs["Color"], bw.inputs[0])
    ramp_node = nt.nodes.new("ShaderNodeValToRGB"); ramp_node.location = (-340, -100)
    ramp_node.name = "FADENFUCHS_light_steps"
    ramp = ramp_node.color_ramp
    ramp.interpolation = "CONSTANT"
    steps = CHAR["light"]["steps"]
    while len(ramp.elements) > 1:
        ramp.elements.remove(ramp.elements[-1])
    for i, (pos, mult) in enumerate(steps):
        e = ramp.elements[0] if i == 0 else ramp.elements.new(pos)
        e.position = pos
        g = mult / LIGHT_MAX
        e.color = (g, g, g, 1.0)
    L(bw.outputs[0], ramp_node.inputs[0])
    sep = nt.nodes.new("ShaderNodeRGBToBW"); sep.location = (-60, -100)
    L(ramp_node.outputs["Color"], sep.inputs[0])
    gain = nt.nodes.new("ShaderNodeMath"); gain.location = (120, -100)
    gain.operation = "MULTIPLY"; gain.inputs[1].default_value = LIGHT_MAX
    L(sep.outputs[0], gain.inputs[0])
    lit = nt.nodes.new("ShaderNodeVectorMath"); lit.location = (320, 150)
    lit.operation = "SCALE"
    L(tex.outputs["Color"], lit.inputs[0])
    L(gain.outputs[0], lit.inputs["Scale"])

    ttex = nt.nodes.new("ShaderNodeTexImage"); ttex.location = (-650, -400)
    ttex.image = threads; ttex.interpolation = "Closest"; ttex.name = "FADENFUCHS_threads"
    L(uv.outputs[0], ttex.inputs["Vector"])
    tsep = nt.nodes.new("ShaderNodeSeparateColor"); tsep.location = (-350, -400)
    L(ttex.outputs["Color"], tsep.inputs[0])
    thread = nt.nodes.new("ShaderNodeMix"); thread.location = (620, 100)
    thread.data_type = "RGBA"; thread.name = "FADENFUCHS_thread"
    L(tsep.outputs["Red"], thread.inputs["Factor"])
    L(lit.outputs[0], thread.inputs[6])
    thread.inputs[7].default_value = _rgba("thread")

    emit = nt.nodes.new("ShaderNodeEmission"); emit.location = (900, 0)
    L(thread.outputs[2], emit.inputs["Color"])
    emit.inputs["Strength"].default_value = 1.0
    L(emit.outputs[0], out.inputs["Surface"])
    return mat


# ---------------------------------------------------------------- rig
def _joint(ref) -> Vector:
    """A rig_setup joint: "Bone_NNN.head" / ".tail" of the UniRig guide, [x, y, z] master metres,
    or {"ground": ref} (the point on z = 0 below ref)."""
    if isinstance(ref, dict):
        v = _joint(ref["ground"])
        return Vector((v.x, v.y, 0.0))
    if isinstance(ref, list):
        return Vector(ref)
    return JOINTS[ref].copy()


def _calibrate_pole(rig, con, chain: list[str]) -> float:
    """Pole angle that keeps the rest pose unchanged (searched, so it holds for any proportions)."""
    best = (0.0, 1e9)
    for tenth in range(-1800, 1800, 5):
        con.pole_angle = math.radians(tenth / 10)
        bpy.context.view_layer.update()
        err = 0.0
        for n in chain:
            q = rig.pose.bones[n].matrix.to_quaternion()
            err += q.rotation_difference(rig.data.bones[n].matrix_local.to_quaternion()).angle
        if err < best[1]:
            best = (con.pole_angle, err)
    return best[0]


def build_rig(col, root_obj) -> bpy.types.Object:
    """Own named rig (user decision 2026-09-26, hybrid): joints from the UniRig guide
    (character.json "rig_setup" "bones"), paw IK with pole per leg."""
    cfg = CHAR["rig_setup"]
    arm = bpy.data.armatures.new("FADENFUCHS_rig_data")
    arm.display_type = "OCTAHEDRAL"
    rig = bpy.data.objects.new("FADENFUCHS_RIG", arm)
    col.objects.link(rig)
    rig.parent = root_obj
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones
    root = eb.new("ROOT"); root.head = (0, 0, 0); root.tail = (0, 0.2, 0); root.use_deform = False
    for name, head, tail, parent, deform in cfg["bones"]:
        b = eb.new(name)
        b.head, b.tail = _joint(head), _joint(tail)
        b.parent = eb[parent]
        b.use_deform = deform
        b.use_connect = False
    for leg in cfg["legs"]:
        paw = eb[leg["paw"]]
        ik = eb.new(leg["ik"])
        ik.head = paw.head.copy(); ik.tail = paw.head + Vector((0.0, -0.08, 0.0))
        ik.parent = eb["ROOT"]; ik.use_deform = False
        paw.parent = ik
        mid = eb[leg["chain"][1]].head
        pole = eb.new(leg["pole"])
        off = Vector((0.0, leg["pole_y"], 0.0))
        pole.head = mid + off; pole.tail = mid + off + Vector((0.0, 0.0, 0.08))
        pole.parent = eb["ROOT"]; pole.use_deform = False
    # rolls: steep bones (legs, ears, tail) local Z forward (-Y): rot X = pitch, rot Z = side swing;
    # flat bones (hips, spine, neck, head) local Z up: rot X = pitch, rot Z = turn; controls Z up
    for b in eb:
        d = (b.tail - b.head).normalized()
        steep = abs(d.z) > 0.7 and not b.name.startswith(("IK_", "POLE_"))
        b.align_roll(Vector((0.0, -1.0, 0.0)) if steep else Vector((0.0, 0.0, 1.0)))
    bpy.ops.object.mode_set(mode="OBJECT")
    pb = rig.pose.bones
    for leg in cfg["legs"]:
        c = pb[leg["chain"][-1]].constraints.new("IK")
        c.target = rig; c.subtarget = leg["ik"]
        c.pole_target = rig; c.pole_subtarget = leg["pole"]
        c.chain_count = len(leg["chain"])
        c.pole_angle = _calibrate_pole(rig, c, leg["chain"])
    for p in pb:
        p.rotation_mode = "XYZ"
    ctrl = arm.collections.new("CONTROLS")
    dfm = arm.collections.new("DEFORM")
    for b in arm.bones:
        (dfm if b.use_deform else ctrl).assign(b)
    return rig


def _smooth(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _seg_dist(co: np.ndarray, a: Vector, b: Vector) -> np.ndarray:
    a, b = np.array(a), np.array(b)
    ab = b - a
    t = np.clip(((co - a) @ ab) / max(ab @ ab, 1e-12), 0.0, 1.0)
    return np.linalg.norm(co - (a + t[:, None] * ab), axis=1)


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
        bones = leg["chain"] + [leg["paw"]]
        share = sum(raw[b] for b in bones)
        sharp = _smooth(*W["leg_share"], share)
        for b in bones:
            out[b] = sharp * raw[b] / np.maximum(share, 1e-9)
    legs = np.clip(sum(out.values()), 0.0, 1.0)
    out = {b: w / np.maximum(sum(out.values()), 1.0) for b, w in out.items()}
    bones = {b.name: b for b in rig.data.bones}
    inv = {}
    for name in W["idw_bones"]:
        b = bones[name]
        d = _seg_dist(co, b.head_local, b.tail_local)
        inv[name] = 1.0 / np.maximum(d, 1e-4) ** W["idw_power"]
    isum = sum(inv.values())
    for name, v in inv.items():
        out[name] = (1.0 - legs) * v / isum
    return out


def bind(body, rig) -> dict:
    weights = rig_weights(body, rig)
    body.vertex_groups.clear()  # the UniRig groups were only the leg-weight source
    stats = {}
    for name, w in weights.items():
        vg = body.vertex_groups.new(name=name)
        idx = np.nonzero(w > 1e-4)[0]
        for i in idx:
            vg.add([int(i)], float(w[i]), "REPLACE")
        stats[name] = int(len(idx))
    body.parent = rig
    mod = body.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    return stats


# ---------------------------------------------------------------- main
def build(save: bool = False, save_copy: Path | None = None, target: str | dict | None = None,
          threads: bool = True, reshape: str | None = None, pose_style: dict | None = None) -> dict:
    """target: a name of source_model "targets" (e.g. "juvenile") or a dict ({"height_px": ..}); default
    source_model "target" (the adult).
    reshape: a name of source_model "reshapes"; default source_model "reshape" (none when absent)."""
    reset_scene()
    scene = bpy.context.scene
    scene.name = "FADENFUCHS"
    char = _collection("FADENFUCHS")
    geo_col = _collection("FADENFUCHS_GEO", char)
    rig_col = _collection("FADENFUCHS_RIG", char)

    root = bpy.data.objects.new("FADENFUCHS_ROOT", None)  # direction root: rotated per facing
    root.empty_display_type = "ARROWS"
    root.empty_display_size = 0.3
    rig_col.objects.link(root)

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
    body, source_tex, body_info = import_body(geo_col, profile, target, shape)
    body_info["reshape"] = shape_name
    body.parent = root
    build_render_rig(scene, profile, target=root)
    scene.render.fps = 24

    px = base_texture(source_tex)
    if threads:
        mask, body_info["threads"] = project_reference_threads(scene, root, body, px)
    else:
        mask = np.zeros(px.shape[:2], dtype=bool)
    body_info["thread_texels"] = int(mask.sum())
    tex_dir = TEX_DIR if save_copy is None else Path(save_copy).with_suffix("") / "textures"
    base, thread_img = save_textures(px, mask, tex_dir)
    body.data.materials.append(build_material(base, thread_img))
    bpy.data.images.remove(source_tex)
    for img in list(bpy.data.images):  # the GLB's metallic/roughness and normal maps
        if img.users == 0:
            bpy.data.images.remove(img)

    rig = build_rig(rig_col, root)
    body_info["weights"] = bind(body, rig)
    body_info["bones"] = [b.name for b in rig.data.bones]
    info_actions = actions.build_all(rig, pose_style)

    info = {"objects": sorted(o.name for o in bpy.data.objects), "body": body_info, "actions": info_actions}
    if save_copy is not None:
        Path(save_copy).parent.mkdir(parents=True, exist_ok=True)
        for img in (base, thread_img):
            img.pack()
        bpy.ops.wm.save_as_mainfile(filepath=str(save_copy), copy=True, compress=True)
        for img in (base, thread_img):
            img.unpack(method="REMOVE")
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
