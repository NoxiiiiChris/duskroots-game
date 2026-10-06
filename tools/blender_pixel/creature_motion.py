"""Motion data of a creature's clips for the game (runs inside Blender on the master, no render).

    Blender --background <master.blend> --python tools/blender_pixel/creature_motion.py -- --character sylvaroth

Prints CREATURE_MOTION <json>: per clip
  "feet"    where each foot control (character.json rig_setup.legs[].ik) is at every key pose, in the rig's
            space from the ground centre (master m): [to the model's left, forward, above its rest height];
  "travel"  for clips with "travel": true, the master metres the body moves from each key pose to the next so
            the planted foot stays put (the character's actions.travel: forward, or [forward, to its right]
            for a figure whose clips curve).
creature_export.py turns both into game metres (library.json feet_m, travel_m, travel_side_m): the game sets a
foot's shadow, print and footfall by "feet" and moves the body by "travel" at each pose change.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import sys
from pathlib import Path

import bpy

TOOLS = Path(__file__).resolve().parent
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


def motion(character: str) -> dict:
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    scene = bpy.context.scene
    rig = bpy.data.objects[char["rig"]]
    controls = [leg["ik"] for leg in char.get("rig_setup", {}).get("legs", [])]
    actions = character_actions(character) if any(a.get("travel") for a in char["animations"].values()) else None
    out = {}
    for clip, spec in char["animations"].items():
        if clip == RIG_GATE:
            continue
        action = bpy.data.actions[spec["action"]]
        # an action that does not key every bone must not inherit the clip before (a turned or lying root)
        for bone in rig.pose.bones:
            bone.location, bone.rotation_euler, bone.scale = (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)
        rig.animation_data_create()
        rig.animation_data.action = action
        if hasattr(rig.animation_data, "action_slot") and action.slots:
            rig.animation_data.action_slot = action.slots[0]
        out[clip] = {"feet": feet(scene, rig, controls, spec["sample_frames"])}
        if spec.get("travel"):
            out[clip]["travel"] = actions.travel(clip)
    return out


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--character", required=True)
    print("CREATURE_MOTION", json.dumps(motion(ap.parse_args(argv).character)))
