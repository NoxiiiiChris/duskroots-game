"""Rifthollow Blender Actions (one action per animation, rendered for all 8 directions).

Key poses live here; export sampling (sample_frames, fps, loop) lives in
character.json "animations" so metadata has a single source. Authoring rate is
24 fps; loops repeat their first key one frame after frame_end.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent


def _pose(**bones):
    return bones


# --- IDLE: calm breathing with a slight weight shift, planted feet (IK), minimal head.
# Visible amplitude at 128 px logical: 1 logical px = 0.02 m.
_EXHALE = _pose(
    COG={"loc": (0.0, -0.014, 0.0)},
    CHEST={"rot": (3, 0, 0)},
    HEAD={"rot": (-2, 0, 0)},
    **{"UPPERARM.L": {"rot": (0, 0, 1)}, "UPPERARM.R": {"rot": (0, 0, -1)},
       "FOREARM.L": {"rot": (4, 0, 0)}, "FOREARM.R": {"rot": (4, 0, 0)}},
)
_INHALE = _pose(
    COG={"loc": (0.006, 0.008, 0.0)},
    SPINE={"rot": (-1, 0, 1)},
    CHEST={"rot": (-3, 0, 0)},
    HEAD={"rot": (1, 0, -1)},
    **{"UPPERARM.L": {"rot": (0, 0, 5)}, "UPPERARM.R": {"rot": (0, 0, -5)},
       "FOREARM.L": {"rot": (-2, 0, 0)}, "FOREARM.R": {"rot": (-2, 0, 0)}},
)
_INHALE_HEAD_LAG = _pose(HEAD={"rot": (2, 0, -1)})

IDLE_KEYS = {1: _EXHALE, 19: _INHALE, 22: {**_INHALE, **_INHALE_HEAD_LAG}}

# --- WALK (in place, no root motion): contact / passing, mirrored halves.
STRIDE = 0.095  # IK_FOOT local +Y = forward (the bone points toward -Y world = facing)
LIFT = 0.075     # >= 3 logical px so the step reads from the front (S/N) views too
ARM = 24
SWAY = 0.014     # hip shift toward the planted foot (COG local X = world X)


def _walk_contact(front: str, back: str, sign: int):
    return _pose(**{
        "COG": {"loc": (0.0, -0.016, 0.0)},
        "SPINE": {"rot": (4, 5 * sign, 0)},
        "HEAD": {"rot": (-3, -4 * sign, 0)},
        f"IK_FOOT.{front}": {"loc": (0.0, STRIDE, 0.0), "rot": (12, 0, 0)},       # heel strike, toe up
        f"IK_FOOT.{back}": {"loc": (0.0, -STRIDE, 0.012), "rot": (-18, 0, 0)},   # push-off, heel up
        f"UPPERARM.{front}": {"rot": (-ARM, 0, 4 if front == "L" else -4)},
        f"UPPERARM.{back}": {"rot": (ARM, 0, 4 if back == "L" else -4)},
        f"FOREARM.{front}": {"rot": (6, 0, 0)},
        f"FOREARM.{back}": {"rot": (-14, 0, 0)},
    })


def _walk_passing(plant: str, swing: str, sign: int):
    side = 1.0 if plant == "L" else -1.0  # .L = +X
    return _pose(**{
        "COG": {"loc": (SWAY * side, 0.012, 0.0), "rot": (0, 0, 0)},
        "SPINE": {"rot": (4, 0, -4 * side)},
        "HEAD": {"rot": (-3, 0, 3 * side)},
        f"IK_FOOT.{plant}": {"loc": (0.0, 0.0, 0.0)},
        f"IK_FOOT.{swing}": {"loc": (0.0, 0.0, LIFT), "rot": (-6, 0, 0)},
        f"UPPERARM.{plant}": {"rot": (0, 0, 3 if plant == "L" else -3)},
        f"UPPERARM.{swing}": {"rot": (0, 0, 3 if swing == "L" else -3)},
    })


WALK_KEYS = {
    1: _walk_contact("L", "R", 1),
    5: _walk_passing("L", "R", 1),
    9: _walk_contact("R", "L", -1),
    13: _walk_passing("R", "L", -1),
}

ACTION_KEYS = {"RIFTHOLLOW_IDLE": IDLE_KEYS, "RIFTHOLLOW_WALK": WALK_KEYS}

CHANNELS = ("location", "rotation_euler", "scale")


def _set(pb, ch):
    pb.location = ch.get("loc", (0, 0, 0))
    pb.rotation_euler = tuple(math.radians(a) for a in ch.get("rot", (0, 0, 0)))
    pb.scale = ch.get("scale", (1, 1, 1))


def _key_all(rig, frame: int, pose: dict, bones: set[str]) -> None:
    for name in bones:
        pb = rig.pose.bones[name]
        pb.rotation_mode = "XYZ"
        _set(pb, pose.get(name, {}))
        for c in CHANNELS:
            pb.keyframe_insert(c, frame=frame)


def build_action(rig, name: str, spec: dict) -> bpy.types.Action:
    keys = ACTION_KEYS[name]
    old = bpy.data.actions.get(name)
    if old:
        bpy.data.actions.remove(old)
    rig.animation_data_create()
    rig.animation_data.action = None
    bones = sorted({b for pose in keys.values() for b in pose})
    frames = sorted(keys)
    for f in frames:
        _key_all(rig, f, keys[f], bones)
    if spec.get("loop"):
        _key_all(rig, spec["frame_end"] + 1, keys[frames[0]], bones)  # seamless loop
    action = rig.animation_data.action
    action.name = name
    action.use_fake_user = True
    action.frame_range = (spec["frame_start"], spec["frame_end"])
    action.use_frame_range = True
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        _set(pb, {})
    return action


def build_all(rig) -> list[str]:
    char = json.loads((HERE / "character.json").read_text())
    names = []
    for spec in char["animations"].values():
        action = build_action(rig, spec["action"], spec)
        if spec["action"] == "RIFTHOLLOW_WALK":
            linearize(action, '"IK_FOOT.', index=1)  # planted foot: constant backward slide
        names.append(action.name)
    return names


def _fcurves(action):
    """F-curves of a (Blender 4.4+ layered or legacy) action."""
    if hasattr(action, "layers") and action.layers:
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    yield from bag.fcurves
    else:
        yield from action.fcurves


def linearize(action, data_path_contains: str, index: int | None = None) -> None:
    """Linear keys for constant-speed channels (e.g. planted feet sliding back in an in-place walk)."""
    for fc in _fcurves(action):
        if data_path_contains in fc.data_path and (index is None or fc.array_index == index):
            for kp in fc.keyframe_points:
                kp.interpolation = "LINEAR"
