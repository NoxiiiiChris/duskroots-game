"""Seat anchors of a mount's clips (runs inside Blender on the master, no render; mount readiness 2026-10-27).

    Blender --background <master.blend> --python tools/blender_pixel/seat_anchors.py -- --character firnhauer

Prints SEAT_ANCHORS <json>: {"clips": {clip: {direction: [[x, y, depth] per key pose]}},
"tilt": {clip: [[pitch, roll] per key pose]}, "fit_rms_m": {clip: the worst fit of its poses},
"points": {name: {clip: {direction: [[x, y, depth] per key pose]}}}} for every clip character.json "mount" names
("clips": fnmatch patterns); "mount" "points" are further anchors at a bone's "end" ("head" or "tail") in the
clips each lists (the Firnhauer's trunk scoop, where the rider stands while the trunk lifts them). The seat ("mount" "seat") is a point on the body
("at_m": master metres in the rest pose, the figure facing south) that moves with the skin under it: the
vertices of "mount" "mesh" within "radius_m" of it are fitted rigidly (Kabsch) from the rest pose to each
posed frame, and the fit carries the point and turns its axes:
  x, y   the point projected through the sprite camera, in output pixels from the frame's top-left corner;
  depth  output pixels the point stands in front of the frame anchor's plane, toward the camera;
  pitch  degrees the seat's forward axis rises above the horizontal (front up positive);
  roll   degrees the seat's right axis rises above the horizontal (right side up positive).
The frames are posed exactly as blender_render_rig.render_character renders them (hand_anchors.py's way: the
direction root turned by set_direction, each clip shown from the rest pose); the world origin must project on
the profile's frame anchor first. seat_anchor_data.py checks this against the frames and writes seat.json.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import blender_render_rig as br  # noqa: E402
import creature_rig  # noqa: E402
from hand_anchors import ANCHOR_EPS_PX, _pixel  # noqa: E402
from seat_anchor_data import mounted_clips  # noqa: E402

FORWARD = Vector((0.0, -1.0, 0.0))   # a master faces south (-Y) at rest ...
RIGHT = Vector((-1.0, 0.0, 0.0))     # ... so its right side lies at -X
MIN_PATCH = 12                       # vertices a rigid fit needs at least


def _rigid(rest: np.ndarray, posed: np.ndarray) -> tuple[np.ndarray, np.ndarray, float]:
    """The rotation and translation that carry `rest` onto `posed` best (Kabsch) and the fit's RMS (m)."""
    a, b = rest.mean(axis=0), posed.mean(axis=0)
    u, _, vt = np.linalg.svd((rest - a).T @ (posed - b))
    turn = np.diag([1.0, 1.0, float(np.sign(np.linalg.det(vt.T @ u.T)))])
    rot = vt.T @ turn @ u.T
    shift = b - rot @ a
    rms = float(np.sqrt(((rest @ rot.T + shift - posed) ** 2).sum(axis=1).mean()))
    return rot, shift, rms


def _tilt(rot: np.ndarray) -> list[float]:
    fwd, right = rot @ np.array(FORWARD), rot @ np.array(RIGHT)
    return [round(math.degrees(math.asin(max(-1.0, min(1.0, float(axis[2]))))), 1) for axis in (fwd, right)]


def measure(character: str) -> dict:
    char = br.load_character(character)
    profile = br.load_profile(char["profile"])
    setup = char["mount"]
    scene = bpy.context.scene
    br.apply_render_settings(scene, profile)
    cam = bpy.data.objects[profile["camera_name"]]
    root = bpy.data.objects[char["direction_root"]]
    rig = bpy.data.objects[char["rig"]]
    body = bpy.data.objects[setup["mesh"]]
    ax, ay, anchor_depth = _pixel(scene, cam, profile, Vector((0.0, 0.0, 0.0)))
    want = profile["frame_anchor"]
    if abs(ax - want[0]) > ANCHOR_EPS_PX or abs(ay - want[1]) > ANCHOR_EPS_PX:
        raise SystemExit(f"the world origin projects to ({ax:.2f}, {ay:.2f}), not the frame anchor {want}")
    metres_per_px = cam.data.ortho_scale / max(profile["output_width"], profile["output_height"])
    br.set_direction(root, profile, "S")
    bpy.context.view_layer.update()
    # every position below in the direction root's space, where the directions do not differ
    to_root = root.matrix_world.inverted() @ body.matrix_world
    seat = np.array(setup["seat"]["at_m"], dtype=float)
    rest_all = np.array([list(to_root @ v.co) for v in body.data.vertices])
    patch = np.flatnonzero(np.linalg.norm(rest_all - seat, axis=1) <= setup["seat"]["radius_m"])
    if len(patch) < MIN_PATCH:
        raise SystemExit(f"{len(patch)} vertices of {body.name} lie within {setup['seat']['radius_m']} m of the "
                         f"seat {list(seat)}: a rigid fit needs {MIN_PATCH}")
    rest = rest_all[patch]
    out = {"clips": {}, "tilt": {}, "fit_rms_m": {}}
    for clip in mounted_clips(char):
        spec = char["animations"][clip]
        creature_rig.show_action(rig, bpy.data.actions[spec["action"]])
        br.set_direction(root, profile, "S")
        seats, tilts, worst = [], [], 0.0
        for frame in spec["sample_frames"]:
            scene.frame_set(frame)
            posed_body = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
            mesh = posed_body.to_mesh()
            posed = np.array([list(to_root @ mesh.vertices[int(i)].co) for i in patch])
            posed_body.to_mesh_clear()
            rot, shift, rms = _rigid(rest, posed)
            seats.append(Vector(rot @ seat + shift))
            tilts.append(_tilt(rot))
            worst = max(worst, rms)
        out["tilt"][clip], out["fit_rms_m"][clip] = tilts, round(worst, 4)
        out["clips"][clip] = {}
        for direction in spec.get("directions") or profile["direction_order"]:
            br.set_direction(root, profile, direction)
            bpy.context.view_layer.update()
            turn = Matrix(root.matrix_world)
            poses = []
            for point in seats:
                x, y, depth = _pixel(scene, cam, profile, turn @ point)
                poses.append([round(x, 1), round(y, 1), round((anchor_depth - depth) / metres_per_px, 1)])
            out["clips"][clip][direction] = poses
    out["points"] = {}
    for name, point in setup.get("points", {}).items():
        bone = rig.pose.bones[point["bone"]]
        out["points"][name] = {}
        for clip in point["clips"]:
            spec = char["animations"][clip]
            creature_rig.show_action(rig, bpy.data.actions[spec["action"]])
            out["points"][name][clip] = {}
            for direction in spec.get("directions") or profile["direction_order"]:
                br.set_direction(root, profile, direction)
                poses = []
                for frame in spec["sample_frames"]:
                    scene.frame_set(frame)
                    x, y, depth = _pixel(scene, cam, profile, rig.matrix_world @ getattr(bone, point["end"]))
                    poses.append([round(x, 1), round(y, 1), round((anchor_depth - depth) / metres_per_px, 1)])
                out["points"][name][clip][direction] = poses
    br.set_direction(root, profile, "S")
    return out


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--character", required=True)
    print("SEAT_ANCHORS", json.dumps(measure(ap.parse_args(argv).character)))
