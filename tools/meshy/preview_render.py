"""Blender side of the preview sheet: imports one GLB into an empty scene and renders six
review views (front, right, back, left and the game's three-quarter view textured, the
three-quarter view as clay) with Workbench into transparent PNGs. Writes nothing else.

    Blender --background --factory-startup --python preview_render.py -- <glb> <out dir>
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from preview_views import VIEWS  # noqa: E402

RESOLUTION_PX = 384
FRAME_MARGIN = 1.0
CAMERA_DISTANCE_RADII = 8.0


def bounds(objects: list[bpy.types.Object]) -> tuple[Vector, float]:
    low = Vector((math.inf,) * 3)
    high = Vector((-math.inf,) * 3)
    for obj in objects:
        for corner in obj.bound_box:
            world = obj.matrix_world @ Vector(corner)
            low = Vector(map(min, low, world))
            high = Vector(map(max, high, world))
    return (low + high) / 2, (high - low).length / 2


def main() -> None:
    glb, out_dir = Path(sys.argv[sys.argv.index("--") + 1]), Path(sys.argv[sys.argv.index("--") + 2])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(glb))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        raise SystemExit(f"no mesh in {glb.name}")
    centre, radius = bounds(meshes)

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = scene.render.resolution_y = RESOLUTION_PX
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    shading = scene.display.shading
    shading.light = "STUDIO"

    camera_data = bpy.data.cameras.new("preview_cam")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 2 * radius * FRAME_MARGIN
    camera_data.clip_end = radius * CAMERA_DISTANCE_RADII * 4
    camera = bpy.data.objects.new("preview_cam", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera

    out_dir.mkdir(parents=True, exist_ok=True)
    for name, (azimuth, elevation, textured) in VIEWS.items():
        a, e = math.radians(azimuth), math.radians(elevation)
        direction = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
        camera.location = centre + direction * radius * CAMERA_DISTANCE_RADII
        camera.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
        shading.color_type = "TEXTURE" if textured else "SINGLE"
        scene.render.filepath = str(out_dir / f"{name}.png")
        bpy.ops.render.render(write_still=True)


main()
