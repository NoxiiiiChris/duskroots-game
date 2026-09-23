"""Preview rendering: warm three-point rig on the game's isometric camera.

The camera matches the Godot runtime camera in Documentation/architecture.md
(orthographic, 45 deg yaw, 35.264 deg elevation) so a preview shows the asset
the way the player will actually see it.
"""

from __future__ import annotations

import math
import os

import bpy
from mathutils import Euler, Vector

YAW = math.radians(45.0)
ELEV = math.radians(35.264)


def _clear(names):
    for n in names:
        ob = bpy.data.objects.get(n)
        if ob:
            bpy.data.objects.remove(ob, do_unlink=True)


def world_sky(strength=0.62):
    w = bpy.data.worlds.get("DR_PreviewWorld") or bpy.data.worlds.new("DR_PreviewWorld")
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    grad = nt.nodes.new("ShaderNodeTexGradient")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    tex = nt.nodes.new("ShaderNodeTexCoord")
    map_ = nt.nodes.new("ShaderNodeMapping")
    map_.inputs["Rotation"].default_value = (math.radians(90), 0, 0)
    ramp.color_ramp.elements[0].color = (0.055, 0.062, 0.075, 1)   # cool floor
    ramp.color_ramp.elements[1].color = (0.42, 0.47, 0.55, 1)      # sky
    nt.links.new(tex.outputs["Generated"], map_.inputs["Vector"])
    nt.links.new(map_.outputs["Vector"], grad.inputs["Vector"])
    nt.links.new(grad.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])
    bpy.context.scene.world = w
    return w


def ground(size=40.0):
    _clear(["DR_PreviewGround"])
    from . import core
    bm = core.box(size, size, 0.4, bevel=0.0)
    me = bpy.data.meshes.new("DR_PreviewGround")
    bm.to_mesh(me)
    bm.free()
    mat = bpy.data.materials.get("DR_PREVIEW_Ground")
    if not mat:
        mat = bpy.data.materials.new("DR_PREVIEW_Ground")
        mat.use_nodes = True
        b = mat.node_tree.nodes["Principled BSDF"]
        r, g, bl = core.hex_to_linear("8C9B78")
        b.inputs["Base Color"].default_value = (r, g, bl, 1)
        b.inputs["Roughness"].default_value = 0.95
    me.materials.append(mat)
    ob = bpy.data.objects.new("DR_PreviewGround", me)
    ob.location = (0, 0, -0.2)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def lights():
    _clear(["DR_Key", "DR_Fill", "DR_Rim"])
    sc = bpy.context.scene
    specs = [
        ("DR_Key", "SUN", 3.6, (1.0, 0.945, 0.86), (math.radians(52), 0, math.radians(-38))),
        ("DR_Fill", "SUN", 1.15, (0.72, 0.80, 1.0), (math.radians(64), 0, math.radians(140))),
        ("DR_Rim", "SUN", 1.5, (1.0, 0.86, 0.66), (math.radians(74), 0, math.radians(58))),
    ]
    for name, kind, energy, color, rot in specs:
        data = bpy.data.lights.new(name, kind)
        data.energy = energy
        data.color = color
        if kind == "SUN":
            data.angle = math.radians(6.0)
        ob = bpy.data.objects.new(name, data)
        ob.rotation_euler = Euler(rot, "XYZ")
        sc.collection.objects.link(ob)


def iso_camera(lo, hi, margin=1.15, lift=0.0):
    """Orthographic isometric camera framed on an axis-aligned bounding box.

    The on-screen footprint of an AABB under a 45 deg / 35.264 deg orthographic
    view is derived analytically, so framing is tight and identical for every
    asset regardless of shape.
    """
    _clear(["DR_PreviewCam"])
    sc = bpy.context.scene
    lo, hi = Vector(lo), Vector(hi)
    span = hi - lo
    diag = (span.x + span.y) * math.cos(math.radians(45.0))
    width = diag
    height = diag * math.sin(ELEV) + span.z * math.cos(ELEV)

    rx, ry = sc.render.resolution_x, sc.render.resolution_y
    if rx >= ry:
        scale = max(width, height * rx / ry)
    else:
        scale = max(width * ry / rx, height)

    cam_data = bpy.data.cameras.new("DR_PreviewCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = max(scale * margin, 0.4)
    cam_data.clip_start = 0.05
    cam_data.clip_end = 600.0
    cam = bpy.data.objects.new("DR_PreviewCam", cam_data)

    d = Vector((
        math.cos(ELEV) * math.sin(YAW),
        -math.cos(ELEV) * math.cos(YAW),
        math.sin(ELEV),
    ))
    focus = (lo + hi) / 2.0 + Vector((0, 0, lift))
    cam.location = focus + d * 120.0
    cam.rotation_euler = Euler((math.pi / 2 - ELEV, 0, YAW), "XYZ")
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def setup(engine="CYCLES", samples=64, res=(900, 900), transparent=False):
    sc = bpy.context.scene
    avail = [i.identifier for i in
             sc.bl_rna.properties["render"].fixed_type.bl_rna
             .properties["engine"].enum_items] if False else None
    try:
        sc.render.engine = engine
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    if sc.render.engine == "CYCLES":
        sc.cycles.samples = samples
        sc.cycles.use_denoising = True
        sc.cycles.max_bounces = 6
        sc.cycles.transparent_max_bounces = 6
        sc.cycles.device = "CPU"
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = transparent
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA" if transparent else "RGB"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = 0.35
    world_sky()
    lights()
    return sc


def bounds(objects):
    # Parented meshes need an evaluated depsgraph before matrix_world is valid.
    bpy.context.view_layer.update()
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for ob in objects:
        if ob.type != "MESH":
            continue
        for c in ob.bound_box:
            w = ob.matrix_world @ Vector(c)
            lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
            hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
    return lo, hi


def render_to(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def asset_meshes():
    """Every visible asset mesh, excluding preview scaffolding and collision."""
    out = []
    for ob in bpy.data.objects:
        if ob.type != "MESH":
            continue
        if ob.name.startswith("DR_Preview"):
            continue
        if ob.name.endswith("-colonly") or ob.name.endswith("_LOD1"):
            continue
        if ob.hide_render:
            continue
        out.append(ob)
    return out


def stage(objects=None, margin=1.16, res=(900, 760), samples=64,
          transparent=False, ground_pad=4.0, lift=0.0):
    """Full preview setup: engine, lights, sky, ground sized to content, camera."""
    objects = objects if objects is not None else asset_meshes()
    setup("CYCLES", samples=samples, res=res, transparent=transparent)
    lo, hi = bounds(objects)
    span = hi - lo
    ground(max(span.x, span.y) + ground_pad * 2.0)
    iso_camera(lo, hi, margin=margin, lift=lift)
    return lo, hi
