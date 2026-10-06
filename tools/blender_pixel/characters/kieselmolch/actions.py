"""Kiesel-Molch Blender Actions (keying in tools/blender_pixel/creature_actions.py).

The standing clips, the attacks, the curl, hurt and death are keyed pose by pose (below; the attacks, the
curl, hurt and death are the approved poses of 2026-09-29, unchanged). Every clip in which the newt moves (the
gaits with their starts, stops and curves, the turns on the spot) is planned in gaits.py as a function of time
and sampled at the 100 ms beat (locomotion quality rule, user 2026-10-01/02); those poses are keyed as they
are (no pose_style: the body's travel is measured on them).
Pose parts and bone axes: poses.py.
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

# its own helpers, loaded fresh from this folder (another character's poses may be cached in a live session)
poses, gaits = ca.local_modules(HERE, ["poses", "gaits"])
_p, _feet, _tail, FEET = poses.p, poses.foot_offsets, poses.tail_bends, poses.FEET
ANIMS = poses.CHAR["animations"]


# --- RIG STRESS (rig gate only, never exported to the game)
STRESS_POSES = [
    {},                                                                                       # rest
    _feet({"FL": (0.08, 0.05), "HR": (0.08, 0.05), "FR": (-0.05, 0), "HL": (-0.05, 0)}),      # diagonal stride
    {"COG": {"loc": (0, -0.05, 0)}, "NECK": {"rot": (-10, 0, 0)}, **_feet({"FL": (0.05, 0.06)})},  # crouch + scrape
    {"NECK": {"rot": (25, 0, 0)}, "HEAD": {"rot": (15, 0, 0)}},                                # head up
    {"COG": {"loc": (0, -0.08, 0)}, "CHEST": {"rot": (8, 0, 25)}, "HIPS": {"rot": (8, 0, 25)},
     "NECK": {"rot": (-30, 0, 35)}, "HEAD": {"rot": (-25, 0, 0)},
     **_feet({"FL": (0.12, -0.08, 0.1), "FR": (0.12, -0.08, 0.1), "HL": (0.12, 0.08, 0.1), "HR": (0.12, 0.08, 0.1)}),
     **_tail(45, 50, 55, lift=(-15, -15, -20))},                                              # curl into a boulder
    {"COG": {"rot": (8, 0, 0)}, "NECK": {"rot": (-12, 0, 0)}, **_feet({"HL": (-0.1, 0), "HR": (-0.1, 0)})},  # ram
    {"CHEST": {"rot": (22, 0, 0)}, **_feet({"FL": (0.04, 0.14), "FR": (0.04, 0.14)})},       # stomp: front raised
    _tail(25, 25, 20),                                                                        # tail swing
    {"COG": {"loc": (0, -0.07, 0)}, "HEAD": {"rot": (-15, 0, 0)}, **_tail(lift=(-15, -20, -30))},  # still as a rock
]


CURLED = dict(drop=0.08, chest=(8, 0, 25), hips=(8, 0, 25), neck=(-30, 0, 35), head=(-25, 0, 0),
              tail=(45, 50, 55), tail_lift=(-15, -15, -20),
              feet={"FL": (0.12, -0.08, 0.1), "FR": (0.12, -0.08, 0.1), "HL": (0.12, 0.08, 0.1), "HR": (0.12, 0.08, 0.1)})
ROCK = dict(drop=0.07, head=(-15, 0, 0), neck=(-6, 0, 0), tail_lift=(-15, -20, -30),
            feet={k: (0.04, 0.0, 0.0) for k in FEET})

# --- IDLE: 6 poses x 300 ms = 1.8 s. Slow breathing through the stone plates, a head tilt, the tail tip
# ticks once.
IDLE_POSES = [
    _p(k=0.994),
    _p(k=1.0, neck=(2, 0, 0)),
    _p(k=1.006, neck=(3, 0, 4), head=(2, 0, 0)),
    _p(k=1.004, neck=(3, 0, 4), head=(2, 0, 0), tail=(0, 0, 6)),
    _p(k=1.0, neck=(1, 0, 0), tail=(0, 0, 3)),
    _p(k=0.996),
]

# --- GRAZE: 6 poses (1.4 s loop): head down to the moss, two nibbles, look up, down again.
GRAZE_POSES = [
    _p(drop=0.01, lean=4, neck=(-14, 0, 0), head=(-12, 0, 0)),
    _p(drop=0.015, lean=5, neck=(-18, 0, 4), head=(-16, 0, 0)),
    _p(drop=0.015, lean=5, neck=(-16, 0, 4), head=(-10, 0, 0)),
    _p(drop=0.015, lean=5, neck=(-18, 0, -3), head=(-16, 0, 0)),
    _p(drop=0.005, lean=2, neck=(-4, 0, -3), head=(-2, 0, 0)),
    _p(drop=0.01, lean=4, neck=(-12, 0, 0), head=(-10, 0, 0)),
]

# --- STILL: one held pose: flat on the ground like an ordinary rock (head down, tail on the ground).
STILL_POSES = [_p(**ROCK)]

# --- CURL (Kiesel-Panzer): 5 poses (0.6 s) from standing into a closed boulder; uncurl plays it backwards.
CURL_POSES = [
    _p(drop=0.02, neck=(-12, 0, 8), head=(-10, 0, 0), tail=(12, 12, 12)),
    _p(drop=0.04, chest=(3, 0, 10), hips=(3, 0, 10), neck=(-20, 0, 18), head=(-16, 0, 0), tail=(25, 28, 30),
       tail_lift=(-5, -5, -10), feet={k: (0.05, 0.0, 0.04) for k in FEET}),
    _p(drop=0.06, chest=(6, 0, 18), hips=(6, 0, 18), neck=(-26, 0, 28), head=(-22, 0, 0), tail=(36, 40, 44),
       tail_lift=(-10, -10, -15), feet={"FL": (0.09, -0.05, 0.07), "FR": (0.09, -0.05, 0.07),
                                        "HL": (0.09, 0.05, 0.07), "HR": (0.09, 0.05, 0.07)}),
    _p(**CURLED),
    _p(**{**CURLED, "k": 0.98}),
]

# --- CURLED: 2 poses x 400 ms (loop): the boulder breathes.
CURLED_POSES = [_p(**{**CURLED, "k": 0.985}), _p(**{**CURLED, "k": 1.0})]

# --- RAM_WINDUP: 4 poses (0.6 s): head low, the front paws scrape the ground left and right.
RAM_WINDUP_POSES = [
    _p(drop=0.03, lean=8, neck=(-10, 0, 0), head=(-6, 0, 0), feet={"FL": (0.06, 0.04)}),
    _p(drop=0.035, lean=9, neck=(-11, 0, 0), head=(-6, 0, 0), feet={"FL": (-0.05, 0.0)}),
    _p(drop=0.03, lean=8, neck=(-10, 0, 0), head=(-6, 0, 0), feet={"FR": (0.06, 0.04)}),
    _p(drop=0.035, lean=9, neck=(-11, 0, 0), head=(-6, 0, 0), feet={"FR": (-0.05, 0.0), "HL": (-0.03, 0.0), "HR": (-0.03, 0.0)}),
]

# --- STOMP (Bodenerdbeben): 8 poses (1.1 s): crouch, rear the front, top, slam both front feet (the hit),
# impact squash, hold, rise, settle.
STOMP_POSES = [
    _p(drop=0.03, lean=4),
    _p(drop=0.0, chest=(12, 0, 0), neck=(6, 0, 0), feet={"FL": (0.02, 0.07), "FR": (0.02, 0.07)}),
    _p(drop=-0.02, chest=(24, 0, 0), neck=(10, 0, 0), head=(6, 0, 0), feet={"FL": (0.04, 0.15), "FR": (0.04, 0.15)}),
    _p(drop=0.02, chest=(4, 0, 0), neck=(-6, 0, 0), feet={"FL": (0.05, 0.03), "FR": (0.05, 0.03)}),
    _p(drop=0.05, k=0.95, lean=6, neck=(-10, 0, 0), head=(-6, 0, 0), feet={"FL": (0.05, 0.0), "FR": (0.05, 0.0)}),
    _p(drop=0.045, k=0.96, lean=5, neck=(-8, 0, 0), feet={"FL": (0.05, 0.0), "FR": (0.05, 0.0)}),
    _p(drop=0.02, lean=2, feet={"FL": (0.02, 0.0), "FR": (0.02, 0.0)}),
    _p(),
]

# --- HURT: 3 poses (0.3 s): the head snaps aside, flinch, recover.
HURT_POSES = [
    _p(lean=-6, roll=6, neck=(8, 0, 22), head=(6, 0, 0), tail=(-10, -10, -10)),
    _p(drop=0.02, roll=-3, neck=(-4, 0, -8), tail=(6, 6, 6)),
    _p(drop=0.008),
]

# --- DEATH: 8 poses (1.5 s): a last jolt, the legs give way, it settles flat and goes still as a rock.
DEATH_POSES = [
    _p(lean=-6, neck=(14, 0, 10), head=(8, 0, 0)),
    _p(drop=0.02, roll=5, neck=(4, 0, 12)),
    _p(drop=0.05, roll=9, neck=(-6, 0, 10), feet={k: (0.02, 0.0, 0.02) for k in FEET}),
    _p(drop=0.07, roll=12, neck=(-12, 0, 8), head=(-10, 0, 0), feet={k: (0.03, 0.0, 0.03) for k in FEET},
       tail_lift=(-8, -10, -15)),
    _p(drop=0.08, roll=14, neck=(-14, 0, 6), head=(-14, 0, 0), feet={k: (0.04, 0.0, 0.0) for k in FEET},
       tail_lift=(-12, -16, -25)),
    _p(drop=0.085, roll=14, neck=(-15, 0, 5), head=(-15, 0, 0), feet={k: (0.04, 0.0, 0.0) for k in FEET},
       tail_lift=(-15, -20, -30)),
    _p(drop=0.085, roll=14, neck=(-15, 0, 5), head=(-15, 0, 0), feet={k: (0.04, 0.0, 0.0) for k in FEET},
       tail_lift=(-15, -20, -30)),
    _p(drop=0.085, roll=14, neck=(-15, 0, 5), head=(-15, 0, 0), feet={k: (0.04, 0.0, 0.0) for k in FEET},
       tail_lift=(-15, -20, -30)),
]

# The tail's wave over the standing clips (user 2026-10-06: also in idle and graze; the attacks, the curl,
# hurt and death stay as approved): per pose (phase, side deg, pitch deg) of poses.tail_wave.
TAIL_WAVES = {
    "IDLE": [(i / 6, 5.0, 1.5) for i in range(6)],        # one slow sway per breath
    "GRAZE": [(i / 6, 4.0, 1.0) for i in range(6)],       # the tail idles behind the grazing head
}


def _waved(name: str, clip_poses: list[dict]) -> list[dict]:
    """The clip's poses with the tail's wave added to their tail bends (a clip without one: as they are)."""
    waves = TAIL_WAVES.get(name)
    if waves is None:
        return clip_poses
    return [poses.waved(pose, poses.tail_wave(phase, side=side, pitch=pitch, pitch_cycles=1.0))
            for pose, (phase, side, pitch) in zip(clip_poses, waves, strict=True)]


_CLIPS = {"IDLE": IDLE_POSES, "GRAZE": GRAZE_POSES, "STILL": STILL_POSES, "CURL": CURL_POSES, "CURLED": CURLED_POSES,
          "RAM_WINDUP": RAM_WINDUP_POSES, "STOMP": STOMP_POSES, "HURT": HURT_POSES, "DEATH": DEATH_POSES}
# timeline frames between two keys (default creature_gait.KEY_GAP)
KEY_STEP = {"IDLE": 4, "GRAZE": 4, "CURLED": 4, "RAM_WINDUP": 4, "DEATH": 4}


def action_keys() -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}: the keyed clips and the planned locomotion (gaits.py)."""
    keys = {f"{gaits.PREFIX}_{name}": ca.keyed(_waved(name, clip), KEY_STEP.get(name, gaits.KEY_GAP))
            for name, clip in _CLIPS.items()}
    keys[f"{gaits.PREFIX}_RIG_STRESS"] = ca.keyed(STRESS_POSES)
    for name, clip in gaits.CLIPS.items():
        if len(ANIMS.get(name, {}).get("frame_durations_ms", [])) != clip.poses:
            raise ValueError(f"{name}: character.json is stale, run tools/blender_pixel/gait_specs.py kieselmolch")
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
