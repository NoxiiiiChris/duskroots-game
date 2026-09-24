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

# --- RUN (in place): lean, bent arms, flight phase; mirrored halves. Game contract:
# 8 frames x 70 ms loop (player.gd plays run clips scaled to ground speed).
R_STRIDE = 0.13
R_LIFT = 0.13
R_ARM = 42


def _arm(side: str, swing: float, bend: float, out: float = 4.0):
    return {f"UPPERARM.{side}": {"rot": (swing, 0, out if side == "L" else -out)},
            f"FOREARM.{side}": {"rot": (bend, 0, 0)}}


def _run_phase(a: str, b: str, phase: int):
    """a = leg that lands at phase 0; b = the other one. Arms swing opposite to the legs."""
    sign = 1 if a == "L" else -1
    cog = {0: (0.0, -0.030, 0.0), 1: (0.0, -0.040, 0.0), 2: (0.0, 0.000, 0.0), 3: (0.0, 0.022, 0.0)}[phase]
    feet = {
        0: ({"loc": (0, R_STRIDE, 0.0), "rot": (10, 0, 0)}, {"loc": (0, -R_STRIDE, 0.035), "rot": (-30, 0, 0)}),
        1: ({"loc": (0, 0.045, 0.0)}, {"loc": (0, -0.07, 0.085), "rot": (-20, 0, 0)}),
        2: ({"loc": (0, -0.035, 0.0), "rot": (-8, 0, 0)}, {"loc": (0, 0.02, R_LIFT), "rot": (-10, 0, 0)}),
        3: ({"loc": (0, -0.105, 0.03), "rot": (-32, 0, 0)}, {"loc": (0, 0.105, 0.05), "rot": (8, 0, 0)}),
    }[phase]
    swing = {0: 1.0, 1: 0.55, 2: 0.0, 3: -0.6}[phase]
    pose = {
        "COG": {"loc": cog},
        "SPINE": {"rot": (12, 6 * sign * swing, 0)},
        "CHEST": {"rot": (4, 0, 0)},
        "HEAD": {"rot": (-9, -5 * sign * swing, 0)},
        f"IK_FOOT.{a}": feet[0],
        f"IK_FOOT.{b}": feet[1],
    }
    pose.update(_arm(a, -R_ARM * swing, 70))  # arm on the landing-leg side swings back
    pose.update(_arm(b, R_ARM * swing, 80))
    return pose


RUN_KEYS = {1 + 2 * i: _run_phase("L", "R", i) for i in range(4)}
RUN_KEYS.update({9 + 2 * i: _run_phase("R", "L", i) for i in range(4)})

# --- JUMP (in place; player.gd moves the body). 12 calm key poses with small
# pose deltas; held phases (rise, apex, fall) are driven by the game's physics.
# Frame meaning lives in character.json "jump" -> "phases".
def _feet(z, y=0.0, rot=0.0, zr=None, yr=None, rotr=None):
    return {"IK_FOOT.L": {"loc": (0, y, z), "rot": (rot, 0, 0)},
            "IK_FOOT.R": {"loc": (0, y if yr is None else yr, z if zr is None else zr),
                          "rot": (rot if rotr is None else rotr, 0, 0)}}


JUMP_POSES = [
    # 0 anticipation: small dip, arms start back
    {"COG": {"loc": (0, -0.03, 0)}, "SPINE": {"rot": (6, 0, 0)}, "HEAD": {"rot": (-4, 0, 0)},
     **_arm("L", -18, 15, 6), **_arm("R", -18, 15, 6)},
    # 1 crouch: squash (1-2 px), arms back
    {"COG": {"loc": (0, -0.07, 0), "scale": (1.04, 0.95, 1.04)}, "SPINE": {"rot": (14, 0, 0)},
     "HEAD": {"rot": (-8, 0, 0)}, **_arm("L", -38, 22, 8), **_arm("R", -38, 22, 8)},
    # 2 push: body rising, heels up, arms swinging through
    {"COG": {"loc": (0, -0.02, 0)}, "SPINE": {"rot": (6, 0, 0)}, **_feet(0.008, rot=-18),
     **_arm("L", 10, 20, 10), **_arm("R", 10, 20, 10)},
    # 3 launch: stretch (1-2 px), toes leave the ground, arms forward-up
    {"COG": {"loc": (0, 0.02, 0), "scale": (0.97, 1.05, 0.97)}, "HEAD": {"rot": (3, 0, 0)},
     **_feet(0.04, rot=-26), **_arm("L", 45, 12, 22), **_arm("R", 45, 12, 22)},
    # 4 lift: stretch relaxes, knees start to come up
    {"COG": {"loc": (0, 0.01, 0), "scale": (0.99, 1.02, 0.99)}, "SPINE": {"rot": (3, 0, 0)},
     **_feet(0.08, 0.01, -18, zr=0.07), **_arm("L", 55, 25, 30), **_arm("R", 55, 25, 30)},
    # 5 rise (held while going up): compact tuck
    {"SPINE": {"rot": (6, 0, 0)}, **_feet(0.12, 0.03, -10, zr=0.105, yr=0.01),
     **_arm("L", 50, 38, 36), **_arm("R", 50, 38, 36)},
    # 6 apex (held around the top): hang, tuck opens slightly, arms float out
    {"SPINE": {"rot": (4, 0, 0)}, "HEAD": {"rot": (2, 0, 0)}, **_feet(0.10, 0.025, -4, zr=0.09, yr=0.01),
     **_arm("L", 35, 30, 46), **_arm("R", 35, 30, 46)},
    # 7 fall entry: legs begin to reach down
    {"SPINE": {"rot": (2, 0, 0)}, **_feet(0.07, 0.02, 4, zr=0.06),
     **_arm("L", 25, 22, 52), **_arm("R", 25, 22, 52)},
    # 8 fall (held until touch-down): legs extended, arms up-out for balance
    {"HEAD": {"rot": (-3, 0, 0)}, **_feet(0.035, 0.015, 8, zr=0.03),
     **_arm("L", 20, 18, 58), **_arm("R", 20, 18, 58)},
    # 9 impact: squash (1-2 px), knees bend
    {"COG": {"loc": (0, -0.06, 0), "scale": (1.05, 0.94, 1.05)}, "SPINE": {"rot": (12, 0, 0)},
     "HEAD": {"rot": (-6, 0, 0)}, **_arm("L", 25, 28, 30), **_arm("R", 25, 28, 30)},
    # 10 absorb: settling up, arms coming down
    {"COG": {"loc": (0, -0.04, 0), "scale": (1.02, 0.98, 1.02)}, "SPINE": {"rot": (8, 0, 0)},
     "HEAD": {"rot": (-3, 0, 0)}, **_arm("L", 12, 18, 16), **_arm("R", 12, 18, 16)},
    # 11 recovery: back towards idle
    {"COG": {"loc": (0, -0.012, 0)}, "SPINE": {"rot": (3, 0, 0)}, **_arm("L", 3, 6, 3), **_arm("R", 3, 6, 3)},
]
JUMP_KEYS = {1 + 3 * i: pose for i, pose in enumerate(JUMP_POSES)}

ACTION_KEYS = {"RIFTHOLLOW_IDLE": IDLE_KEYS, "RIFTHOLLOW_WALK": WALK_KEYS,
               "RIFTHOLLOW_RUN": RUN_KEYS, "RIFTHOLLOW_JUMP": JUMP_KEYS}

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
        if spec["action"] in ("RIFTHOLLOW_WALK", "RIFTHOLLOW_RUN"):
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
