"""Hohlspinne Blender Actions (keying in tools/blender_pixel/creature_actions.py).

The standing clips, the attacks, the clips on the wall and on the thread, hurt and death are keyed pose by
pose (below). Every clip in which the spider walks (the gaits with their starts, stops, curves and changes,
the turns on the spot) is planned in gaits.py as a function of time and sampled at the 100 ms beat
(locomotion quality rule, user 2026-10-01/02); those poses are keyed as they are (no pose_style: the body's
travel is measured on them).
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
_p, LIMBS = poses.p, poses.LIMBS
FOURS_A = ("L1", "R2", "L3", "R4")
FRONT = ("L1", "R1")
LEFT = ("L1", "L2", "L3", "L4")
THREAD_LIFT = 1.0      # m the spider's fore body hangs above its standing height on the thread (its front
                        # feet, which reach down, then stay above the ground the game lowers it to)
THREAD_PITCH = 78.0     # deg it hangs head down
WALL_LIFT = 0.5         # m up the wall from the sprite's pivot (the frame has 70 px under the pivot: any lower
                        # and the front feet, which reach down the wall, leave it)
STRESS_WALL_LIFT = 1.2  # ... in the rig gate's posture

# How it hangs on its thread (the descent and the rig gate's posture): the legs spread, the hind pair up at
# the thread.
_HANG_FEET = {"L1": (0.12, 0.1, 0.06), "R1": (0.12, 0.1, 0.06), "L2": (0.2, 0.04, 0.04), "R2": (0.2, 0.04, 0.04),
              "L3": (0.24, -0.04, 0.06), "R3": (0.24, -0.04, 0.06), "L4": (0.4, -0.12, 0.3), "R4": (0.4, -0.12, 0.3)}
_HANG_TIPS = {"L1": (20, 26), "R1": (20, 26), "L2": (8, 34), "R2": (8, 34), "L3": (-8, 34), "R3": (-8, 34),
              "L4": (-50, -30), "R4": (-50, -30)}


def _hang(roll: float = 0.0, feet: dict | None = None, **pose) -> dict:
    return poses.hung(_p(feet={**_HANG_FEET, **(feet or {})}, foot_tips=_HANG_TIPS, **pose), THREAD_PITCH,
                      THREAD_LIFT, roll)


# --- RIG STRESS (rig gate only, never exported to the game): the rest pose, a step of four legs, a crouch,
# the reared threat, a bite, a leg drawn through the jaws, the legs curled in, a flinch, and the two
# postures off the ground: hanging head down on its thread and sitting head down on a wall.
STRESS_POSES = [
    {},
    _p(feet={limb: (0.24, 0.12) for limb in FOURS_A}),
    _p(drop=0.15, abdomen=(-6, 0, 0)),
    _p(drop=0.02, lean=-14, prosoma=(14, 0, 0), abdomen=(-10, 0, 0), jaws=18, fangs=30, palps=(28, 10),
       feet={limb: (-0.14, -0.22, 0.72) for limb in FRONT}, foot_tips={limb: (112, 16) for limb in FRONT}),
    _p(drop=0.07, lean=9, shift=0.08, prosoma=(-8, 0, 0), jaws=34, fangs=48, palps=(12, 16), palp_tips=20,
       feet={limb: (0.12, 0.0) for limb in FRONT}),
    _p(drop=0.05, lean=5, prosoma=(-6, 0, 8), jaws=14, fangs=10, palp_l=(-6, -16),
       feet={"L1": (0.36, -0.3, -0.06)}, foot_tips={"L1": (-34, -30)}),
    _p(drop=poses.BELLY_DROP, roll=6, abdomen=(-8, 0, 0), feet={limb: (0.36, 0.0, 0.16) for limb in LIMBS},
       foot_tips={limb: (0, -46) for limb in LIMBS}),
    _p(drop=0.06, lean=-12, shift=-0.12, prosoma=(8, 0, 0), abdomen=(8, 0, 0), jaws=8, palps=(-10, -8),
       feet={limb: (0.16, -0.16, 0.42) for limb in FRONT}, foot_tips={limb: (30, -18) for limb in FRONT}),
    _hang(abdomen=(-12, 0, 0), palps=(10, 6)),
    poses.on_wall(_p(drop=0.1, prosoma=(6, 0, 0), palps=(8, 8)), STRESS_WALL_LIFT),
]


def _front(inward: float, forward: float, up: float) -> dict:
    """Both front feet moved alike."""
    return {limb: (inward, forward, up) for limb in FRONT}


def _all(inward: float, forward: float, up: float) -> dict:
    """All eight feet moved alike."""
    return {limb: (inward, forward, up) for limb in LIMBS}


def _tips(limbs: tuple, forward: float, outward: float) -> dict:
    return {limb: (forward, outward) for limb in limbs}


# --- IDLE: 6 poses x 200 ms = 1.2 s. It waits: the body breathes, the abdomen pulses, the feelers feel one
# after the other.
IDLE_POSES = [
    _p(drop=0.014, abdomen=(-2, 0, 0), palps=(2, 2)),
    _p(abdomen=(0, 0, 1), palp_l=(10, 6)),
    _p(drop=-0.014, abdomen=(3, 0, 2), palp_l=(16, 8), palp_r=(4, -2), palp_tips=6),
    _p(drop=-0.014, abdomen=(4, 0, 0), palp_l=(4, 2), palp_r=(14, -8), palp_tips=6),
    _p(abdomen=(1, 0, -2), palp_r=(10, -6), jaws=4),
    _p(drop=0.014, abdomen=(-2, 0, -1), palps=(2, 2)),
]

# --- IDLE_CLEAN: 8 poses x 200 ms = 1.6 s (one shot). It cleans its legs: each front leg is lifted to the
# jaws, drawn through them and set down on its spot again.
_CLEAN = ((0.36, -0.3, 0.02), (0.42, -0.36, -0.02), (0.3, -0.22, 0.06))       # a front foot at the jaws
_CLEAN_TIPS = ((-34, -30), (-48, -36), (-20, -20))
IDLE_CLEAN_POSES = [
    _p(drop=0.03, lean=4, prosoma=(-4, 0, 6), jaws=10),
    _p(drop=0.05, lean=5, prosoma=(-6, 0, 8), jaws=16, fangs=10, palp_l=(-6, -16), feet={"L1": _CLEAN[0]},
       foot_tips={"L1": _CLEAN_TIPS[0]}),
    _p(drop=0.05, lean=5, prosoma=(-7, 0, 9), jaws=6, fangs=4, palp_l=(-12, -20), palp_r=(-8, 10),
       feet={"L1": _CLEAN[1]}, foot_tips={"L1": _CLEAN_TIPS[1]}, abdomen=(3, 0, 0)),
    _p(drop=0.05, lean=5, prosoma=(-6, 0, 7), jaws=14, fangs=8, palp_l=(-4, -12), feet={"L1": _CLEAN[2]},
       foot_tips={"L1": _CLEAN_TIPS[2]}),
    _p(drop=0.05, lean=5, prosoma=(-6, 0, -8), jaws=16, fangs=10, palp_r=(-6, 16), feet={"R1": _CLEAN[0]},
       foot_tips={"R1": _CLEAN_TIPS[0]}),
    _p(drop=0.05, lean=5, prosoma=(-7, 0, -9), jaws=6, fangs=4, palp_r=(-12, 20), palp_l=(-8, -10),
       feet={"R1": _CLEAN[1]}, foot_tips={"R1": _CLEAN_TIPS[1]}, abdomen=(3, 0, 0)),
    _p(drop=0.05, lean=5, prosoma=(-6, 0, -7), jaws=14, fangs=8, palp_r=(-4, 12), feet={"R1": _CLEAN[2]},
       foot_tips={"R1": _CLEAN_TIPS[2]}),
    _p(drop=0.015, lean=1, jaws=4),
]

# --- IDLE_FEEL: 8 poses (1.4 s, one shot). It feels its way: each front leg rises, taps the air ahead of it
# (it never sets down off its spot), waves and comes back.
_FEEL = ((0.0, 0.15, 0.4), (0.0, 0.26, 0.05), (-0.1, 0.1, 0.46))
_FEEL_TIPS = ((50, 10), (20, 0), (72, 20))
IDLE_FEEL_POSES = [
    _p(drop=0.01, palps=(8, 4)),
    _p(prosoma=(4, 0, 4), palps=(16, 8), feet={"L1": _FEEL[0]}, foot_tips={"L1": _FEEL_TIPS[0]}),
    _p(drop=0.02, lean=3, prosoma=(0, 0, 5), palps=(4, 10), palp_tips=12, feet={"L1": _FEEL[1]},
       foot_tips={"L1": _FEEL_TIPS[1]}),
    _p(prosoma=(5, 0, 6), palps=(18, 10), abdomen=(0, 0, -3), feet={"L1": _FEEL[2]}, foot_tips={"L1": _FEEL_TIPS[2]}),
    _p(prosoma=(4, 0, -4), palps=(16, 8), feet={"R1": _FEEL[0]}, foot_tips={"R1": _FEEL_TIPS[0]}),
    _p(drop=0.02, lean=3, prosoma=(0, 0, -5), palps=(4, 10), palp_tips=12, feet={"R1": _FEEL[1]},
       foot_tips={"R1": _FEEL_TIPS[1]}),
    _p(prosoma=(5, 0, -6), palps=(18, 10), abdomen=(0, 0, 3), feet={"R1": _FEEL[2]}, foot_tips={"R1": _FEEL_TIPS[2]}),
    _p(drop=0.008, palps=(4, 2)),
]

# --- BITE: 7 poses (0.8 s). It crouches, rears with the front legs high and the fangs bared, lunges, comes
# down on its prey and stabs (the hit), holds, lifts its front feet back to their spots and settles.
_BITE_AT = (0.12, 0.22, 0.0)        # where the front feet come down round the prey
BITE_POSES = [
    _p(drop=0.05, lean=2, jaws=6, palps=(-6, -6)),
    _p(lean=-12, shift=-0.1, prosoma=(12, 0, 0), abdomen=(-8, 0, 0), jaws=22, fangs=34, palps=(26, 12),
       feet=_front(-0.1, -0.15, 0.6), foot_tips=_tips(FRONT, 100, 16)),
    _p(drop=0.04, lean=8, shift=0.18, prosoma=(-4, 0, 0), abdomen=(6, 0, 0), jaws=34, fangs=50, palps=(10, 18),
       feet=_front(-0.05, 0.2, 0.35), foot_tips=_tips(FRONT, 60, 10)),
    _p(drop=0.07, lean=8, shift=0.22, prosoma=(-6, 0, 0), abdomen=(10, 0, 0), jaws=8, fangs=-10, palps=(-8, 10),
       palp_tips=20, feet={limb: _BITE_AT for limb in FRONT}, foot_tips=_tips(FRONT, 10, -10)),
    _p(drop=0.065, lean=7, shift=0.21, prosoma=(-5, 0, 3), abdomen=(8, 0, -3), jaws=4, fangs=-14, palps=(-10, 8),
       palp_tips=24, feet={limb: _BITE_AT for limb in FRONT}, foot_tips=_tips(FRONT, 10, -10)),
    _p(drop=0.03, lean=2, shift=0.05, jaws=10, fangs=10, feet=_front(0.04, 0.08, 0.2), foot_tips=_tips(FRONT, 30, 5)),
    _p(),
]

# --- FLINCH: 5 poses (0.9 s). Light: it starts back, throws its front legs up before its eyes, cowers, peers
# out from behind them and settles (the game then lets it back away).
FLINCH_POSES = [
    _p(drop=0.04, lean=-6, shift=-0.06, prosoma=(5, 0, 0), palps=(-10, -8)),
    _p(drop=0.08, lean=-14, shift=-0.16, prosoma=(10, 0, 0), abdomen=(8, 0, 0), jaws=8, palps=(-12, -10),
       feet=_front(0.16, -0.16, 0.42), foot_tips=_tips(FRONT, 30, -18)),
    _p(drop=0.12, lean=-10, shift=-0.2, prosoma=(6, 0, -6), abdomen=(4, 0, 4), palps=(-14, -12),
       feet=_front(0.2, -0.2, 0.3), foot_tips=_tips(FRONT, 10, -24)),
    _p(drop=0.08, lean=-6, shift=-0.12, prosoma=(4, 0, 4), palps=(4, 2), feet=_front(0.1, -0.1, 0.15),
       foot_tips=_tips(FRONT, 10, -10)),
    _p(drop=0.02, shift=-0.03),
]

# --- WEB_THROW: 9 poses (1.4 s). The ranged attack: it plants itself and raises its abdomen over its back
# step by step (0.7 s telegraph), coils back and flings a lump of thread forward over its head (the game's
# lump leaves on the fling pose), follows through and settles.
WEB_THROW_POSES = [
    _p(drop=0.04, palps=(-6, -6)),
    _p(drop=0.05, lean=4, prosoma=(-2, 0, 0), abdomen=(26, 0, 0), palps=(-8, -8)),
    _p(drop=0.06, lean=7, prosoma=(-3, 0, 0), abdomen=(50, 0, 0), jaws=6, palps=(-10, -10)),
    _p(drop=0.07, lean=9, prosoma=(-4, 0, 0), abdomen=(66, 0, 4), jaws=10, palps=(-10, -10)),
    _p(drop=0.05, lean=2, shift=-0.08, prosoma=(2, 0, 0), abdomen=(54, 0, -3), jaws=6),
    _p(drop=0.07, lean=13, shift=0.14, prosoma=(-6, 0, 0), abdomen=(90, 0, 0), jaws=14, palps=(8, 14)),
    _p(drop=0.07, lean=10, shift=0.1, prosoma=(-4, 0, 0), abdomen=(74, 0, 0), jaws=8, palps=(4, 10)),
    _p(drop=0.04, lean=4, abdomen=(24, 0, 0)),
    _p(),
]

# --- HURT: 3 poses (0.3 s). Knocked back with the front legs flung up, a cower, recover.
HURT_POSES = [
    _p(drop=0.03, lean=-10, roll=6, prosoma=(8, 0, 8), abdomen=(-8, 0, -6), jaws=10, palps=(-10, -10),
       feet={"L1": (0.1, -0.1, 0.25), "R1": (0.1, -0.1, 0.2)}, foot_tips=_tips(FRONT, 30, 0)),
    _p(drop=0.1, lean=-4, roll=-4, prosoma=(2, 0, -4), palps=(-12, -12), feet=_front(0.06, -0.04, 0.08)),
    _p(drop=0.03),
]

# --- DEATH: 8 poses (1.5 s). A last threat, the legs buckle, it rolls over onto its back, the legs stand up
# and curl in over its belly.
_BACK_LIFT = 0.21       # m the spider on its back is held up so its back lies on the ground
_CURL = ((0.25, 0.0, -0.05), (0.34, 0.0, -0.14), (0.42, 0.0, -0.2))


def _rolled(pose: dict, roll: float, lift: float) -> dict:
    """The pose rolled onto its left side about its fore body (180 = on its back)."""
    return poses.hung(pose, 0.0, lift, roll)


DEATH_POSES = [
    _p(lean=-12, prosoma=(12, 0, 0), jaws=20, fangs=30, palps=(24, 12), feet=_front(-0.1, -0.15, 0.55),
       foot_tips=_tips(FRONT, 100, 16)),
    _p(drop=0.08, roll=-14, prosoma=(4, 0, 6), abdomen=(-6, 0, -6), jaws=10,
       feet={"L1": (0.1, 0.0, 0.2), "L2": (0.1, 0.0, 0.1)}),
    _rolled(_p(abdomen=(-4, 0, 0), feet={**_all(0.1, 0.0, 0.0), **{limb: (0.5, 0.0, 0.1) for limb in LEFT}},
               foot_tips=_tips(LIMBS, 0, -20)), 62.0, 0.2),
    _rolled(_p(feet={**_all(0.3, 0.0, -0.1), **{limb: (0.5, 0.0, 0.0) for limb in LEFT}},
               foot_tips=_tips(LIMBS, 0, -30)), 128.0, 0.3),
    _rolled(_p(abdomen=(4, 0, 0), feet=_all(*_CURL[0]), foot_tips=_tips(LIMBS, 0, -10)), 180.0, _BACK_LIFT),
    _rolled(_p(feet=_all(*_CURL[1]), foot_tips=_tips(LIMBS, 0, -34)), 180.0, _BACK_LIFT),
    _rolled(_p(feet=_all(*_CURL[2]), foot_tips=_tips(LIMBS, 0, -50)), 180.0, _BACK_LIFT),
    _rolled(_p(jaws=6, feet=_all(*_CURL[2]), foot_tips=_tips(LIMBS, 0, -54)), 180.0, _BACK_LIFT),
]

# --- WALL_LURK: 6 poses x 300 ms = 1.8 s (loop). It sits head down on a wall (user 2026-10-09), pressed to
# the rock, and waits: it breathes, a front leg feels off the rock, the fore body turns to either side.
def _wall(**pose) -> dict:
    return poses.on_wall(_p(**pose), WALL_LIFT)


WALL_LURK_POSES = [
    _wall(drop=0.1, prosoma=(6, 0, 0), abdomen=(-2, 0, 0), palps=(8, 8)),
    _wall(drop=0.07, prosoma=(6, 0, 0), palp_l=(14, 10), palp_r=(6, -6), feet={"L1": (0.0, -0.08, 0.22)},
          foot_tips={"L1": (24, 0)}),
    _wall(drop=0.06, prosoma=(10, 0, 6), abdomen=(4, 0, 4), palp_l=(18, 12), palp_r=(6, -6)),
    _wall(drop=0.06, prosoma=(10, 0, -6), abdomen=(4, 0, -4), palp_l=(6, 6), palp_r=(18, -12)),
    _wall(drop=0.07, prosoma=(6, 0, 0), palps=(10, 8), jaws=4, feet={"R1": (0.0, -0.08, 0.22)},
          foot_tips={"R1": (24, 0)}),
    _wall(drop=0.1, prosoma=(6, 0, 0), abdomen=(-2, 0, 0), palps=(6, 6)),
]

# --- WALL_LEAP: 7 poses (0.8 s). The leap from the wall: it gathers, pushes off (the hind feet still on the
# rock), turns feet down through the air with its legs spread (three poses, in which the game carries it to
# where it lands), touches down in a deep squat and settles.
WALL_LEAP_POSES = [
    _wall(drop=0.16, prosoma=(2, 0, 0), abdomen=(-6, 0, 0), jaws=10, palps=(-6, -6)),
    _wall(drop=-0.12, lean=-8, prosoma=(-8, 0, 0), abdomen=(6, 0, 0), jaws=20, fangs=20, palps=(16, 12),
          feet={"L1": (-0.06, -0.1, 0.5), "R1": (-0.06, -0.1, 0.5), "L2": (-0.04, -0.04, 0.3), "R2": (-0.04, -0.04, 0.3)},
          foot_tips={"L1": (10, 10), "R1": (10, 10), "L2": (5, 10), "R2": (5, 10)}),
    poses.hung(_p(prosoma=(-6, 0, 0), abdomen=(8, 0, 0), jaws=24, fangs=30, palps=(18, 14),
                  feet=_all(-0.02, -0.14, 0.12), foot_tips=_tips(LIMBS, -20, 14)), 62.0, 0.4, back=-0.3),
    poses.hung(_p(abdomen=(4, 0, 0), jaws=24, fangs=30, palps=(18, 14), feet=_all(-0.1, 0.0, 0.2),
                  foot_tips=_tips(LIMBS, 0, 24)), 30.0, 0.22, back=-0.1),
    poses.hung(_p(prosoma=(4, 0, 0), abdomen=(-4, 0, 0), jaws=16, fangs=20, palps=(10, 10),
                  feet=_all(-0.06, 0.04, 0.1), foot_tips=_tips(LIMBS, 10, 14)), 6.0, 0.05),
    _p(drop=0.12, lean=2, abdomen=(8, 0, 0), jaws=8, palps=(-8, -8)),
    _p(drop=0.03, abdomen=(-3, 0, 0)),
]

# --- DESCEND: 4 poses x 200 ms (loop). It lets itself down head first on its thread (the game draws the
# thread from its spinnerets upward and lowers it): the hind feet pay the thread out in turn, the body sways.
DESCEND_POSES = [
    _hang(abdomen=(-12, 0, 0), palps=(10, 6)),
    _hang(3.0, {"L4": (0.42, -0.2, 0.36), "L1": (0.1, 0.14, 0.04)}, abdomen=(-10, 0, 2), palps=(14, 8)),
    _hang(abdomen=(-13, 0, 0), palps=(8, 6), jaws=4),
    _hang(-3.0, {"R4": (0.42, -0.2, 0.36), "R1": (0.1, 0.14, 0.04)}, abdomen=(-10, 0, -2), palps=(14, 8)),
]

# --- LAND: 5 poses (0.6 s). Off the thread: it lets go, swings its legs under it (the height it still has
# is the clip's: the game holds it where the thread ended), touches down in a squat and rises to its stance.
LAND_POSES = [
    poses.hung(_p(abdomen=(-8, 0, 0), palps=(12, 8), feet=_all(0.06, 0.06, 0.0), foot_tips=_tips(LIMBS, 10, 20)),
               56.0, 0.8),
    poses.hung(_p(abdomen=(-2, 0, 0), palps=(8, 6), feet=_all(-0.08, 0.0, 0.14), foot_tips=_tips(LIMBS, 0, 20)),
               22.0, 0.32),
    _p(drop=0.12, lean=2, abdomen=(8, 0, 0), palps=(-8, -8)),
    _p(drop=0.05, abdomen=(-3, 0, 0)),
    _p(),
]

_CLIPS: dict[str, list[dict]] = {
    "IDLE": IDLE_POSES, "IDLE_CLEAN": IDLE_CLEAN_POSES, "IDLE_FEEL": IDLE_FEEL_POSES, "BITE": BITE_POSES,
    "FLINCH": FLINCH_POSES, "WEB_THROW": WEB_THROW_POSES, "HURT": HURT_POSES, "DEATH": DEATH_POSES,
    "WALL_LURK": WALL_LURK_POSES, "WALL_LEAP": WALL_LEAP_POSES, "DESCEND": DESCEND_POSES, "LAND": LAND_POSES,
}
ANIMS = poses.CHAR["animations"]


def action_keys() -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}: the keyed clips and the planned locomotion (gaits.py)."""
    keys = {f"{gaits.PREFIX}_{name}": ca.keyed(clip, gaits.KEY_GAP) for name, clip in _CLIPS.items()}
    keys[f"{gaits.PREFIX}_RIG_STRESS"] = ca.keyed(STRESS_POSES)
    for name, clip in gaits.CLIPS.items():
        if len(ANIMS.get(name, {}).get("frame_durations_ms", [])) != clip.poses:
            raise ValueError(f"{name}: character.json is stale, run tools/blender_pixel/gait_specs.py hohlspinne")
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
