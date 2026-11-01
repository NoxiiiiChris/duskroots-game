"""Data render of a spell effect (runs inside Blender), Documentation/plan/spells.md §5.

    Blender --background --factory-startup --python tools/blender_pixel/spells/render.py -- \
        --effect bolt_flame --clip fly --out build/spells/bolt_flame/chunky/fly

Builds each pose of the effect fresh from its module (effects.py names it: a function of the pose returning a
geom.Mesh), turns it to each of the eight directions under the creature render rig (blender_render_rig: the 25
degree orthographic camera, key and rim light) and renders one data frame per pose and direction. A data frame
is no picture: its emission writes R = the heat of a glowing part or the toon light of a lit one (times one
less its shade), G = the post class, B = the view depth, alpha = coverage (Raw view transform, one sample, no
filter, so nothing blends). The post (post.py) turns it into pixel art in the element's ramp. Writes
<out>/raw/p<pose>_<dir>.png and <out>/raw/manifest.json.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(TOOLS))
import blender_render_rig as brr  # noqa: E402
import effects  # noqa: E402

MATERIAL = "SPELL_DATA"
ROOT = "SPELL_ROOT"
# B channel: the view depth over DEPTH_SPAN_M round the camera distance (an effect stays within +-1.5 m)
DEPTH_SPAN_M = 3.0
# R channel of a lit part: the rig's diffuse light (key + rim reach ~1.16) over LIGHT_SPAN
LIGHT_SPAN = 1.25
CLASS_STEP = 8           # G = class * 8 / 255: thirty-two classes, exact in eight bits


def _node(nt, kind: str, loc=(0, 0), **inputs):
    node = nt.nodes.new(kind)
    node.location = loc
    for key, value in inputs.items():
        node.inputs[key].default_value = value
    return node


def _attr(nt, name: str, loc):
    node = nt.nodes.new("ShaderNodeAttribute")
    node.attribute_type = "GEOMETRY"
    node.attribute_name = name
    node.location = loc
    return node


def _math(nt, op: str, a, b=None, loc=(0, 0), clamp: bool = False):
    node = nt.nodes.new("ShaderNodeMath")
    node.operation = op
    node.use_clamp = clamp
    node.location = loc
    for i, value in enumerate((a, b)):
        if value is None:
            continue
        if isinstance(value, (int, float)):
            node.inputs[i].default_value = value
        else:
            nt.links.new(value, node.inputs[i])
    return node.outputs[0]


def data_material(camera_distance: float) -> bpy.types.Material:
    mat = bpy.data.materials.get(MATERIAL) or bpy.data.materials.new(MATERIAL)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    heat = _attr(nt, "heat", (-900, 300)).outputs["Fac"]
    view = _attr(nt, "view", (-900, 100)).outputs["Fac"]
    lit = _attr(nt, "lit", (-900, -100)).outputs["Fac"]
    cls = _attr(nt, "cls", (-900, -300)).outputs["Fac"]
    shade = _attr(nt, "shade", (-900, -900)).outputs["Fac"]
    weight = _node(nt, "ShaderNodeLayerWeight", (-900, 500), Blend=0.5)
    facing = _math(nt, "SUBTRACT", 1.0, weight.outputs["Facing"], (-700, 500))
    # heat * (1 - view + view * facing)
    keep = _math(nt, "SUBTRACT", 1.0, view, (-700, 300))
    fall = _math(nt, "MULTIPLY", view, facing, (-700, 400))
    glow = _math(nt, "MULTIPLY", heat, _math(nt, "ADD", keep, fall, (-550, 350)), (-400, 350), clamp=True)
    diffuse = _node(nt, "ShaderNodeBsdfDiffuse", (-900, -500), Color=(1.0, 1.0, 1.0, 1.0))
    to_rgb = nt.nodes.new("ShaderNodeShaderToRGB")
    to_rgb.location = (-700, -500)
    nt.links.new(diffuse.outputs[0], to_rgb.inputs[0])
    bw = nt.nodes.new("ShaderNodeRGBToBW")
    bw.location = (-550, -500)
    nt.links.new(to_rgb.outputs["Color"], bw.inputs[0])
    light = _math(nt, "DIVIDE", bw.outputs[0], LIGHT_SPAN, (-400, -500), clamp=True)
    # a lit part's light times one less its shade (dirt, strata, a darker stone; 0 keeps the light)
    light = _math(nt, "MULTIPLY", light, _math(nt, "SUBTRACT", 1.0, shade, (-550, -900)), (-300, -600))
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "FLOAT"
    mix.location = (-200, 0)
    nt.links.new(lit, mix.inputs["Factor"])
    nt.links.new(glow, mix.inputs["A"])
    nt.links.new(light, mix.inputs["B"])
    green = _math(nt, "MULTIPLY", cls, CLASS_STEP / 255.0, (-400, -300))
    cam = nt.nodes.new("ShaderNodeCameraData")
    cam.location = (-900, -700)
    near = camera_distance - DEPTH_SPAN_M / 2.0
    depth = _math(nt, "DIVIDE", _math(nt, "SUBTRACT", cam.outputs["View Z Depth"], near, (-700, -700)),
                  DEPTH_SPAN_M, (-550, -700), clamp=True)
    combine = nt.nodes.new("ShaderNodeCombineColor")
    combine.location = (0, 0)
    nt.links.new(mix.outputs["Result"], combine.inputs[0])
    nt.links.new(green, combine.inputs[1])
    nt.links.new(depth, combine.inputs[2])
    emit = _node(nt, "ShaderNodeEmission", (200, 0), Strength=1.0)
    nt.links.new(combine.outputs[0], emit.inputs["Color"])
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    return mat


def to_object(mesh_data, name: str, root, material) -> bpy.types.Object:
    me = bpy.data.meshes.new(name)
    me.from_pydata(mesh_data.verts, [], mesh_data.tris)
    me.update()
    me.polygons.foreach_set("use_smooth", mesh_data.smooth)
    for attr, domain, values in (("heat", "POINT", mesh_data.heat), ("shade", "POINT", mesh_data.shade),
                                 ("cls", "FACE", mesh_data.cls),
                                 ("view", "FACE", mesh_data.view), ("lit", "FACE", mesh_data.lit)):
        a = me.attributes.new(attr, "FLOAT", domain)
        a.data.foreach_set("value", [float(v) for v in values])
    me.materials.append(material)
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = root
    return obj


GROUND_SIZE_M = 40.0


def ground_holdout(scene) -> bpy.types.Object:
    """A holdout plane at the ground (z = 0): what an impact has below the ground is not drawn, as a ground
    eruption rises out of it (the creature pipeline's ground_mask)."""
    me = bpy.data.meshes.new("SPELL_GROUND")
    h = GROUND_SIZE_M / 2.0
    me.from_pydata([(-h, -h, 0.0), (h, -h, 0.0), (h, h, 0.0), (-h, h, 0.0)], [], [(0, 1, 2, 3)])
    obj = bpy.data.objects.new("SPELL_GROUND", me)
    scene.collection.objects.link(obj)
    obj.is_holdout = True
    return obj


def to_camera(prof: dict, direction: str) -> tuple[float, float, float]:
    """The unit vector from the effect toward the camera in the effect's own space when it faces
    `direction` (the direction root turns the effect about Z, the camera stands south and above)."""
    el = math.radians(prof["camera_elevation_deg"])
    turn = -math.radians(prof["direction_angles_deg"][direction])
    x, y, z = 0.0, -math.cos(el), math.sin(el)
    return (x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn), z)


def profile_for(effect: dict, variant: str) -> dict:
    """The creature profile of the effect (camera, light, density) with the effect's own frame and anchor; the
    chunky variant renders half the texels per side (each texel shown as 2 x 2 in the exported frame, the same
    frame and anchor in the game)."""
    prof = dict(brr.load_profile(effect["profile"]))
    k = effect.get("variants", {}).get(variant, {}).get("texel", 1)
    w, h = effect.get("frame", (prof["output_width"], prof["output_height"]))
    ax, ay = effect.get("anchor", prof["frame_anchor"])
    texel_m = prof["ortho_scale"] / prof["output_width"] * k
    prof.update({"logical_width": w // k, "logical_height": h // k, "output_width": w // k, "output_height": h // k,
                 "frame_anchor": [ax // k, ay // k], "texel_m": texel_m, "texel": k})
    return prof


def aim(cam_data, prof: dict) -> None:
    """The world origin on the frame anchor at the profile's density, for any frame shape (the orthographic
    scale and the shifts are relative to the frame's larger side)."""
    w, h = prof["output_width"], prof["output_height"]
    ax, ay = prof["frame_anchor"]
    side = max(w, h)
    cam_data.ortho_scale = side * prof["texel_m"]
    cam_data.shift_x = -(ax - w / 2.0) / side
    cam_data.shift_y = (ay - h / 2.0) / side


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--effect", required=True)
    ap.add_argument("--clip", default="fly")
    ap.add_argument("--variant", default=effects.DEFAULT_VARIANT)
    ap.add_argument("--out", required=True)
    ap.add_argument("--directions", default="")
    ap.add_argument("--size", type=int, default=0, help="override the effect's size_px (size studies)")
    a = ap.parse_args(argv)
    effect = dict(effects.EFFECTS[a.effect])
    if a.size:
        effect["size_px"] = a.size
    module = effects.module(a.effect, a.clip)
    prof = profile_for(effect, a.variant)
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    scene = bpy.context.scene
    brr.build_render_rig(scene, prof)
    aim(scene.camera.data, prof)
    scene.view_settings.view_transform = "Raw"
    scene.render.image_settings.color_management = "FOLLOW_SCENE"
    root = bpy.data.objects.new(ROOT, None)
    scene.collection.objects.link(root)
    material = data_material(prof["camera_distance"])
    if effect.get("ground"):
        ground_holdout(scene)
    out = Path(a.out) / "raw"
    out.mkdir(parents=True, exist_ok=True)
    order = [d for d in prof["direction_order"] if not a.directions or d in a.directions.split(",")]
    poses = effects.poses(a.effect, a.clip, a.variant)
    frames = {}
    for i, pose in enumerate(poses):
        for d in order:
            # each pose is built for its view: parts that face the camera (a crescent, glints) know where it is
            obj = to_object(module.pose(pose, effect, to_camera(prof, d)), f"POSE_{i:02d}", root, material)
            brr.set_direction(root, prof, d)
            path = out / f"p{i:02d}_{prof['direction_file_tokens'][d]}.png"
            brr.render_raw(scene, path)
            frames.setdefault(d, []).append(str(path))
            bpy.data.objects.remove(obj, do_unlink=True)
    manifest = {"effect": a.effect, "clip": a.clip, "variant": a.variant, "profile": prof, "poses": len(poses),
                "frames": frames, "size_px": effect["size_px"], "depth_span_m": DEPTH_SPAN_M, "light_span": LIGHT_SPAN,
                "class_step": CLASS_STEP}
    (out / "manifest.json").write_text(json.dumps(manifest, indent=1))
    print("SPELL_MANIFEST", out / "manifest.json")


if __name__ == "__main__":
    main()
