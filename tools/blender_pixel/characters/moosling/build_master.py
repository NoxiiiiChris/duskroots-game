"""Deterministic construction of the Moosling master scene (run inside Blender).

The saved `art/blender/creatures/moosling/moosling_master.blend` is the canonical
source of truth. The body is the user-supplied source model (character.json
"source_model"): the GLB mesh without its UniRig armature and the stray
Icosphere, scaled to the reference size and centred on its ground contact.
The material keeps the baked base colour and adds flat toon light steps; the
cracks are painted in the exact crack band from a mask derived from the base
colour (the game glow source). pixelpost snaps everything else to the palette.
The rig is the Moosling's own (user decision 2026-09-26): named bones placed from
character.json "rig_setup", procedural spatial weights (the GLB is a patchwork of
thousands of loose shells, so weights must be a smooth function of position,
never per shell).

    Blender --background --factory-startup --python build_master.py -- --save
    Blender ... --python build_master.py -- --target=breite --save-copy=build/variants/moosling_breite.blend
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

# live MCP sessions keep modules cached between runs
importlib.reload(actions)
importlib.reload(blender_render_rig)
build_render_rig = blender_render_rig.build_render_rig
load_profile = blender_render_rig.load_profile

CHAR = json.loads((HERE / "character.json").read_text())
BLEND_PATH = REPO / CHAR["blend"]
TEX_DIR = BLEND_PATH.parent / "textures"
BASE_PATH = TEX_DIR / "moosling_base.png"
CRACK_PATH = TEX_DIR / "moosling_cracks.png"
BANDS = {k: tuple(v) for k, v in CHAR["bands"].items()}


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


def _box_sum(a: np.ndarray, r: int) -> np.ndarray:
    """Sum over a (2r+1)^2 window (zero padded) via integral images."""
    p = np.pad(a, ((r + 1, r), (r + 1, r)))
    c = p.cumsum(0).cumsum(1)
    k = 2 * r + 1
    return c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]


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


def crack_mask(px: np.ndarray, cfg: dict) -> np.ndarray:
    """Thin bright lines (see character.json "cracks"): texels clearly brighter than their local mean
    (a ridge, also inside the glow halo), away from large bright areas (the face mask and its edge)
    and from moss (the flowers)."""
    rgb = px[..., :3]
    luma = _luma(rgb)
    hue, sat, val = _hsv(rgb)
    moss = ((hue >= 35) & (hue <= 100) & (sat >= 0.35) & (val > 0.08)).astype(np.float64)

    def mean(a, r):
        return _box_sum(a, r) / _box_sum(np.ones(a.shape), r)
    ridge = luma - mean(luma, cfg["ridge_radius"]) >= cfg["ridge_delta"]
    area = mean((luma >= cfg["area_luma"]).astype(np.float64), cfg["area_radius"]) > cfg["max_area_share"]
    # cracks run through the dark, unsaturated body: highlights on saturated moss or antler
    # brown (sat >= colour_sat, luma above the body) are not cracks
    coloured = ((sat >= cfg["colour_sat"]) & (luma >= 0.12)).astype(np.float64)
    return (ridge & (luma >= cfg["min_luma"]) & ~area
            & (mean(moss, cfg["ridge_radius"]) <= cfg["max_moss_share"])
            & (mean(coloured, cfg["colour_radius"]) <= cfg["max_colour_share"]))


def _hsv(rgb: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = np.where(mx - mn > 1e-6, mx - mn, 1.0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    h = np.where(mx == r, (g - b) / d % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60.0
    h = np.where(mx - mn > 1e-6, h, 0.0)
    return h, np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0.0), mx


def reduce_flowers(px: np.ndarray, cfg: dict) -> tuple[np.ndarray, dict]:
    """Large white flower patches on the moss become moss; small groups and a sparse dot grid stay
    (user decision 2026-09-26, character.json "flowers"). Works at texture_size."""
    rgb = px[..., :3]
    hue, sat, val = _hsv(rgb)
    moss = (hue >= cfg["moss_hue"][0]) & (hue <= cfg["moss_hue"][1]) & (sat >= cfg["moss_min_sat"]) & (val > 0.08)
    r = cfg["radius"]
    n = _box_sum(np.ones(moss.shape), r)
    flower = (_luma(rgb) >= cfg["min_luma"]) & (_box_sum(moss.astype(np.float64), r) / n >= cfg["min_moss_share"])
    density = _box_sum(flower.astype(np.float64), cfg["group_radius"]) / _box_sum(np.ones(moss.shape), cfg["group_radius"])
    h, w = flower.shape
    yy, xx = np.mgrid[0:h, 0:w]
    c = cfg["dot_cell"]
    dots = ((xx % c - c / 2) ** 2 + (yy % c - c / 2) ** 2) <= cfg["dot_radius"] ** 2
    keep = flower & ((density <= cfg["max_group_density"]) | dots)
    drop = flower & ~keep
    mr = cfg["moss_radius"]
    cnt = _box_sum(moss.astype(np.float64), mr)
    out = px.copy()
    for ch in range(3):
        mean = _box_sum(rgb[..., ch] * moss, mr) / np.maximum(cnt, 1.0)
        out[..., ch] = np.where(drop & (cnt > 0), mean, rgb[..., ch])
    return out, {"flower_texels": int(flower.sum()), "flower_texels_kept": int(keep.sum())}


def derive_texture_arrays(src: bpy.types.Image, flowers: str) -> tuple[np.ndarray, np.ndarray, dict]:
    """Base colour at texture_size and the crack mask (bool). The mask is detected at the source
    resolution (thin lines blur away when downscaled), reduced by max-pooling and widened by
    `dilate` texels so each crack covers >= 1 supersampled render px.
    flowers: "reduce" (character.json "flowers") or "keep" (the GLB texture)."""
    size = CHAR["source_model"]["texture_size"]
    cfg = CHAR["cracks"]
    full = crack_mask(_pixels(src), cfg)
    f = full.shape[0] // size
    crack = full[:size * f, :size * f].reshape(size, f, size, f).any(axis=(1, 3))
    d = cfg.get("dilate", 0)
    if d:
        crack = _box_sum(crack.astype(np.float64), d) > 0
    img = src.copy()
    img.scale(size, size)
    px = _pixels(img)
    bpy.data.images.remove(img)
    px[..., 3] = 1.0
    info = {"texture_size": size, "crack_texels_source": int(full.sum()), "flowers": flowers}
    if flowers == "reduce":
        px, finfo = reduce_flowers(px, CHAR["flowers"])
        info.update(finfo)
    return px, crack, info


def project_reference_cracks(scene, body, crack: np.ndarray) -> int:
    """Paint the crack pixels of the South reference (inside reference_cracks "box") into the crack
    mask: sub-pixel rays from the identical sprite camera onto the rest mesh, the hit texel and its
    `paint_radius` neighbours become crack. "target_box" maps the reference box linearly onto the
    render (the GLB face sits lower than in the reference, so the Y moves onto the visible belly). South wins where it sees the surface; the painted UVs
    deform with the rig."""
    from mathutils.bvhtree import BVHTree
    from mathutils.geometry import barycentric_transform
    cfg = CHAR["reference_cracks"]
    ref = bpy.data.images.load(str(REPO / CHAR["canonical_reference"]), check_existing=False)
    w, h = ref.size
    rp = _pixels(ref)
    bpy.data.images.remove(ref)
    x0, y0, x1, y1 = cfg["box"]
    tx0, ty0, tx1, ty1 = cfg.get("target_box", cfg["box"])  # where the box lands on the render (proportions differ)
    bpy.context.view_layer.update()  # camera matrix_world is stale right after build_render_rig
    cam = scene.camera
    tr, _br, bl, tl = cam.data.view_frame(scene=scene)
    cw = cam.matrix_world
    fwd = (cw.to_3x3() @ Vector((0.0, 0.0, -1.0))).normalized()
    mesh = body.data
    mesh.calc_loop_triangles()
    verts = [v.co.copy() for v in mesh.vertices]
    tris = [tuple(t.vertices) for t in mesh.loop_triangles]
    bvh = BVHTree.FromPolygons(verts, tris)
    uv = mesh.uv_layers[CHAR.get("uv_map", "UVMap")].data
    size = crack.shape[0]
    rad = cfg["paint_radius"]
    ss = cfg["subsamples"]
    painted = 0
    for y in range(y0, y1):
        for x in range(x0, x1):
            p = rp[h - 1 - y, x]
            if p[3] < 0.5 or p[0] * 255 < cfg["min_red"] or (p[0] - p[2]) * 255 < cfg["min_warmth"]:
                continue
            for j in range(ss):
                for i in range(ss):
                    u = (tx0 + (x + (i + 0.5) / ss - x0) * (tx1 - tx0) / (x1 - x0)) / w
                    v = (ty0 + (y + (j + 0.5) / ss - y0) * (ty1 - ty0) / (y1 - y0)) / h
                    local = tl + (tr - tl) * u + (bl - tl) * v
                    origin = cw @ Vector((local.x, local.y, 0.0)) - fwd * 50.0
                    hit, _n, idx, _d = bvh.ray_cast(origin, fwd)
                    if hit is None:
                        continue
                    t = mesh.loop_triangles[idx]
                    a, b, c = (verts[k] for k in t.vertices)
                    ua, ub, uc = (uv[k].uv.to_3d() for k in t.loops)
                    tu = barycentric_transform(hit, a, b, c, ua, ub, uc)
                    cx, cy = int(tu.x * size), int(tu.y * size)
                    crack[max(0, cy - rad):cy + rad + 1, max(0, cx - rad):cx + rad + 1] = True
                    painted += 1
    return painted


def save_textures(px: np.ndarray, crack: np.ndarray) -> tuple[bpy.types.Image, bpy.types.Image]:
    base = _save_png(px, BASE_PATH, non_color=False)
    mask = np.zeros(px.shape, dtype=np.float32)
    mask[..., 0] = crack
    mask[..., 3] = 1.0
    return base, _save_png(mask, CRACK_PATH, non_color=True)


# ---------------------------------------------------------------- geometry
def import_body(col, profile: dict, target: dict) -> tuple[bpy.types.Object, bpy.types.Image, dict]:
    src = CHAR["source_model"]
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(REPO / src["file"]))
    new = [o for o in bpy.data.objects if o not in before]
    body = next(o for o in new if o.name == src["object"])
    dropped = sorted(o.name for o in new if o is not body)
    mesh = body.data
    mw = body.matrix_world.copy()
    body.parent = None
    for o in new:
        if o is not body:
            bpy.data.objects.remove(o)
    for m in list(body.modifiers):
        body.modifiers.remove(m)
    body.vertex_groups.clear()
    body.name = "MOOSLING_GEO_body"
    mesh.name = "MOOSLING_body_mesh"
    _link(body, col)
    mesh.transform(mw)
    body.matrix_world = Matrix.Identity(4)
    tex = next(n.image for m in mesh.materials if m and m.node_tree for n in m.node_tree.nodes
               if n.type == "TEX_IMAGE" and any(l.to_socket.name == "Base Color" for o in n.outputs for l in o.links))
    tex.name = "MOOSLING_source_base"
    mesh.materials.clear()

    # scale: projected size at the sprite camera (South), target in logical px
    co = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    el = math.radians(profile["camera_elevation_deg"])
    screen_v = co[:, 1] * math.sin(el) + co[:, 2] * math.cos(el)
    px_m = profile["ortho_scale"] / profile["logical_width"]
    if "height_px" in target:
        s = target["height_px"] * px_m / (screen_v.max() - screen_v.min())
    else:
        s = target["width_px"] * px_m / (co[:, 0].max() - co[:, 0].min())
    # centre on the ground contact (the feet), bottom on z = 0
    z0 = co[:, 2].min()
    ground = co[co[:, 2] <= z0 + src["ground_band"] * (co[:, 2].max() - z0)]
    off = Vector(((ground[:, 0].max() + ground[:, 0].min()) / 2, (ground[:, 1].max() + ground[:, 1].min()) / 2, z0))
    mesh.transform(Matrix.Diagonal((s, s, s, 1.0)) @ Matrix.Translation(-off))
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.update()
    info = {"scale": round(s, 5), "target": target, "dimensions_m": [round(d, 4) for d in body.dimensions],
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


def build_material(base: bpy.types.Image, cracks: bpy.types.Image) -> bpy.types.Material:
    mat = bpy.data.materials.new("MOOSLING_MAT_toon")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    L = nt.links.new
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (1200, 0)

    uv = nt.nodes.new("ShaderNodeUVMap"); uv.location = (-900, 200)
    uv.uv_map = CHAR.get("uv_map", "UVMap")
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-650, 250)
    tex.image = base; tex.interpolation = "Linear"; tex.name = "MOOSLING_base"
    L(uv.outputs[0], tex.inputs["Vector"])

    diff = nt.nodes.new("ShaderNodeBsdfDiffuse"); diff.location = (-900, -100)
    d2rgb = nt.nodes.new("ShaderNodeShaderToRGB"); d2rgb.location = (-700, -100)
    L(diff.outputs[0], d2rgb.inputs[0])
    bw = nt.nodes.new("ShaderNodeRGBToBW"); bw.location = (-520, -100)
    L(d2rgb.outputs["Color"], bw.inputs[0])
    ramp_node = nt.nodes.new("ShaderNodeValToRGB"); ramp_node.location = (-340, -100)
    ramp_node.name = "MOOSLING_light_steps"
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

    ctex = nt.nodes.new("ShaderNodeTexImage"); ctex.location = (-650, -400)
    ctex.image = cracks; ctex.interpolation = "Closest"; ctex.name = "MOOSLING_cracks"
    L(uv.outputs[0], ctex.inputs["Vector"])
    csep = nt.nodes.new("ShaderNodeSeparateColor"); csep.location = (-350, -400)
    L(ctex.outputs["Color"], csep.inputs[0])
    crack = nt.nodes.new("ShaderNodeMix"); crack.location = (620, 100)
    crack.data_type = "RGBA"; crack.name = "MOOSLING_crack"
    L(csep.outputs["Red"], crack.inputs["Factor"])
    L(lit.outputs[0], crack.inputs[6])
    crack.inputs[7].default_value = _rgba("crack")

    emit = nt.nodes.new("ShaderNodeEmission"); emit.location = (900, 0)
    L(crack.outputs[2], emit.inputs["Color"])
    emit.inputs["Strength"].default_value = 1.0
    L(emit.outputs[0], out.inputs["Surface"])
    return mat


# ---------------------------------------------------------------- rig
def _smooth(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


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


def _joints() -> dict[str, Vector]:
    """character.json "rig_setup" joints (master metres, .L = +X); .R joints mirror .L."""
    j = {k: Vector(v) for k, v in CHAR["rig_setup"]["joints"].items()}
    for k in list(j):
        if k.endswith(".L"):
            v = j[k]
            j[k[:-2] + ".R"] = Vector((-v.x, v.y, v.z))
    return j


# (name, head joint, tail joint, parent, deform)
BONES = [
    ("COG", "ground", "cog_top", "ROOT", False),
    ("BODY", "body", "neck", "COG", True),
    ("HEAD", "neck", "head_top", "BODY", True),
]
for _s in "LR":
    BONES += [
        (f"ANTLER.{_s}", f"antler.{_s}", f"antler_tip.{_s}", "HEAD", True),
        (f"THIGH.{_s}", f"hip.{_s}", f"knee.{_s}", "BODY", True),
        (f"SHIN.{_s}", f"knee.{_s}", f"ankle.{_s}", f"THIGH.{_s}", True),
        (f"FOOT.{_s}", f"ankle.{_s}", f"toe.{_s}", f"SHIN.{_s}", True),
        (f"MOSS.{_s}", f"moss.{_s}", f"moss_tip.{_s}", "BODY", True),
    ]
BONES.append(("MOSS.B", "moss.B", "moss_tip.B", "BODY", True))


def build_rig(col, root_obj) -> bpy.types.Object:
    J = _joints()
    arm = bpy.data.armatures.new("MOOSLING_rig_data")
    arm.display_type = "OCTAHEDRAL"
    rig = bpy.data.objects.new("MOOSLING_RIG", arm)
    col.objects.link(rig)
    rig.parent = root_obj
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones
    root = eb.new("ROOT"); root.head = (0, 0, 0); root.tail = (0, 0.2, 0); root.use_deform = False
    for name, h, t, parent, deform in BONES:
        b = eb.new(name)
        b.head, b.tail = J[h], J[t]
        b.parent = eb[parent]
        b.use_connect = name.startswith(("SHIN", "FOOT"))
        b.use_deform = deform
    for s in "LR":
        # leg IK: IK_FOOT sits at the ankle and owns the foot (planted feet)
        ank = eb[f"FOOT.{s}"].head.copy()
        knee = eb[f"SHIN.{s}"].head.copy()
        ik = eb.new(f"IK_FOOT.{s}")
        ik.head = ank; ik.tail = (ank.x, ank.y - 0.1, ank.z); ik.parent = eb["ROOT"]; ik.use_deform = False
        eb[f"FOOT.{s}"].use_connect = False
        eb[f"FOOT.{s}"].parent = ik
        pole = eb.new(f"POLE_KNEE.{s}")
        pole.head = (knee.x, knee.y - 0.4, knee.z); pole.tail = (knee.x, knee.y - 0.5, knee.z)
        pole.parent = eb["ROOT"]; pole.use_deform = False
    # rolls: local Z forward (-Y) on the spine, legs, antlers and moss (rot X = bend forward/back,
    # rot Z = swing sideways); feet and foot controls: local Z up
    for b in eb:
        up = b.name.startswith(("FOOT", "IK_FOOT", "POLE"))
        b.align_roll(Vector((0.0, 0.0, 1.0)) if up else Vector((0.0, -1.0, 0.0)))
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
    ctrl = arm.collections.new("CONTROLS")
    dfm = arm.collections.new("DEFORM")
    for b in arm.bones:
        (dfm if b.use_deform else ctrl).assign(b)
    return rig


def rig_weights(co: np.ndarray) -> dict[str, np.ndarray]:
    """Procedural spatial weights (character.json "rig_setup" "weights"): smooth functions of the rest
    position, so neighbouring shells of the patchwork mesh always move together."""
    W = CHAR["rig_setup"]["weights"]
    J = _joints()
    x, y, z = co[:, 0], co[:, 1], co[:, 2]
    out: dict[str, np.ndarray] = {}
    # antlers + hanging leaves: above antler_z, outside the head sphere
    hc, hr = np.array(W["head_centre"]), W["head_radius"]
    d_head = np.linalg.norm(co - hc, axis=1)
    antler = _smooth(*W["antler_z"], z) * _smooth(hr + W["antler_out"][0], hr + W["antler_out"][1], d_head)
    antler = np.maximum(antler, _smooth(*W["leaf_x"], np.abs(x)) * _smooth(*W["leaf_z"], z))
    # legs: a cylinder around each foot centre, below the belly
    leg_low = 1.0 - _smooth(*W["leg_top_z"], z)
    legs = {}
    for s in "LR":
        fx = J[f"ankle.{s}"].x
        rad = np.hypot(x - fx, y - J[f"ankle.{s}"].y)
        legs[s] = leg_low * (1.0 - _smooth(*W["leg_radius"], rad))
    # moss skirt: outside the belly cylinder, hanging below moss_attach_z
    bc = np.array(W["belly_centre"])
    rxy = np.hypot(x - bc[0], y - bc[1])
    moss = (_smooth(W["belly_radius"] + W["moss_out"][0], W["belly_radius"] + W["moss_out"][1], rxy)
            * _smooth(W["moss_attach_z"][0], W["moss_attach_z"][1], z) * W["moss_max"])
    moss = moss * (1.0 - antler)
    safe = np.maximum(rxy, 1e-6)
    dirs = {"L": np.maximum(0, (x - bc[0]) / safe), "R": np.maximum(0, -(x - bc[0]) / safe),
            "B": np.maximum(0, (y - bc[1]) / safe)}
    dirs = {k: v ** 1.5 for k, v in dirs.items()}
    dsum = np.maximum(sum(dirs.values()), 1e-6)
    for s in "LR":
        out[f"ANTLER.{s}"] = antler * _smooth(-0.02, 0.02, x if s == "L" else -x)
        leg = legs[s] * (1.0 - antler) * (1.0 - moss)
        foot = leg * (1.0 - _smooth(*W["foot_top_z"], z))
        shin = leg * _smooth(*W["foot_top_z"], z) * (1.0 - _smooth(*W["shin_top_z"], z))
        out[f"FOOT.{s}"], out[f"SHIN.{s}"], out[f"THIGH.{s}"] = foot, shin, leg - foot - shin
    for k in "LRB":
        out[f"MOSS.{k}"] = moss * dirs[k] / dsum
    rest = np.clip(1.0 - sum(out.values()), 0.0, 1.0)
    head = _smooth(*W["neck_z"], z)
    out["HEAD"] = rest * head
    out["BODY"] = rest * (1.0 - head)
    return out


def bind(body, rig) -> dict:
    n = len(body.data.vertices)
    co = np.empty(n * 3)
    body.data.vertices.foreach_get("co", co)
    weights = rig_weights(co.reshape(-1, 3))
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
          flowers: str | None = None, pose_style: dict | None = None) -> dict:
    """target: a name of source_model "targets" or a dict ({"height_px": ..} / {"width_px": ..});
    default source_model "target"."""
    reset_scene()
    scene = bpy.context.scene
    scene.name = "MOOSLING"
    char = _collection("MOOSLING")
    geo_col = _collection("MOOSLING_GEO", char)
    rig_col = _collection("MOOSLING_RIG", char)

    root = bpy.data.objects.new("MOOSLING_ROOT", None)  # direction root: rotated per facing
    root.empty_display_type = "ARROWS"
    root.empty_display_size = 0.3
    rig_col.objects.link(root)

    profile = load_profile(CHAR["profile"])
    src = CHAR["source_model"]
    if isinstance(target, str):
        target = src["targets"][target]
    body, source_tex, body_info = import_body(geo_col, profile, target or src["target"])
    body.parent = root
    build_render_rig(scene, profile, target=root)
    scene.render.fps = 24

    px, crack, tex_info = derive_texture_arrays(source_tex, flowers or CHAR["flowers"]["mode"])
    tex_info["reference_crack_hits"] = project_reference_cracks(scene, body, crack)
    tex_info["crack_texels"] = int(crack.sum())
    base, cracks = save_textures(px, crack)
    body.data.materials.append(build_material(base, cracks))
    bpy.data.images.remove(source_tex)
    for img in list(bpy.data.images):  # the GLB's metallic/roughness and normal maps
        if img.users == 0:
            bpy.data.images.remove(img)
    body_info.update(tex_info)

    rig = build_rig(rig_col, root)
    body_info["weights"] = bind(body, rig)
    body_info["bones"] = [b.name for b in rig.data.bones]
    info_actions = actions.build_all(rig, pose_style)

    info = {"objects": sorted(o.name for o in bpy.data.objects), "body": body_info, "actions": info_actions}
    if save_copy is not None:
        Path(save_copy).parent.mkdir(parents=True, exist_ok=True)
        for img in (base, cracks):
            img.pack()
        bpy.ops.wm.save_as_mainfile(filepath=str(save_copy), copy=True, compress=True)
        for img in (base, cracks):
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
    flw = next((a.split("=", 1)[1] for a in argv if a.startswith("--flowers=")), None)
    style = next((json.loads(a.split("=", 1)[1]) for a in argv if a.startswith("--style=")), None)
    if tgt and tgt.startswith("{"):
        tgt = json.loads(tgt)
    print("MOOSLING_BUILD", json.dumps(build(save="--save" in argv, save_copy=Path(copy) if copy else None,
                                             target=tgt, flowers=flw, pose_style=style)))
