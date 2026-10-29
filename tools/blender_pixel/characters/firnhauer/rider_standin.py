"""Stand-in rider for the Firnhauer's mount proof (runs inside Blender on the Rifthollow's master; 2026-10-27).

    Blender --background art/blender/characters/rifthollow/rifthollow_master.blend \
        --python tools/blender_pixel/characters/firnhauer/rider_standin.py -- --out <dir> --profile <profile>

The rider's pose classes (user 2026-10-27: the game picks one per mount frame from the seat's data): the
Rifthollow's chair sit (its first key pose) as a straddle, both hands gripping the crest in front and the
torso leaning over them, then per class (steps as fine as the mount moves, user 2026-10-27)
  lean  -2 .. 2      leaned back or forward with the seat's pitch (the whole rider turned about the seat
                     contact, the torso further into the lean), LEAN_STEP_DEG a step;
  sway  -2 .. 2      with the seat's roll: its right side down or up (the torso lagging behind), ROLL_STEP_DEG
                     a step;
  bob   -1 / 0 / 1   stretched as the seat falls away, upright, or sunk in as the seat rises (the back rounded,
                     the head held up),
each rendered at the riding profile's density in eight directions: the toon frame and its data pass
(blender_render_rig.render_data). The seat contact (between the thigh roots, SEAT_DROP_M below them) is the
pivot of every class, so one projected [x, y, depth] per direction serves them all. Beside the classes the
standing rider (the Rifthollow's idle, its first key pose, the grip released) for the trunk lift, its contact
the ground under its feet (the frame anchor), and the trunk lift's other poses (LIFT_POSES: a foot on the step,
crouched gripping the trunk, a leg swinging over the neck), each with its feet's contact. Writes
<out>/manifest.json.
Only a placeholder for the proof: the rider's riding poses are the mount package's (after-alpha.md); the
Rifthollow's master is opened and never saved.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
sys.path.insert(0, str(TOOLS))
import blender_render_rig as br  # noqa: E402
import creature_rig  # noqa: E402
from hand_anchors import ANCHOR_EPS_PX, _pixel  # noqa: E402

RIDER = "rifthollow"
POSE_CLIP = "sit_chair"
STAND_CLIP = "idle"                       # the base of the trunk lift's poses
# the trunk lift's poses (user 2026-10-29: the first stand-in stood stiffly through the lift): standing in front,
# a foot on the step, crouched and gripping the trunk while lifted, a leg swinging over the neck
LIFT_POSES = ("stand", "step", "lift", "climb")
# per pose: {bone: (x, y, z) armature-space move} of foot controls and the COG, {bone: (axis, deg)} turns, and the
# wrists' grip (x mirrored, armature space; None: the arms hang as in the idle)
LIFT_MOVES = {
    "stand": ({}, {}, None),
    "step": ({"IK_FOOT.L": (0.02, -0.12, 0.22)}, {"SPINE": (("X", 8.0),)}, (0.12, -0.22, 0.62)),
    "lift": ({"COG": (0.0, 0.0, -0.12)}, {"SPINE": (("X", 18.0),)}, (0.08, -0.2, 0.42)),
    "climb": ({"IK_FOOT.R": (-0.12, 0.15, 0.3)}, {"SPINE": (("X", 14.0), ("Z", 15.0))}, (0.14, -0.25, 0.8)),
}
LEANS, SWAYS, BOBS = (-2, -1, 0, 1, 2), (-2, -1, 0, 1, 2), (-1, 0, 1)
SEAT_DROP_M = 0.05                        # the seat contact lies this far below the thigh roots' middle
STRADDLE_FOOT_M = (0.137, -0.08, -0.193)  # each foot from its thigh root: out, forward (-Y), down
BASE_LEAN_DEG = 12.0                      # the torso leans forward over the grip
GRIP_WRIST_M = (0.10, -0.16, 0.42)        # each wrist (x mirrored), armature space: the hands on the crest ahead
ELBOW_POLE_M = (0.40, 0.10, 0.50)         # the elbows bend out and back toward these points (x mirrored)
LEAN_STEP_DEG = 4.0                       # a lean step turns the rider about the seat contact by this much ...
LEAN_EXTRA_STEP_DEG = 3.0                 # ... and its torso this much further into the lean
ROLL_STEP_DEG = 2.5                       # a sway step rolls the rider about the contact by this much ...
SWAY_LAG_STEP_DEG = 1.0                   # ... its torso lagging back by this much
BOB_DEG = {1: {"SPINE": 8.0, "CHEST": 6.0, "HEAD": -10.0},    # sunk in: the back rounded, the head held up
           -1: {"SPINE": -4.0, "CHEST": -3.0, "HEAD": 4.0}}   # stretched: the back straightened


def class_key(lean: int, sway: int, bob: int) -> str:
    return f"lean{lean}_sway{sway}_bob{bob}"


def _turn(rig, bone: str, axis: str, deg: float, about: Vector | None = None) -> None:
    """Turns a pose bone (and what hangs on it) about an armature-space axis through `about` (default its head)."""
    pb = rig.pose.bones[bone]
    pivot = about if about is not None else pb.head.copy()
    pb.matrix = (Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(deg), 4, axis)
                 @ Matrix.Translation(-pivot) @ pb.matrix)
    bpy.context.view_layer.update()


def _base(rig, action, frame: int) -> None:
    """The chair sit as a straddle: the action's pose kept, the feet set wide (keys must not override it)."""
    creature_rig.show_action(rig, action)
    bpy.context.scene.frame_set(frame)
    rig.animation_data.action = None
    for side, out in (("L", 1.0), ("R", -1.0)):
        hip = rig.pose.bones[f"THIGH.{side}"].head
        foot = rig.pose.bones[f"IK_FOOT.{side}"]
        target = foot.matrix.copy()
        dx, dy, dz = STRADDLE_FOOT_M
        target.translation = hip + Vector((out * dx, dy, dz))
        foot.matrix = target
        bpy.context.view_layer.update()


def _grip(rig) -> None:
    """Both forearms reach for points on the crest that ride the ROOT bone (IK on the opened master only)."""
    scene = bpy.context.scene
    for side, out in (("L", 1.0), ("R", -1.0)):
        points = {}
        for name, at in (("wrist", GRIP_WRIST_M), ("elbow", ELBOW_POLE_M)):
            empty = bpy.data.objects.new(f"STANDIN_{name}_{side}", None)
            scene.collection.objects.link(empty)
            empty.parent, empty.parent_type, empty.parent_bone = rig, "BONE", "ROOT"
            bpy.context.view_layer.update()
            empty.matrix_world = rig.matrix_world @ Matrix.Translation(Vector((out * at[0], at[1], at[2])))
            points[name] = empty
        ik = rig.pose.bones[f"FOREARM.{side}"].constraints.new("IK")
        ik.target, ik.pole_target, ik.chain_count, ik.pole_angle = points["wrist"], points["elbow"], 2, 0.0
    bpy.context.view_layer.update()


def _reach(rig, wrist: tuple | None) -> None:
    """The grip's wrists moved to `wrist` (x mirrored, armature space) with the forearms' IK on, or the IK off."""
    for side, out in (("L", 1.0), ("R", -1.0)):
        for c in rig.pose.bones[f"FOREARM.{side}"].constraints:
            c.mute = wrist is None
        if wrist is not None:
            empty = bpy.data.objects[f"STANDIN_wrist_{side}"]
            empty.matrix_world = rig.matrix_world @ Matrix.Translation(Vector((out * wrist[0], wrist[1], wrist[2])))
    bpy.context.view_layer.update()


def _lift_pose(rig, action, frame: int, name: str) -> None:
    """A trunk-lift pose on the idle's first key pose (LIFT_MOVES)."""
    creature_rig.show_action(rig, action)
    bpy.context.scene.frame_set(frame)
    rig.animation_data.action = None
    moves, turns, wrist = LIFT_MOVES[name]
    for bone, (dx, dy, dz) in moves.items():
        pb = rig.pose.bones[bone]
        m = pb.matrix.copy()
        m.translation = m.translation + Vector((dx, dy, dz))
        pb.matrix = m
        bpy.context.view_layer.update()
    for bone, steps in turns.items():
        for axis, deg in steps:
            _turn(rig, bone, axis, deg)
    _reach(rig, wrist)


def _pose(rig, action, frame: int, contact: Vector, lean: int, sway: int, bob: int) -> None:
    _base(rig, action, frame)
    _turn(rig, "SPINE", "X", BASE_LEAN_DEG)
    for bone, deg in BOB_DEG.get(bob, {}).items():
        _turn(rig, bone, "X", deg)
    if lean:
        _turn(rig, "ROOT", "X", lean * LEAN_STEP_DEG, about=contact)   # +X turns the front down: forward
        _turn(rig, "SPINE", "X", lean * LEAN_EXTRA_STEP_DEG)
    if sway:
        _turn(rig, "ROOT", "Y", sway * ROLL_STEP_DEG, about=contact)   # +Y lifts the right side (-X)
        _turn(rig, "SPINE", "Y", -sway * SWAY_LAG_STEP_DEG)


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--profile", required=True)
    args = ap.parse_args(argv)
    profile = br.load_profile(args.profile)
    char = br.load_character(RIDER)
    scene = bpy.context.scene
    br.apply_render_settings(scene, profile)
    cam = bpy.data.objects[profile["camera_name"]]
    br.aim_camera(cam.data, profile)
    root = bpy.data.objects[char["direction_root"]]
    rig = bpy.data.objects[char["rig"]]
    br.set_direction(root, profile, "S")
    bpy.context.view_layer.update()
    ax, ay, anchor_depth = _pixel(scene, cam, profile, Vector((0.0, 0.0, 0.0)))
    want = profile["frame_anchor"]
    if abs(ax - want[0]) > ANCHOR_EPS_PX or abs(ay - want[1]) > ANCHOR_EPS_PX:
        raise SystemExit(f"the world origin projects to ({ax:.2f}, {ay:.2f}), not the frame anchor {want}")
    metres_per_px = cam.data.ortho_scale / max(profile["output_width"], profile["output_height"])
    spec = char["animations"][POSE_CLIP]
    action, frame = bpy.data.actions[spec["action"]], spec["sample_frames"][0]
    _base(rig, action, frame)
    hips = (rig.pose.bones["THIGH.L"].head + rig.pose.bones["THIGH.R"].head) / 2
    contact = hips - Vector((0.0, 0.0, SEAT_DROP_M))   # armature space
    _grip(rig)
    manifest = {"rider": RIDER, "pose": POSE_CLIP, "profile": args.profile, "classes": {}, "seat": {},
                "data": {"profile": args.profile, "light_span": br.DATA_LIGHT_SPAN,
                         "depth_near_m": profile["camera_distance"] - br.DATA_DEPTH_SPAN_M / 2,
                         "depth_span_m": br.DATA_DEPTH_SPAN_M, "flat_light": br.flat_light(scene)}}
    for d in profile["direction_order"]:
        br.set_direction(root, profile, d)
        bpy.context.view_layer.update()
        x, y, depth = _pixel(scene, cam, profile, rig.matrix_world @ contact)
        manifest["seat"][d] = [round(x, 1), round(y, 1), round((anchor_depth - depth) / metres_per_px, 1)]
    for lean in LEANS:
        for sway in SWAYS:
            for bob in BOBS:
                key = class_key(lean, sway, bob)
                _pose(rig, action, frame, contact, lean, sway, bob)
                entry = manifest["classes"][key] = {"frames": {}, "data": {}}
                for d in profile["direction_order"]:
                    br.set_direction(root, profile, d)
                    bpy.context.view_layer.update()
                    tok = profile["direction_file_tokens"][d]
                    entry["frames"][d] = str(br.render_raw(scene, args.out / key / "toon" / f"{tok}.png"))
                    entry["data"][d] = str(br.render_data(scene, profile, args.out / key / "data" / f"{tok}.png"))
                br.set_direction(root, profile, "S")
    stand = char["animations"][STAND_CLIP]
    manifest["poses"] = {}
    for name in LIFT_POSES:
        _lift_pose(rig, bpy.data.actions[stand["action"]], stand["sample_frames"][0], name)
        entry = manifest["poses"][name] = {"frames": {}, "data": {}, "contact": {}}
        for d in profile["direction_order"]:
            br.set_direction(root, profile, d)
            bpy.context.view_layer.update()
            tok = profile["direction_file_tokens"][d]
            entry["frames"][d] = str(br.render_raw(scene, args.out / name / "toon" / f"{tok}.png"))
            entry["data"][d] = str(br.render_data(scene, profile, args.out / name / "data" / f"{tok}.png"))
            entry["contact"][d] = [float(want[0]), float(want[1]), 0.0]   # the feet on the ground: the frame anchor
        br.set_direction(root, profile, "S")
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "manifest.json").write_text(json.dumps(manifest, indent=1))
    print("RIDER_STANDIN", args.out / "manifest.json")


if __name__ == "__main__":
    main()
