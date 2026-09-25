"""Deterministic construction of the Slime master scene (run inside Blender).

The saved `art/blender/creatures/slime/slime_master.blend` is the canonical
source of truth. The body is the user-supplied source model (character.json
"source_model", imported 1:1), scaled to the South reference width and placed
on the ground plane. Eyes are a face attribute from the measured eye grooves.
The material is a grey toon/gel shader whose output is exactly the character.json
bands; the game maps those greys onto element ramps.

    Blender --background --factory-startup --python build_master.py -- --save
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent.parent))

import importlib  # noqa: E402

import actions  # noqa: E402
import blender_render_rig  # noqa: E402

# live MCP sessions keep modules cached between runs
importlib.reload(actions)
importlib.reload(blender_render_rig)
build_render_rig = blender_render_rig.build_render_rig
load_profile = blender_render_rig.load_profile

CHAR = json.loads((HERE / "character.json").read_text())
BLEND_PATH = REPO / CHAR["blend"]
BANDS = {k: tuple(v) for k, v in CHAR["bands"].items()}
EYE_ATTR = "slime_eye"
EYE_MASK_PATH = BLEND_PATH.parent / "textures" / "slime_eyes_ref.png"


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


# ---------------------------------------------------------------- geometry
def _in_eye(x: float, z: float) -> bool:
    """Arch per eye (source coordinates): straight sides, semicircular top."""
    x0, x1 = CHAR["eye_regions"]["x_abs"]
    z0, z1 = CHAR["eye_regions"]["z"]
    ax = abs(x)
    if not (x0 <= ax <= x1 and z0 <= z <= z1):
        return False
    r = (x1 - x0) / 2
    zc = z1 - r
    return z <= zc or (ax - (x0 + r)) ** 2 + (z - zc) ** 2 <= r * r


def reshape(mesh, shape: dict) -> None:
    """Optional shape adaption toward the reference (source coordinates, z from -h to +h):
    `flatten` scales the height, `bulge` widens the lower body (peak at `bulge_at` of the
    height), the width is renormalised afterwards by the reference-width scaling."""
    zs = [v.co.z for v in mesh.vertices]
    z0, z1 = min(zs), max(zs)
    for v in mesh.vertices:
        t = (v.co.z - z0) / (z1 - z0)
        k = 1.0 + shape.get("bulge", 0.0) * max(0.0, 1.0 - abs(t - shape.get("bulge_at", 0.2)) / 0.45)
        v.co.x *= k
        v.co.y *= k
        v.co.z = z0 + (v.co.z - z0) * shape.get("flatten", 1.0)


def import_body(col, profile: dict, shape: dict | None = None) -> bpy.types.Object:
    src = CHAR["source_model"]
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(REPO / src["file"]))
    new = [o for o in bpy.data.objects if o not in before]
    body = next(o for o in new if o.name == src["object"])
    for o in new:
        if o is not body:
            bpy.data.objects.remove(o)
    body.name = "SLIME_GEO_body"
    body.data.name = "SLIME_body_mesh"
    _link(body, col)
    mesh = body.data
    mesh.transform(body.matrix_world)
    body.matrix_world = Matrix.Identity(4)
    for m in list(mesh.materials):
        if m and m.users <= 1:
            bpy.data.materials.remove(m)
    mesh.materials.clear()
    for img in list(bpy.data.images):
        if img.users == 0:
            bpy.data.images.remove(img)

    # eyes: face attribute from the measured grooves (source coordinates, before scaling)
    attr = mesh.attributes.get(EYE_ATTR) or mesh.attributes.new(EYE_ATTR, "FLOAT", "FACE")
    eye_faces = 0
    for poly in mesh.polygons:
        c = poly.center
        hit = c.y < 0.0 and _in_eye(c.x, c.z)
        attr.data[poly.index].value = 1.0 if hit else 0.0
        eye_faces += hit

    if shape:
        reshape(mesh, shape)
    # scale to the reference width, bottom on the ground plane, centred on the origin
    xs = [v.co.x for v in mesh.vertices]
    ys = [v.co.y for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    px_m = profile["ortho_scale"] / profile["logical_width"]
    s = src["target_width_px"] * px_m / (max(xs) - min(xs))
    off = Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, min(zs)))
    mesh.transform(Matrix.Diagonal((s, s, s, 1.0)) @ Matrix.Translation(-off))
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.update()
    dims = [round(d, 4) for d in body.dimensions]
    return body, {"scale": round(s, 5), "dimensions_m": dims, "faces": len(mesh.polygons), "eye_faces": eye_faces}


def project_reference_eyes(scene, body) -> tuple[bpy.types.Image, int]:
    """Eyes from the South reference: a South-camera projection UV (EYE_UV, rest mesh, front
    faces only) and a packed mask image of the reference eye pixels (Closest). South renders
    pixel-exact; the eyes stay on the surface in every direction and under deformation.
    Pixel grids match because the reference and the render share frame size and ground row."""
    ref = bpy.data.images.load(str(REPO / CHAR["canonical_reference"]), check_existing=False)
    w, h = ref.size
    px = list(ref.pixels)  # 8-bit PNG: stored sRGB values as floats, rows bottom-up
    bpy.data.images.remove(ref)
    eye = BANDS["eye"][0] / 255.0
    x0, y0, x1, y1 = CHAR["eye_regions"]["reference_box"]
    tmp = bpy.data.images.new("SLIME_eyes_tmp", w, h, alpha=False)
    out = [0.0] * (w * h * 4)
    count = 0
    for i in range(w * h):
        x, y = i % w, h - 1 - i // w
        hit = (x0 <= x < x1 and y0 <= y < y1 and px[i * 4 + 3] > 0.5 and abs(px[i * 4] - eye) < 0.01)
        out[i * 4:i * 4 + 4] = (1.0, 1.0, 1.0, 1.0) if hit else (0.0, 0.0, 0.0, 1.0)
        count += hit
    tmp.pixels = out
    EYE_MASK_PATH.parent.mkdir(parents=True, exist_ok=True)
    tmp.filepath_raw = str(EYE_MASK_PATH)
    tmp.file_format = "PNG"
    tmp.save()
    bpy.data.images.remove(tmp)
    mask = bpy.data.images.load(str(EYE_MASK_PATH), check_existing=False)
    mask.name = "SLIME_eyes_ref"
    mask.colorspace_settings.name = "Non-Color"

    bpy.context.view_layer.update()  # camera matrix_world is stale right after build_render_rig
    cam = scene.camera
    tr, _br, bl, tl = cam.data.view_frame(scene=scene)
    to_cam = cam.matrix_world.inverted() @ body.matrix_world
    mesh = body.data
    uv = mesh.uv_layers.get("EYE_UV") or mesh.uv_layers.new(name="EYE_UV")
    for poly in mesh.polygons:
        front = poly.normal.y < -0.2
        for li in poly.loop_indices:
            if not front:
                uv.data[li].uv = (-1.0, -1.0)
                continue
            c = to_cam @ mesh.vertices[mesh.loops[li].vertex_index].co
            uv.data[li].uv = ((c.x - tl.x) / (tr.x - tl.x), (c.y - bl.y) / (tl.y - bl.y))
    return mask, count



# ---------------------------------------------------------------- rig
# Blob rig (user decision 2026-09-25): COG at the ground centre (its scale squashes
# the whole body about the ground), a spine of BASE -> BODY -> TOP and four
# horizontal LOBE bones for bulges. Weights are procedural (height bands and
# direction lobes), so they are deterministic and smooth on the dense source mesh.
BAND = {"base_top": 0.50, "top_start": 0.55}   # height fractions (t = z / height)
LOBES = {"F": (0.0, -1.0), "B": (0.0, 1.0), "L": (1.0, 0.0), "R": (-1.0, 0.0)}  # .L = +X (Blender convention)
LOBE_T, LOBE_WIDTH, LOBE_MAX = 0.30, 0.50, 0.50  # broad and soft: a narrow lobe pinched a nose with a crease


def _smooth(a: float, b: float, x: float) -> float:
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def build_rig(col, root_obj, body) -> bpy.types.Object:
    zs = [v.co.z for v in body.data.vertices]
    xs = [v.co.x for v in body.data.vertices]
    h, r = max(zs), (max(xs) - min(xs)) / 2
    arm = bpy.data.armatures.new("SLIME_rig_data")
    arm.display_type = "OCTAHEDRAL"
    rig = bpy.data.objects.new("SLIME_RIG", arm)
    col.objects.link(rig)
    rig.parent = root_obj
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones

    def bone(name, head, tail, parent=None, deform=True, connect=False):
        b = eb.new(name)
        b.head, b.tail = head, tail
        if parent:
            b.parent = eb[parent]
            b.use_connect = connect
        b.use_deform = deform
        return b
    bone("ROOT", (0, 0, 0), (0, 0.25 * r, 0), deform=False)
    bone("COG", (0, 0, 0), (0, 0, 0.25 * h), "ROOT", deform=False)
    bone("BASE", (0, 0, 0), (0, 0, 0.40 * h), "COG")
    bone("BODY", (0, 0, 0.40 * h), (0, 0, 0.70 * h), "BASE", connect=True)
    bone("TOP", (0, 0, 0.70 * h), (0, 0, 1.00 * h), "BODY", connect=True)
    for key, (dx, dy) in LOBES.items():
        bone(f"LOBE.{key}", (0, 0, LOBE_T * h), (dx * 0.9 * r, dy * 0.9 * r, LOBE_T * h), "BASE")
    for b in eb:  # rolls: spine local Z forward (-Y), lobes local Z up
        b.align_roll(Vector((0.0, 0.0, 1.0)) if b.name.startswith("LOBE") else Vector((0.0, -1.0, 0.0)))
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
    ctrl = arm.collections.new("CONTROLS")
    dfm = arm.collections.new("DEFORM")
    for b in arm.bones:
        (dfm if b.use_deform else ctrl).assign(b)

    # procedural weights
    groups = {n: body.vertex_groups.new(name=n) for n in ["BASE", "BODY", "TOP"] + [f"LOBE.{k}" for k in LOBES]}
    for v in body.data.vertices:
        t = v.co.z / h
        rad = math.hypot(v.co.x, v.co.y)
        w_top = _smooth(BAND["top_start"], 0.95, t)
        w_base = 1.0 - _smooth(0.15, BAND["base_top"], t)
        w_body = max(0.0, 1.0 - w_top - w_base)
        lobes = {}
        if rad > 1e-6:
            for k, (dx, dy) in LOBES.items():
                c = max(0.0, (v.co.x * dx + v.co.y * dy) / rad)
                bell = max(0.0, 1.0 - abs(t - LOBE_T) / LOBE_WIDTH)
                lobes[k] = LOBE_MAX * c ** 1.5 * (rad / r) ** 1.5 * bell
        rest = 1.0 - min(0.9, sum(lobes.values()))
        for name, w in (("BASE", w_base * rest), ("BODY", w_body * rest), ("TOP", w_top * rest)):
            if w > 1e-4:
                groups[name].add([v.index], w, "REPLACE")
        for k, w in lobes.items():
            if w > 1e-4:
                groups[f"LOBE.{k}"].add([v.index], w, "REPLACE")
    body.parent = rig
    mod = body.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    return rig


# ---------------------------------------------------------------- material
def _srgb_to_linear(c: float) -> float:
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _rgba(key: str):
    r, g, b = BANDS[key]
    return (_srgb_to_linear(r), _srgb_to_linear(g), _srgb_to_linear(b), 1.0)


def _ramp(nt, stops, x, y):
    node = nt.nodes.new("ShaderNodeValToRGB")
    node.location = (x, y)
    ramp = node.color_ramp
    ramp.interpolation = "CONSTANT"
    while len(ramp.elements) > 1:
        ramp.elements.remove(ramp.elements[-1])
    ramp.elements[0].position = stops[0][0]
    ramp.elements[0].color = stops[0][1]
    for pos, col in stops[1:]:
        e = ramp.elements.new(pos)
        e.color = col
    return node


# Gel look of the reference: dark core, lighter rim toward the silhouette,
# hard gloss highlights where the key light reflects, white eyes.
RIM_STOPS = [(0.0, "core"), (0.26, "shadow"), (0.40, "base"), (0.52, "mid"), (0.64, "rim"), (0.80, "rim_hi")]
# Camera space: +X right, +Y up, +Z towards the camera. Directions = model normals
# under the highlight pixels of the South reference (main streak upper left, a
# small spot on the left edge, one upper right).
GLOSS_SPOTS = [
    ((-0.50, 0.53, 0.68), [(0.965, "gloss"), (0.978, "gloss_hi")]),
    ((-0.75, 0.20, 0.63), [(0.992, "gloss_hi")]),
    ((0.65, 0.34, 0.68), [(0.99, "gloss")]),
]
SHADE_WEIGHT = 0.18   # how much the diffuse light shifts the rim ramp (core_deep on the unlit side)


def build_material(profile: dict, eye_mask: bpy.types.Image | None = None) -> bpy.types.Material:
    mat = bpy.data.materials.get("SLIME_MAT_gel") or bpy.data.materials.new("SLIME_MAT_gel")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    L = nt.links.new
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (1400, 0)

    # rim: facing (0 = towards camera, 1 = silhouette), nudged by diffuse light
    lw = nt.nodes.new("ShaderNodeLayerWeight"); lw.location = (-700, 200)
    lw.inputs["Blend"].default_value = 0.5
    diff = nt.nodes.new("ShaderNodeBsdfDiffuse"); diff.location = (-900, 0)
    d2rgb = nt.nodes.new("ShaderNodeShaderToRGB"); d2rgb.location = (-700, 0)
    L(diff.outputs[0], d2rgb.inputs[0])
    dbw = nt.nodes.new("ShaderNodeRGBToBW"); dbw.location = (-520, 0)
    L(d2rgb.outputs["Color"], dbw.inputs[0])
    shade = nt.nodes.new("ShaderNodeMath"); shade.location = (-340, 0)
    shade.operation = "MULTIPLY_ADD"
    shade.inputs[1].default_value = SHADE_WEIGHT
    shade.inputs[2].default_value = -SHADE_WEIGHT * 0.5
    L(dbw.outputs[0], shade.inputs[0])
    add = nt.nodes.new("ShaderNodeMath"); add.location = (-160, 150)
    add.operation = "ADD"; add.use_clamp = True
    L(lw.outputs["Facing"], add.inputs[0])
    L(shade.outputs[0], add.inputs[1])
    body = _ramp(nt, [(p, _rgba(k)) for p, k in RIM_STOPS], 20, 200)
    body.name = "SLIME_rim_bands"
    L(add.outputs[0], body.inputs[0])
    # unlit core: a darker band where the light does not reach and the surface faces the camera
    deep = nt.nodes.new("ShaderNodeMath"); deep.location = (20, -40)
    deep.operation = "LESS_THAN"; deep.inputs[1].default_value = 0.08
    L(dbw.outputs[0], deep.inputs[0])
    deep_mix = nt.nodes.new("ShaderNodeMix"); deep_mix.location = (300, 150)
    deep_mix.data_type = "RGBA"; deep_mix.name = "SLIME_core_deep"
    L(deep.outputs[0], deep_mix.inputs["Factor"])
    L(body.outputs["Color"], deep_mix.inputs[6])
    deep_mix.inputs[7].default_value = _rgba("core_deep")

    # gloss: camera-space highlight spots (the reference keeps them at the same screen
    # place in every direction): dot(camera normal, spot direction) -> constant bands
    # the camera is fixed in the world, so camera-space spots become constant world directions
    geo = nt.nodes.new("ShaderNodeNewGeometry"); geo.location = (-1100, -300)
    el = math.radians(profile["camera_elevation_deg"])
    cam_rot = Euler((math.pi / 2 - el, 0.0, 0.0)).to_matrix()
    black = (0.0, 0.0, 0.0, 1.0)
    prev = deep_mix.outputs[2]
    for i, (direction, stops) in enumerate(GLOSS_SPOTS):
        dot = nt.nodes.new("ShaderNodeVectorMath"); dot.location = (-700, -300 - 220 * i)
        dot.operation = "DOT_PRODUCT"
        L(geo.outputs["Normal"], dot.inputs[0])
        dot.inputs[1].default_value = cam_rot @ Vector(direction).normalized()
        gloss = _ramp(nt, [(0.0, black)] + [(p, _rgba(k)) for p, k in stops], -480, -300 - 220 * i)
        gloss.name = f"SLIME_gloss_{i}"
        L(dot.outputs["Value"], gloss.inputs[0])
        lighten = nt.nodes.new("ShaderNodeMix"); lighten.location = (320 + 120 * i, 50 - 60 * i)
        lighten.data_type = "RGBA"; lighten.blend_type = "LIGHTEN"
        lighten.inputs["Factor"].default_value = 1.0
        L(prev, lighten.inputs[6])
        L(gloss.outputs["Color"], lighten.inputs[7])
        prev = lighten.outputs[2]

    # eyes
    eye_attr = nt.nodes.new("ShaderNodeAttribute"); eye_attr.location = (520, -250)
    eye_attr.attribute_type = "GEOMETRY"; eye_attr.attribute_name = EYE_ATTR
    eye = nt.nodes.new("ShaderNodeMix"); eye.location = (760, 0)
    eye.data_type = "RGBA"; eye.name = "SLIME_eye"
    eye_fac = eye_attr.outputs["Fac"]
    if eye_mask is not None:
        uvn = nt.nodes.new("ShaderNodeUVMap"); uvn.location = (120, -420); uvn.uv_map = "EYE_UV"
        tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (320, -420)
        tex.image = eye_mask; tex.interpolation = "Closest"; tex.extension = "CLIP"; tex.name = "SLIME_eye_mask"
        L(uvn.outputs[0], tex.inputs["Vector"])
        mx = nt.nodes.new("ShaderNodeMath"); mx.location = (620, -300); mx.operation = "MAXIMUM"
        L(eye_attr.outputs["Fac"], mx.inputs[0])
        L(tex.outputs["Color"], mx.inputs[1])
        eye_fac = mx.outputs[0]
    L(eye_fac, eye.inputs["Factor"])
    L(prev, eye.inputs[6])
    eye.inputs[7].default_value = _rgba("eye")

    emit = nt.nodes.new("ShaderNodeEmission"); emit.location = (1000, 0)
    L(eye.outputs[2], emit.inputs["Color"])
    emit.inputs["Strength"].default_value = 1.0
    L(emit.outputs[0], out.inputs["Surface"])
    return mat


# ---------------------------------------------------------------- main
def build(save: bool = False, save_copy: Path | None = None, eye_source: str | None = None,
          shape: dict | None = None, pose_style: dict | None = None) -> dict:
    """eye_source: "model" (grooves of the source model) or "reference" (projected from the
    South reference); default character.json "eye_source"."""
    reset_scene()
    scene = bpy.context.scene
    scene.name = "SLIME"
    char = _collection("SLIME")
    geo_col = _collection("SLIME_GEO", char)
    rig_col = _collection("SLIME_RIG", char)

    root = bpy.data.objects.new("SLIME_ROOT", None)  # direction root: rotated per facing
    root.empty_display_type = "ARROWS"
    root.empty_display_size = 0.3
    rig_col.objects.link(root)

    profile = load_profile(CHAR["profile"])
    shape = shape if shape is not None else CHAR["source_model"].get("shape")
    body, body_info = import_body(geo_col, profile, shape)
    body_info["shape"] = shape
    body.parent = root
    build_render_rig(scene, profile, target=root)
    scene.render.fps = 24

    eye_source = eye_source or CHAR.get("eye_source", "model")
    eye_mask = None
    if eye_source == "reference":
        for a in body.data.attributes[EYE_ATTR].data:
            a.value = 0.0
        eye_mask, body_info["eye_pixels"] = project_reference_eyes(scene, body)
        body_info.pop("eye_faces")
    body_info["eye_source"] = eye_source
    body.data.materials.append(build_material(profile, eye_mask))
    rig = build_rig(rig_col, root, body)
    info_actions = actions.build_all(rig, pose_style)
    body_info["bones"] = [b.name for b in rig.data.bones]

    info = {"objects": sorted(o.name for o in bpy.data.objects), "body": body_info, "actions": info_actions}
    if save_copy is not None:
        Path(save_copy).parent.mkdir(parents=True, exist_ok=True)
        if eye_mask is not None:
            eye_mask.pack()
        bpy.ops.wm.save_as_mainfile(filepath=str(save_copy), copy=True, compress=True)
        if eye_mask is not None:
            eye_mask.unpack(method="REMOVE")
        info["saved_copy"] = str(save_copy)
    if save:
        BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH), relative_remap=True, compress=True)
        info["saved"] = str(BLEND_PATH)
    return info


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    copy = next((a.split("=", 1)[1] for a in argv if a.startswith("--save-copy=")), None)
    eyes = next((a.split("=", 1)[1] for a in argv if a.startswith("--eyes=")), None)
    shape = next((json.loads(a.split("=", 1)[1]) for a in argv if a.startswith("--shape=")), None)
    style = next((json.loads(a.split("=", 1)[1]) for a in argv if a.startswith("--style=")), None)
    print("SLIME_BUILD", json.dumps(build(save="--save" in argv, save_copy=Path(copy) if copy else None,
                                          eye_source=eyes, shape=shape, pose_style=style)))
