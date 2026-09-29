"""Render the book's data passes (runs inside Blender on the master).

    Blender --background <master.blend> --python tools/blender_pixel/ui/bestiary_book/render.py -- \
        --out build/book/raw --clips static_open open

Per clip frame, supersampled (profile): albedo (texture colour, Standard),
light (white clay under the key light, shadows, Raw), depth (camera view
distance, 16-bit, Raw) and uv (page texel x, y and slot, Raw). Writes
<out>/<clip>/<pass>_NNN.png and <out>/<clip>/manifest.json.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import blender_render_rig as br  # noqa: E402

SPEC = json.loads((HERE / "book.json").read_text())
PX = SPEC["px_m"]
KEY_STEP = SPEC["key_step"]
DEPTH_SPAN_M = 6.0   # view depths stored: camera_distance -/+ 3 m (the book spans < 2 m)
CLAY = 0.8


def emission_override(name: str):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat, nt, emit


def math_node(nt, op, a=None, b=None):
    n = nt.nodes.new("ShaderNodeMath")
    n.operation = op
    for i, v in enumerate((a, b)):
        if isinstance(v, (int, float)):
            n.inputs[i].default_value = v
        elif v is not None:
            nt.links.new(v, n.inputs[i])
    return n.outputs[0]


def overrides(profile: dict) -> dict:
    clay = bpy.data.materials.new("BOOK_PASS_light")
    clay.use_nodes = True
    bsdf = next(n for n in clay.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (CLAY, CLAY, CLAY, 1.0)
    bsdf.inputs["Roughness"].default_value = 1.0
    bsdf.inputs["Specular IOR Level"].default_value = 0.0

    depth, nt, emit = emission_override("BOOK_PASS_depth")
    cam = nt.nodes.new("ShaderNodeCameraData")
    near = profile["camera_distance"] - DEPTH_SPAN_M / 2
    v = math_node(nt, "DIVIDE", math_node(nt, "SUBTRACT", cam.outputs["View Z Depth"], near), DEPTH_SPAN_M)
    nt.links.new(v, emit.inputs["Color"])

    uvm, nt, emit = emission_override("BOOK_PASS_uv")
    uv = nt.nodes.new("ShaderNodeUVMap")
    split = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(uv.outputs["UV"], split.inputs["Vector"])
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    slot1 = nt.nodes.new("ShaderNodeAttribute")
    slot1.attribute_name = "slot1"
    back = nt.nodes.new("ShaderNodeAttribute")
    back.attribute_name = "backstep"
    flipped = math_node(nt, "MULTIPLY", back.outputs["Fac"], geo.outputs["Backfacing"])
    # back side of a sheet: mirrored u (its spine edge is u = 1), slot + 1
    u = math_node(nt, "ADD", split.outputs["X"],
                  math_node(nt, "MULTIPLY", flipped, math_node(nt, "SUBTRACT", 1.0,
                                                                math_node(nt, "MULTIPLY", split.outputs["X"], 2.0))))
    w, h = SPEC["layout"]["page_w"], SPEC["layout"]["page_h"]
    ux = math_node(nt, "DIVIDE", math_node(nt, "MINIMUM", math_node(nt, "FLOOR", math_node(nt, "MULTIPLY", u, w)), w - 1), 255.0)
    vy = math_node(nt, "DIVIDE", math_node(nt, "MINIMUM", math_node(
        nt, "FLOOR", math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", 1.0, split.outputs["Y"]), h)), h - 1), 255.0)
    slot = math_node(nt, "DIVIDE", math_node(nt, "ADD", slot1.outputs["Fac"], flipped), 255.0)
    rgb = nt.nodes.new("ShaderNodeCombineColor")
    for i, s in enumerate((ux, vy, slot)):
        nt.links.new(s, rgb.inputs[i])
    nt.links.new(rgb.outputs["Color"], emit.inputs["Color"])
    return {"light": clay, "depth": depth, "uv": uvm}


def render_pass(scene, override, raw: bool, path: Path, bw16: bool = False) -> None:
    bpy.context.view_layer.material_override = override
    scene.view_settings.view_transform = "Raw" if raw else "Standard"
    s = scene.render.image_settings
    s.color_mode, s.color_depth = ("BW", "16") if bw16 else ("RGBA", "8")
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def render_clip(clip: str, out: Path, passes: dict, profile: dict) -> dict:
    scene = bpy.context.scene
    key = bpy.data.objects["BOOK_MESH"].data.shape_keys
    for kb in key.key_blocks:
        kb.value = 0.0
    action = bpy.data.actions[f"BOOK_{clip}"]
    key.animation_data_create()
    key.animation_data.action = action
    if action.slots:
        key.animation_data.action_slot = action.slots[0]
    n = len(SPEC["clips"][clip]["frames"])
    frames = []
    for i in range(n):
        scene.frame_set(1 + KEY_STEP * i)
        entry = {}
        for name, override, raw, bw16 in (("albedo", None, False, False), ("light", passes["light"], True, False),
                                          ("depth", passes["depth"], True, True), ("uv", passes["uv"], True, False)):
            path = out / clip / f"{name}_{i:03d}.png"
            render_pass(scene, override, raw, path, bw16)
            entry[name] = path.name
        frames.append(entry)
    key.animation_data.action = None
    bpy.context.view_layer.material_override = None
    manifest = {"clip": clip, "frames": frames, "px_m": PX, "depth_near_m": profile["camera_distance"] - DEPTH_SPAN_M / 2,
                "depth_span_m": DEPTH_SPAN_M, "supersample": profile["supersample"]}
    (out / clip / "manifest.json").write_text(json.dumps(manifest, indent=2))
    return manifest


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--clips", nargs="+", required=True)
    args = ap.parse_args(argv)
    profile = br.load_profile(SPEC["profile"])
    scene = bpy.context.scene
    br.apply_render_settings(scene, profile)
    scene.render.use_file_extension = True
    passes = overrides(profile)
    for clip in args.clips:
        render_clip(clip, Path(args.out), passes, profile)
        print("BOOK_CLIP", clip)


if __name__ == "__main__":
    main()
