"""Shared master-scene builder for Blender-pipeline creatures from a rigged Meshy GLB (runs inside Blender).

Used by the fragment mobs (Glutkaefer, Eisschnepfe, Kiesel-Molch). The Fadenfuchs and Moosling builders keep
their own body import, texture masks and weights (approved assets) but take the scene, texture, material and
rig helpers from here; the Slime keeps its own builder. Everything creature-specific comes from
characters/<id>/character.json and the creature's actions.py:

- "source_model": the GLB (sha256 checked) without its UniRig armature and stray objects (drop_objects,
  checked), scaled from the real size (real_scale = metres per GLB unit) to master metres at the game's
  texel density (game_pixel_size) and centred on its ground contact ("centre": "body" = on its plan
  bounding box instead, for long creatures). The UniRig joints stay available as a guide for our own rig.
- "light": flat toon light steps on the baked base colour; pixelpost snaps the render to the palette.
- "glow" (optional): texel rules (colour limits, optionally limited to body parts by UniRig weight) whose
  texels render in the exact glow band colour, the game's glow source (dr_creature_crack_glow).
- "rig_setup" (optional until the rig gate): our own named bones from UniRig joints, leg IK with poles,
  weights mapped from the UniRig groups (weight_map), see build_rig / bind.

    Blender --background --factory-startup --python tools/blender_pixel/characters/<id>/build_master.py -- --save
"""
from __future__ import annotations

import hashlib
import importlib
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import blender_render_rig  # noqa: E402

importlib.reload(blender_render_rig)  # live MCP sessions keep modules cached between runs

LIGHT_MAX = 1.25  # ramp colours hold multiplier / LIGHT_MAX (a ramp stop cannot exceed 1)
TIMELINE_FPS = 24          # action timeline (keys >= 2 frames apart, pipeline style rule)
ROOT_DISPLAY_SIZE = 0.3    # direction-root empty, viewport only
CONTROL_BONE_LENGTH = 0.08  # IK and pole control bones (m)
ROOT_BONE_LENGTH = 0.2
STEEP_BONE_Z = 0.7         # |direction.z| above this: a limb bone (roll local Z forward)
POLE_SEARCH_TENTHS = (-1800, 1800, 5)  # pole-angle search range and step in 0.1 degrees
WEIGHT_EPS = 1e-4          # vertex weights below this are not stored
UV_EDGE_TOLERANCE = 0.05   # barycentric slack so glow texels along UV seams are not lost


# ---------------------------------------------------------------- scene helpers
def _collection(name: str, parent=None) -> bpy.types.Collection:
    col = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    parent = parent or bpy.context.scene.collection
    if col.name not in parent.children:
        parent.children.link(col)
    return col


def _link(obj, col) -> None:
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


def new_scene(char: dict) -> tuple[bpy.types.Scene, bpy.types.Collection, bpy.types.Collection, bpy.types.Object]:
    """Empty scene with the <prefix>, _GEO and _RIG collections and the direction root (rotated per facing).
    Returns (scene, geo collection, rig collection, root)."""
    prefix = char["prefix"]
    reset_scene()
    scene = bpy.context.scene
    scene.name = prefix
    top = _collection(prefix)
    geo_col = _collection(f"{prefix}_GEO", top)
    rig_col = _collection(f"{prefix}_RIG", top)
    root = bpy.data.objects.new(char["direction_root"], None)
    root.empty_display_type = "ARROWS"
    root.empty_display_size = ROOT_DISPLAY_SIZE
    rig_col.objects.link(root)
    return scene, geo_col, rig_col, root


def save_blend_copy(path: Path, images: list[bpy.types.Image]) -> None:
    """Save a self-contained copy (variants and checks): the textures packed, the master untouched."""
    path.parent.mkdir(parents=True, exist_ok=True)
    for img in images:
        img.pack()
    bpy.ops.wm.save_as_mainfile(filepath=str(path), copy=True, compress=True)
    for img in images:
        img.unpack(method="REMOVE")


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


# ---------------------------------------------------------------- import
def master_scale(char: dict, profile: dict) -> float:
    """Master metres per GLB unit: real size x (profile metres per px / game pixel size), so a game sprite
    at game_pixel_size shows the creature at its real size."""
    src = char["source_model"]
    master_per_real = (profile["ortho_scale"] / profile["logical_width"]) / src["game_pixel_size"]
    return src["real_scale"] * master_per_real


def import_body(char: dict, col, profile: dict) -> tuple[bpy.types.Object, bpy.types.Image, dict, dict]:
    """Returns (body, base colour image, UniRig joints in master metres, info)."""
    src = char["source_model"]
    prefix = char["prefix"]
    path = REPO / src["file"]
    if hashlib.sha256(path.read_bytes()).hexdigest() != src["sha256"]:
        raise ValueError(f"source model changed: {src['file']}")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before]
    body = next(o for o in new if o.name == src["object"])
    dropped = sorted(o.name for o in new if o is not body)
    if dropped != sorted(src["drop_objects"]):
        raise ValueError(f"unexpected GLB objects {dropped}, expected {sorted(src['drop_objects'])}")
    arm = next((o for o in new if o.type == "ARMATURE"), None)
    joints_src = {}
    if arm is not None:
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
    mesh = body.data
    body.name = f"{prefix}_GEO_body"
    mesh.name = f"{prefix}_body_mesh"
    _link(body, col)
    mesh.transform(mw)
    body.matrix_world = Matrix.Identity(4)
    tex = next(n.image for m in mesh.materials if m and m.node_tree for n in m.node_tree.nodes
               if n.type == "TEX_IMAGE" and any(l.to_socket.name == "Base Color" for o in n.outputs for l in o.links))
    tex.name = f"{prefix}_source_base"
    mesh.materials.clear()
    for m in list(bpy.data.materials):
        if m.users == 0:
            bpy.data.materials.remove(m)

    s = master_scale(char, profile)
    co = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    z0 = co[:, 2].min()
    # the pivot: the centre of the ground contact (feet), of the whole body for long creatures whose feet
    # sit far off their middle (source_model "centre": "body"), or the mean of UniRig joints
    # ({"joints": [...]}, e.g. a bird whose tail tip touches the ground behind it)
    centre = src.get("centre")
    if isinstance(centre, dict):
        pts = [joints_src[j] for j in centre["joints"]]
        cx, cy = sum(p.x for p in pts) / len(pts), sum(p.y for p in pts) / len(pts)
    else:
        base = co if centre == "body" else co[co[:, 2] <= z0 + src["ground_band"] * (co[:, 2].max() - z0)]
        cx, cy = (base[:, 0].max() + base[:, 0].min()) / 2, (base[:, 1].max() + base[:, 1].min()) / 2
    off = Vector((cx, cy, z0))
    to_master = Matrix.Diagonal((s, s, s, 1.0)) @ Matrix.Translation(-off)
    mesh.transform(to_master)
    joints = {k: to_master @ v for k, v in joints_src.items()}
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.update()
    dims = [round(d, 4) for d in body.dimensions]
    real = [round(d * src["real_scale"] / s, 3) for d in body.dimensions]
    info = {"master_scale": round(s, 5), "dimensions_master_m": dims, "dimensions_real_m": real,
            "faces": len(mesh.polygons), "dropped": dropped,
            "ground_centre_source": [round(v, 4) for v in off]}
    return body, tex, joints, info


def base_texture(char: dict, src: bpy.types.Image) -> np.ndarray:
    """The GLB base colour at source_model "texture_size", opaque (rows bottom-up like the image)."""
    size = char["source_model"]["texture_size"]
    img = src.copy()
    img.scale(size, size)
    px = _pixels(img)
    bpy.data.images.remove(img)
    px[..., 3] = 1.0
    return px


def drop_glb_images(source_tex: bpy.types.Image) -> None:
    """Remove the GLB's source base colour and its unused metallic/roughness and normal maps."""
    bpy.data.images.remove(source_tex)
    for img in list(bpy.data.images):
        if img.users == 0:
            bpy.data.images.remove(img)


def _srgb_to_linear(c: float) -> float:
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


# ---------------------------------------------------------------- glow mask
def _hsv(px: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb = px[..., :3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = mx - mn
    sat = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0.0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    safe = np.maximum(d, 1e-6)
    hue = np.where(mx == r, ((g - b) / safe) % 6.0, np.where(mx == g, (b - r) / safe + 2.0, (r - g) / safe + 4.0))
    return hue * 60.0, sat, mx


def _group_weight(body, names: list[str]) -> np.ndarray:
    """Per-vertex sum of the GLB's UniRig weights of the listed groups."""
    n = len(body.data.vertices)
    wanted = set(names)
    idx = {g.index for g in body.vertex_groups if g.name in wanted}
    w = np.zeros(n)
    for v in body.data.vertices:
        for g in v.groups:
            if g.group in idx:
                w[v.index] += g.weight
    return w


def _uv_area(body, vertex_ok: np.ndarray, size: int) -> np.ndarray:
    """Texels covered (in UV space) by the triangles whose three vertices are all vertex_ok."""
    mesh = body.data
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.data
    area = np.zeros((size, size), dtype=bool)
    for t in mesh.loop_triangles:
        if not all(vertex_ok[v] for v in t.vertices):
            continue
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
        tol = UV_EDGE_TOLERANCE
        inside = (b1 >= -tol) & (b2 >= -tol) & (b1 + b2 <= 1.0 + tol)
        pts = q[inside].astype(int)
        area[pts[:, 1], pts[:, 0]] = True
    return area


def glow_mask(char: dict, body, px: np.ndarray) -> tuple[np.ndarray, dict]:
    """character.json "glow" "rules" (OR-ed): colour limits on the base texture (hue [lo, hi] degrees,
    min_sat, max_sat, min_value), optionally only on the body parts whose GLB UniRig weight over
    "bones" reaches "min_weight" and never where "exclude_bones" reach it. Returns the texel mask
    (rows bottom-up like the image) and the texel count per rule."""
    cfg = char.get("glow")
    size = px.shape[0]
    mask = np.zeros((size, size), dtype=bool)
    stats = {}
    if not cfg:
        return mask, stats
    hue, sat, val = _hsv(px)
    for rule in cfg["rules"]:
        lo, hi = rule.get("hue", [0.0, 360.0])
        colour = ((hue >= lo) & (hue <= hi) if lo <= hi else (hue >= lo) | (hue <= hi))
        colour &= (sat >= rule.get("min_sat", 0.0)) & (sat <= rule.get("max_sat", 1.0))
        colour &= val >= rule.get("min_value", 0.0)
        if "bones" in rule:
            colour &= _uv_area(body, _group_weight(body, rule["bones"]) >= rule.get("min_weight", 0.5), size)
        if "exclude_bones" in rule:
            colour &= ~_uv_area(body, _group_weight(body, rule["exclude_bones"]) >= rule.get("min_weight", 0.5), size)
        stats[rule["name"]] = int(colour.sum())
        mask |= colour
    return mask, stats


# ---------------------------------------------------------------- material
def build_material(char: dict, base: bpy.types.Image, glow: bpy.types.Image | None = None) -> bpy.types.Material:
    """Flat toon light: diffuse -> Shader to RGB -> constant ramp of multipliers on the texture colour.
    Glow texels (the mask's red channel: glow rules, Fadenfuchs threads, Moosling cracks) are emitted in the
    exact style "energy_band" colour (the game's glow source)."""
    prefix = char["prefix"]
    mat = bpy.data.materials.new(f"{prefix}_MAT_toon")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    L = nt.links.new
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (1200, 0)
    uv = nt.nodes.new("ShaderNodeUVMap"); uv.location = (-900, 200)
    uv.uv_map = char.get("uv_map", "UVMap")
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-650, 250)
    tex.image = base; tex.interpolation = "Linear"; tex.name = f"{prefix}_base"
    L(uv.outputs[0], tex.inputs["Vector"])
    diff = nt.nodes.new("ShaderNodeBsdfDiffuse"); diff.location = (-900, -100)
    d2rgb = nt.nodes.new("ShaderNodeShaderToRGB"); d2rgb.location = (-700, -100)
    L(diff.outputs[0], d2rgb.inputs[0])
    bw = nt.nodes.new("ShaderNodeRGBToBW"); bw.location = (-520, -100)
    L(d2rgb.outputs["Color"], bw.inputs[0])
    ramp_node = nt.nodes.new("ShaderNodeValToRGB"); ramp_node.location = (-340, -100)
    ramp_node.name = f"{prefix}_light_steps"
    ramp = ramp_node.color_ramp
    ramp.interpolation = "CONSTANT"
    while len(ramp.elements) > 1:
        ramp.elements.remove(ramp.elements[-1])
    for i, (pos, mult) in enumerate(char["light"]["steps"]):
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
    colour_out = lit.outputs[0]
    if glow is not None:
        gtex = nt.nodes.new("ShaderNodeTexImage"); gtex.location = (-650, -400)
        gtex.image = glow; gtex.interpolation = "Closest"; gtex.name = f"{prefix}_glow"
        L(uv.outputs[0], gtex.inputs["Vector"])
        gsep = nt.nodes.new("ShaderNodeSeparateColor"); gsep.location = (-350, -400)
        L(gtex.outputs["Color"], gsep.inputs[0])
        mix = nt.nodes.new("ShaderNodeMix"); mix.location = (620, 100)
        mix.data_type = "RGBA"; mix.name = f"{prefix}_glow_mix"
        L(gsep.outputs["Red"], mix.inputs["Factor"])
        L(lit.outputs[0], mix.inputs[6])
        r, g, b = char["bands"][char["style"]["energy_band"]]
        mix.inputs[7].default_value = (_srgb_to_linear(r), _srgb_to_linear(g), _srgb_to_linear(b), 1.0)
        colour_out = mix.outputs[2]
    emit = nt.nodes.new("ShaderNodeEmission"); emit.location = (900, 0)
    L(colour_out, emit.inputs["Color"])
    emit.inputs["Strength"].default_value = 1.0
    L(emit.outputs[0], out.inputs["Surface"])
    return mat


# ---------------------------------------------------------------- rig
def _smooth(a: float, b: float, x: np.ndarray) -> np.ndarray:
    """Smoothstep from 0 at a to 1 at b."""
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _joint(joints: dict, ref) -> Vector:
    """A rig_setup joint: "Bone_NNN.head" / ".tail" of the UniRig guide, [x, y, z] master metres,
    {"ground": ref} (the point on z = 0 below ref) or {"mix": [ref_a, ref_b, t]}."""
    if isinstance(ref, dict):
        if "ground" in ref:
            v = _joint(joints, ref["ground"])
            return Vector((v.x, v.y, 0.0))
        a, b, t = ref["mix"]
        return _joint(joints, a).lerp(_joint(joints, b), t)
    if isinstance(ref, list):
        return Vector(ref)
    return joints[ref].copy()


def _calibrate_pole(rig, con, chain: list[str]) -> float:
    """Pole angle that keeps the rest pose unchanged (searched, so it holds for any proportions)."""
    best = (0.0, 1e9)
    for tenth in range(*POLE_SEARCH_TENTHS):
        con.pole_angle = math.radians(tenth / 10)
        bpy.context.view_layer.update()
        err = 0.0
        for n in chain:
            q = rig.pose.bones[n].matrix.to_quaternion()
            err += q.rotation_difference(rig.data.bones[n].matrix_local.to_quaternion()).angle
        if err < best[1]:
            best = (con.pole_angle, err)
    return best[0]


def build_rig(char: dict, joints: dict, col, root_obj) -> bpy.types.Object:
    """Own named rig from character.json "rig_setup": bones [name, head, tail, parent, deform] and legs
    {chain, foot, ik, pole, pole_offset} (foot IK with a pole at the knee + pole_offset, pole angle
    auto-calibrated)."""
    cfg = char["rig_setup"]
    prefix = char["prefix"]
    arm = bpy.data.armatures.new(f"{prefix}_rig_data")
    arm.display_type = "OCTAHEDRAL"
    rig = bpy.data.objects.new(char["rig"], arm)
    col.objects.link(rig)
    rig.parent = root_obj
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones
    root = eb.new("ROOT"); root.head = (0, 0, 0); root.tail = (0, ROOT_BONE_LENGTH, 0); root.use_deform = False
    for name, head, tail, parent, deform in cfg["bones"]:
        b = eb.new(name)
        b.head, b.tail = _joint(joints, head), _joint(joints, tail)
        b.parent = eb[parent]
        b.use_deform = deform
        b.use_connect = False
    for leg in cfg.get("legs", []):
        foot = eb[leg["foot"]]
        ik = eb.new(leg["ik"])
        ik.head = foot.head.copy(); ik.tail = foot.head + Vector((0.0, -CONTROL_BONE_LENGTH, 0.0))
        ik.parent = eb["ROOT"]; ik.use_deform = False
        foot.parent = ik
        mid = eb[leg["chain"][1]].head if len(leg["chain"]) > 1 else eb[leg["chain"][0]].tail
        pole = eb.new(leg["pole"])
        off = Vector(leg["pole_offset"])
        pole.head = mid + off; pole.tail = mid + off + Vector((0.0, 0.0, CONTROL_BONE_LENGTH))
        pole.parent = eb["ROOT"]; pole.use_deform = False
    # rolls: steep bones local Z forward (-Y): rot X = pitch, rot Z = side swing;
    # flat bones local Z up: rot X = pitch, rot Z = turn; controls Z up
    for b in eb:
        d = (b.tail - b.head).normalized()
        steep = abs(d.z) > STEEP_BONE_Z and not b.name.startswith(("IK_", "POLE_"))
        b.align_roll(Vector((0.0, -1.0, 0.0)) if steep else Vector((0.0, 0.0, 1.0)))
    bpy.ops.object.mode_set(mode="OBJECT")
    pb = rig.pose.bones
    for leg in cfg.get("legs", []):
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


def assign_weights(body, rig, weights: dict[str, np.ndarray]) -> dict:
    """Replace the vertex groups by `weights` (bone -> per-vertex weight, weights <= WEIGHT_EPS dropped) and
    deform the body with the rig. Returns the vertex count per bone."""
    body.vertex_groups.clear()
    stats = {}
    for name, w in weights.items():
        vg = body.vertex_groups.new(name=name)
        idx = np.nonzero(w > WEIGHT_EPS)[0]
        for i in idx:
            vg.add([int(i)], float(w[i]), "REPLACE")
        stats[name] = int(len(idx))
    body.parent = rig
    mod = body.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    return stats


IDW = "_idw"  # weight_map target: share the weight among rig_setup "idw_bones" by inverse distance


def _seg_dist(co: np.ndarray, a: Vector, b: Vector) -> np.ndarray:
    a, b = np.array(a), np.array(b)
    ab = b - a
    t = np.clip(((co - a) @ ab) / max(ab @ ab, 1e-12), 0.0, 1.0)
    return np.linalg.norm(co - (a + t[:, None] * ab), axis=1)


def _smooth_box(co: np.ndarray, box: list[float], falloff: float) -> np.ndarray:
    """1 inside the box, smoothstep to 0 within `falloff` outside it."""
    lo, hi = np.array(box[:3]), np.array(box[3:])
    outside = np.maximum(np.maximum(lo - co, co - hi), 0.0)
    t = np.clip(1.0 - np.linalg.norm(outside, axis=1) / max(falloff, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def bind(char: dict, body, rig) -> dict:
    """Weights from the GLB's UniRig groups (rig_setup "weight_map": UniRig bone -> own bone or "_idw"; every
    unmapped group and every vertex without UniRig weight goes to "weight_default"). "_idw" shares go to
    "idw_bones" by inverse distance to the bone segments (power "idw_power"): the UniRig body bones rarely
    match our body split, and a smooth function of position keeps the Meshy mesh's loose shells together.
    "weight_regions" [{bone, box [x0,y0,z0,x1,y1,z1] master m, falloff m}] then hand the vertices inside a
    box to one bone (e.g. wing cases without a UniRig bone). Weights below WEIGHT_EPS are dropped and the
    rest renormalised per vertex."""
    cfg = char["rig_setup"]
    wmap, default = cfg["weight_map"], cfg["weight_default"]
    deform = {b.name for b in rig.data.bones if b.use_deform}
    named = {*wmap.values(), default, *cfg.get("idw_bones", []), *(r["bone"] for r in cfg.get("weight_regions", []))}
    unknown = sorted(named - deform - {IDW})
    if unknown:
        raise ValueError(f"rig_setup names no deform bone: {unknown}")
    mesh = body.data
    n = len(mesh.vertices)
    co = np.empty(n * 3)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    groups = {g.index: g.name for g in body.vertex_groups}
    out: dict[str, np.ndarray] = {default: np.zeros(n)}
    for v in mesh.vertices:
        for g in v.groups:
            own = wmap.get(groups[g.group], default)
            out.setdefault(own, np.zeros(n))[v.index] += g.weight
    out[default][sum(out.values()) < WEIGHT_EPS] = 1.0
    if IDW in out:
        share = out.pop(IDW)
        bones = {b.name: b for b in rig.data.bones}
        inv = {name: 1.0 / np.maximum(_seg_dist(co, bones[name].head_local, bones[name].tail_local), WEIGHT_EPS)
               ** cfg["idw_power"] for name in cfg["idw_bones"]}
        isum = sum(inv.values())
        for name, w in inv.items():
            out.setdefault(name, np.zeros(n))[:] += share * w / isum
    for region in cfg.get("weight_regions", []):
        k = _smooth_box(co, region["box"], region["falloff"])
        total = sum(out.values())
        for name in out:
            out[name] *= 1.0 - k
        out.setdefault(region["bone"], np.zeros(n))[:] += k * total
    for w in out.values():
        w[w < WEIGHT_EPS] = 0.0
    total = np.maximum(sum(out.values()), WEIGHT_EPS)
    body.vertex_groups.clear()
    stats = {}
    for name, w in out.items():
        w = w / total
        vg = body.vertex_groups.new(name=name)
        idx = np.nonzero(w > 0.0)[0]
        for i in idx:
            vg.add([int(i)], float(w[i]), "REPLACE")
        stats[name] = int(len(idx))
    body.parent = rig
    mod = body.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    return stats


# ---------------------------------------------------------------- main
def build(char_dir: Path, save: bool = False, pose_style: dict | None = None, save_copy: Path | None = None) -> dict:
    char = json.loads((char_dir / "character.json").read_text())
    scene, geo_col, rig_col, root = new_scene(char)
    profile = blender_render_rig.load_profile(char["profile"])
    body, source_tex, joints, info = import_body(char, geo_col, profile)
    body.parent = root
    blender_render_rig.build_render_rig(scene, profile, target=root)
    scene.render.fps = TIMELINE_FPS

    tex_dir = (REPO / char["blend"]).parent / "textures"
    px = base_texture(char, source_tex)
    base = _save_png(px, tex_dir / f"{char['character']}_base.png", non_color=False)
    glow_img = None
    if char.get("glow"):
        mask, info["glow_texels"] = glow_mask(char, body, px)
        gpx = np.zeros(px.shape, dtype=np.float32)
        gpx[..., 0] = mask
        gpx[..., 3] = 1.0
        glow_img = _save_png(gpx, tex_dir / f"{char['character']}_glow.png", non_color=True)
    body.data.materials.append(build_material(char, base, glow_img))
    drop_glb_images(source_tex)

    if "rig_setup" in char:
        rig = build_rig(char, joints, rig_col, root)
        info["weights"] = bind(char, body, rig)
        info["bones"] = [b.name for b in rig.data.bones]
        sys.path.insert(0, str(char_dir))
        actions = importlib.import_module("actions")
        importlib.reload(actions)
        info["actions"] = actions.build_all(rig, pose_style)
    else:
        info["joints"] = {k: [round(c, 4) for c in v] for k, v in sorted(joints.items())}

    result = {"objects": sorted(o.name for o in bpy.data.objects), "body": info}
    if save_copy is not None:  # a variant (e.g. a pose-style comparison) with its textures packed in
        Path(save_copy).parent.mkdir(parents=True, exist_ok=True)
        images = [img for img in bpy.data.images if img.filepath]
        for img in images:
            img.pack()
        bpy.ops.wm.save_as_mainfile(filepath=str(save_copy), copy=True, compress=True)
        for img in images:
            img.unpack(method="REMOVE")
        result["saved_copy"] = str(save_copy)
    if save:
        path = REPO / char["blend"]
        path.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(path), relative_remap=True, compress=True)
        result["saved"] = str(path)
    return result


def main(char_dir: Path) -> None:
    """--save (the master), --save-copy=<path> (a variant blend), --style=<json pose_style for every clip>."""
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    style = next((json.loads(a.split("=", 1)[1]) for a in argv if a.startswith("--style=")), None)
    copy = next((Path(a.split("=", 1)[1]) for a in argv if a.startswith("--save-copy=")), None)
    print("CREATURE_BUILD", json.dumps(build(char_dir, save="--save" in argv, pose_style=style, save_copy=copy)))
