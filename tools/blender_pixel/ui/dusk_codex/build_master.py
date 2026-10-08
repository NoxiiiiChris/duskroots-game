"""Build the Dämmerkodex master (runs inside Blender).

    Blender --background --factory-startup --python tools/blender_pixel/ui/dusk_codex/build_master.py -- --save

One mesh BOOK_MESH (geometry.py) with albedo materials (texture colour as
flat emission, Closest sampling), a shape key per clip frame and one stepped
action per clip on the shape keys (key i fully on at timeline frame
1 + 2 i, CONSTANT keys), plus the shared Duskroot render rig from the
profile. Textures come from textures.py.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parents[1]))
import blender_render_rig as br  # noqa: E402
import geometry as g  # noqa: E402
import variant  # noqa: E402

REPO = HERE.parents[3]
SPEC = g.SPEC
PX = SPEC["px_m"]
KEY_STEP = SPEC["key_step"]   # timeline frames between two stepped keys (pipeline rule: >= 2 at 24 fps)


def reset_scene() -> None:
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.actions,
                 bpy.data.cameras, bpy.data.lights, bpy.data.collections, bpy.data.shape_keys):
        for block in list(coll):
            try:
                coll.remove(block)
            except (RuntimeError, ReferenceError, AttributeError):
                pass


def image(name: str) -> bpy.types.Image:
    img = bpy.data.images.load(str(REPO / SPEC["textures"] / f"{name}.png"), check_existing=True)
    img.colorspace_settings.name = "sRGB"
    return img


def emission_material(name: str) -> bpy.types.Material:
    mat = bpy.data.materials.new(f"BOOK_{name}")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    if name == "sheet":
        # Front = right page, back = left page (its spine edge is u = 1), by Backfacing.
        uv = nt.nodes.new("ShaderNodeUVMap")
        split = nt.nodes.new("ShaderNodeSeparateXYZ")
        flip = nt.nodes.new("ShaderNodeMath")
        flip.operation = "SUBTRACT"
        flip.inputs[0].default_value = 1.0
        join = nt.nodes.new("ShaderNodeCombineXYZ")
        nt.links.new(uv.outputs["UV"], split.inputs["Vector"])
        nt.links.new(split.outputs["X"], flip.inputs[1])
        nt.links.new(flip.outputs[0], join.inputs["X"])
        nt.links.new(split.outputs["Y"], join.inputs["Y"])
        front, back = nt.nodes.new("ShaderNodeTexImage"), nt.nodes.new("ShaderNodeTexImage")
        front.image, back.image = image("page_right"), image("page_left")
        front.interpolation = back.interpolation = "Closest"
        nt.links.new(uv.outputs["UV"], front.inputs["Vector"])
        nt.links.new(join.outputs["Vector"], back.inputs["Vector"])
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        nt.links.new(geo.outputs["Backfacing"], mix.inputs["Factor"])
        nt.links.new(front.outputs["Color"], mix.inputs["A"])
        nt.links.new(back.outputs["Color"], mix.inputs["B"])
        nt.links.new(mix.outputs["Result"], emit.inputs["Color"])
    else:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image(name)
        tex.interpolation = "Closest"
        nt.links.new(tex.outputs["Color"], emit.inputs["Color"])
    return mat


def build_mesh() -> bpy.types.Object:
    m = g.MESH
    mesh = bpy.data.meshes.new("BOOK_MESH")
    mesh.from_pydata([tuple(c * PX for c in v) for v in m.verts], [], m.faces)
    mesh.update()
    uv = mesh.uv_layers.new(name="UVMap")
    for poly, uvs in zip(mesh.polygons, m.uvs):
        for k in range(poly.loop_total):
            uv.data[poly.loop_start + k].uv = uvs[k]
    mesh.polygons.foreach_set("material_index", m.mats)
    for name, values in (("slot1", m.slot1), ("backstep", m.back)):
        attr = mesh.attributes.new(name, "INT", "FACE")
        attr.data.foreach_set("value", values)
    for name in g.MATERIALS:
        mesh.materials.append(emission_material(name))
    obj = bpy.data.objects.new("BOOK_MESH", mesh)
    col = bpy.data.collections.new("DUSK_CODEX")
    bpy.context.scene.collection.children.link(col)
    col.objects.link(obj)
    return obj


def fcurves(action):
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                yield from bag.fcurves


def build_clips(obj: bpy.types.Object) -> None:
    obj.shape_key_add(name="rest", from_mix=False)
    key = obj.data.shape_keys
    key.use_relative = True
    for clip in SPEC["clips"]:
        names = []
        for i, verts in enumerate(g.clip_frames(clip)):
            block = obj.shape_key_add(name=f"{clip}_{i:02d}", from_mix=False)
            block.data.foreach_set("co", [c * PX for v in verts for c in v])
            names.append(block.name)
        key.animation_data_create()
        key.animation_data.action = None
        for i, active in enumerate(names):
            for name in names:
                key.key_blocks[name].value = 1.0 if name == active else 0.0
                key.keyframe_insert(f'key_blocks["{name}"].value', frame=1 + KEY_STEP * i)
        action = key.animation_data.action
        action.name = f"BOOK_{clip}"
        for fc in fcurves(action):
            for kp in fc.keyframe_points:
                kp.interpolation = "CONSTANT"
        action.use_fake_user = True
        action.frame_range = (1, 1 + KEY_STEP * (len(names) - 1))
        action.use_frame_range = True
        key.animation_data.action = None
        for name in names:
            key.key_blocks[name].value = 0.0


def build(save: bool = True) -> None:
    reset_scene()
    scene = bpy.context.scene
    obj = build_mesh()
    build_clips(obj)
    profile = br.load_profile(SPEC["profile"])
    br.build_render_rig(scene, profile)
    light = SPEC["light"]
    bpy.data.objects["DUSKROOT_RIM"].data.energy = light["rim_energy"]
    bpy.data.objects["DUSKROOT_KEY"].rotation_euler = [math.radians(a) for a in light["key_rotation_deg"]]
    background = scene.world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    background.inputs["Strength"].default_value = light["ambient"]
    scene.frame_start, scene.frame_end = 1, 1
    if save:
        path = variant.BLEND
        path.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(path), relative_remap=True, compress=True)
        print("BOOK_MASTER", path)


if __name__ == "__main__":
    build(save="--save" in sys.argv)
