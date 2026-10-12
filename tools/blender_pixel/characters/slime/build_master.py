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
import master_common  # noqa: E402

# live MCP sessions keep modules cached between runs
for _module in (actions, blender_render_rig, master_common):
    importlib.reload(_module)
from master_common import (TIMELINE_FPS, band_rgba, constant_ramp, finish_rig,  # noqa: E402
                           move_to_collection, new_scene, save_blend_copy, smoothstep)

build_render_rig = blender_render_rig.build_render_rig
load_profile = blender_render_rig.load_profile

CHAR = json.loads((HERE / "character.json").read_text())
BLEND_PATH = REPO / CHAR["blend"]
BANDS = {k: tuple(v) for k, v in CHAR["bands"].items()}
EYE_ATTR = "slime_eye"
EYE_MASK_PATH = BLEND_PATH.parent / "textures" / "slime_eyes_ref.png"
# Shut eyes (user 2026-10-09, the rest): a second mask on the same projection, a flat bar per eye
# (character.json eye_regions.shut: its rows of the reference and how far it runs out past the open eye).
# The control bone LID blends from the open mask to it (its local Y: 0 open, 1 shut) through a driver.
SHUT_MASK_PATH = BLEND_PATH.parent / "textures" / "slime_eyes_shut.png"
LID_BONE, LID_NODE = "LID", "SLIME_lid"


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
    height), the width is renormalised afterwards by the reference-width scaling. `tip` (the drop
    form) draws the body above `from` of its height into a point: narrower by up to `pinch` (quickly at
    first, along `power`: a neck, not a cone), higher by `rise` of the height, its end leaning `lean` of the height to one side."""
    zs = [v.co.z for v in mesh.vertices]
    z0, z1 = min(zs), max(zs)
    tip = shape.get("tip")
    for v in mesh.vertices:
        t = (v.co.z - z0) / (z1 - z0)
        k = 1.0 + shape.get("bulge", 0.0) * max(0.0, 1.0 - abs(t - shape.get("bulge_at", 0.2)) / 0.45)
        u = max(0.0, (t - tip["from"]) / (1.0 - tip["from"])) if tip else 0.0
        if u > 0.0:
            k *= 1.0 - tip["pinch"] * (1.0 - (1.0 - u) ** tip["power"])
        v.co.x = v.co.x * k + (tip["lean"] * (z1 - z0) * u * u if u > 0.0 else 0.0)
        v.co.y *= k
        v.co.z = z0 + (v.co.z - z0) * shape.get("flatten", 1.0) + (tip["rise"] * (z1 - z0) * u * u if u > 0.0 else 0.0)


def faceted(body, spec: dict) -> None:
    """The crystal form's body: cut down to `faces` flat facets, their corners pushed in and out by up to
    `jag` of their distance from the upright (seeded), above `from` of the height more (`crest` times)."""
    import random
    mesh = body.data
    cut = body.modifiers.new("facets", "DECIMATE")
    cut.ratio = spec["faces"] / len(mesh.polygons)
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    bpy.ops.object.modifier_apply(modifier=cut.name)
    body.select_set(False)
    mesh = body.data
    top = max(v.co.z for v in mesh.vertices)
    rng = random.Random(spec["seed"])
    for v in mesh.vertices:
        if v.co.z <= 0.02 * top:
            continue   # the base stays on the ground
        k = 1.0 + rng.uniform(-spec["jag"], spec["jag"]) * (spec["crest"] if v.co.z > spec["from"] * top else 1.0)
        v.co.x *= k
        v.co.y *= k
    for poly in mesh.polygons:
        poly.use_smooth = False


def import_body(col, profile: dict, shape: dict | None = None, width_px: float | None = None,
                facets: dict | None = None) -> bpy.types.Object:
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
    move_to_collection(body, col)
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
    s = (width_px or src["target_width_px"]) * px_m / (max(xs) - min(xs))
    off = Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, min(zs)))
    mesh.transform(Matrix.Diagonal((s, s, s, 1.0)) @ Matrix.Translation(-off))
    for p in mesh.polygons:
        p.use_smooth = True
    if facets:
        faceted(body, facets)
        mesh = body.data
    mesh.update()
    dims = [round(d, 4) for d in body.dimensions]
    return body, {"scale": round(s, 5), "dimensions_m": dims, "faces": len(mesh.polygons), "eye_faces": eye_faces}


def _mask_image(name: str, path: Path, size: tuple[int, int], hits: set) -> bpy.types.Image:
    """A black and white mask written to `path` and loaded from it: `hits` are its white pixels (x, y from the top)."""
    w, h = size
    tmp = bpy.data.images.new(name + "_tmp", w, h, alpha=False)
    out = [0.0] * (w * h * 4)
    for i in range(w * h):
        out[i * 4:i * 4 + 4] = (1.0, 1.0, 1.0, 1.0) if (i % w, h - 1 - i // w) in hits else (0.0, 0.0, 0.0, 1.0)
    tmp.pixels = out
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp.filepath_raw = str(path)
    tmp.file_format = "PNG"
    tmp.save()
    bpy.data.images.remove(tmp)
    mask = bpy.data.images.load(str(path), check_existing=False)
    mask.name = name
    mask.colorspace_settings.name = "Non-Color"
    return mask


def shut_eye_mask(size: tuple[int, int], open_pixels: set) -> bpy.types.Image:
    """The shut eyes' mask: per eye of the open mask (a run of columns) a bar over the rows of
    eye_regions.shut, `widen` pixels out to both sides."""
    shut = CHAR["eye_regions"]["shut"]
    columns = sorted({x for x, _y in open_pixels})
    runs, start = [], columns[0]
    for a, b in zip(columns, columns[1:] + [None]):
        if b is None or b != a + 1:
            runs.append((start, a))
            start = b
    hits = {(x, y) for x0, x1 in runs for x in range(x0 - shut["widen"], x1 + shut["widen"] + 1)
            for y in range(shut["rows"][0], shut["rows"][1])}
    return _mask_image("SLIME_eyes_shut", SHUT_MASK_PATH, size, hits)


def project_reference_eyes(scene, body) -> tuple[bpy.types.Image, bpy.types.Image, int]:
    """Eyes from the South reference: a South-camera projection UV (EYE_UV, rest mesh, front
    faces only) and a packed mask image of the reference eye pixels (Closest). South renders
    pixel-exact; the eyes stay on the surface in every direction and under deformation.
    Pixel grids match because the reference and the render share frame size and ground row.
    Returns the open mask, the shut one (shut_eye_mask) and the open eyes' pixel count."""
    ref = bpy.data.images.load(str(REPO / CHAR["canonical_reference"]), check_existing=False)
    w, h = ref.size
    px = list(ref.pixels)  # 8-bit PNG: stored sRGB values as floats, rows bottom-up
    bpy.data.images.remove(ref)
    eye = BANDS["eye"][0] / 255.0
    x0, y0, x1, y1 = CHAR["eye_regions"]["reference_box"]
    hits = set()
    for i in range(w * h):
        x, y = i % w, h - 1 - i // w
        if x0 <= x < x1 and y0 <= y < y1 and px[i * 4 + 3] > 0.5 and abs(px[i * 4] - eye) < 0.01:
            hits.add((x, y))
    count = len(hits)
    mask = _mask_image("SLIME_eyes_ref", EYE_MASK_PATH, (w, h), hits)
    shut = shut_eye_mask((w, h), hits)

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
    return mask, shut, count



# ---------------------------------------------------------------- rig
# Blob rig (user decision 2026-09-25): COG at the ground centre (its scale squashes
# the whole body about the ground), a spine of BASE -> BODY -> TOP and four
# horizontal LOBE bones for bulges. Weights are procedural (height bands and
# direction lobes), so they are deterministic and smooth on the dense source mesh.
BAND = {"base_top": 0.50, "top_start": 0.55}   # height fractions (t = z / height)
LOBES = {"F": (0.0, -1.0), "B": (0.0, 1.0), "L": (1.0, 0.0), "R": (-1.0, 0.0)}  # .L = +X (Blender convention)
LOBE_T, LOBE_WIDTH, LOBE_MAX = 0.30, 0.50, 0.50  # broad and soft: a narrow lobe pinched a nose with a crease
# Swing-after bones (user 2026-10-09, locomotion rework): CAP is the tip of TOP (it swings after the body
# and takes a bubble), SKIRT.* the base's rim at the ground (it runs out under a landing). Each takes its
# weights from the bone it hangs on, so an unposed CAP or SKIRT leaves every older pose as it was.
CAP_FROM, CAP_FULL, CAP_MAX = 0.74, 0.97, 0.85     # height fractions of TOP's share that goes to CAP
SKIRT_T, SKIRT_MAX = 0.26, 0.60                     # the rim reaches up to this height; its largest share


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
    bone("CAP", (0, 0, CAP_FROM * h), (0, 0, 1.00 * h), "TOP")
    bone(LID_BONE, (0, 0, 0), (0, 0, 0.12 * h), "ROOT", deform=False)   # a control: its local Y shuts the eyes
    for key, (dx, dy) in LOBES.items():
        bone(f"LOBE.{key}", (0, 0, LOBE_T * h), (dx * 0.9 * r, dy * 0.9 * r, LOBE_T * h), "BASE")
        bone(f"SKIRT.{key}", (0, 0, 0.04 * h), (dx * 0.9 * r, dy * 0.9 * r, 0.04 * h), "BASE")
    for b in eb:  # rolls: spine local Z forward (-Y), lobes and the rim local Z up
        b.align_roll(Vector((0.0, 0.0, 1.0)) if b.name.startswith(("LOBE", "SKIRT")) else Vector((0.0, -1.0, 0.0)))
    bpy.ops.object.mode_set(mode="OBJECT")
    finish_rig(rig)

    # procedural weights
    groups = {n: body.vertex_groups.new(name=n) for n in ["BASE", "BODY", "TOP", "CAP"]
              + [f"{part}.{k}" for part in ("LOBE", "SKIRT") for k in LOBES]}
    for v in body.data.vertices:
        t = v.co.z / h
        rad = math.hypot(v.co.x, v.co.y)
        w_top = smoothstep(BAND["top_start"], 0.95, t)
        w_base = 1.0 - smoothstep(0.15, BAND["base_top"], t)
        w_body = max(0.0, 1.0 - w_top - w_base)
        lobes = {}
        if rad > 1e-6:
            for k, (dx, dy) in LOBES.items():
                c = max(0.0, (v.co.x * dx + v.co.y * dy) / rad)
                bell = max(0.0, 1.0 - abs(t - LOBE_T) / LOBE_WIDTH)
                lobes[k] = LOBE_MAX * c ** 1.5 * (rad / r) ** 1.5 * bell
        rest = 1.0 - min(0.9, sum(lobes.values()))
        # CAP takes the tip's share of TOP, SKIRT.* the rim's share of BASE (by direction, toward the outside)
        cap = CAP_MAX * smoothstep(CAP_FROM, CAP_FULL, t)
        skirts = {}
        if rad > 1e-6:
            low = 1.0 - smoothstep(0.0, SKIRT_T, t)
            for k, (dx, dy) in LOBES.items():
                c = max(0.0, (v.co.x * dx + v.co.y * dy) / rad)
                skirts[k] = SKIRT_MAX * c ** 1.5 * (rad / r) ** 2 * low
        rim = min(1.0, sum(skirts.values()))
        for name, w in (("BASE", w_base * rest * (1.0 - rim)), ("BODY", w_body * rest),
                        ("TOP", w_top * rest * (1.0 - cap)), ("CAP", w_top * rest * cap),
                        *((f"SKIRT.{k}", w_base * rest * w) for k, w in skirts.items())):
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


# The magma form (user 2026-10-09): a dark crust (its own bands below the gel's, no gloss) with cracks that
# glow (the band "hot": the game's palette ramp draws it in the form's glow colour, lets the glow run
# through it and lights it). The cracks are the cell borders of a Voronoi texture on the rest shape, so they
# stay on the gel as it moves.
CRUST = {"crack_scale": 3.3, "crack_width": 0.075, "randomness": 0.9}
CRUST_STOPS = [(0.0, "crust_deep"), (0.30, "crust"), (0.56, "crust_hi"), (0.80, "core_deep")]


# The glowing core (user 2026-10-09, a celestial form): seen through the gel from every side. A texel shows
# it where the ray to the camera passes within `radius` of a point on the body's upright (`height` of the
# body's height, sinking with the body's squash through a driver), drawn in the band "hot" (the game's glow
# band: the form's glow colour, running in waves, lit), with a paler ring out to `ring`. Master metres.
CORE = {"height": 0.52, "radius": 0.15, "ring": 0.21, "ring_band": "gloss_dim"}
CORE_NODE = "SLIME_core_squash"
# The crystal form: a body of flat facets, toned by the light alone (no rim gradient, no gloss spots).
CRYSTAL_STOPS = [(0.0, "core"), (0.10, "shadow"), (0.22, "mid"), (0.36, "rim"), (0.52, "rim_hi"), (0.70, "gloss_dim"), (0.88, "gloss")]


def _drive(mat: bpy.types.Material, path: str, rig, bone: str, transform: str) -> None:
    """A material value follows one transform channel of a bone (no script: an average of one variable)."""
    curve = mat.node_tree.driver_add(path)
    curve.driver.type = "AVERAGE"
    var = curve.driver.variables.new()
    var.name, var.type = "value", "TRANSFORMS"
    target = var.targets[0]
    target.id, target.bone_target = rig, bone
    target.transform_type, target.transform_space = transform, "LOCAL_SPACE"


def drive_lid(mat: bpy.types.Material, rig) -> None:
    """The eyes' blend from the open mask to the shut one follows the control bone LID, and a core's height
    the body's squash (COG)."""
    if mat.node_tree.nodes.get(LID_NODE) is not None:
        _drive(mat, f'nodes["{LID_NODE}"].inputs[0].default_value', rig, LID_BONE, "LOC_Y")
    if mat.node_tree.nodes.get(CORE_NODE) is not None:
        _drive(mat, f'nodes["{CORE_NODE}"].outputs[0].default_value', rig, "COG", "SCALE_Y")


def build_material(profile: dict, eye_mask: bpy.types.Image | None = None, crust: dict | None = None,
                   shut_mask: bpy.types.Image | None = None, core: dict | None = None,
                   facets: bool = False) -> bpy.types.Material:
    """crust: the magma form's crust and cracks; core: the glowing core ({**CORE, "top": the body's height});
    facets: the crystal form's flat facets."""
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
    body = constant_ramp(nt, [(p, band_rgba(BANDS, k)) for p, k in
                              (CRUST_STOPS if crust else CRYSTAL_STOPS if facets else RIM_STOPS)], 20, 200)
    body.name = "SLIME_rim_bands"
    L(dbw.outputs[0] if facets else add.outputs[0], body.inputs[0])
    # unlit core: a darker band where the light does not reach and the surface faces the camera
    deep = nt.nodes.new("ShaderNodeMath"); deep.location = (20, -40)
    deep.operation = "LESS_THAN"; deep.inputs[1].default_value = 0.08
    L(dbw.outputs[0], deep.inputs[0])
    deep_mix = nt.nodes.new("ShaderNodeMix"); deep_mix.location = (300, 150)
    deep_mix.data_type = "RGBA"; deep_mix.name = "SLIME_core_deep"
    L(deep.outputs[0], deep_mix.inputs["Factor"])
    L(body.outputs["Color"], deep_mix.inputs[6])
    deep_mix.inputs[7].default_value = band_rgba(BANDS, "crust_deep" if crust else "core_deep")

    # gloss: camera-space highlight spots (the reference keeps them at the same screen
    # place in every direction): dot(camera normal, spot direction) -> constant bands
    # the camera is fixed in the world, so camera-space spots become constant world directions
    geo = nt.nodes.new("ShaderNodeNewGeometry"); geo.location = (-1100, -300)
    el = math.radians(profile["camera_elevation_deg"])
    cam_rot = Euler((math.pi / 2 - el, 0.0, 0.0)).to_matrix()
    black = (0.0, 0.0, 0.0, 1.0)
    prev = deep_mix.outputs[2]
    for i, (direction, stops) in enumerate([] if crust or facets else GLOSS_SPOTS):
        dot = nt.nodes.new("ShaderNodeVectorMath"); dot.location = (-700, -300 - 220 * i)
        dot.operation = "DOT_PRODUCT"
        L(geo.outputs["Normal"], dot.inputs[0])
        dot.inputs[1].default_value = cam_rot @ Vector(direction).normalized()
        gloss = constant_ramp(nt, [(0.0, black)] + [(p, band_rgba(BANDS, k)) for p, k in stops], -480, -300 - 220 * i)
        gloss.name = f"SLIME_gloss_{i}"
        L(dot.outputs["Value"], gloss.inputs[0])
        lighten = nt.nodes.new("ShaderNodeMix"); lighten.location = (320 + 120 * i, 50 - 60 * i)
        lighten.data_type = "RGBA"; lighten.blend_type = "LIGHTEN"
        lighten.inputs["Factor"].default_value = 1.0
        L(prev, lighten.inputs[6])
        L(gloss.outputs["Color"], lighten.inputs[7])
        prev = lighten.outputs[2]

    if crust:
        coords = nt.nodes.new("ShaderNodeTexCoord"); coords.location = (-300, -700)
        cells = nt.nodes.new("ShaderNodeTexVoronoi"); cells.location = (-100, -700)
        cells.feature = "DISTANCE_TO_EDGE"
        cells.inputs["Scale"].default_value = crust["crack_scale"]
        cells.inputs["Randomness"].default_value = crust["randomness"]
        L(coords.outputs["Generated"], cells.inputs["Vector"])
        edge = nt.nodes.new("ShaderNodeMath"); edge.location = (100, -700)
        edge.operation = "LESS_THAN"; edge.inputs[1].default_value = crust["crack_width"]
        L(cells.outputs["Distance"], edge.inputs[0])
        hot = nt.nodes.new("ShaderNodeMix"); hot.location = (520, 150)
        hot.data_type = "RGBA"; hot.name = "SLIME_cracks"
        L(edge.outputs[0], hot.inputs["Factor"])
        L(prev, hot.inputs[6])
        hot.inputs[7].default_value = band_rgba(BANDS, "hot")
        prev = hot.outputs[2]

    if core:
        # object space: the direction root turns the body, the camera stands; the armature poses in it
        at = nt.nodes.new("ShaderNodeVectorTransform"); at.location = (-900, -900)
        at.vector_type, at.convert_from, at.convert_to = "POINT", "WORLD", "OBJECT"
        L(geo.outputs["Position"], at.inputs[0])
        ray = nt.nodes.new("ShaderNodeVectorTransform"); ray.location = (-900, -1100)
        ray.vector_type, ray.convert_from, ray.convert_to = "VECTOR", "WORLD", "OBJECT"
        L(geo.outputs["Incoming"], ray.inputs[0])
        squash = nt.nodes.new("ShaderNodeValue"); squash.location = (-1100, -1300); squash.name = CORE_NODE
        squash.outputs[0].default_value = 1.0
        height = nt.nodes.new("ShaderNodeMath"); height.location = (-900, -1300); height.operation = "MULTIPLY"
        L(squash.outputs[0], height.inputs[0])
        height.inputs[1].default_value = core["height"] * core["top"]
        centre = nt.nodes.new("ShaderNodeCombineXYZ"); centre.location = (-700, -1300)
        L(height.outputs[0], centre.inputs["Z"])
        off = nt.nodes.new("ShaderNodeVectorMath"); off.location = (-500, -1000); off.operation = "SUBTRACT"
        L(at.outputs[0], off.inputs[0])
        L(centre.outputs[0], off.inputs[1])
        along = nt.nodes.new("ShaderNodeVectorMath"); along.location = (-300, -1100); along.operation = "DOT_PRODUCT"
        L(off.outputs[0], along.inputs[0])
        L(ray.outputs[0], along.inputs[1])
        back = nt.nodes.new("ShaderNodeVectorMath"); back.location = (-100, -1100); back.operation = "SCALE"
        L(ray.outputs[0], back.inputs[0])
        L(along.outputs["Value"], back.inputs["Scale"])
        beside = nt.nodes.new("ShaderNodeVectorMath"); beside.location = (100, -1000); beside.operation = "SUBTRACT"
        L(off.outputs[0], beside.inputs[0])
        L(back.outputs[0], beside.inputs[1])
        far = nt.nodes.new("ShaderNodeVectorMath"); far.location = (300, -1000); far.operation = "LENGTH"
        L(beside.outputs[0], far.inputs[0])
        for name, reach, band in (("SLIME_core_ring", core["ring"], core["ring_band"]), ("SLIME_core", core["radius"], "hot")):
            near = nt.nodes.new("ShaderNodeMath"); near.location = (500, -1000); near.operation = "LESS_THAN"
            near.inputs[1].default_value = reach
            L(far.outputs["Value"], near.inputs[0])
            lit = nt.nodes.new("ShaderNodeMix"); lit.location = (640, 150)
            lit.data_type = "RGBA"; lit.name = name
            L(near.outputs[0], lit.inputs["Factor"])
            L(prev, lit.inputs[6])
            lit.inputs[7].default_value = band_rgba(BANDS, band)
            prev = lit.outputs[2]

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
        seen = tex.outputs["Color"]
        if shut_mask is not None:   # the open eyes, or the shut ones where LID says so (drive_lid)
            shut = nt.nodes.new("ShaderNodeTexImage"); shut.location = (320, -700)
            shut.image = shut_mask; shut.interpolation = "Closest"; shut.extension = "CLIP"; shut.name = "SLIME_eye_shut_mask"
            L(uvn.outputs[0], shut.inputs["Vector"])
            lid = nt.nodes.new("ShaderNodeMix"); lid.location = (500, -520)
            lid.data_type = "RGBA"; lid.name = LID_NODE
            lid.inputs[0].default_value = 0.0
            L(tex.outputs["Color"], lid.inputs[6])
            L(shut.outputs["Color"], lid.inputs[7])
            seen = lid.outputs[2]
        mx = nt.nodes.new("ShaderNodeMath"); mx.location = (620, -300); mx.operation = "MAXIMUM"
        L(eye_attr.outputs["Fac"], mx.inputs[0])
        L(seen, mx.inputs[1])
        eye_fac = mx.outputs[0]
    L(eye_fac, eye.inputs["Factor"])
    L(prev, eye.inputs[6])
    eye.inputs[7].default_value = band_rgba(BANDS, "eye")

    emit = nt.nodes.new("ShaderNodeEmission"); emit.location = (1000, 0)
    L(eye.outputs[2], emit.inputs["Color"])
    emit.inputs["Strength"].default_value = 1.0
    L(emit.outputs[0], out.inputs["Surface"])
    return mat


# ---------------------------------------------------------------- forms: the sprout
# The nature form (user 2026-10-09): a tuft of leaves on the tip. Modelled here (a midrib strip per leaf,
# folded along it and curled out), on one bone that hangs on CAP: it swings with the tip and after it
# (actions.py adds its swing to every pose). Two flat bands by the light, so the game's palette ramp draws
# the leaves in the element colour, lighter than the gel.
SPROUT = {"leaves": 5, "length": 0.27, "width": 0.13, "rise_deg": 34.0, "curl": 0.42, "fold": 0.22, "rows": 6,
          "small_every": 2, "small": 0.74, "stem": 0.03, "sink": 0.03}
LEAF_STOPS = [(0.0, "mid"), (0.30, "rim_hi"), (0.62, "gloss_dim")]


# Frost (user 2026-10-09: the ice spikes, picked over a crown round the tip): ice crystals. Each crystal is (the side it stands
# on in degrees round the upright, 0 = the front; how far from the upright it stands on the body and how
# far its axis tips, in degrees; its length and its shoulder's radius in master metres).
ICE_STOPS = [(0.0, "mid"), (0.22, "rim_hi"), (0.48, "gloss_dim"), (0.74, "gloss")]
SPIKES = {"sides": 5, "seed": 3, "crystals": [
    (0, 4, 0, 0.40, 0.085), (180, 30, 34, 0.34, 0.078), (140, 44, 50, 0.25, 0.062), (222, 46, 52, 0.27, 0.064),
    (92, 40, 46, 0.22, 0.056), (268, 40, 46, 0.21, 0.056), (180, 58, 66, 0.20, 0.052), (38, 30, 34, 0.18, 0.05),
    (322, 30, 34, 0.17, 0.05)]}
# Earth (user 2026-10-09): a stone cap. A shell of flat facets that follows the body's top `thick` above it
# (each corner by its own share), down to `reach` degrees from the upright with a ragged edge (`edge`).
STONE_STOPS = [(0.0, "shadow"), (0.14, "mid"), (0.30, "rim"), (0.48, "rim_hi"), (0.70, "gloss_dim")]
STONE = {"subdivisions": 2, "seed": 7, "reach": 84.0, "edge": 12.0, "thick": 0.09, "rough": 0.5, "wall": 0.05}
RAY_FROM = 0.45   # share of the body's height on its upright, from which the body's surface is looked for


def _flat_material(name: str, stops: list) -> bpy.types.Material:
    """Flat bands by the light (stops of BANDS), unlit otherwise: leaves, crystals, stone."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    diff = nt.nodes.new("ShaderNodeBsdfDiffuse")
    to_rgb = nt.nodes.new("ShaderNodeShaderToRGB")
    nt.links.new(diff.outputs[0], to_rgb.inputs[0])
    bw = nt.nodes.new("ShaderNodeRGBToBW")
    nt.links.new(to_rgb.outputs["Color"], bw.inputs[0])
    ramp = constant_ramp(nt, [(p, band_rgba(BANDS, k)) for p, k in stops], 0, 0)
    nt.links.new(bw.outputs[0], ramp.inputs[0])
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(ramp.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    return mat


def build_leaf_material() -> bpy.types.Material:
    return _flat_material("SLIME_MAT_leaf", LEAF_STOPS)


def _tip_bone(rig, name: str, head: float, tail: float, parent: str = "CAP") -> None:
    """The bone something on the body rides (added to the rig here): upright from `head` to `tail`."""
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    bone = eb.new(name)
    bone.head, bone.tail = (0.0, 0.0, head), (0.0, 0.0, tail)
    bone.parent = eb[parent]
    bone.align_roll(Vector((0.0, -1.0, 0.0)))
    bpy.ops.object.mode_set(mode="OBJECT")
    rig.pose.bones[name].rotation_mode = "XYZ"


def _tip_object(col, rig, name: str, bm, material: bpy.types.Material, bone: str, wall: float) -> bpy.types.Object:
    """The mesh of something on the body, all of it on `bone`, `wall` thick (two sides and an edge the outline finds)."""
    mesh = bpy.data.meshes.new(f"SLIME_{name}_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(f"SLIME_GEO_{name}", mesh)
    col.objects.link(obj)
    obj.parent = rig
    obj.vertex_groups.new(name=bone).add(range(len(mesh.vertices)), 1.0, "REPLACE")
    obj.modifiers.new("rig", "ARMATURE").object = rig
    if wall:
        solid = obj.modifiers.new("thick", "SOLIDIFY")
        solid.thickness = wall
    return obj


def _toward(side_deg: float, from_up_deg: float) -> Vector:
    """A direction by the side it points to (degrees round the upright, 0 = the front, -Y) and its angle from the upright."""
    side, tilt = math.radians(side_deg), math.radians(from_up_deg)
    return Vector((math.sin(tilt) * math.sin(side), -math.sin(tilt) * math.cos(side), math.cos(tilt)))


def _surface(body):
    """The body's rest surface, to stand things on (_on_body)."""
    from mathutils.bvhtree import BVHTree
    mesh = body.data
    return BVHTree.FromPolygons([v.co.copy() for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons])


def _on_body(tree, origin: Vector, direction: Vector) -> Vector:
    """The point of the body's surface that lies along `direction` from `origin` (looked for from outside)."""
    direction = direction.normalized()
    hit = tree.ray_cast(origin + direction * 10.0, -direction)
    if hit[0] is None:
        raise ValueError(f"no body along {tuple(direction)}")
    return hit[0]


def _crystal(bm, base: Vector, axis: Vector, length: float, radius: float, sides: int, rng) -> None:
    """One crystal: a prism of `sides` flat faces that widens to its shoulder and ends in a point; its foot is sunk in the body."""
    axis = axis.normalized()
    right = axis.orthogonal().normalized()
    ahead = axis.cross(right)
    turn = rng.uniform(0.0, math.tau)

    def ring(at: float, r: float) -> list:
        return [bm.verts.new(base + axis * at + (right * math.cos(a) + ahead * math.sin(a)) * r * rng.uniform(0.85, 1.15))
                for a in (turn + math.tau * i / sides for i in range(sides))]
    foot, shoulder = ring(-0.2 * length, radius * 0.8), ring(0.6 * length, radius)
    point = bm.verts.new(base + axis * length)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((foot[i], foot[j], shoulder[j], shoulder[i]))
        bm.faces.new((shoulder[i], shoulder[j], point))


def build_crystals(col, rig, body, spec: dict, name: str) -> bpy.types.Object:
    """Ice crystals on the body (SPIKES: over the top and the back), on one bone named like them that hangs
    on CAP."""
    import bmesh
    import random
    top = max(v.co.z for v in body.data.vertices)
    tree, origin, rng = _surface(body), Vector((0.0, 0.0, RAY_FROM * top)), random.Random(spec["seed"])
    bone = name.upper()
    _tip_bone(rig, bone, 0.86 * top, 1.1 * top)
    bm = bmesh.new()
    for side, stand, tip, length, radius in spec["crystals"]:
        _crystal(bm, _on_body(tree, origin, _toward(side, stand)), _toward(side, tip), length, radius, spec["sides"], rng)
    return _tip_object(col, rig, name, bm, _flat_material("SLIME_MAT_ice", ICE_STOPS), bone, 0.0)


def build_stone(col, rig, body) -> bpy.types.Object:
    """The stone cap, on the bone STONE that hangs on TOP (it rides the body's top and keeps its size)."""
    import bmesh
    import random
    spec = STONE
    top = max(v.co.z for v in body.data.vertices)
    tree, origin, rng = _surface(body), Vector((0.0, 0.0, RAY_FROM * top)), random.Random(spec["seed"])
    _tip_bone(rig, "STONE", 0.70 * top, 1.05 * top, "TOP")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=spec["subdivisions"], radius=1.0)
    gone = []
    for v in sorted(bm.verts, key=lambda vert: vert.index):
        direction = v.co.normalized()
        if math.degrees(math.acos(max(-1.0, min(1.0, direction.z)))) > spec["reach"] + rng.uniform(-spec["edge"], spec["edge"]):
            gone.append(v)
            continue
        v.co = _on_body(tree, origin, direction) + direction * spec["thick"] * rng.uniform(1.0 - spec["rough"], 1.0 + spec["rough"])
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    return _tip_object(col, rig, "stone", bm, _flat_material("SLIME_MAT_stone", STONE_STOPS), "STONE", spec["wall"])


def build_sprout(col, rig, body) -> bpy.types.Object:
    """The leaves on the tip, on the bone SPROUT (added to the rig here, a child of CAP)."""
    import bmesh
    spec = SPROUT
    top = max(v.co.z for v in body.data.vertices)
    _tip_bone(rig, "SPROUT", top - spec["sink"], top + spec["length"] * 0.6)
    bm = bmesh.new()
    for i in range(spec["leaves"]):
        size = spec["small"] if i % spec["small_every"] else 1.0
        length, width = spec["length"] * size, spec["width"] * size
        turn = Matrix.Rotation(math.radians(360.0 * i / spec["leaves"] + 18.0), 4, "Z")
        rise = math.radians(spec["rise_deg"] + (10.0 if size < 1.0 else 0.0))
        rows = []
        for r in range(spec["rows"] + 1):
            u = r / spec["rows"]
            half = 0.5 * width * math.sin(math.pi * min(1.0, 0.08 + 0.92 * u)) ** 0.8
            out = spec["stem"] + length * u
            # the leaf rises from the tip and curls outward toward its end; its halves fold up along the midrib
            up = out * math.sin(rise) - spec["curl"] * length * u * u
            along = out * math.cos(rise)
            fold = spec["fold"] * half
            rows.append([bm.verts.new(turn @ Vector((-half, -along, top - spec["sink"] + up + fold))),
                         bm.verts.new(turn @ Vector((0.0, -along, top - spec["sink"] + up))),
                         bm.verts.new(turn @ Vector((half, -along, top - spec["sink"] + up + fold)))])
        for a, b in zip(rows, rows[1:]):
            bm.faces.new((a[0], a[1], b[1], b[0]))
            bm.faces.new((a[1], a[2], b[2], b[1]))
    return _tip_object(col, rig, "sprout", bm, build_leaf_material(), "SPROUT", 0.008)


# What a form wears on its body (character.json forms.<id>.attachment).
ATTACHMENTS = {
    "sprout": build_sprout,
    "spikes": lambda col, rig, body: build_crystals(col, rig, body, SPIKES, "spikes"),
    "stone": build_stone,
}


# ---------------------------------------------------------------- main
def build(save: bool = False, save_copy: Path | None = None, eye_source: str | None = None,
          shape: dict | None = None, pose_style: dict | None = None, form: str | None = None) -> dict:
    """eye_source: "model" (grooves of the source model) or "reference" (projected from the
    South reference); default character.json "eye_source". form: a look of the Slime (character.json
    "forms": its own body shape, material or attachment on the same rig and clips), saved as a copy."""
    scene, geo_col, rig_col, root = new_scene(CHAR)
    profile = load_profile(CHAR["profile"])
    look = CHAR["forms"][form] if form else {}
    if form and save:
        raise ValueError("a form is saved as a copy (--save-copy), never as the master")
    shape = shape if shape is not None else {**CHAR["source_model"].get("shape", {}), **look.get("shape", {})}
    body, body_info = import_body(geo_col, profile, shape, look.get("target_width_px"), look.get("facets"))
    body_info["shape"] = shape
    body.parent = root
    build_render_rig(scene, profile, target=root)
    scene.render.fps = TIMELINE_FPS

    eye_source = eye_source or CHAR.get("eye_source", "model")
    eye_mask = shut_mask = None
    if eye_source == "reference":
        for a in body.data.attributes[EYE_ATTR].data:
            a.value = 0.0
        eye_mask, shut_mask, body_info["eye_pixels"] = project_reference_eyes(scene, body)
        body_info.pop("eye_faces")
    body_info["eye_source"] = eye_source
    gel = build_material(profile, eye_mask, CRUST if look.get("material") == "magma" else None, shut_mask,
                         {**CORE, "top": max(v.co.z for v in body.data.vertices)} if look.get("material") == "core" else None,
                         look.get("material") == "crystal")
    body.data.materials.append(gel)
    rig = build_rig(rig_col, root, body)
    drive_lid(gel, rig)
    if look.get("attachment"):
        ATTACHMENTS[look["attachment"]](geo_col, rig, body)
    info_actions = actions.build_all(rig, pose_style, look)
    body_info["form"] = form
    body_info["bones"] = [b.name for b in rig.data.bones]

    info = {"objects": sorted(o.name for o in bpy.data.objects), "body": body_info, "actions": info_actions}
    if save_copy is not None:
        save_blend_copy(Path(save_copy), [image for image in (eye_mask, shut_mask) if image is not None])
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
    form = next((a.split("=", 1)[1] for a in argv if a.startswith("--form=")), None)
    print("SLIME_BUILD", json.dumps(build(save="--save" in argv, save_copy=Path(copy) if copy else None,
                                          eye_source=eyes, shape=shape, pose_style=style, form=form)))
