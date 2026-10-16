"""Hand anchors of a character's clips (runs inside Blender on the master, no render; spells v1, 2026-10-16).

    Blender --background <master.blend> --python tools/blender_pixel/hand_anchors.py -- --character rifthollow

Prints HAND_ANCHORS <json>: {clip: {direction: [{hand: [x, y, depth, front]} per key pose]}} for every clip
character.json "hand_anchors" names ("clips": fnmatch patterns; "points": {hand: bone}, the point is the
bone's tail):
  x, y   the point projected through the sprite camera, in output pixels from the frame's top-left corner
         (the PNG's own coordinates, a pixel's centre at +0.5), rounded to 0.1 px;
  depth  output pixels the point stands in front of the frame anchor's plane, toward the camera
         (negative: behind it);
  front  1 where the camera sees the point: nothing covers it by more than "hidden_margin_m" (the hand's
         own surface lies within that margin of its middle), else 0.
The frames are posed exactly as blender_render_rig.render_character renders them (the direction root turned
by set_direction, the clip's sample frames). Before measuring, the world origin is projected and must land
on the profile's frame anchor: the camera is the one the frames were rendered with.
hand_anchor_data.py turns this into <version>/hands.json and checks it against the exported frames.
"""
from __future__ import annotations

import argparse
import fnmatch
import json
import sys
from pathlib import Path

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import blender_render_rig as br  # noqa: E402
import creature_rig  # noqa: E402

ANCHOR_EPS_PX = 0.05      # the world origin must project this close to the profile's frame anchor
RAY_REACH_M = 50.0        # the occlusion ray starts this far in front of the point, toward the camera


def anchored_clips(char: dict) -> list[str]:
    """The clips character.json hand_anchors names, in the order of its animations."""
    patterns = char.get("hand_anchors", {}).get("clips", [])
    return [clip for clip in char["animations"] if any(fnmatch.fnmatchcase(clip, p) for p in patterns)]


def _pixel(scene, cam, profile: dict, point: Vector) -> tuple[float, float, float]:
    """Output pixel (x, y from the top-left) and the camera distance (m) of a world point."""
    at = world_to_camera_view(scene, cam, point)
    return at.x * profile["output_width"], (1.0 - at.y) * profile["output_height"], at.z


def _seen(scene, depsgraph, cam, point: Vector, margin: float) -> bool:
    """Whether the camera sees `point`: an orthographic camera looks along its own -Z everywhere."""
    view = (cam.matrix_world.to_quaternion() @ Vector((0.0, 0.0, -1.0))).normalized()
    origin = point - view * RAY_REACH_M
    hit, location, *_ = scene.ray_cast(depsgraph, origin, view, distance=RAY_REACH_M)
    return not hit or (location - origin).length >= RAY_REACH_M - margin


def measure(character: str) -> dict:
    char = br.load_character(character)
    profile = br.load_profile(char["profile"])
    setup = char["hand_anchors"]
    scene = bpy.context.scene
    br.apply_render_settings(scene, profile)
    cam = bpy.data.objects[profile["camera_name"]]
    root = bpy.data.objects[char["direction_root"]]
    rig = bpy.data.objects[char["rig"]]
    ax, ay, anchor_depth = _pixel(scene, cam, profile, Vector((0.0, 0.0, 0.0)))
    want = profile["frame_anchor"]
    if abs(ax - want[0]) > ANCHOR_EPS_PX or abs(ay - want[1]) > ANCHOR_EPS_PX:
        raise SystemExit(f"the world origin projects to ({ax:.2f}, {ay:.2f}), not the frame anchor {want}")
    metres_per_px = cam.data.ortho_scale / max(profile["output_width"], profile["output_height"])
    margin = setup["hidden_margin_m"]
    out = {}
    for clip in anchored_clips(char):
        spec = char["animations"][clip]
        creature_rig.show_action(rig, bpy.data.actions[spec["action"]])
        out[clip] = {}
        for direction in spec.get("directions") or profile["direction_order"]:
            br.set_direction(root, profile, direction)
            poses = []
            for frame in spec["sample_frames"]:
                scene.frame_set(frame)
                depsgraph = bpy.context.evaluated_depsgraph_get()
                pose = {}
                for hand, bone in setup["points"].items():
                    point = rig.matrix_world @ rig.pose.bones[bone].tail
                    x, y, depth = _pixel(scene, cam, profile, point)
                    pose[hand] = [round(x, 1), round(y, 1), round((anchor_depth - depth) / metres_per_px, 1),
                                  int(_seen(scene, depsgraph, cam, point, margin))]
                poses.append(pose)
            out[clip][direction] = poses
    br.set_direction(root, profile, "S")
    return out


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--character", required=True)
    print("HAND_ANCHORS", json.dumps(measure(ap.parse_args(argv).character)))
