"""Erzknacker Blender Actions (keying in tools/blender_pixel/creature_actions.py).

The standing clips, the attacks, hurt and death are keyed pose by pose (below). Every clip in which the beetle
moves (the gaits with their starts, stops, curves and changes, the turns on the spot) is planned in gaits.py
as a function of time and sampled at the 100 ms beat (locomotion quality rule, user 2026-10-01/02); those
poses are keyed as they are (no pose_style: the body's travel is measured on them).
Pose parts, bone axes and the stance every clip stands on: poses.py.
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

# its own helpers, loaded fresh from this folder (another character's poses may be cached in a live session)
poses, gaits = ca.local_modules(HERE, ["poses", "gaits"])
_p = poses.p
TRIPOD_A = ("F.L", "M.R", "H.L")
LEGS = tuple(f"{key}{side}" for key in "FMH" for side in (".L", ".R"))


def _raw_feet(offsets: dict[str, tuple]) -> dict:
    """Foot controls moved from the rig's rest pose: {leg: (forward, up) or (inward, forward, up)}."""
    pose = {}
    for leg, value in offsets.items():
        inward, fwd, up = value if len(value) == 3 else (0.0, *value)
        pose[f"IK_LEG_{leg}"] = {"loc": (inward if leg.endswith(".L") else -inward, fwd, up)}
    return pose


def _pair(bone: str, lift: float, out: float) -> dict:
    """A mirrored pair: both tips lifted by `lift` and swung outward by `out` degrees."""
    return {bone + ".L": {"rot": (lift, 0, out)}, bone + ".R": {"rot": (lift, 0, -out)}}


# --- RIG STRESS (rig gate only, never exported to the game)
STRESS_POSES = [
    {},                                                                                     # rest
    _raw_feet({leg: (0.2, 0.09) for leg in TRIPOD_A}),                                      # tripod step
    {"COG": {"loc": (0, -0.06, 0)}},                                                        # crouch (feet planted)
    {"COG": {"rot": (-8, 0, 0)}, "THORAX": {"rot": (12, 0, 0)}, "HEAD": {"rot": (10, 0, 0)},     # threaten
     **_pair("MANDIBLE", 8, 26), **_pair("MANDIBLE_TIP", 0, 14), **_pair("ANTENNA", 20, 12),
     **_raw_feet({"F.L": (0.08, 0.16), "F.R": (0.08, 0.16)})},
    {"ELYTRON.L": {"rot": (20, 9, 0)}, "ELYTRON.R": {"rot": (20, -9, 0)}, "ABDOMEN": {"rot": (-6, 0, 0)}},  # cases
    {"COG": {"loc": (0, -0.06, 0), "rot": (3, 0, 0)}, "HEAD": {"loc": (0, -0.15, 0), "rot": (-10, 0, 0)},  # head in
     "THORAX": {"rot": (-4, 0, 0)}, **_pair("MANDIBLE", -8, -4), **_pair("MANDIBLE_TIP", 0, -7),
     **_pair("ANTENNA", -10, -40), **_raw_feet({leg: (0.1, 0.0, 0.0) for leg in LEGS})},
    {"COG": {"rot": (7, 0, 0)}, "HEAD": {"loc": (0, 0.05, 0), "rot": (-8, 0, 0)},                   # bite, shut
     **_pair("MANDIBLE", -4, -4), **_pair("MANDIBLE_TIP", 0, -7)},
    {"HEAD": {"rot": (6, 0, 14)}, "THORAX": {"rot": (0, 0, 6)}, "ABDOMEN": {"rot": (0, 0, 8)},       # feelers
     "ANTENNA.L": {"rot": (28, 0, 20)}, "ANTENNA.R": {"rot": (-12, 0, 16)}},
    {"COG": {"loc": (0, -0.05, 0), "rot": (0, 0, 10)}, **_pair("MANDIBLE", -6, 10),                    # curled
     **_raw_feet({leg: (0.22, 0.0, 0.1) for leg in LEGS})},
    {"COG": {"rot": (-10, 0, 5)}, "THORAX": {"rot": (9, 0, 10)}, "BODY": {"rot": (0, 0, -8)},          # recoil
     "HEAD": {"rot": (6, 0, -8)}, **_pair("MANDIBLE", 6, 18)},
]

FRONT = ("FL", "FR")
ALL = poses.LIMBS
SHUT = dict(mand=poses.MANDIBLES_SHUT[0], curl=poses.MANDIBLES_SHUT[1])


def _front(inward: float, forward: float, up: float) -> dict:
    """Both front feet moved alike."""
    return {limb: (inward, forward, up) for limb in FRONT}


# --- IDLE: 6 poses x 200 ms = 1.2 s. A slow heavy breath: the shell rises and settles, the wing cases tick
# up, the mandibles ease open and shut, the feelers feel one after the other.
IDLE_POSES = [
    _p(drop=0.012, curl=2, feelers=(4, 2)),
    _p(mand=2, feeler_l=(10, 4), feeler_r=(2, -2)),
    _p(drop=-0.014, mand=5, curl=-3, elytra=2.5, head=(2, 0, 2), feeler_l=(16, 8), feeler_r=(-4, -4)),
    _p(drop=-0.014, mand=3, elytra=2.5, head=(2, 0, -1), feeler_l=(6, 2), feeler_r=(12, -8)),
    _p(mand=-1, curl=4, head=(0, 0, -2), feeler_l=(-2, 0), feeler_r=(16, -10)),
    _p(drop=0.012, curl=2, feelers=(2, 0)),
]

# --- IDLE_SCENT: 8 poses (1.4 s, one shot). It scents: the front rises a little, the head swings to both
# sides, the feelers reach up in turn, the mandibles ease open.
IDLE_SCENT_POSES = [
    _p(drop=0.01, head=(3, 0, 0), feelers=(8, 4)),
    _p(drop=-0.01, lean=-3, thorax=(5, 0, 0), head=(8, 0, 6), mand=6, feeler_l=(30, 14), feeler_r=(14, -6)),
    _p(drop=-0.014, lean=-4, thorax=(6, 0, 4), head=(10, 0, 14), mand=4, feeler_l=(38, 20), feeler_r=(6, -2),
       abdomen=(-2, 0, -3)),
    _p(drop=-0.014, lean=-4, thorax=(6, 0, 0), head=(11, 0, 2), mand=8, curl=-4, feeler_l=(18, 6), feeler_r=(30, -12)),
    _p(drop=-0.014, lean=-4, thorax=(6, 0, -4), head=(10, 0, -14), mand=4, feeler_l=(6, 2), feeler_r=(38, -20),
       abdomen=(-2, 0, 3)),
    _p(drop=-0.012, lean=-3, thorax=(5, 0, -3), head=(9, 0, -10), mand=8, curl=-4, feeler_l=(22, 10),
       feeler_r=(24, -14)),
    _p(thorax=(2, 0, 0), head=(3, 0, -3), mand=3, feelers=(10, 4)),
    _p(drop=0.008, mand=1, feelers=(3, 1)),
]

# --- IDLE_WHET: 8 poses (1.4 s, one shot). It whets its mandibles: the head goes down, the hooks grind
# shut and spring open three times, each grind a little to one side.
IDLE_WHET_POSES = [
    _p(drop=0.012, lean=3, head=(-5, 0, 0), mand=4),
    _p(drop=0.02, lean=5, head=(-9, 0, 3), mand=14, curl=-6, feelers=(-6, 10)),
    _p(drop=0.02, lean=5, head=(-10, 0, 3), tip_lift=-3, feelers=(-8, 12), abdomen=(2, 0, 0), **SHUT),
    _p(drop=0.02, lean=5, head=(-9, 0, -2), mand=10, curl=-4, feelers=(-6, 10)),
    _p(drop=0.02, lean=5, head=(-10, 0, -3), tip_lift=-3, feelers=(-8, 12), abdomen=(2, 0, 0), **SHUT),
    _p(drop=0.02, lean=5, head=(-9, 0, 0), mand=16, curl=-8, feelers=(-4, 8)),
    _p(drop=0.02, lean=4, head=(-8, 0, 0), feelers=(-6, 10), **SHUT),
    _p(drop=0.008, lean=1, head=(-2, 0, 0), mand=2, feelers=(2, 2)),
]

# --- FEED: 6 poses (1.0 s, loop). It eats from its vein: reaches in with the mandibles wide, clamps (sparks),
# wrenches the ore to both sides, tears back (sparks) and chews.
FEED_POSES = [
    _p(drop=0.02, lean=5, shift=0.03, head=(-5, 0, 0), mand=18, curl=-6, feelers=(-10, 14)),
    _p(drop=0.03, lean=6, shift=0.05, head=(-6, 0, 0), pull=-0.03, feelers=(-14, 18), **SHUT),
    _p(drop=0.03, lean=6, shift=0.05, thorax=(0, 0, 3), head=(-6, 0, 9), pull=-0.03, feelers=(-12, 16),
       abdomen=(2, 0, -3), **SHUT),
    _p(drop=0.03, lean=6, shift=0.05, thorax=(0, 0, -3), head=(-6, 0, -9), pull=-0.03, feelers=(-12, 16),
       abdomen=(2, 0, 3), **SHUT),
    _p(drop=0.015, lean=3, shift=-0.01, thorax=(3, 0, 0), head=(4, 0, 0), mand=2, curl=4, feelers=(6, 8), elytra=3),
    _p(drop=0.02, lean=4, head=(-2, 0, 0), mand=8, curl=-2, feelers=(0, 10)),
]

# --- THREATEN: 4 poses (0.9 s, one shot). It gathers, rears its front with the mandibles wide, clacks them
# shut and holds them wide again.
THREATEN_POSES = [
    _p(drop=0.03, lean=3, head=(-4, 0, 0), mand=-2, feelers=(-8, 6)),
    _p(drop=-0.02, lean=-9, thorax=(10, 0, 0), head=(4, 0, 0), mand=30, mand_lift=6, curl=-14, feelers=(26, 16),
       elytra=8, feet=_front(0.02, 0.05, 0.14), foot_tips={limb: -24 for limb in FRONT}),
    _p(drop=-0.01, lean=-6, thorax=(8, 0, 0), head=(-2, 0, 0), feelers=(14, 8), elytra=4, feet=_front(0.02, 0.05, 0.1),
       foot_tips={limb: -16 for limb in FRONT}, **SHUT),
    _p(drop=-0.02, lean=-9, thorax=(10, 0, 0), head=(5, 0, 0), mand=26, mand_lift=6, curl=-12, feelers=(28, 18),
       elytra=10, feet=_front(0.02, 0.05, 0.14), foot_tips={limb: -24 for limb in FRONT}),
]

# --- STRIKE: 7 poses (0.8 s). The mandible strike: crouch, coil back with the mandibles wide, lunge, snap
# shut (the hit), hold, recoil, settle. The feet stay where they stand.
STRIKE_POSES = [
    _p(drop=0.03, lean=3, mand=8, feelers=(-6, 8)),
    _p(drop=0.04, lean=-6, shift=-0.08, thorax=(5, 0, 0), head=(4, 0, 0), mand=30, mand_lift=5, curl=-12,
       feelers=(16, 20)),
    _p(drop=0.01, lean=6, shift=0.12, thorax=(-2, 0, 0), head=(-3, 0, 0), pull=-0.05, mand=24, curl=-8,
       feelers=(-16, 22)),
    _p(drop=0.02, lean=7, shift=0.15, thorax=(-2, 0, 0), head=(-4, 0, 0), pull=-0.06, tip_lift=-2,
       feelers=(-22, 26), **SHUT),
    _p(drop=0.02, lean=6, shift=0.13, thorax=(-2, 0, 0), head=(-3, 0, 4), pull=-0.05, feelers=(-18, 22), **SHUT),
    _p(drop=0.01, lean=2, shift=0.04, mand=6, feelers=(4, 10)),
    _p(),
]

# --- RAM_WINDUP: 5 poses (0.9 s, the ram's telegraph). The head goes down behind the mandibles, each front
# foot reaches out and rakes the ground back to its spot, the wing cases rattle.
RAM_WINDUP_POSES = [
    _p(drop=0.02, lean=4, head=(-8, 0, 0), mand=10, feelers=(-10, 14)),
    _p(drop=0.03, lean=5, shift=-0.04, head=(-8, 0, 0), mand=14, feelers=(-20, 20), elytra=4,
       feet={"FL": (0.12, 0.07)}, foot_tips={"FL": -20}),
    _p(drop=0.03, lean=5, shift=-0.06, head=(-8, 0, 0), mand=16, feelers=(-22, 22), elytra=7),
    _p(drop=0.035, lean=6, shift=-0.08, head=(-9, 0, 0), mand=18, feelers=(-24, 24), elytra=4,
       feet={"FR": (0.12, 0.07)}, foot_tips={"FR": -20}),
    _p(drop=0.04, lean=6, shift=-0.1, head=(-10, 0, 0), mand=20, curl=-6, feelers=(-26, 26), elytra=8),
]

# --- SHELL_IN / SHELL_HOLD / SHELL_OUT: hit, it pulls its head in under the neck shield and lies down in
# its armour; the feet stay on their spots. In: 3 poses. Hold: 4 poses x 200 ms (loop), the wing cases
# tremble. Out: 3 poses, the feelers come out first.
_SHELL = dict(drop=0.052, pull=0.15, head=(-10, 0, 0), thorax=(-4, 0, 0), mand_lift=-8, **SHUT)
SHELL_IN_POSES = [
    _p(drop=0.02, lean=-3, pull=0.06, mand=4, feelers=(-10, -10)),
    _p(drop=0.042, pull=0.12, head=(-8, 0, 0), thorax=(-3, 0, 0), mand_lift=-6, feelers=(-10, -34), **SHUT),
    _p(feelers=(-10, -44), **_SHELL),
]
SHELL_HOLD_POSES = [
    _p(feelers=(-10, -44), **_SHELL),
    _p(feelers=(-10, -44), elytra=2.5, **_SHELL),
    _p(feelers=(-10, -42), abdomen=(-2, 0, 0), **_SHELL),
    _p(feelers=(-10, -44), elytra=1.5, **_SHELL),
]
SHELL_OUT_POSES = [
    _p(drop=0.05, pull=0.12, head=(-8, 0, 0), thorax=(-3, 0, 0), mand_lift=-6, feeler_l=(12, 6), feeler_r=(-4, -30),
       **SHUT),
    _p(drop=0.035, pull=0.05, head=(-3, 0, 0), mand=2, feelers=(16, 10)),
    _p(drop=0.01, mand=3, feelers=(6, 4)),
]

# --- SLAM: 8 poses (1.3 s). The ground slam: it gathers, rears up on its hind and middle legs (0.7 s
# telegraph), slams both front feet down in front of it (the blow: rock splinters fly, the game's effect),
# trembles low on its legs, lifts the front feet back to their spots and settles.
_SLAM_AT = (-0.03, 0.06, 0.0)       # where the front feet land: a little out and ahead of their spots
SLAM_POSES = [
    _p(drop=0.04, lean=4, head=(-6, 0, 0), mand=4, feelers=(-8, 8)),
    _p(drop=-0.04, lean=-9, thorax=(12, 0, 0), head=(4, 0, 0), mand=16, feelers=(20, 14), elytra=6,
       feet=_front(0.04, -0.02, 0.24), foot_tips={limb: -25 for limb in FRONT}),
    _p(drop=-0.08, lean=-12, thorax=(18, 0, 0), head=(6, 0, 0), mand=26, mand_lift=6, curl=-10, feelers=(34, 20),
       elytra=12, feet=_front(0.08, -0.04, 0.42), foot_tips={limb: -34 for limb in FRONT}),
    _p(drop=-0.1, lean=-13, thorax=(20, 0, 0), head=(8, 0, 0), mand=30, mand_lift=7, curl=-12, feelers=(38, 24),
       elytra=16, feet=_front(0.08, -0.04, 0.48), foot_tips={limb: -38 for limb in FRONT}),
    _p(drop=0.055, lean=5, thorax=(-2, 0, 0), head=(-5, 0, 0), mand=10, feelers=(-24, 24), elytra=4,
       feet={limb: _SLAM_AT for limb in FRONT}),
    _p(drop=0.05, lean=5, head=(-6, 0, 0), mand=6, feelers=(-16, 18), elytra=10,
       feet={limb: _SLAM_AT for limb in FRONT}),
    _p(drop=0.01, mand=4, elytra=3, feet=_front(0.0, 0.03, 0.07), foot_tips={limb: -14 for limb in FRONT}),
    _p(),
]

# --- HURT: 3 poses (0.3 s). Knocked back with the head flinching in, a squat, recover.
HURT_POSES = [
    _p(drop=0.01, lean=-8, roll=5, thorax=(6, 0, 7), head=(5, 0, -6), pull=0.05, mand=12, feelers=(-12, -16), elytra=5),
    _p(drop=0.035, lean=-3, roll=-3, thorax=(2, 0, -3), pull=0.09, feelers=(-10, -30), **SHUT),
    _p(drop=0.012, pull=0.03, feelers=(-4, -8)),
]

# --- DEATH: 8 poses (1.5 s). A last threat, the legs give way on one side, the shell comes down and tips,
# the head sinks, the feelers droop and the legs draw in.
DEATH_POSES = [
    _p(drop=-0.01, lean=-8, thorax=(8, 0, 0), head=(8, 0, 0), mand=24, curl=-10, feelers=(24, 14), elytra=8),
    _p(drop=0.025, lean=-2, roll=5, head=(2, 0, 4), mand=14, feelers=(8, 10), elytra=10),
    _p(drop=0.04, lean=3, roll=9, head=(-6, 0, 6), mand=8, feelers=(-8, 8), elytra=12,
       feet={"FL": (0.06, 0.0, 0.05), "ML": (0.06, 0.0, 0.05)}),
    _p(drop=0.045, lean=4, roll=12, head=(-12, 0, 8), mand=6, feelers=(-18, 4), elytra=9,
       feet={limb: (0.1, 0.0, 0.06) for limb in ALL}),
    _p(drop=0.045, lean=4, roll=14, head=(-14, 0, 9), mand=10, curl=-4, feelers=(-24, 0), elytra=6,
       feet={limb: (0.16, 0.0, 0.09) for limb in ALL}, foot_tips={limb: -20 for limb in ALL}),
    _p(drop=0.045, lean=4, roll=15, head=(-15, 0, 9), mand=12, curl=-4, feelers=(-28, -4), elytra=5,
       feet={limb: (0.2, 0.0, 0.1) for limb in ALL}, foot_tips={limb: -30 for limb in ALL}),
    _p(drop=0.048, lean=4, roll=15, head=(-16, 0, 9), mand=13, curl=-4, feelers=(-30, -6), elytra=4,
       feet={limb: (0.22, 0.0, 0.1) for limb in ALL}, foot_tips={limb: -34 for limb in ALL}),
    _p(drop=0.048, lean=4, roll=15, head=(-16, 0, 9), mand=13, curl=-4, feelers=(-32, -8), elytra=4,
       feet={limb: (0.22, 0.0, 0.1) for limb in ALL}, foot_tips={limb: -34 for limb in ALL}),
]

_CLIPS: dict[str, list[dict]] = {
    "IDLE": IDLE_POSES, "IDLE_SCENT": IDLE_SCENT_POSES, "IDLE_WHET": IDLE_WHET_POSES, "FEED": FEED_POSES,
    "THREATEN": THREATEN_POSES, "STRIKE": STRIKE_POSES, "RAM_WINDUP": RAM_WINDUP_POSES, "SHELL_IN": SHELL_IN_POSES,
    "SHELL_HOLD": SHELL_HOLD_POSES, "SHELL_OUT": SHELL_OUT_POSES, "SLAM": SLAM_POSES, "HURT": HURT_POSES,
    "DEATH": DEATH_POSES,
}
ANIMS = poses.CHAR["animations"]


def action_keys() -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}: the keyed clips and the planned locomotion (gaits.py)."""
    keys = {f"{gaits.PREFIX}_{name}": ca.keyed(clip, gaits.KEY_GAP) for name, clip in _CLIPS.items()}
    keys[f"{gaits.PREFIX}_RIG_STRESS"] = ca.keyed(STRESS_POSES)
    for name, clip in gaits.CLIPS.items():
        if len(ANIMS.get(name, {}).get("frame_durations_ms", [])) != clip.poses:
            raise ValueError(f"{name}: character.json is stale, run tools/blender_pixel/gait_specs.py erzknacker")
        keys[ANIMS[name]["action"]] = ca.keyed([{**gaits.pose_at(name, t), "_fixed": True} for t in clip.starts()])
    return keys


def planned_frames() -> dict[str, list[int]]:
    """Action name -> key frames of the planned clips (the legs' reach is checked on them after the build)."""
    return {ANIMS[name]["action"]: ANIMS[name]["sample_frames"] for name, clip in gaits.CLIPS.items() if clip.motion}


def travel(anim: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right], so the planted
    feet stay where they stand (creature_motion.py -> library.json travel_m)."""
    return gaits.travel(anim)


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, action_keys(), style)
