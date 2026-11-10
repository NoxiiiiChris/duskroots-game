"""Reusable Duskroot sprite render rig + direction renderer (runs inside Blender).

Fixed orthographic camera, fixed lights, rotating character direction root.
All constants come from profiles/<profile>.json. Character specifics come from
characters/<name>/character.json.
"""
from __future__ import annotations

import json
import math
from contextlib import contextmanager
from pathlib import Path

import bpy
from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
PROFILES = TOOLS / "profiles"
CHARACTERS = TOOLS / "characters"
REPO = TOOLS.parents[1]
# Data pass (character.json "data_pass", the C+ look: creature_cplus.py): one Raw render per frame after the
# toon frame, R = the toon light input / DATA_LIGHT_SPAN, G and B = the view depth over DATA_DEPTH_SPAN_M
# round the camera distance, 16 bits split into a high (G) and a low (B) byte.
DATA_SUFFIX = "_data"
DATA_MATERIAL = "DUSKROOT_PASS_data"
DATA_LIGHT_SPAN = 1.25     # key + rim light on the toon albedo reach ~1.16
DATA_DEPTH_SPAN_M = 24.0   # camera distance -/+ 12 m: the FX canvas sees ground from ~7 m before to ~11 m behind
BYTE = 255.0
GLOW_ID_SUFFIX = "_glowid"    # raw layer: which crystal each pixel shows (a figure lit from inside)
GLOW_ID_ATTR = "glow_id"      # the body mesh's crystal numbers (creature_material.inner_glow_ids)
GLOW_ID_MATERIAL = "DUSKROOT_PASS_glow_id"
GLOW_ID_BASE = 256.0          # a number's low byte goes to red, the high byte to green


def load_profile(name: str = "duskroot_pixel") -> dict:
    return json.loads((PROFILES / f"{name}.json").read_text())


def load_character(name: str) -> dict:
    return json.loads((CHARACTERS / name / "character.json").read_text())


def _collection(scene, name):
    col = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if col.name not in scene.collection.children:
        scene.collection.children.link(col)
    return col


def apply_render_settings(scene, profile: dict) -> None:
    r = scene.render
    r.engine = profile["render_engine"]
    ss = profile.get("supersample", 1)  # pixelpost reduces supersampled renders to logical size
    r.resolution_x = profile["logical_width"] * ss
    r.resolution_y = profile["logical_height"] * ss
    r.resolution_percentage = 100
    r.film_transparent = profile["film_transparent"]
    r.filter_size = profile["film_filter_size"]
    r.use_motion_blur = profile["motion_blur"]
    r.image_settings.file_format = "PNG"
    r.image_settings.color_mode = "RGBA"
    r.image_settings.color_depth = "8"
    r.dither_intensity = 0.0
    scene.eevee.taa_render_samples = profile["samples"]
    scene.eevee.taa_samples = profile["samples"]
    scene.view_settings.view_transform = profile["view_transform"]
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0
    scene.display_settings.display_device = "sRGB"
    scene.sequencer_colorspace_settings.name = "sRGB"


def build_render_rig(scene, profile: dict, target=None) -> dict:
    """Create DUSKROOT_RENDER: camera rig + light rig. Idempotent."""
    col = _collection(scene, "DUSKROOT_RENDER")
    apply_render_settings(scene, profile)

    # --- camera: fixed, orthographic, looking at the world origin from the South
    cam_data = bpy.data.cameras.get(profile["camera_name"]) or bpy.data.cameras.new(profile["camera_name"])
    cam_data.type = "ORTHO"
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.get(profile["camera_name"]) or bpy.data.objects.new(profile["camera_name"], cam_data)
    if cam.name not in col.objects:
        col.objects.link(cam)
    el = math.radians(profile["camera_elevation_deg"])
    d = profile["camera_distance"]
    cam.location = (0.0, -d * math.cos(el), d * math.sin(el))
    cam.rotation_euler = (math.pi / 2 - el, 0.0, 0.0)
    aim_camera(cam_data, profile)
    scene.camera = cam

    # --- world: black, no ambient (bands are fully light-rig controlled)
    world = bpy.data.worlds.get("DUSKROOT_SPRITE_WORLD") or bpy.data.worlds.new("DUSKROOT_SPRITE_WORLD")
    world.use_nodes = True
    nt = world.node_tree
    bg = next((n for n in nt.nodes if n.type == "BACKGROUND"), None) or nt.nodes.new("ShaderNodeBackground")
    wout = next((n for n in nt.nodes if n.type == "OUTPUT_WORLD"), None) or nt.nodes.new("ShaderNodeOutputWorld")
    if not wout.inputs["Surface"].is_linked:
        nt.links.new(bg.outputs[0], wout.inputs["Surface"])
    bg.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
    bg.inputs["Strength"].default_value = 0.0
    scene.world = world

    # --- light rig: key (upper left front) + gloss rim (upper right back), fixed to camera space
    lights = {
        "DUSKROOT_KEY": dict(energy=math.pi, rot=(math.radians(50), 0.0, math.radians(-35))),
        "DUSKROOT_RIM": dict(energy=0.45 * math.pi, rot=(math.radians(-60), 0.0, math.radians(-150))),
    }
    for name, spec in lights.items():
        ld = bpy.data.lights.get(name) or bpy.data.lights.new(name, "SUN")
        ld.energy = spec["energy"]
        ld.angle = 0.0
        ld.use_shadow = True
        ob = bpy.data.objects.get(name) or bpy.data.objects.new(name, ld)
        if ob.name not in col.objects:
            col.objects.link(ob)
        ob.rotation_euler = spec["rot"]
    return {"camera": cam.name, "lights": list(lights)}


def aim_camera(cam_data, profile: dict, scale: int = 1) -> None:
    """World origin (feet contact) on frame_anchor. scale > 1: a canvas `scale` times the frame at the same
    texel density with the frame centred in it (the FX layer, creature_fx.py)."""
    ax, ay = profile["frame_anchor"]
    ow, oh = profile["output_width"], profile["output_height"]
    cam_data.ortho_scale = profile["ortho_scale"] * scale
    cam_data.shift_x = -(ax - ow / 2) / (ow * scale)
    cam_data.shift_y = (ay - oh / 2) / (ow * scale)  # shift is relative to the larger dimension


def set_direction(root, profile: dict, direction: str) -> None:
    root.rotation_mode = "XYZ"
    root.rotation_euler = (0.0, 0.0, math.radians(profile["direction_angles_deg"][direction]))


def render_raw(scene, path: Path) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    return path


def data_material(profile: dict) -> bpy.types.Material:
    """The data pass override (see DATA_SUFFIX): the same light input as the toon steps, the view depth."""
    mat = bpy.data.materials.get(DATA_MATERIAL)
    if mat:
        return mat
    # imported here: builders reload this module before master_common in live sessions
    from creature_material import toon_light
    from master_common import emission_override, math_node, view_depth
    mat, nt, emit = emission_override(DATA_MATERIAL)
    light = math_node(nt, "DIVIDE", toon_light(nt, -900, 200), DATA_LIGHT_SPAN)
    near = profile["camera_distance"] - DATA_DEPTH_SPAN_M / 2
    depth = math_node(nt, "MULTIPLY", view_depth(nt, near, DATA_DEPTH_SPAN_M), BYTE)
    rgb = nt.nodes.new("ShaderNodeCombineColor")
    for i, sock in enumerate((light, math_node(nt, "DIVIDE", math_node(nt, "FLOOR", depth), BYTE),
                              math_node(nt, "FRACT", depth))):
        nt.links.new(sock, rgb.inputs[i])
    nt.links.new(rgb.outputs["Color"], emit.inputs["Color"])
    return mat


def render_data(scene, profile: dict, path: Path) -> Path:
    """The data pass of the current frame: every surface with the data override, the Raw view transform."""
    vl = bpy.context.view_layer
    saved = (vl.material_override, scene.view_settings.view_transform)
    vl.material_override = data_material(profile)
    scene.view_settings.view_transform = "Raw"
    try:
        return render_raw(scene, path)
    finally:
        vl.material_override, scene.view_settings.view_transform = saved


def glow_id_material() -> bpy.types.Material:
    """The crystal number pass override: R = number % 256, G = number // 256, B = 1 on a numbered crystal
    (the mesh's GLOW_ID_ATTR, creature_material.inner_glow_ids)."""
    mat = bpy.data.materials.get(GLOW_ID_MATERIAL)
    if mat:
        return mat
    from master_common import emission_override, math_node
    mat, nt, emit = emission_override(GLOW_ID_MATERIAL)
    attr = nt.nodes.new("ShaderNodeAttribute")
    attr.attribute_name = GLOW_ID_ATTR
    number = attr.outputs["Fac"]
    rgb = nt.nodes.new("ShaderNodeCombineColor")
    for i, sock in enumerate((math_node(nt, "DIVIDE", math_node(nt, "MODULO", number, GLOW_ID_BASE), BYTE),
                              math_node(nt, "DIVIDE", math_node(nt, "FLOOR", math_node(nt, "DIVIDE", number, GLOW_ID_BASE)), BYTE),
                              math_node(nt, "GREATER_THAN", number, 0.5))):
        nt.links.new(sock, rgb.inputs[i])
    nt.links.new(rgb.outputs["Color"], emit.inputs["Color"])
    return mat


def render_glow_ids(scene, path: Path) -> Path:
    """The crystal number pass of the current frame (see glow_id_material), the Raw view transform."""
    vl = bpy.context.view_layer
    saved = (vl.material_override, scene.view_settings.view_transform)
    vl.material_override = glow_id_material()
    scene.view_settings.view_transform = "Raw"
    try:
        return render_raw(scene, path)
    finally:
        vl.material_override, scene.view_settings.view_transform = saved


def flat_light(scene) -> float:
    """The toon light input of an unshadowed face looking straight up (the flat ground): the C+ base-tone
    reference. A diffuse face of albedo a under a white sun of strength E reads a * E / pi times the cosine."""
    from creature_material import TOON_ALBEDO
    total = 0.0
    for ob in scene.objects:
        if ob.type != "LIGHT" or ob.hide_render:
            continue
        if ob.data.type != "SUN" or tuple(ob.data.color) != (1.0, 1.0, 1.0):
            raise ValueError(f"{ob.name}: flat_light expects white sun lights only")
        travel = ob.matrix_world.to_3x3() @ Vector((0.0, 0.0, -1.0))
        total += TOON_ALBEDO * ob.data.energy * ob.data.diffuse_factor / math.pi * max(0.0, -travel.z)
    return total


def render_character(character: str, animation: str | None, out_dir: Path, profile_name: str = "duskroot_pixel",
                     directions: list[str] | None = None, fx_ground: str | None = None) -> dict:
    """Render raw logical frames for one animation (or the static rest pose) in all directions.

    Returns a manifest {direction: [raw frame paths]} plus the resolved sampling. fx_ground: render only the FX
    layer again with its ground parts in that terrain set (creature_fx.set_ground), as "<animation>_ground_<set>".
    """
    profile = load_profile(profile_name)
    char = load_character(character)
    scene = bpy.context.scene
    apply_render_settings(scene, profile)
    # The lens is the profile's, not the one the master was built with: a creature rendered from another's master on
    # a profile of its own (the Firnhauer juvenile) frames as its profile says, as its FX pass always did.
    aim_camera(scene.camera.data, profile)
    root = bpy.data.objects[char["direction_root"]]
    rig = bpy.data.objects.get(char["rig"])
    directions = directions or profile["direction_order"]

    if animation is None:
        spec = {"action": None, "sample_frames": [scene.frame_current], "loop": False, "fps": 1}
        if rig and rig.animation_data:
            rig.animation_data.action = None
        if rig:
            for pb in rig.pose.bones:
                pb.location = (0, 0, 0); pb.rotation_euler = (0, 0, 0); pb.scale = (1, 1, 1)
    else:
        spec = char["animations"][animation]
        action = bpy.data.actions[spec["action"]]
        rig.animation_data_create()
        rig.animation_data.action = action
        if hasattr(rig.animation_data, "action_slot") and action.slots:
            rig.animation_data.action_slot = action.slots[0]
    name = animation or "static"
    # Optional per animation (A4.5): a subset of directions (e.g. the four
    # world-axis diagonals of ladders and beds) and extra objects rendered
    # with the character (e.g. the sleep clip's blanket).
    directions = spec.get("directions") or directions
    extras = spawn_extras(spec.get("extras", []), root)
    # self-modelled effects (creature_fx.py): a second pass per frame on the enlarged FX canvas
    fx_mod = fx_used = None
    if spec.get("fx") or spec.get("ground_mask"):
        import creature_fx as fx_mod
        import fx_materials
        fx_used = fx_mod.attach(char, spec)
        if fx_ground:
            fx_materials.set_ground(char, fx_ground)
            name = f"{name}_ground_{fx_ground}"
    elif fx_ground:
        raise ValueError(f"{name}: fx_ground needs a clip with FX")
    data = char.get("data_pass", False)
    flat = flat_light(scene) if data else None  # before the renders: an unsupported light fails at once
    # Swim clips: every frame is rendered whole and once more with the water
    # surface, which tells the post-processing what lies under water.
    water = [obj for obj in extras if obj.get(WATER_SURFACE_TAG)]
    # Parts rendered as layers of their own (character.json "layers": name -> {"objects"}; the elementals'
    # free hands): the character pass leaves them out, each layer's pass shows only its objects and holds
    # every other body mesh out, so the layers composite exactly over the character frame.
    parts = {layer: [bpy.data.objects[o] for o in entry["objects"]] for layer, entry in char.get("layers", {}).items()}
    layered = [obj for objs in parts.values() for obj in objs]
    # layer suffix -> {direction: paths}
    layers = {"": {}, "_fx": {}, DATA_SUFFIX: {}, f"_fx{DATA_SUFFIX}": {}, ABOVE_WATER_SUFFIX: {}, GLOW_ID_SUFFIX: {},
              **{f"_{layer}{tail}": {} for layer in parts for tail in ("", DATA_SUFFIX)}}
    # a figure lit from inside (creature_material.inner_glow_ids): which crystal each pixel shows
    numbered = any(GLOW_ID_ATTR in o.data.attributes for o in bpy.data.collections[f"{char['prefix']}_GEO"].all_objects
                   if o.type == "MESH") if f"{char['prefix']}_GEO" in bpy.data.collections else False

    def render_layer(suffix: str, direction: str, i: int) -> None:
        tok = profile["direction_file_tokens"][direction]
        path = out_dir / f"{name}{suffix}" / tok / f"{character}_{name}{suffix}_{tok}_{i:03d}.png"
        render = (render_data(scene, profile, path) if suffix.endswith(DATA_SUFFIX) else
                  render_glow_ids(scene, path) if suffix == GLOW_ID_SUFFIX else render_raw(scene, path))
        layers[suffix].setdefault(direction, []).append(str(render))

    for d in directions:
        set_direction(root, profile, d)
        for i, f in enumerate(spec["sample_frames"]):
            scene.frame_set(f)
            if not fx_ground:  # a ground variant re-renders the FX layer only
                _show(water, False)
                _show(layered, False)
                for suffix in ("", DATA_SUFFIX) if data else ("",):
                    render_layer(suffix, d, i)
                if numbered:
                    render_layer(GLOW_ID_SUFFIX, d, i)
                _show(layered, True)
                for layer, objs in parts.items():
                    with held_out(char, objs):
                        for tail in ("", DATA_SUFFIX) if data else ("",):
                            render_layer(f"_{layer}{tail}", d, i)
                if water:
                    _show(water, True)
                    render_layer(ABOVE_WATER_SUFFIX, d, i)
            if fx_used:
                with fx_mod.fx_pass(scene, char, fx_used, profile, extras, alone=bool(spec.get("only_fx"))):
                    for suffix in ("_fx", f"_fx{DATA_SUFFIX}") if data else ("_fx",):
                        render_layer(suffix, d, i)
    manifest, fx_manifest = layers[""], layers["_fx"]
    set_direction(root, profile, "S")
    for obj in extras:
        bpy.data.objects.remove(obj, do_unlink=True)
    result = {"character": character, "animation": name, "spec": spec, "frames": manifest}
    if data:
        result["data"] = {"frames": layers[DATA_SUFFIX], "profile": profile_name, "light_span": DATA_LIGHT_SPAN,
                          "depth_near_m": profile["camera_distance"] - DATA_DEPTH_SPAN_M / 2,
                          "depth_span_m": DATA_DEPTH_SPAN_M, "flat_light": flat}
    if parts:
        result["layers"] = {layer: {"frames": layers[f"_{layer}"], **({"data": layers[f"_{layer}{DATA_SUFFIX}"]} if data else {})}
                            for layer in parts}
    if fx_ground:
        result["ground"] = fx_ground
    if fx_mod:
        fx_mod.detach(char)
        if fx_ground:
            fx_materials.set_ground(char, char["fx_ground"]["default"])
        if fx_manifest:
            k = char.get("fx_canvas_scale", 1)
            result["fx"] = {"frames": fx_manifest, "canvas_scale": k,
                            "frame_offset": list(fx_mod.fx_canvas_offset(profile, k))}
            if data:
                result["fx"]["data"] = layers[f"_fx{DATA_SUFFIX}"]
    if water:
        result["above_water"] = layers[ABOVE_WATER_SUFFIX]
    if layers[GLOW_ID_SUFFIX]:
        result["glow_ids"] = layers[GLOW_ID_SUFFIX]
    return result


@contextmanager
def held_out(char: dict, shown: list):
    """Every body mesh but `shown` is a holdout while this runs."""
    held = [o for o in bpy.data.collections[f"{char['prefix']}_GEO"].all_objects if o.type == "MESH" and o not in shown]
    for obj in held:
        obj.is_holdout = True
    try:
        yield
    finally:
        for obj in held:
            obj.is_holdout = False


def _show(objects: list, shown: bool) -> None:
    for obj in objects:
        obj.hide_render = not shown


def spawn_extras(extras: list, root) -> list:
    """Boxes {"box": [x0, y0, z0, x1, y1, z1] (m, character space: -Y is the
    facing), "color": [r, g, b] (0-255)} parented to the direction root, so they
    turn with the character, and water surfaces {"water_level": z} (swim
    clips, see render_character). Removed again after the render."""
    made = []
    for i, extra in enumerate(extras):
        if "water_level" in extra:
            made.append(_water_surface(i, float(extra["water_level"]), root))
            continue
        x0, y0, z0, x1, y1, z1 = extra["box"]
        mesh = bpy.data.meshes.new(f"EXTRA_{i}")
        v = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
        mesh.from_pydata(v, [], [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)])
        mat = bpy.data.materials.new(f"EXTRA_{i}")
        mat.use_nodes = True
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = tuple((c / 255.0) ** 2.2 for c in extra["color"]) + (1.0,)
        bsdf.inputs["Roughness"].default_value = 1.0
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(f"EXTRA_{i}", mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = root
        made.append(obj)
    return made


WATER_SURFACE_HALF_M = 4.0  # far beyond the frame in every direction
WATER_SURFACE_TAG = "duskroot_water_surface"
ABOVE_WATER_SUFFIX = "_above_water"  # raw layer of the frames rendered with the water surface


def _water_surface(index: int, level: float, root):
    """A holdout plane at `level` (m above the anchor): with it, everything
    under water renders transparent (the "above_water" frames)."""
    h = WATER_SURFACE_HALF_M
    mesh = bpy.data.meshes.new(f"EXTRA_{index}")
    mesh.from_pydata([(-h, -h, level), (h, -h, level), (h, h, level), (-h, h, level)], [], [(0, 1, 2, 3)])
    mat = bpy.data.materials.new(f"EXTRA_{index}")
    mat.use_nodes = True
    nt = mat.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    nt.links.new(nt.nodes.new("ShaderNodeHoldout").outputs[0], out.inputs["Surface"])
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(f"EXTRA_{index}", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = root
    obj.visible_shadow = False
    obj[WATER_SURFACE_TAG] = True
    return obj


def render_clay_review(root, out_dir: Path, angles=(0, 45, 90, 180), size: int = 512) -> list[str]:
    """Smooth grey shape-review renders (modeling QA only, never sprite output)."""
    scene = bpy.context.scene
    mat = bpy.data.materials.new("REVIEW_CLAY")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.6, 0.6, 0.6, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.6
    vl = scene.view_layers[0]
    r = scene.render
    saved = (vl.material_override, r.resolution_x, r.resolution_y, r.filter_size, scene.eevee.taa_render_samples,
             tuple(root.rotation_euler))
    vl.material_override = mat
    r.resolution_x = r.resolution_y = size
    r.filter_size = 1.5
    scene.eevee.taa_render_samples = 16
    paths = []
    try:
        for ang in angles:
            root.rotation_euler = (0.0, 0.0, math.radians(ang))
            paths.append(str(render_raw(scene, out_dir / f"clay_{ang:03d}.png")))
    finally:
        vl.material_override, r.resolution_x, r.resolution_y, r.filter_size, scene.eevee.taa_render_samples, rot = saved
        root.rotation_euler = rot
        bpy.data.materials.remove(mat)
    return paths
