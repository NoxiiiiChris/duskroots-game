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


# Pixel-art timing (user 2026-09-24: "too fluid"): few, clearly different key
# poses that are HELD, no soft in-betweens. Squash/stretch 2-3 px so the pose
# change reads as a deliberate step, like hand-keyed sprite jumps.
JUMP_POSES = [
    # 0 anticipation (ground)
    {"COG": {"loc": (0, -0.035, 0)}, "SPINE": {"rot": (8, 0, 0)}, "HEAD": {"rot": (-5, 0, 0)},
     **_arm("L", -22, 18, 6), **_arm("R", -22, 18, 6)},
    # 1 crouch (ground): clear squash, arms back
    {"COG": {"loc": (0, -0.09, 0), "scale": (1.07, 0.91, 1.07)}, "SPINE": {"rot": (16, 0, 0)},
     "HEAD": {"rot": (-9, 0, 0)}, **_arm("L", -45, 25, 8), **_arm("R", -45, 25, 8)},
    # 2 launch: clear stretch, toes pointed, arms up-out
    {"COG": {"loc": (0, 0.03, 0), "scale": (0.93, 1.10, 0.93)}, "HEAD": {"rot": (4, 0, 0)},
     **_feet(0.05, rot=-30), **_arm("L", 60, 10, 34), **_arm("R", 60, 10, 34)},
    # 3 rise (held while going up): compact tuck
    {"SPINE": {"rot": (6, 0, 0)}, **_feet(0.12, 0.03, -10, zr=0.105, yr=0.01),
     **_arm("L", 48, 38, 38), **_arm("R", 48, 38, 38)},
    # 4 apex (held around the top): hang, arms float out
    {"SPINE": {"rot": (3, 0, 0)}, "HEAD": {"rot": (2, 0, 0)}, **_feet(0.09, 0.02, -2, zr=0.08, yr=0.01),
     **_arm("L", 30, 28, 50), **_arm("R", 30, 28, 50)},
    # 5 fall (held until touch-down): legs extended, arms up-out
    {"HEAD": {"rot": (-3, 0, 0)}, **_feet(0.035, 0.015, 8, zr=0.03),
     **_arm("L", 20, 18, 60), **_arm("R", 20, 18, 60)},
    # 6 impact: clear squash
    {"COG": {"loc": (0, -0.08, 0), "scale": (1.08, 0.90, 1.08)}, "SPINE": {"rot": (14, 0, 0)},
     "HEAD": {"rot": (-7, 0, 0)}, **_arm("L", 28, 30, 30), **_arm("R", 28, 30, 30)},
    # 7 settle
    {"COG": {"loc": (0, -0.035, 0), "scale": (1.03, 0.97, 1.03)}, "SPINE": {"rot": (7, 0, 0)},
     **_arm("L", 10, 16, 14), **_arm("R", 10, 16, 14)},
    # 8 recovery
    {"COG": {"loc": (0, -0.01, 0)}, "SPINE": {"rot": (2, 0, 0)}, **_arm("L", 2, 6, 3), **_arm("R", 2, 6, 3)},
]
JUMP_KEYS = {1 + 3 * i: pose for i, pose in enumerate(JUMP_POSES)}

# --- FALL (walking off an edge): subtle; landing strength chosen by drop height.
FALL_POSES = [
    # 0 enter: small startle, legs leave the ground, arms rise a little
    {"HEAD": {"rot": (4, 0, 0)}, **_feet(0.03, 0.01, 4, zr=0.02), **_arm("L", 12, 14, 26), **_arm("R", 12, 14, 26)},
    # 1 fall (held): legs dangling, arms up-out
    {"HEAD": {"rot": (-2, 0, 0)}, **_feet(0.04, 0.015, 8, zr=0.035), **_arm("L", 18, 18, 48), **_arm("R", 18, 18, 48)},
    # 2 light landing: small squash
    {"COG": {"loc": (0, -0.04, 0), "scale": (1.04, 0.95, 1.04)}, "SPINE": {"rot": (8, 0, 0)},
     **_arm("L", 14, 20, 18), **_arm("R", 14, 20, 18)},
    # 3 light settle
    {"COG": {"loc": (0, -0.012, 0)}, "SPINE": {"rot": (3, 0, 0)}, **_arm("L", 4, 8, 6), **_arm("R", 4, 8, 6)},
    # 4 heavy landing: deep squash, arms forward-down for balance
    {"COG": {"loc": (0, -0.10, 0), "scale": (1.09, 0.89, 1.09)}, "SPINE": {"rot": (18, 0, 0)},
     "HEAD": {"rot": (-8, 0, 0)}, **_arm("L", 32, 32, 30), **_arm("R", 32, 32, 30)},
    # 5 heavy recovery: pushing back up
    {"COG": {"loc": (0, -0.045, 0), "scale": (1.03, 0.97, 1.03)}, "SPINE": {"rot": (9, 0, 0)},
     **_arm("L", 12, 18, 14), **_arm("R", 12, 18, 14)},
]
FALL_KEYS = {1 + 3 * i: pose for i, pose in enumerate(FALL_POSES)}

# --- SPRINT JUMP (from a sprint): running leap, no ground crouch (keeps momentum).
# Same held-pose pixel timing; stride split instead of a tuck.
def _leap(front_z, front_y, back_z, back_y, front_rot=0.0, back_rot=0.0):
    return {"IK_FOOT.L": {"loc": (0, front_y, front_z), "rot": (front_rot, 0, 0)},
            "IK_FOOT.R": {"loc": (0, back_y, back_z), "rot": (back_rot, 0, 0)}}


SPRINT_JUMP_POSES = [
    # 0 push-off: lean, back leg extended, arms counter-swing
    {"COG": {"loc": (0, -0.02, 0)}, "SPINE": {"rot": (16, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
     **_leap(0.0, 0.06, 0.03, -0.12, 0, -34), **_arm("L", -40, 70), **_arm("R", 38, 80)},
    # 1 launch: stretch, front knee drives up
    {"COG": {"loc": (0, 0.03, 0), "scale": (0.94, 1.08, 0.94)}, "SPINE": {"rot": (12, 0, 0)}, "HEAD": {"rot": (-8, 0, 0)},
     **_leap(0.10, 0.08, 0.05, -0.13, -8, -30), **_arm("L", -30, 60, 10), **_arm("R", 50, 70, 10)},
    # 2 rise (held): stride split
    {"SPINE": {"rot": (10, 0, 0)}, "HEAD": {"rot": (-6, 0, 0)},
     **_leap(0.12, 0.11, 0.09, -0.12, -6, -20), **_arm("L", -24, 50, 20), **_arm("R", 44, 60, 20)},
    # 3 apex (held): legs gather slightly, arms float
    {"SPINE": {"rot": (8, 0, 0)}, "HEAD": {"rot": (-4, 0, 0)},
     **_leap(0.11, 0.08, 0.10, -0.07, -2, -10), **_arm("L", -10, 40, 32), **_arm("R", 30, 45, 32)},
    # 4 fall (held): front leg reaches for the ground
    {"SPINE": {"rot": (8, 0, 0)}, "HEAD": {"rot": (-5, 0, 0)},
     **_leap(0.04, 0.12, 0.08, -0.06, 10, -12), **_arm("L", 10, 40, 30), **_arm("R", 10, 45, 30)},
    # 5 impact: front foot lands, small squash
    {"COG": {"loc": (0, -0.05, 0), "scale": (1.05, 0.94, 1.05)}, "SPINE": {"rot": (14, 0, 0)}, "HEAD": {"rot": (-8, 0, 0)},
     **_leap(0.0, 0.08, 0.05, -0.08, 6, -24), **_arm("L", 20, 60), **_arm("R", -20, 70)},
    # 6 recover into the run (run contact pose)
    {"COG": {"loc": (0, -0.025, 0)}, "SPINE": {"rot": (12, 0, 0)}, "HEAD": {"rot": (-9, 0, 0)},
     **_leap(0.0, 0.10, 0.04, -0.10, 8, -28), **_arm("L", 30, 70), **_arm("R", -34, 80)},
]
SPRINT_JUMP_KEYS = {1 + 3 * i: pose for i, pose in enumerate(SPRINT_JUMP_POSES)}

ACTION_KEYS = {"RIFTHOLLOW_IDLE": IDLE_KEYS, "RIFTHOLLOW_WALK": WALK_KEYS,
               "RIFTHOLLOW_RUN": RUN_KEYS, "RIFTHOLLOW_JUMP": JUMP_KEYS, "RIFTHOLLOW_FALL": FALL_KEYS,
               "RIFTHOLLOW_SPRINT_JUMP": SPRINT_JUMP_KEYS}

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
