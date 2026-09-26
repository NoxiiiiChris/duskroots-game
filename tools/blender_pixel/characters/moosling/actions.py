"""Moosling Blender Actions (one action per animation, rendered for all 8 directions).

Key poses live here; export sampling (sample_frames, fps, loop, durations) lives in
character.json "animations". Binding style (user 2026-09-25/26): every exported frame
is its own key pose, keys are CONSTANT (stepped) and at least 2 timeline frames
apart at 24 fps; durations on the 10 fps grid. Exaggeration comes from the
per-animation "pose_style" (body, squash, stride), applied by stylize().

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Keep head + body forward pitch below ~8 deg: more hides the face mask under the moss cap
(25 deg sprite camera). Bone axes (build_master aligns rolls): COG/BODY/HEAD point up (local Y = up, local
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


def _p(k: float = 1.0, head: tuple = (0, 0, 0), moss: float = 0.0, moss_b: float | None = None,
       roll: float = 0.0, shift: float = 0.0, feet: dict | None = None, lean: float = 0.0,
       drop: float = 0.0, moss_back: float = 0.0, antler: float = 0.0, head_loc: tuple = (0, 0, 0)) -> dict:
    """Compact Moosling pose: k = height squash/stretch about the ground (volume kept),
    head = HEAD rot (deg), moss = sideways moss swing (deg, + = L out / R in),
    moss_b = back moss swing (deg, - = out), moss_back = every moss bone swings back (deg, - = back),
    roll = COG side roll (deg), shift = COG side shift (m), drop = COG down (m, + = lower),
    lean = BODY forward lean (deg), antler = antlers tip inward (deg, + = in),
    head_loc = HEAD offset (m, local: Y up, Z forward),
    feet = {"L": (forward m, up m), "R": ...} on IK_FOOT."""
    pose = {"COG": {"scale": _squash(k)}}
    if roll or shift or drop:
        pose["COG"]["rot"] = (0, 0, roll)
        pose["COG"]["loc"] = (shift, -drop, 0)
    if lean:
        pose["BODY"] = {"rot": (lean, 0, 0)}
    if any(head) or any(head_loc):
        pose["HEAD"] = {"rot": head, "loc": head_loc}
    if moss or moss_back:
        pose["MOSS.L"] = {"rot": (moss_back, 0, moss)}
        pose["MOSS.R"] = {"rot": (moss_back, 0, moss)}
    if moss_b or moss_back:
        pose["MOSS.B"] = {"rot": ((moss_b or 0.0) + moss_back, 0, 0)}
    if antler:
        pose["ANTLER.L"] = {"rot": (0, 0, antler)}
        pose["ANTLER.R"] = {"rot": (0, 0, -antler)}
    for side, (fwd, up) in (feet or {}).items():
        pose[f"IK_FOOT.{side}"] = {"loc": (0, fwd, up)}
    return pose


# --- IDLE (user 2026-09-26): 6 held poses x 300 ms = 1.8 s; breathing (COG squash about the
# ground, the head nods after) and the moss skirt swinging out/in one pose behind the breath.
# Moss "out" = L +, R - (rot Z), back moss - (rot X); breathing in pulls the moss in.
IDLE_POSES = [
    _p(0.975, head=(1.5, 0, 0), moss=0, moss_b=0),        # settle (exhaled)
    _p(0.99, head=(1.0, 0, 0), moss=0, moss_b=0),         # rise
    _p(1.01, head=(0, 0, 0), moss=-2, moss_b=2),          # rise, moss starts in
    _p(1.025, head=(-1.0, 0, 0), moss=-4, moss_b=4),      # full breath
    _p(1.01, head=(-0.5, 0, 0), moss=-2, moss_b=2),       # fall, moss follows
    _p(0.99, head=(1.0, 0, 0), moss=2, moss_b=-2),        # settle, moss swings out past rest
]
IDLE_KEYS = {1 + 3 * i: pose for i, pose in enumerate(IDLE_POSES)}


# --- WALK (user 2026-09-26): waddle, 8 poses x 100 ms, in place (the game moves the body).
# Stance foot slides back A/2 per pose (planted in the game when the playback speed matches
# ground_cycle_m); swing foot lifts. The body rolls over the stance foot, the head counters
# half, the moss lags one pose behind the roll. Little vertical bob (no bounce).
A = 0.05                        # foot travel amplitude (m, master scale): +A forward .. -A back
LIFT = (0.02, 0.035, 0.02)      # swing foot height over the three swing poses (m)
ROLL = 5.0                      # body roll (deg) at mid-stance
_L_STANCE = [A, A / 2, 0.0, -A / 2, -A]
_SWING = [(-A / 2, LIFT[0]), (0.0, LIFT[1]), (A / 2, LIFT[2])]
_L_FEET = [(y, 0.0) for y in _L_STANCE] + _SWING          # 8 poses, L contact at pose 0
_R_FEET = _L_FEET[4:] + _L_FEET[:4]                       # R contact at pose 4
_ROLL = [0.0, -ROLL, -1.2 * ROLL, -0.6 * ROLL, 0.0, ROLL, 1.2 * ROLL, 0.6 * ROLL]  # - = over L (+X)
_BOB = [0.99, 0.975, 1.0, 1.012, 0.99, 0.975, 1.0, 1.012]  # contact, down, passing, up (per foot)
WALK_POSES = [
    _p(_BOB[i], head=(0, 0, -0.5 * _ROLL[i]), moss=-1.2 * _ROLL[i - 1], moss_b=0,
       roll=_ROLL[i], shift=0.0, feet={"L": _L_FEET[i], "R": _R_FEET[i]})
    for i in range(8)
]
WALK_KEYS = {1 + 2 * i: pose for i, pose in enumerate(WALK_POSES)}


# --- TAME (user 2026-09-26): Freudensprung, one-shot, 7 poses ~1.0 s, in place; the game lifts
# the sprite (character.json game.height_px). Crouch, takeoff, rise (feet tucked, moss lags
# down), apex (moss floats out), landing squash, antler wiggle, settle.
_TUCK = {"L": (0.0, 0.045), "R": (0.0, 0.045)}
TAME_POSES = [
    _p(0.93, head=(2, 0, 0), moss=2, moss_b=-2, drop=0.025),                       # crouch
    _p(1.06, head=(-4, 0, 0), moss=-4, moss_b=4, feet={"L": (0, 0.01), "R": (0, 0.01)}),  # takeoff
    _p(1.04, head=(-6, 0, 0), moss=-6, moss_b=6, feet=_TUCK),                      # rise
    _p(1.0, head=(-8, 0, 0), moss=6, moss_b=-6, feet=_TUCK, antler=-6),           # apex, joy
    _p(0.92, head=(2, 0, 0), moss=8, moss_b=-8, drop=0.02),                        # landing squash
    _p(1.02, head=(0, 0, 10), moss=-3, moss_b=3, antler=8),                        # antler wiggle
    _p(0.99, head=(0, 0, -5), moss=2, moss_b=-2, antler=-3),                       # settle
]
TAME_KEYS = {1 + 2 * i: pose for i, pose in enumerate(TAME_POSES)}


# --- FLEE (user 2026-09-26): crouched hasty run, 6 poses x 100 ms, in place. Low stance (COG
# drop), body leans forward, head tucked, the moss skirt blows back. Stance foot slides back
# 2*AF per half cycle; lighter roll than the walk, small lift.
AF = 0.06
_F_STANCE = [AF, AF / 3, -AF / 3]
_F_L = [(y, 0.0) for y in _F_STANCE] + [(-AF, 0.012), (-AF / 3, 0.03), (AF / 3, 0.02)]
_F_R = _F_L[3:] + _F_L[:3]
_F_ROLL = [0.0, -3.0, -2.0, 0.0, 3.0, 2.0]
_F_BOB = [0.97, 0.955, 0.975, 0.97, 0.955, 0.975]
FLEE_POSES = [
    _p(_F_BOB[i], head=(3, 0, -0.5 * _F_ROLL[i]), moss=-_F_ROLL[i - 1], moss_back=-10 - 3 * (i % 3 == 1),
       roll=_F_ROLL[i], drop=0.02, lean=5, feet={"L": _F_L[i], "R": _F_R[i]})
    for i in range(6)
]
FLEE_KEYS = {1 + 2 * i: pose for i, pose in enumerate(FLEE_POSES)}


# --- CURIOUS (user 2026-09-26): head-tilt loop, 8 poses x 200 ms = 1.6 s: look, tilt one way,
# hold, back, tilt the other way, hold, lean in and sniff twice. Moss follows the tilt lightly.
CURIOUS_POSES = [
    _p(1.0),                                                        # look
    _p(1.0, head=(2, 0, 12), moss=-2),                              # tilt
    _p(1.01, head=(4, 0, 15), moss=-3, antler=2),                   # hold
    _p(1.0, head=(0, 0, 2), moss=0),                                # back
    _p(1.0, head=(2, 0, -12), moss=2),                              # tilt other way
    _p(1.01, head=(4, 0, -15), moss=3, antler=2),                   # hold
    _p(0.99, head_loc=(0, -0.005, 0.03), moss_b=3),                 # lean in, sniff
    _p(1.0, head_loc=(0, 0.0, 0.02), moss_b=2),                     # sniff
]
CURIOUS_KEYS = {1 + 2 * i: pose for i, pose in enumerate(CURIOUS_POSES)}

ACTION_KEYS = {
    "MOOSLING_RIG_STRESS": STRESS_KEYS,
    "MOOSLING_IDLE": IDLE_KEYS,
    "MOOSLING_WALK": WALK_KEYS,
    "MOOSLING_TAME": TAME_KEYS,
    "MOOSLING_FLEE": FLEE_KEYS,
    "MOOSLING_CURIOUS": CURIOUS_KEYS,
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
