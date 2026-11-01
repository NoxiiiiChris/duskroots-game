"""Rifthollow Blender Actions (one action per animation, rendered for all 8 directions).

Key poses live here; export sampling (sample_frames, fps, loop) lives in
character.json "animations" so metadata has a single source. Authoring rate is
24 fps; loops repeat their first key one frame after frame_end.
"""
from __future__ import annotations

import importlib
import json
import math
import sys
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import actions_body  # noqa: E402
import actions_cast  # noqa: E402
import actions_climb  # noqa: E402
import actions_fly  # noqa: E402
import actions_life  # noqa: E402
import actions_moves  # noqa: E402
import actions_rift  # noqa: E402
import actions_sit  # noqa: E402
import gaits  # noqa: E402
import pose_kit  # noqa: E402

# Live MCP authoring re-runs build_master in one Blender session: pick up edits.
for _module in (pose_kit, actions_moves, actions_life, actions_sit, actions_body, actions_rift, actions_cast, actions_climb, actions_fly, gaits):
    importlib.reload(_module)
from pose_kit import DEFAULT_STYLE, IDLE_POSES, PELVIS, _arm, _feet, _limb, spaced_keys, stylize  # noqa: E402


# Pixel-art animation style (user 2026-09-25): every exported frame is its own
# key pose, keys are CONSTANT (stepped) and at least 2 timeline frames apart at
# 24 fps; exported clips play at 8-12 fps; limbs are pushed away from the body
# so the silhouette keeps negative space. Exaggeration comes from STYLE
# (character.json "pose_style"), applied to every pose by stylize().

IDLE_KEYS = spaced_keys(IDLE_POSES)

# --- JUMP (in place; player.gd moves the body). 12 calm key poses with small
# pose deltas; held phases (rise, apex, fall) are driven by the game's physics.
# Frame meaning lives in character.json "jump" -> "phases".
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
JUMP_KEYS = spaced_keys(JUMP_POSES)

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
FALL_KEYS = spaced_keys(FALL_POSES)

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
SPRINT_JUMP_KEYS = spaced_keys(SPRINT_JUMP_POSES)

# --- CLIMB (A4.5, rope ladder; in place, the game moves the body up/down;
# down plays the loop backwards, holding on the ladder shows one pose).
# The character faces the ladder: 4 stepped poses, per side reach then pull.
# The Rifthollow's head (centre 0.94 m, radius 0.34 m) is wider than its arm
# reach: a raised hand vanishes in the head silhouette. Readable grips are
# out sideways just below the head (hand about 0.44 m out, 0.70 m high).
def _climb(reach: str, hold: str, pull: bool):
    s = 1 if reach == "L" else -1
    if not pull:
        return {"COG": {"loc": (0.012 * s, 0.0, 0.0)}, "SPINE": {"rot": (8, 0, -4 * s)}, "HEAD": {"rot": (-14, 0, 0)},
                **_limb(reach, (10, 0, 85), (0, 0, 20)), **_limb(hold, (45, 0, 60), (30, 0, 20)),
                f"IK_FOOT.{reach}": {"loc": (0, 0.04, 0.11), "rot": (-8, 0, 0)},
                f"IK_FOOT.{hold}": {"loc": (0, 0.0, 0.0), "rot": (0, 0, 0)}}
    return {"COG": {"loc": (0.0, 0.035, 0.0)}, "SPINE": {"rot": (10, 0, 2 * s)}, "HEAD": {"rot": (-10, 0, 0)},
            **_limb(reach, (30, 0, 50), (40, 0, 0)), **_limb(hold, (20, 0, 30), (50, 0, 0)),
            f"IK_FOOT.{reach}": {"loc": (0, 0.03, 0.06), "rot": (-4, 0, 0)},
            f"IK_FOOT.{hold}": {"loc": (0, 0.01, 0.03), "rot": (4, 0, 0)}}


CLIMB_POSES = [_climb("L", "R", False), _climb("L", "R", True), _climb("R", "L", False), _climb("R", "L", True)]
CLIMB_KEYS = spaced_keys(CLIMB_POSES)

# --- CLIMB EXIT (top of the ladder): hands on the edge, knee up, standing.
CLIMB_EXIT_POSES = [
    # hands on the edge
    {"COG": {"loc": (0, 0.06, 0)}, "SPINE": {"rot": (30, 0, 0)}, "HEAD": {"rot": (-16, 0, 0)},
     **_limb("L", (80, 0, 40), (20, 0, 0)), **_limb("R", (80, 0, 40), (20, 0, 0)), **_feet(0.10, 0.03, 10, zr=0.06)},
    # pulling up: elbows bent, the body rises over the hands
    {"COG": {"loc": (0, 0.11, 0), "scale": (0.97, 1.04, 0.97)}, "SPINE": {"rot": (24, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
     **_limb("L", (40, 0, 30), (70, 0, 0)), **_limb("R", (40, 0, 30), (70, 0, 0)), **_feet(0.05, -0.02, 14, zr=0.03)},
    # knee on the edge
    {"COG": {"loc": (0, 0.02, 0)}, "SPINE": {"rot": (34, 0, 0)}, "HEAD": {"rot": (-12, 0, 0)},
     **_arm("L", 58, 40, 16), **_arm("R", 58, 40, 16),
     "IK_FOOT.L": {"loc": (0, 0.12, 0.16), "rot": (-6, 0, 0)}, "IK_FOOT.R": {"loc": (0, -0.03, 0.04), "rot": (6, 0, 0)}},
    # standing
    {"COG": {"loc": (0, -0.01, 0)}, "SPINE": {"rot": (4, 0, 0)}, **_arm("L", 10, 8, 6), **_arm("R", 10, 8, 6),
     "IK_FOOT.L": {"loc": (0, 0.08, 0.0)}, "IK_FOOT.R": {"loc": (0, -0.05, 0.0)}},
]
CLIMB_EXIT_KEYS = spaced_keys(CLIMB_EXIT_POSES)

# --- SLEEP (A4.5, bed). The ROOT bone lays the whole character down: the
# mattress top is BED_TOP over the floor, the lying body is centred on the
# anchor, head toward +Y (away from the facing), face up. No blanket (user
# 2026-09-28, pose review 1).
BED_TOP = 0.35
BACK = 0.18       # back surface behind the ROOT pivot
HALF = 0.62       # half the lying length


def _lying(chest: float, bob: float):
    return {"ROOT": {"loc": (0, -HALF, BED_TOP + BACK), "rot": (-90, 0, 0)},
            "COG": {"loc": (0, bob, 0)}, "CHEST": {"rot": (chest, 0, 0)}, "HEAD": {"rot": (-4, 0, 0)},
            **_arm("L", -6, 12, 6), **_arm("R", -6, 12, 6)}


SIT_Y = PELVIS - HALF - 0.02   # the sitting spot (hips over the lying hips)
EDGE_Y = -HALF + 0.04           # the foot edge of the mattress


def _sitting(lean: float, arm_swing: float, fore: float, back: float = 0.0, lift: float = 0.0):
    """Sitting up on the mattress, legs stretched out toward the foot end.
    `back` leans the upper body back from the hips (COG, negative = back) so
    the legs stay on the mattress; `lift` raises the hips a little."""
    return {"ROOT": {"loc": (0, SIT_Y, BED_TOP)},
            "COG": {"loc": (0, -PELVIS + 0.06 + lift, 0), "rot": (back, 0, 0)},
            "SPINE": {"rot": (lean, 0, 0)}, "HEAD": {"rot": (-lean * 0.4 - back * 0.3, 0, 0)},
            **_arm("L", arm_swing, fore, 14), **_arm("R", arm_swing, fore, 14),
            # Legs straight out along the mattress at hip height (the IK
            # targets sit at the ankle, whose rest height matches the lowered
            # hips; IK_FOOT local +Y is forward). Toes point up (user review 3:
            # flat feet seen end-on looked tiny).
            **_feet(0.0, 0.36, 80.0)}


def _edge_sit(lean: float, arm_swing: float, fore: float):
    """Sitting on the foot edge of the bed, lower legs down to the floor."""
    return {"ROOT": {"loc": (0, EDGE_Y, BED_TOP)}, "COG": {"loc": (0, -PELVIS + 0.06, 0)},
            "SPINE": {"rot": (lean, 0, 0)}, "HEAD": {"rot": (-lean * 0.4, 0, 0)},
            **_arm("L", arm_swing, fore, 18), **_arm("R", arm_swing, fore, 18),
            **_feet(-BED_TOP + 0.02, 0.14, 0.0)}


def _standing_at_foot(**extra):
    pose = {"ROOT": {"loc": (0, -HALF - 0.30, 0)}}
    pose.update(extra)
    return pose


# User 2026-09-28 (review 4): denser transitions, like the jump's pose density.
LIE_DOWN_POSES = [
    _edge_sit(14, 22, 30),                                   # sat down on the foot edge
    _sitting(18, 40, 30),                                    # on the mattress, hands on the knees
    _sitting(-4, -40, 12, back=-28, lift=0.02),              # leaning back on the arms
    _sitting(-6, -60, 20, back=-60, lift=0.05),              # half lying, propped on the elbows
    _lying(0, 0.0),                                          # lying
]
LIE_DOWN_KEYS = spaced_keys(LIE_DOWN_POSES)
SLEEP_POSES = [_lying(-3, 0.012), _lying(3, -0.004)]  # breathing in / out
SLEEP_KEYS = spaced_keys(SLEEP_POSES)
GET_UP_POSES = [
    _sitting(-6, -60, 20, back=-55, lift=0.05),              # rising onto the elbows
    _sitting(22, 45, 36),                                    # sitting up
    _edge_sit(20, 26, 30),                                   # legs off the bed, on the foot edge
    _standing_at_foot(COG={"loc": (0, -0.02, 0)}, SPINE={"rot": (6, 0, 0)},
                      **_arm("L", 6, 8, 6), **_arm("R", 6, 8, 6)),       # standing
    _standing_at_foot(COG={"loc": (0, 0.03, 0), "scale": (0.95, 1.07, 0.95)}, SPINE={"rot": (-6, 0, 0)},
                      HEAD={"rot": (8, 0, 0)}, **_limb("L", (0, 0, 80), (0, 0, 30)), **_limb("R", (0, 0, 80), (0, 0, 30))),  # stretch
]
GET_UP_KEYS = spaced_keys(GET_UP_POSES)

def _planned_keys() -> dict:
    """The planned locomotion (gaits.py: every clip in which the figure walks, sampled at its key-pose
    times), keyed as it is: the body's travel is measured on these poses."""
    specs = json.loads((HERE / "character.json").read_text())["animations"]
    keys = {}
    for name, clip in gaits.CLIPS.items():
        if len(specs.get(name, {}).get("frame_durations_ms", [])) != len(clip.times):
            raise ValueError(f"{name}: character.json is stale, run tools/blender_pixel/gait_specs.py rifthollow")
        keys[specs[name]["action"]] = {frame: {**gaits.pose_at(name, t), "_fixed": True}
                                       for frame, t in zip(specs[name]["sample_frames"], clip.times)}
    return keys


def travel(anim: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right], so the planted
    foot stays where it stands (creature_motion.py -> motion.json travel_m)."""
    return gaits.travel(anim)


_KEYED = {"RIFTHOLLOW_CLIMB": CLIMB_KEYS, "RIFTHOLLOW_CLIMB_EXIT": CLIMB_EXIT_KEYS,
               "RIFTHOLLOW_LIE_DOWN": LIE_DOWN_KEYS, "RIFTHOLLOW_SLEEP": SLEEP_KEYS, "RIFTHOLLOW_GET_UP": GET_UP_KEYS,
               "RIFTHOLLOW_IDLE": IDLE_KEYS, "RIFTHOLLOW_JUMP": JUMP_KEYS, "RIFTHOLLOW_FALL": FALL_KEYS,
               "RIFTHOLLOW_SPRINT_JUMP": SPRINT_JUMP_KEYS,
               **actions_moves.KEYS, **actions_life.KEYS, **actions_sit.KEYS, **actions_rift.KEYS,
               **actions_body.KEYS, **actions_cast.KEYS, **actions_climb.KEYS, **actions_fly.KEYS}
# The planned locomotion owns its actions; a keyed action of the same name would hide one.
_PLANNED = _planned_keys()
if set(_KEYED) & set(_PLANNED):
    raise ValueError(f"keyed and planned actions clash: {sorted(set(_KEYED) & set(_PLANNED))}")
ACTION_KEYS = {**_KEYED, **_PLANNED}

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


def build_action(rig, name: str, spec: dict, style: dict | None = None) -> bpy.types.Action:
    style = {**DEFAULT_STYLE, **(style or {})}
    keys = {f: stylize(p, style) for f, p in ACTION_KEYS[name].items()}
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
    # Stepped: every key snaps to the next (no wobbling in-between pixels).
    for fc in _fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "CONSTANT"
    action.use_fake_user = True
    action.frame_range = (spec["frame_start"], spec["frame_end"])
    action.use_frame_range = True
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        _set(pb, {})
    return action


def _check_legs(rig) -> None:
    """The leg measures the planned gaits rely on (pose_kit) against the rig as built."""
    bones = rig.data.bones
    measured = {"FOOT_OUT": bones["IK_FOOT.L"].head_local.x, "LEG": bones["THIGH.L"].length + bones["SHIN.L"].length,
                "HIP_OUT": bones["THIGH.L"].head_local.x, "HIP_UP": bones["THIGH.L"].head_local.z,
                "ANKLE_UP": bones["IK_FOOT.L"].head_local.z}
    off = {name: round(value, 4) for name, value in measured.items() if abs(value - getattr(pose_kit, name)) > 5e-4}
    if off:
        raise ValueError(f"pose_kit leg measures differ from the rig: {off}")


def build_all(rig, style: dict | None = None) -> list[str]:
    """style overrides every animation (comparison variants); otherwise each animation
    uses its own character.json "pose_style" (absent = neutral)."""
    _check_legs(rig)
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
