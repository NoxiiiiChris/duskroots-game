"""Slime Blender Actions (one action per animation, rendered for all 8 directions).

Key poses live here; export sampling (sample_frames, fps, loop, durations) lives in
character.json "animations". Binding style (user 2026-09-25): every exported frame
is its own key pose, keys are CONSTANT (stepped) and at least 2 timeline frames
apart at 24 fps; durations on the 10 fps grid. Exaggeration comes from the
per-animation "pose_style" (body, squash), applied by stylize().

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Keep BODY + TOP lean below ~30 deg combined (x1.6 at "stark"): more folds the cap
over the front into a pinched knob.
Bone axes (build_master aligns rolls): COG/BASE/BODY/TOP point up, local Y = up,
local Z = forward (South at facing S), local X = right; rot X + leans forward,
rot Z + tips toward -X. Scale (x, y, z) = (width, height, depth).
LOBE.* point outward horizontally (local Y = outward, local Z = up); loc Y pushes out.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent


import sys  # noqa: E402

for _path in (str(HERE.parents[1]), str(HERE)):
    if _path not in sys.path:
        sys.path.insert(0, _path)
import gaits  # noqa: E402
import poses  # noqa: E402
from poses import squash as _squash  # noqa: E402


# --- RIG STRESS (rig gate only, never exported to the game)
STRESS_POSES = [
    {},                                                                     # rest
    {"COG": {"scale": _squash(0.70)}},                                      # squash
    {"COG": {"scale": _squash(1.30)}},                                      # stretch
    {"BODY": {"rot": (14, 0, 0)}, "TOP": {"rot": (14, 0, 0)}},              # lean forward
    {"BODY": {"rot": (0, 0, 12)}, "TOP": {"rot": (0, 0, 12)}},              # lean sideways
    {"LOBE.F": {"loc": (0, 0.05, 0)}, "LOBE.B": {"loc": (0, -0.02, 0)}},    # front bulge
    {"COG": {"scale": (1.55, 0.35, 1.55)}, "TOP": {"scale": _squash(0.6)}},  # melt (death)
    {"BASE": {"scale": (0.8, 1.0, 0.8)}, "TOP": {"scale": _squash(1.25)}},   # pinched base (spawn)
]
STRESS_KEYS = {1 + 2 * i: pose for i, pose in enumerate(STRESS_POSES)}


def _keys(poses: list[dict], spacing: int = 3) -> dict:
    return {1 + spacing * i: pose for i, pose in enumerate(poses)}


# The keyed clips (the body does not move in them); the clips of gaits.py (hops, turns, lunges) join below.
KEYED = {
    "idle": poses.IDLE_POSES,
    "idle_look": poses.IDLE_LOOK_POSES,
    "idle_bubble": poses.IDLE_BUBBLE_POSES,
    "idle_melt": poses.IDLE_MELT_POSES,
    "idle_shiver": poses.IDLE_SHIVER_POSES,
    "spit": poses.SPIT_POSES,
    "death": poses.DEATH_POSES,
    "hurt": poses.HURT_POSES,
    "spawn": poses.SPAWN_POSES,
}
ACTION_KEYS = {
    "SLIME_RIG_STRESS": STRESS_KEYS,
    **{f"SLIME_{name.upper()}": _keys(clip) for name, clip in KEYED.items()},
    **{f"SLIME_{name.upper()}": _keys(gaits.pose_list(name), gaits.KEY_GAP) for name in gaits.CLIPS},
}


def travel(anim: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right] (gaits.py:
    the way lies in a hop's flight; creature_motion.py hands it to the export)."""
    return gaits.travel(anim)


CHANNELS = ("location", "rotation_euler", "scale")

DEFAULT_STYLE = {"body": 1.0, "squash": 1.0}


def stylize(pose: dict, style: dict) -> dict:
    """Exaggerate a key pose: body (lean angles, lobe and COG offsets) and squash (scale deviation)."""
    if "_fixed" in pose:
        return {b: ch for b, ch in pose.items() if b != "_fixed"}
    out = {}
    for bone, ch in pose.items():
        ch = dict(ch)
        if "rot" in ch:
            ch["rot"] = tuple(a * style["body"] for a in ch["rot"])
        if "loc" in ch:
            ch["loc"] = tuple(v * style["body"] for v in ch["loc"])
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
