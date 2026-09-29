"""Clay review of an action's sample poses (rig gate: deformation QA, never sprite output).

    Blender --background <master.blend> --python tools/blender_pixel/clay_poses.py -- \
        --character moosling --animation rig_stress --out build/sprites/moosling/clay_rig_stress.png
    (--animation static renders the rest mesh: the model gate)

Renders every sample frame of the animation as smooth grey clay from several angles
(rows = poses, columns = angles) with a camera framed on the whole figure.
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import blender_render_rig as br  # noqa: E402


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--character", required=True)
    ap.add_argument("--animation", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--angles", default="0,45,90,180")
    ap.add_argument("--size", type=int, default=320)
    ap.add_argument("--ortho", type=float, default=1.45)
    ap.add_argument("--centre-z", type=float, default=0.55)
    a = ap.parse_args(argv)
    char = br.load_character(a.character)
    scene = bpy.context.scene
    root = bpy.data.objects[char["direction_root"]]
    if a.animation == "static":  # model gate: the rest mesh, no rig or action needed
        spec = {"sample_frames": [scene.frame_current]}
    else:
        spec = char["animations"][a.animation]
        rig = bpy.data.objects[char["rig"]]
        rig.animation_data_create()
        rig.animation_data.action = bpy.data.actions[spec["action"]]
        if hasattr(rig.animation_data, "action_slot") and rig.animation_data.action.slots:
            rig.animation_data.action_slot = rig.animation_data.action.slots[0]
    cam = scene.camera.data
    cam.shift_x = cam.shift_y = 0.0
    cam.ortho_scale = a.ortho
    root.location.z = -a.centre_z
    out = Path(a.out)
    tmp = out.parent / f"_clay_{a.animation}"
    angles = [int(x) for x in a.angles.split(",")]
    tiles = []
    for i, f in enumerate(spec["sample_frames"]):
        scene.frame_set(f)
        paths = br.render_clay_review(root, tmp / f"{i:02d}", angles=angles, size=a.size)
        tiles.append(paths)
    # contact sheet: rows = poses, columns = angles
    cols, rows = len(angles), len(tiles)
    sheet = bpy.data.images.new("clay_sheet", cols * a.size, rows * a.size, alpha=True)
    buf = [0.0] * (cols * a.size * rows * a.size * 4)
    for r, paths in enumerate(tiles):
        for c, p in enumerate(paths):
            img = bpy.data.images.load(p)
            px = list(img.pixels)
            for y in range(a.size):
                src = y * a.size * 4
                dst = (((rows - 1 - r) * a.size + y) * cols * a.size + c * a.size) * 4
                buf[dst:dst + a.size * 4] = px[src:src + a.size * 4]
            bpy.data.images.remove(img)
    sheet.pixels = buf
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.filepath_raw = str(out)
    sheet.file_format = "PNG"
    sheet.save()
    print("CLAY_POSES", out, math.nan if not tiles else len(tiles))


if __name__ == "__main__":
    main()
