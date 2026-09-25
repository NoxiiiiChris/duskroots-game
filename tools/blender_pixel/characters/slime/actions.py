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


def _squash(k: float) -> tuple[float, float, float]:
    """Volume-keeping squash (k < 1) / stretch (k > 1) of the height."""
    w = 1.0 / math.sqrt(k)
    return (w, k, w)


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

def _p(k: float = 1.0, lean: float = 0.0, top: float | None = None, spread: float = 0.0, front: float = 0.0,
       fixed_scale: tuple | None = None, top_k: float = 1.0) -> dict:
    """Compact slime pose: k = height squash/stretch about the ground (volume kept), lean = forward
    lean in degrees (BODY, TOP follows with `top`), spread = side lobes out (m), front = front lobe
    out (m, negative pulls back), fixed_scale = explicit COG scale (melt/puddle), top_k = cap squash."""
    pose = {"COG": {"scale": fixed_scale or _squash(k)}}
    if lean:
        pose["BODY"] = {"rot": (lean, 0, 0)}
        pose["TOP"] = {"rot": (lean if top is None else top, 0, 0)}
    if top_k != 1.0:
        pose.setdefault("TOP", {})["scale"] = _squash(top_k)
    if spread:
        for s in ("L", "R", "B"):
            pose[f"LOBE.{s}"] = {"loc": (0, spread, 0)}
    if front:
        pose["LOBE.F"] = {"loc": (0, front, 0)}
    return pose


def _fixed(pose: dict) -> dict:
    """Mark a pose as exempt from pose_style exaggeration (melt/puddle extremes)."""
    return {**pose, "_fixed": {}}


# --- IDLE: 6 held breathing poses (settle, rise, rise, tallest, fall, settle), 200 ms each.
IDLE_POSES = [
    _p(0.95, spread=0.006),
    _p(0.99),
    _p(1.03, top_k=1.02),
    _p(1.06, top_k=1.04),
    _p(1.01),
    _p(0.97, spread=0.004),
]

# --- WALK (hop, in place; the game lifts the sprite with height_px): 8 poses, 100 ms each.
WALK_POSES = [
    _p(0.95),                                   # 0 rest
    _p(0.78, lean=-4, spread=0.010),            # 1 crouch (anticipation)
    _p(1.22, lean=6, top=3),                    # 2 takeoff stretch
    _p(1.12, lean=4),                           # 3 rise
    _p(1.00),                                   # 4 apex, round
    _p(1.08, lean=-3),                          # 5 fall
    _p(0.75, spread=0.014, front=0.008),        # 6 landing squash
    _p(1.03),                                   # 7 recover
]

# --- ATTACK (leap strike, in place): 11 poses, 100 ms each. Events: takeoff 400 (pose 4),
# active 600-800 (poses 6-7), impact 700 (pose 7), recovery end 1100.
ATTACK_POSES = [
    _p(1.05),                                   # 0 notice
    _p(0.90, lean=-8),                          # 1 wind back
    _p(0.70, lean=-6, front=-0.010, spread=0.008),   # 2 crouch
    _p(0.65, lean=-4, spread=0.014),            # 3 coiled (held tension)
    _p(1.30, lean=10, top=6),                   # 4 takeoff
    _p(1.18, lean=12, top=8),                   # 5 flight
    _p(1.10, lean=14, top=12, front=0.012),     # 6 strike (active)
    _p(0.80, lean=8, top=6, front=0.016),       # 7 impact
    _p(0.70, spread=0.014),                     # 8 land
    _p(1.10),                                   # 9 recoil overshoot
    _p(0.97),                                   # 10 settle
]

# --- DEATH: 8 poses (100,100,200 x 6 ms): recoil, wobble, sag, melt into a puddle (held).
DEATH_POSES = [
    _p(1.15, lean=-8),                                          # 0 recoil
    _p(0.85, lean=6),                                            # 1 wobble
    _p(0.72, spread=0.010),                                      # 2 sag
    _p(0.58, spread=0.016),                                      # 3 sag deeper
    _fixed(_p(fixed_scale=(1.35, 0.45, 1.35), top_k=0.8)),        # 4 melt
    _fixed(_p(fixed_scale=(1.50, 0.30, 1.50), top_k=0.7)),        # 5 puddle
    _fixed(_p(fixed_scale=(1.58, 0.20, 1.58), top_k=0.6)),        # 6 puddle spreads
    _fixed(_p(fixed_scale=(1.62, 0.14, 1.62), top_k=0.6)),        # 7 thin puddle (hold)
]

# --- HURT: 3 poses, 100 ms each: squash back, overshoot forward, settle.
HURT_POSES = [
    _p(0.82, lean=-10, front=-0.008),
    _p(1.10, lean=8),
    _p(0.97),
]

# --- SPAWN: 5 poses (100,100,100,200,200 ms): puddle, pinched swell, stretch up, squash, rest.
SPAWN_POSES = [
    _fixed(_p(fixed_scale=(1.55, 0.22, 1.55), top_k=0.6)),
    {**_p(fixed_scale=(1.05, 0.70, 1.05)), "BASE": {"scale": (0.82, 1.0, 0.82)}, "_fixed": {}},
    _p(1.30, top_k=1.1),
    _p(0.82, spread=0.010),
    _p(1.00),
]


def _keys(poses: list[dict], spacing: int = 3) -> dict:
    return {1 + spacing * i: pose for i, pose in enumerate(poses)}


ACTION_KEYS = {
    "SLIME_RIG_STRESS": STRESS_KEYS,
    "SLIME_IDLE": _keys(IDLE_POSES),
    "SLIME_WALK": _keys(WALK_POSES),
    "SLIME_ATTACK": _keys(ATTACK_POSES),
    "SLIME_DEATH": _keys(DEATH_POSES),
    "SLIME_HURT": _keys(HURT_POSES),
    "SLIME_SPAWN": _keys(SPAWN_POSES),
}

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
