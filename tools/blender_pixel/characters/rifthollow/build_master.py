"""Deterministic construction of the Rifthollow master scene (run inside Blender).

The saved `art/blender/characters/rifthollow/rifthollow_master.blend` is the
canonical source of truth. This script documents and reproduces how its base
was built (geometry, UVs, markings, materials, rig, render rig, actions from
`actions.py`). Re-running rebuilds the scene from nothing.

    Blender --background --factory-startup --python build_master.py -- --save
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent.parent))

import importlib  # noqa: E402

import actions  # noqa: E402
import blender_render_rig  # noqa: E402
import markings  # noqa: E402

# live MCP sessions keep modules cached between runs
importlib.reload(actions)
importlib.reload(markings)
importlib.reload(blender_render_rig)
build_render_rig = blender_render_rig.build_render_rig
load_profile = blender_render_rig.load_profile

ASSET_DIR = REPO / "art" / "blender" / "characters" / "rifthollow"
BLEND_PATH = ASSET_DIR / "rifthollow_master.blend"
MARKS_PATH = ASSET_DIR / "textures" / "rifthollow_marks.png"

# Palette bands (sRGB 0-255) sampled from the approved South reference.
BANDS = {
    "deep": (5, 3, 3),
    "shadow": (12, 10, 10),
    "base": (20, 18, 18),
    "light": (38, 35, 36),
    "sheen": (70, 67, 71),
    "gloss": (150, 148, 150),
    "mark": (246, 246, 246),
}

# Gloss highlight direction in Blender camera space (x right, y up, -z toward
# the camera; verified by a dot-product debug render): upper-left, like the
# reference's vinyl crescents.
HIGHLIGHT_DIR = (-0.58, 0.60, -0.55)
# Vinyl gloss lines (reference): 1-px light lines running parallel to the
# silhouette on the highlight side. GLOSS_CONTOUR ramps the camera-facing
# amount (0 = silhouette, 1 = facing the camera); GLOSS_SIDE_MIN masks it to
# normals leaning toward HIGHLIGHT_DIR.
GLOSS_CONTOUR = [(0.0, None), (0.30, "gloss"), (0.40, None)]
GLOSS_SIDE_MIN = 0.35

# ---------------------------------------------------------------- skeleton
# Joint positions in rest pose (metres, character faces -Y = South).
# Body = user-approved "first attempt" shape (2026-09-24): single skin mesh
# incl. arms, original joints/radii. Changes vs. that attempt, per user: head
# lowered onto the body, narrower shoulder girdle, thicker arms, subtle
# forward feet, torso depth x1.2. Sole clamp keeps the feet on the ground plane (anchor).
J = {
    "pelvis": (0.0, 0.0, 0.33),
    "spine": (0.0, 0.0, 0.44),
    "chest": (0.0, 0.0, 0.55),
    "neck": (0.0, 0.0, 0.64),
    "head": (0.0, 0.0, 0.62),
    "head_top": (0.0, 0.0, 1.11),
}
for side, sx in (("L", 1.0), ("R", -1.0)):  # Blender convention: .L = +X
    J[f"hip.{side}"] = (0.100 * sx, 0.0, 0.30)
    J[f"knee.{side}"] = (0.110 * sx, -0.012, 0.165)
    J[f"ankle.{side}"] = (0.118 * sx, 0.0, 0.058)
    J[f"toe.{side}"] = (0.126 * sx, -0.105, 0.042)  # subtle forward foot
    J[f"shoulder.{side}"] = (0.150 * sx, 0.0, 0.525)  # below chest: sloped shoulders
    J[f"elbow.{side}"] = (0.205 * sx, 0.010, 0.440)
    J[f"wrist.{side}"] = (0.222 * sx, -0.005, 0.345)
    J[f"hand.{side}"] = (0.226 * sx, -0.010, 0.275)

# Skin radii (x, y) per skeleton vertex.
SKIN = {
    "pelvis": (0.200, 0.160), "spine": (0.205, 0.160), "chest": (0.195, 0.160), "neck": (0.150, 0.130),
}
for side in "LR":
    SKIN.update({
        f"hip.{side}": (0.105, 0.105), f"knee.{side}": (0.090, 0.092), f"ankle.{side}": (0.092, 0.095),
        f"toe.{side}": (0.088, 0.070), f"shoulder.{side}": (0.110, 0.110), f"elbow.{side}": (0.082, 0.082),
        f"wrist.{side}": (0.064, 0.064), f"hand.{side}": (0.086, 0.080),  # forearm tapers into a round hand
    })
EDGES = [("pelvis", "spine"), ("spine", "chest"), ("chest", "neck")]
for side in "LR":
    EDGES += [
        ("pelvis", f"hip.{side}"), (f"hip.{side}", f"knee.{side}"), (f"knee.{side}", f"ankle.{side}"),
        (f"ankle.{side}", f"toe.{side}"), ("chest", f"shoulder.{side}"), (f"shoulder.{side}", f"elbow.{side}"),
        (f"elbow.{side}", f"wrist.{side}"), (f"wrist.{side}", f"hand.{side}"),
    ]

TORSO_DEPTH = 1.2

# head sits on the body: its underside is buried in neck/shoulders (no visible neck)
HEAD_CENTER = (0.0, -0.005, 0.834)
HEAD_RADII = (0.298, 0.282, 0.300)  # rounder, slightly egg-shaped (user 2026-09-24)
HEAD_EGG_TAPER = 0.07  # top narrows by this fraction

CHAR_SCALE = markings.CHAR_SCALE  # single source: markings.py (UV atlas shares it)
J = {k: tuple(c * CHAR_SCALE for c in v) for k, v in J.items()}
SKIN = {k: tuple(c * CHAR_SCALE for c in v) for k, v in SKIN.items()}
HEAD_CENTER = tuple(c * CHAR_SCALE for c in HEAD_CENTER)
HEAD_RADII = tuple(c * CHAR_SCALE for c in HEAD_RADII)


# ---------------------------------------------------------------- helpers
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


def _apply_modifiers(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    old = obj.data
    obj.modifiers.clear()
    obj.data = mesh
    bpy.data.meshes.remove(old)


# ---------------------------------------------------------------- geometry


def _skin_mesh(col, name, joints, edges, root, depth):
    """Skin-modifier tube mesh (clean quad topology), subdivided and applied."""
    mesh = bpy.data.meshes.new(f"{name}_mesh")
    idx = {n: i for i, n in enumerate(joints)}
    mesh.from_pydata([J[n] for n in joints], [(idx[a], idx[b]) for a, b in edges], [])
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    skin = obj.modifiers.new("skin", "SKIN")
    skin.use_smooth_shade = True
    skin.branch_smoothing = 0.6
    for n, i in idx.items():
        sv = mesh.skin_vertices[0].data[i]
        sv.radius = SKIN[n]
        sv.use_root = n == root
    sub = obj.modifiers.new("subd", "SUBSURF")
    sub.levels = sub.render_levels = 2
    _apply_modifiers(obj)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for v in bm.verts:
        v.co.y *= depth
    bm.to_mesh(obj.data)
    bm.free()
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def build_body(col) -> bpy.types.Object:
    """Torso, neck, legs and arms as one continuous blob mesh."""
    joints = [n for n in J if n in SKIN]
    obj = _skin_mesh(col, "RIFTHOLLOW_GEO_body", joints, EDGES, "pelvis", 1.0)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    k = CHAR_SCALE
    for v in bm.verts:
        z = v.co.z
        # torso/legs slightly deeper (user 2026-09-24: side views too flat); arms untouched
        if z < 0.30 * k or abs(v.co.x) < 0.15 * k:
            v.co.y *= TORSO_DEPTH
        # gentle belly/buttock volume so the blob body is not a tube
        if 0.28 * k < z < 0.62 * k and abs(v.co.x) < 0.24 * k:
            w = math.sin((z - 0.28 * k) / (0.34 * k) * math.pi)
            v.co.y *= 1.0 + 0.10 * w
            v.co.x *= 1.0 + 0.05 * w
        if v.co.z < 0.0:  # flat soles exactly on the ground plane (anchor)
            v.co.z = 0.0
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def build_head(col) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.0)
    for v in bm.verts:
        taper = 1.0 - HEAD_EGG_TAPER * max(v.co.z, 0.0)
        v.co = Vector((v.co.x * HEAD_RADII[0] * taper, v.co.y * HEAD_RADII[1] * taper, v.co.z * HEAD_RADII[2]))
        # flatten the underside slightly (chin sits on the body like the reference)
        if v.co.z < -0.15:
            v.co.z = -0.15 + (v.co.z + 0.15) * 0.75
        v.co += Vector(HEAD_CENTER)
    mesh = bpy.data.meshes.new("RIFTHOLLOW_head_mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("RIFTHOLLOW_GEO_head", mesh)
    col.objects.link(obj)
    for p in mesh.polygons:
        p.use_smooth = True
    return obj


def paper_doll_uv(obj) -> None:
    """Planar front/back UV atlas matching markings.LAYOUT (stable under deformation)."""
    mesh = obj.data
    uv = mesh.uv_layers.get("UVMap") or mesh.uv_layers.new(name="UVMap")
    x0, x1 = markings.X_MIN, markings.X_MAX
    z0, z1 = markings.Z_MIN, markings.Z_MAX
    for poly in mesh.polygons:
        back = poly.normal.y > 0.0
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            u = (co.x - x0) / (x1 - x0)
            if back:
                u = 1.0 - u  # painted as seen from behind
            u = u * 0.5 + (0.5 if back else 0.0)
            v = (co.z - z0) / (z1 - z0)
            uv.data[li].uv = (min(max(u, 0.0), 1.0), min(max(v, 0.0), 1.0))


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


def build_material(marks_img) -> bpy.types.Material:
    """Toon/NPR: diffuse + gloss -> Shader to RGB -> constant ramps -> flat emission."""
    mat = bpy.data.materials.get("RH_MAT_skin") or bpy.data.materials.new("RH_MAT_skin")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    L = nt.links.new
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (1400, 0)

    diff = nt.nodes.new("ShaderNodeBsdfDiffuse"); diff.location = (-600, 200)
    diff.inputs["Color"].default_value = (1, 1, 1, 1)
    d2rgb = nt.nodes.new("ShaderNodeShaderToRGB"); d2rgb.location = (-400, 200)
    L(diff.outputs[0], d2rgb.inputs[0])
    dbw = nt.nodes.new("ShaderNodeRGBToBW"); dbw.location = (-220, 200)
    L(d2rgb.outputs["Color"], dbw.inputs[0])
    # key energy = pi, so lit == cos(angle to key) (+ rim contribution)
    body = _ramp(nt, [(0.0, _rgba("deep")), (0.08, _rgba("shadow")), (0.30, _rgba("base")), (0.80, _rgba("light"))], -40, 200)
    body.name = "RH_body_bands"
    L(dbw.outputs[0], body.inputs[0])

    # Gloss crescents: the reference's vinyl sheen sits on lit, grazing surfaces.
    # facing(view) x lit -> constant ramp. No specular BSDF: sun speculars made
    # stray dots that read as extra eyes.
    lw = nt.nodes.new("ShaderNodeLayerWeight"); lw.location = (-600, -150)
    lw.inputs["Blend"].default_value = 0.5
    fpow = nt.nodes.new("ShaderNodeMath"); fpow.location = (-400, -150)
    fpow.operation = "POWER"; fpow.inputs[1].default_value = 1.6
    L(lw.outputs["Facing"], fpow.inputs[0])
    gmul = nt.nodes.new("ShaderNodeMath"); gmul.location = (-220, -150)
    gmul.operation = "MULTIPLY"; gmul.name = "RH_gloss_amount"
    L(fpow.outputs[0], gmul.inputs[0])
    L(dbw.outputs[0], gmul.inputs[1])
    black = (0, 0, 0, 1)
    edge = _ramp(nt, [(0.0, black), (0.40, _rgba("sheen"))], -40, -150)
    edge.name = "RH_edge_sheen"
    L(gmul.outputs[0], edge.inputs[0])

    # Camera-space highlight: dot(view normal, HIGHLIGHT_DIR) -> arc + core.
    # Fixed to the camera, so the vinyl gloss sits identically in every direction.
    geo = nt.nodes.new("ShaderNodeNewGeometry"); geo.location = (-800, -420)
    vt = nt.nodes.new("ShaderNodeVectorTransform"); vt.location = (-600, -420)
    vt.vector_type = "NORMAL"; vt.convert_from = "WORLD"; vt.convert_to = "CAMERA"
    L(geo.outputs["Normal"], vt.inputs[0])
    dot = nt.nodes.new("ShaderNodeVectorMath"); dot.location = (-400, -420)
    dot.operation = "DOT_PRODUCT"
    hx, hy, hz = HIGHLIGHT_DIR
    n = math.sqrt(hx * hx + hy * hy + hz * hz)
    dot.inputs[1].default_value = (hx / n, hy / n, hz / n)
    L(vt.outputs[0], dot.inputs[0])
    # contour band: camera-facing amount (-z) within a narrow range = a line
    # running parallel to the silhouette, a few pixels inside it
    sep = nt.nodes.new("ShaderNodeSeparateXYZ"); sep.location = (-400, -600)
    L(vt.outputs[0], sep.inputs[0])
    face = nt.nodes.new("ShaderNodeMath"); face.location = (-220, -600)
    face.operation = "MULTIPLY"; face.inputs[1].default_value = -1.0
    L(sep.outputs["Z"], face.inputs[0])
    band = _ramp(nt, [(pos, _rgba(k) if k else black) for pos, k in GLOSS_CONTOUR], -40, -600)
    band.name = "RH_gloss_contour"
    L(face.outputs[0], band.inputs[0])
    # only on the highlight side (upper-left in camera space)
    side = nt.nodes.new("ShaderNodeMath"); side.location = (-220, -420)
    side.operation = "GREATER_THAN"; side.inputs[1].default_value = GLOSS_SIDE_MIN
    L(dot.outputs["Value"], side.inputs[0])
    gloss = nt.nodes.new("ShaderNodeMix"); gloss.location = (-40, -420)
    gloss.data_type = "RGBA"; gloss.name = "RH_gloss_bands"
    L(side.outputs[0], gloss.inputs["Factor"])
    gloss.inputs[6].default_value = black
    L(band.outputs["Color"], gloss.inputs[7])
    glmix = nt.nodes.new("ShaderNodeMix"); glmix.location = (100, -250)
    glmix.data_type = "RGBA"; glmix.blend_type = "LIGHTEN"
    glmix.inputs["Factor"].default_value = 1.0
    L(edge.outputs["Color"], glmix.inputs[6])
    L(gloss.outputs[2], glmix.inputs[7])

    lighten = nt.nodes.new("ShaderNodeMix"); lighten.location = (300, 50)
    lighten.data_type = "RGBA"; lighten.blend_type = "LIGHTEN"
    lighten.inputs["Factor"].default_value = 1.0
    L(body.outputs["Color"], lighten.inputs[6])
    L(glmix.outputs[2], lighten.inputs[7])

    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-40, -450)
    tex.image = marks_img
    tex.interpolation = "Closest"
    tex.name = "RH_marks"
    uvn = nt.nodes.new("ShaderNodeUVMap"); uvn.location = (-240, -450); uvn.uv_map = "UVMap"
    L(uvn.outputs[0], tex.inputs["Vector"])
    marks = nt.nodes.new("ShaderNodeMix"); marks.location = (600, 0)
    marks.data_type = "RGBA"
    L(tex.outputs["Alpha"], marks.inputs["Factor"])
    L(lighten.outputs[2], marks.inputs[6])
    marks.inputs[7].default_value = _rgba("mark")

    emit = nt.nodes.new("ShaderNodeEmission"); emit.location = (900, 0)
    L(marks.outputs[2], emit.inputs["Color"])
    emit.inputs["Strength"].default_value = 1.0
    L(emit.outputs[0], out.inputs["Surface"])
    return mat


def load_marks_image():
    markings.build(MARKS_PATH)
    img = bpy.data.images.get(MARKS_PATH.name)
    if img:
        img.reload()
    else:
        img = bpy.data.images.load(str(MARKS_PATH))
    img.colorspace_settings.name = "sRGB"
    img.alpha_mode = "STRAIGHT"
    img.filepath = bpy.path.relpath(str(MARKS_PATH)) if bpy.data.filepath else str(MARKS_PATH)
    return img


# ---------------------------------------------------------------- rig
DEFORM_BONES = [
    # name, head joint, tail joint, parent
    ("COG", "pelvis", "spine", "ROOT"),
    ("SPINE", "spine", "chest", "COG"),
    ("CHEST", "chest", "neck", "SPINE"),
    ("NECK", "neck", "head", "CHEST"),
    ("HEAD", "head", "head_top", "NECK"),
]
for _s in "LR":
    DEFORM_BONES += [
        (f"THIGH.{_s}", f"hip.{_s}", f"knee.{_s}", "COG"),
        (f"SHIN.{_s}", f"knee.{_s}", f"ankle.{_s}", f"THIGH.{_s}"),
        (f"FOOT.{_s}", f"ankle.{_s}", f"toe.{_s}", f"SHIN.{_s}"),
        (f"UPPERARM.{_s}", f"shoulder.{_s}", f"elbow.{_s}", "CHEST"),
        (f"FOREARM.{_s}", f"elbow.{_s}", f"wrist.{_s}", f"UPPERARM.{_s}"),
        (f"HAND.{_s}", f"wrist.{_s}", f"hand.{_s}", f"FOREARM.{_s}"),
    ]


def _calibrate_pole(rig, con, side: str) -> float:
    """Pole angle that keeps the rest pose unchanged (searched, so it holds for any proportions)."""
    best = (0.0, 1e9)
    for tenth in range(-1800, 1800, 5):
        con.pole_angle = math.radians(tenth / 10)
        bpy.context.view_layer.update()
        err = 0.0
        for n in (f"THIGH.{side}", f"SHIN.{side}"):
            q = rig.pose.bones[n].matrix.to_quaternion()
            err += q.rotation_difference(rig.data.bones[n].matrix_local.to_quaternion()).angle
        if err < best[1]:
            best = (con.pole_angle, err)
    return best[0]


def build_rig(col, root_obj):
    arm = bpy.data.armatures.new("RIFTHOLLOW_rig_data")
    arm.display_type = "OCTAHEDRAL"
    rig = bpy.data.objects.new("RIFTHOLLOW_RIG", arm)
    col.objects.link(rig)
    rig.parent = root_obj
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones
    root = eb.new("ROOT"); root.head = (0, 0, 0); root.tail = (0, 0.25, 0); root.use_deform = False
    for name, h, t, parent in DEFORM_BONES:
        b = eb.new(name)
        b.head, b.tail = J[h], J[t]
        b.parent = eb[parent]
        b.use_connect = parent not in ("ROOT", "COG", "CHEST") or name in ("SPINE", "NECK")
        if name.startswith(("THIGH", "UPPERARM")):
            b.use_connect = False
        b.use_deform = True
    # the COG/pelvis bone points up; COG itself should not be connected
    eb["COG"].use_connect = False
    for s in "LR":
        # leg IK: IK_FOOT sits at the ankle and owns the foot (planted feet for walk/idle)
        ank = eb[f"FOOT.{s}"].head.copy()
        knee = eb[f"SHIN.{s}"].head.copy()
        ik = eb.new(f"IK_FOOT.{s}")
        ik.head = ank; ik.tail = (ank.x, ank.y - 0.16, ank.z); ik.parent = eb["ROOT"]; ik.use_deform = False
        eb[f"FOOT.{s}"].use_connect = False
        eb[f"FOOT.{s}"].parent = ik
        pole = eb.new(f"POLE_KNEE.{s}")
        pole.head = (knee.x, -0.5, knee.z); pole.tail = (knee.x, -0.6, knee.z)
        pole.parent = eb["ROOT"]; pole.use_deform = False
    # Consistent rolls: local Z points forward (-Y) on every spine/limb bone, so
    # rot X = bend forward/back and rot Z = swing sideways everywhere; feet: Z up.
    for b in eb:
        if b.name.startswith("FOOT"):
            b.align_roll(Vector((0.0, 0.0, 1.0)))
        elif b.name in ("COG", "SPINE", "CHEST", "NECK", "HEAD") or b.name.startswith(
                ("THIGH", "SHIN", "UPPERARM", "FOREARM", "HAND")):
            b.align_roll(Vector((0.0, -1.0, 0.0)))
    bpy.ops.object.mode_set(mode="OBJECT")

    pb = rig.pose.bones
    for s in "LR":
        c = pb[f"SHIN.{s}"].constraints.new("IK")
        c.target = rig; c.subtarget = f"IK_FOOT.{s}"
        c.pole_target = rig; c.pole_subtarget = f"POLE_KNEE.{s}"
        c.chain_count = 2
        c.pole_angle = _calibrate_pole(rig, c, s)
    for p in pb:
        p.rotation_mode = "XYZ"
    # bone collections: controls vs deform
    ctrl = arm.collections.new("CONTROLS")
    dfm = arm.collections.new("DEFORM")
    for b in arm.bones:
        (dfm if b.use_deform else ctrl).assign(b)
    return rig


def bind(obj, rig, head_rigid=False):
    obj.parent = rig
    mod = obj.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    if head_rigid:
        vg = obj.vertex_groups.new(name="HEAD")
        vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        return
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    obj.modifiers.remove(mod)
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    # keep the head bone off the body mesh except around the neck
    if "HEAD" in obj.vertex_groups:
        obj.vertex_groups.remove(obj.vertex_groups["HEAD"])


# ---------------------------------------------------------------- main
def build(save: bool = False) -> dict:
    reset_scene()
    scene = bpy.context.scene
    scene.name = "RIFTHOLLOW"
    char = _collection("RIFTHOLLOW")
    geo_col = _collection("RIFTHOLLOW_GEO", char)
    rig_col = _collection("RIFTHOLLOW_RIG", char)

    root = bpy.data.objects.new("RIFTHOLLOW_ROOT", None)  # direction root: rotated per facing
    root.empty_display_type = "ARROWS"
    root.empty_display_size = 0.3
    rig_col.objects.link(root)

    body = build_body(geo_col)
    head = build_head(geo_col)
    meshes = [body, head]
    for o in meshes:
        paper_doll_uv(o)
    mat = build_material(load_marks_image())
    for o in meshes:
        o.data.materials.append(mat)

    rig = build_rig(rig_col, root)
    bind(body, rig)
    bind(head, rig, head_rigid=True)

    profile = load_profile()
    build_render_rig(scene, profile, target=root)
    scene.render.fps = 24
    info_actions = actions.build_all(rig)

    info = {"objects": sorted(o.name for o in bpy.data.objects),
            "body_faces": len(body.data.polygons), "head_faces": len(head.data.polygons),
            "actions": info_actions}
    if save:
        ASSET_DIR.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH), relative_remap=True, compress=True)
        info["saved"] = str(BLEND_PATH)
    return info


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    print(json.dumps(build(save="--save" in argv)))
