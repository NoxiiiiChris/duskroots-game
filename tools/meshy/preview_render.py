"""Blender side of the preview sheet: imports one GLB into an empty scene and renders six
review views (front, right, back, left and the game's three-quarter view textured, the
three-quarter view as clay) with Workbench into transparent PNGs. Writes nothing else.

    Blender --background --factory-startup --python preview_render.py -- <glb> <out dir> [--objects]

With --objects (a split set) each mesh object is rendered alone in the game's view into <out dir>/<object>/.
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


def show_base_colour(objects: list[bpy.types.Object]) -> None:
    """Workbench shows a material's active image node: make it the one feeding Base Color
    (the glTF import leaves the last one active, often the emission or metal map)."""
    for obj in objects:
        for material in obj.data.materials:
            if not material or not material.node_tree:
                continue
            for node in material.node_tree.nodes:
                if node.type == "TEX_IMAGE" and any(link.to_socket.name == "Base Color"
                                                    for out in node.outputs for link in out.links):
                    material.node_tree.nodes.active = node
                    break


def shoot(scene: bpy.types.Scene, camera: bpy.types.Object, objects: list[bpy.types.Object],
          views: dict[str, tuple[float, float, bool]], out_dir: Path) -> None:
    """Frames `objects` and renders each view to <out_dir>/<view>.png."""
    centre, radius = bounds(objects)
    camera.data.ortho_scale = 2 * radius * FRAME_MARGIN
    camera.data.clip_end = radius * CAMERA_DISTANCE_RADII * 4
    out_dir.mkdir(parents=True, exist_ok=True)
    for name, (azimuth, elevation, textured) in views.items():
        a, e = math.radians(azimuth), math.radians(elevation)
        direction = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
        camera.location = centre + direction * radius * CAMERA_DISTANCE_RADII
        camera.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
        scene.display.shading.color_type = "TEXTURE" if textured else "SINGLE"
        scene.render.filepath = str(out_dir / f"{name}.png")
        bpy.ops.render.render(write_still=True)


def main() -> None:
    args = sys.argv[sys.argv.index("--") + 1:]
    glb, out_dir = Path(args[0]), Path(args[1])
    per_object = "--objects" in args
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(glb))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        raise SystemExit(f"no mesh in {glb.name}")
    show_base_colour(meshes)

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = scene.render.resolution_y = RESOLUTION_PX
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.display.shading.light = "STUDIO"
    camera = bpy.data.objects.new("preview_cam", bpy.data.cameras.new("preview_cam"))
    camera.data.type = "ORTHO"
    scene.collection.objects.link(camera)
    scene.camera = camera

    if not per_object:
        shoot(scene, camera, meshes, VIEWS, out_dir)
        return
    # A split set: the game's three-quarter view of each object alone, in <out_dir>/<object>/.
    game_view = {"game": VIEWS["game"]}
    for obj in meshes:
        for other in meshes:
            other.hide_render = other is not obj
        shoot(scene, camera, [obj], game_view, out_dir / obj.name)

main()
