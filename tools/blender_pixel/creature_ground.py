"""Report key poses in which a part of a creature sinks below the ground (runs inside Blender on the master,
no render).

    Blender --background <master.blend> --python tools/blender_pixel/creature_ground.py -- <creature>
        [--below 0.03] [clip ...]

Prints per clip with a pose deeper than `--below` master m: GROUND_LOW <clip>: pose <n> <depth> m <part>, ...
(the part is the bone that owns the lowest vertex), then GROUND_REPORT <clips> clips, <poses> poses low.
A sprite has no ground to hide behind: a mandible, a belly or a foot that dips below the ground plane is drawn
over the ground in front of the figure. Poses that leave the ground on purpose (on a wall, on a thread) are
reported like the others: read them as such.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import bpy
import numpy as np

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import creature_rig  # noqa: E402
from creature_motion import RIG_GATE  # noqa: E402

DEFAULT_BELOW_M = 0.03  # about two master pixels (profile duskroot_pixel_creature_256: 0.0133 m per pixel)


def _owner(obj: bpy.types.Object, index: int) -> str:
    """The bone whose vertex group weighs most on a vertex."""
    groups = obj.data.vertices[index].groups
    if not groups:
        return obj.name
    return obj.vertex_groups[max(groups, key=lambda g: g.weight).group].name


def lowest(meshes: list[bpy.types.Object]) -> tuple[float, str]:
    """The lowest point of the posed meshes: (its height above the ground, the bone that owns it)."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    best = (float("inf"), "")
    for obj in meshes:
        posed = obj.evaluated_get(depsgraph)
        mesh = posed.to_mesh()
        co = np.empty(len(mesh.vertices) * 3)
        mesh.vertices.foreach_get("co", co)
        row = np.array(posed.matrix_world)[2]
        heights = co.reshape(-1, 3) @ row[:3] + row[3]
        index = int(heights.argmin())
        if heights[index] < best[0]:
            # the armature only moves vertices: the posed mesh keeps the order of the one that carries the groups
            best = (float(heights[index]), _owner(obj, index) if len(obj.data.vertices) == len(mesh.vertices) else obj.name)
        posed.to_mesh_clear()
    return best


def report(creature: str, below: float, only: list[str]) -> None:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    scene = bpy.context.scene
    rig = bpy.data.objects[char["rig"]]
    meshes = [obj for obj in bpy.data.objects
              if obj.type == "MESH" and any(m.type == "ARMATURE" and m.object == rig for m in obj.modifiers)]
    if not meshes:
        raise SystemExit(f"{creature}: no mesh hangs on {rig.name}")
    clips = poses = 0
    for clip, spec in char["animations"].items():
        if clip == RIG_GATE or (only and clip not in only):
            continue
        creature_rig.show_action(rig, bpy.data.actions[spec["action"]])
        low = []
        for pose, frame in enumerate(spec["sample_frames"]):
            scene.frame_set(frame)
            height, part = lowest(meshes)
            if height < -below:
                low.append(f"pose {pose} {height:.3f} m {part}")
        clips += 1
        poses += len(low)
        if low:
            print("GROUND_LOW", f"{clip}:", ", ".join(low))
    print("GROUND_REPORT", clips, "clips,", poses, "poses lower than", below, "m below the ground")


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("--below", type=float, default=DEFAULT_BELOW_M)
    ap.add_argument("clips", nargs="*")
    args = ap.parse_args(argv)
    report(args.creature, args.below, args.clips)
