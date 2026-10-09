"""Motion data of a creature's clips for the game (runs inside Blender on the master, no render).

    Blender --background <master.blend> --python tools/blender_pixel/creature_motion.py -- --character sylvaroth

Prints CREATURE_MOTION <json>: per clip
  "feet"    where each foot control (character.json rig_setup.legs[].ik) is at every key pose, in the rig's
            space from the ground centre (master m): [to the model's left, forward, above its rest height];
  "travel"  for clips with "travel": true, the master metres the body moves from each key pose to the next so
            the planted foot stays put (the character's actions.travel: forward, or [forward, to its right]
            for a figure whose clips curve).
  "markers" for clips a marker names (character.json rig_setup.markers: {name: {"points": [{"bone", "at":
            the point in the rig's rest space}], "clips": [...]}}): where the middle of those points, each
            riding on its bone, is at every key pose: [to the model's left, forward, above the ground]. A marker
            is a spot the game needs and cannot read from the sprite: the spinnerets a thread leaves from, the
            mandible tips between which sparks fly.
creature_export.py turns them into game metres (library.json feet_m, travel_m, travel_side_m, markers_m): the
game sets a foot's shadow, print and footfall by "feet" and moves the body by "travel" at each pose change.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import sys
from pathlib import Path

import bpy
from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import creature_rig  # noqa: E402

RIG_GATE = "rig_stress"


def character_actions(character: str):
    """The character's actions.py (its motion as functions of time)."""
    path = TOOLS / "characters" / character / "actions.py"
    spec = importlib.util.spec_from_file_location(f"{character}_actions", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def feet(scene, rig, controls: list[str], frames: list[int]) -> dict:
    out = {name: [] for name in controls}
    for f in frames:
        scene.frame_set(f)
        for name in controls:
            pb = rig.pose.bones[name]
            at = pb.matrix.translation
            out[name].append([round(at.x, 4), round(-at.y, 4), round(at.z - pb.bone.head_local.z, 4)])
    return out


def markers(scene: bpy.types.Scene, rig: bpy.types.Object, setup: dict, clip: str, frames: list[int]) -> dict:
    """The markers that name `clip`, per key pose: [to the model's left, forward, above the ground]."""
    out = {}
    for name, marker in setup.items():
        if clip not in marker["clips"]:
            continue
        riding = [(rig.pose.bones[point["bone"]], Vector(point["at"])) for point in marker["points"]]
        riding = [(pb, pb.bone.matrix_local.inverted() @ at) for pb, at in riding]
        out[name] = []
        for f in frames:
            scene.frame_set(f)
            at = sum((pb.matrix @ rest for pb, rest in riding), Vector()) / len(riding)
            out[name].append([round(at.x, 4), round(-at.y, 4), round(at.z, 4)])
    return out


def motion(character: str) -> dict:
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    scene = bpy.context.scene
    rig = bpy.data.objects[char["rig"]]
    controls = [leg["ik"] for leg in char.get("rig_setup", {}).get("legs", [])]
    marked = char.get("rig_setup", {}).get("markers", {})
    unknown = sorted({clip for marker in marked.values() for clip in marker["clips"]} - set(char["animations"]))
    if unknown:
        raise SystemExit(f"{character}: rig_setup.markers name unknown clips {unknown}")
    actions = character_actions(character) if any(a.get("travel") for a in char["animations"].values()) else None
    out = {}
    for clip, spec in char["animations"].items():
        if clip == RIG_GATE:
            continue
        creature_rig.show_action(rig, bpy.data.actions[spec["action"]])
        out[clip] = {"feet": feet(scene, rig, controls, spec["sample_frames"])}
        spots = markers(scene, rig, marked, clip, spec["sample_frames"])
        if spots:
            out[clip]["markers"] = spots
        if spec.get("travel"):
            out[clip]["travel"] = actions.travel(clip)
    return out


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--character", required=True)
    print("CREATURE_MOTION", json.dumps(motion(ap.parse_args(argv).character)))
