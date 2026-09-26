"""Moosling Blender Actions (one action per animation, rendered for all 8 directions).

Key poses live here; export sampling (sample_frames, fps, loop, durations) lives in
character.json "animations". Binding style (user 2026-09-25/26): every exported frame
is its own key pose, keys are CONSTANT (stepped) and at least 2 timeline frames
apart at 24 fps; durations on the 10 fps grid. Exaggeration comes from the
per-animation "pose_style" (body, squash, stride), applied by stylize().

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Bone axes (build_master aligns rolls): COG/BODY/HEAD point up (local Y = up, local
Z = forward, local X = +X world); rot X + leans forward, rot Z swings sideways.
ANTLER.* point outward-up, MOSS.* hang down (local Z = forward). IK_FOOT.* point
forward with local Z = up: loc Z lifts the foot, loc Y moves it forward.
COG scale (x, y, z) = (width, height, depth), about the ground.
Jumps happen in place; the game lifts the sprite (user decision 2026-09-26, like the
Slime's height_px). Stretch stays <= ~+8 % so the side-view antlers keep inside the
112 px frame (they reach row 11 at rest).
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent


def _squash(k: float) -> tuple[float, float, float]:
    """Volume-keeping squash (k < 1) / stretch (k > 1) of the height."""
    w = 1.0 / math.sqrt(k)
    return (w, k, w)


# --- RIG STRESS (rig gate only, never exported to the game)
STRESS_POSES = [
    {},                                                                                   # rest
    {"COG": {"scale": _squash(0.80)}},                                                    # squash
    {"COG": {"scale": _squash(1.08)}},                                                    # stretch (antler headroom)
    {"HEAD": {"rot": (14, 0, 18)}},                                                       # head tilt + nod
    {"ANTLER.L": {"rot": (0, 0, 25)}, "ANTLER.R": {"rot": (0, 0, -25)}},                  # antler shake
    {"COG": {"loc": (0, -0.05, 0)}, "BODY": {"rot": (16, 0, 0)}, "HEAD": {"rot": (12, 0, 0)}},  # crouch/lean
    {"IK_FOOT.L": {"loc": (0, 0.03, 0.08)}, "BODY": {"rot": (0, 0, -8)}},                 # one leg lift
    {"MOSS.L": {"rot": (0, 0, 22)}, "MOSS.R": {"rot": (0, 0, -22)}, "MOSS.B": {"rot": (-22, 0, 0)}},  # moss swing
    {"COG": {"loc": (0, 0.04, 0), "scale": _squash(1.06)},
     "IK_FOOT.L": {"loc": (0, 0, 0.04)}, "IK_FOOT.R": {"loc": (0, 0, 0.04)}},             # airborne, feet tucked
]
STRESS_KEYS = {1 + 2 * i: pose for i, pose in enumerate(STRESS_POSES)}

ACTION_KEYS = {
    "MOOSLING_RIG_STRESS": STRESS_KEYS,
}

CHANNELS = ("location", "rotation_euler", "scale")

DEFAULT_STYLE = {"body": 1.0, "squash": 1.0, "stride": 1.0}


def stylize(pose: dict, style: dict) -> dict:
    """Exaggerate a key pose: body (angles and offsets), squash (scale deviation), stride (foot offsets)."""
    if "_fixed" in pose:
        return {b: ch for b, ch in pose.items() if b != "_fixed"}
    out = {}
    for bone, ch in pose.items():
        ch = dict(ch)
        k = style["stride"] if bone.startswith("IK_FOOT") else style["body"]
        if "rot" in ch:
            ch["rot"] = tuple(a * style["body"] for a in ch["rot"])
        if "loc" in ch:
            ch["loc"] = tuple(v * k for v in ch["loc"])
        if "scale" in ch:
            ch["scale"] = tuple(min(2.2, max(0.1, 1.0 + (v - 1.0) * style["squash"])) for v in ch["scale"])
        out[bone] = ch
    return out


def _set(pb, ch):
    pb.location = ch.get("loc", (0, 0, 0))
    pb.rotation_euler = tuple(math.radians(a) for a in ch.get("rot", (0, 0, 0)))
    pb.scale = ch.get("scale", (1, 1, 1))


def _key_all(rig, frame: int, pose: dict, bones: list[str]) -> None:
    for name in bones:
        pb = rig.pose.bones[name]
        pb.rotation_mode = "XYZ"
        _set(pb, pose.get(name, {}))
        for c in CHANNELS:
            pb.keyframe_insert(c, frame=frame)


def build_action(rig, name: str, spec: dict, style: dict | None = None) -> bpy.types.Action:
    style = {**DEFAULT_STYLE, **(style or {})}
    keys = {f: stylize(p, style) for f, p in ACTION_KEYS[name].items()}
    frames = sorted(keys)
    if any(b - a < 2 for a, b in zip(frames, frames[1:])):
        raise ValueError(f"{name}: keys must be at least 2 frames apart")
    old = bpy.data.actions.get(name)
    if old:
        bpy.data.actions.remove(old)
    rig.animation_data_create()
    rig.animation_data.action = None
    # key every deform/control bone so a pose never inherits another pose's channels
    bones = sorted(pb.name for pb in rig.pose.bones if pb.name != "ROOT")
    for f in frames:
        _key_all(rig, f, keys[f], bones)
    if spec.get("loop"):
        _key_all(rig, spec["frame_end"] + 1, keys[frames[0]], bones)  # seamless loop
    action = rig.animation_data.action
    action.name = name
    for fc in _fcurves(action):  # stepped: every key snaps to the next
        for kp in fc.keyframe_points:
            kp.interpolation = "CONSTANT"
    bad = [fc.data_path for fc in _fcurves(action) if any(kp.interpolation != "CONSTANT" for kp in fc.keyframe_points)]
    if bad:  # user rule 2026-09-26: every key CONSTANT, checked per fcurve
        raise ValueError(f"{name}: non-CONSTANT keys on {bad[:3]}")
    action.use_fake_user = True
    action.frame_range = (spec["frame_start"], spec["frame_end"])
    action.use_frame_range = True
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        _set(pb, {})
    return action


def build_all(rig, style: dict | None = None) -> list[str]:
    """style overrides every animation (comparison variants); otherwise each animation
    uses its own character.json "pose_style" (absent = neutral)."""
    char = json.loads((HERE / "character.json").read_text())
    return [build_action(rig, spec["action"], spec, style if style is not None else spec.get("pose_style")).name
            for spec in char["animations"].values()]


def _fcurves(action):
    """F-curves of a (Blender 4.4+ layered or legacy) action."""
    if hasattr(action, "layers") and action.layers:
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    yield from bag.fcurves
    else:
        yield from action.fcurves
