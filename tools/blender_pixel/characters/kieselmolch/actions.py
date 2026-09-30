"""Kiesel-Molch Blender Actions (key poses only; keying in tools/blender_pixel/creature_actions.py).

Bone axes (creature_rig.py aligns rolls):
- COG stands on the ground (local Y = up): loc Y lifts/lowers the body, rot X leans, scale squashes.
- CHEST / NECK point forward (local Z = up): rot X + lifts the front, rot Z turns. HEAD points down to
  the snout (a steep bone, local Z forward): rot X pitches it. HIPS points back: rot X + lifts the rump.
- TAIL.1-3 point back: rot X + lifts the tip, rot Z + swings it to -X.
- IK_{FRONT,HIND}.{L,R} own the feet (local Y = forward, Z = up): loc (x out, forward, up).
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

FEET = {"FL": "IK_FRONT.L", "FR": "IK_FRONT.R", "HL": "IK_HIND.L", "HR": "IK_HIND.R"}


def _feet(offsets: dict[str, tuple]) -> dict:
    """{"FL": (forward, up) or (inward, forward, up)}; inward is toward the body middle. The IK controls
    point forward (-Y) with Z up, so their local +X is world -X: inward is local +X on the .L (+X) side."""
    pose = {}
    for key, value in offsets.items():
        inward, fwd, up = value if len(value) == 3 else (0.0, *value)
        sign = 1.0 if key.endswith("L") else -1.0
        pose[FEET[key]] = {"loc": (inward * sign, fwd, up)}
    return pose


def _tail(*rz: float, lift: tuple = ()) -> dict:
    return {f"TAIL.{i + 1}": {"rot": (lift[i] if i < len(lift) else 0.0, 0, rz[i] if i < len(rz) else 0.0)}
            for i in range(3)}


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


def _p(drop: float = 0.0, lean: float = 0.0, k: float = 1.0, roll: float = 0.0, chest: tuple = (0, 0, 0),
       hips: tuple = (0, 0, 0), neck: tuple = (0, 0, 0), head: tuple = (0, 0, 0), tail: tuple = (),
       tail_lift: tuple = (), feet: dict | None = None) -> dict:
    """Compact Kiesel-Molch pose: drop = COG down (m), lean = forward lean (deg), k = height squash,
    roll = COG bank (deg), chest / hips / neck / head = rot (x pitch, y, z turn) deg, tail = TAIL.1-3
    sideways swings (deg, + = to -X), tail_lift = TAIL.1-3 lifts (deg), feet = _feet offsets."""
    pose = {"COG": {"loc": (0, -drop, 0), "rot": (lean, 0, roll), "scale": ca.squash(k)}}
    for bone, rot in (("CHEST", chest), ("HIPS", hips), ("NECK", neck), ("HEAD", head)):
        if any(rot):
            pose[bone] = {"rot": rot}
    if tail or tail_lift:
        pose.update(_tail(*tail, lift=tail_lift))
    if feet:
        pose.update(_feet(feet))
    return pose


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

# --- WALK: diagonal sequence (FL + HR, then FR + HL), 8 poses x 100 ms, in place; the spine snakes
# (chest and hips turn against each other) and the tail swings with it.
# Doubled 2026-09-29 (user): 0.5 m/s at ~12 fps with planted feet.
A = 0.14
LIFT = 0.04
_STANCE = [A, A / 3, -A / 3, -A]
_SWING = [(-A / 2, LIFT * 0.6), (0.0, LIFT), (A / 2, LIFT * 0.6), (A, LIFT * 0.15)]
PAIRS = (("FL", "HR"), ("FR", "HL"))


def _walk_feet(i: int) -> dict:
    feet = {}
    for t, pair in enumerate(PAIRS):
        j = (i + 4 * t) % 8
        for key in pair:
            feet[key] = (_STANCE[j], 0.0) if j < 4 else _SWING[j - 4]
    return feet


_SNAKE = [6, 4, 0, -4, -6, -4, 0, 4]
WALK_POSES = [_p(drop=(0.004 if i % 4 == 1 else 0.0), chest=(0, 0, _SNAKE[i]), hips=(0, 0, _SNAKE[i]),
                 neck=(0, 0, -_SNAKE[i] * 0.5), tail=(-_SNAKE[i], -_SNAKE[i] * 1.2, -_SNAKE[i] * 1.2),
                 feet=_walk_feet(i)) for i in range(8)]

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

# --- RAM (Granit-Rammstoss): 4 poses x 100 ms (loop), a bounding sprint with the stone skull low.
R = 0.1
RAM_POSES = [
    _p(drop=0.02, lean=10, neck=(-12, 0, 0), feet={"FL": (R, 0.03), "FR": (R, 0.02), "HL": (-R, 0.0), "HR": (-R, 0.0)}),
    _p(drop=-0.02, lean=6, neck=(-10, 0, 0), k=1.03, feet={"FL": (0.0, 0.0), "FR": (0.0, 0.0), "HL": (-R * 0.5, 0.05), "HR": (-R * 0.5, 0.05)}),
    _p(drop=0.01, lean=12, neck=(-14, 0, 0), feet={"FL": (-R, 0.0), "FR": (-R, 0.0), "HL": (R, 0.03), "HR": (R, 0.02)}),
    _p(drop=-0.01, lean=8, neck=(-12, 0, 0), k=1.02, feet={"FL": (-R * 0.5, 0.05), "FR": (-R * 0.5, 0.05), "HL": (0.0, 0.0), "HR": (0.0, 0.0)}),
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

ACTION_KEYS = {
    "KIESELMOLCH_RIG_STRESS": ca.keyed(STRESS_POSES),
    "KIESELMOLCH_IDLE": ca.keyed(IDLE_POSES, step=4),
    "KIESELMOLCH_WALK": ca.keyed(WALK_POSES),
    "KIESELMOLCH_GRAZE": ca.keyed(GRAZE_POSES, step=4),
    "KIESELMOLCH_STILL": ca.keyed(STILL_POSES),
    "KIESELMOLCH_CURL": ca.keyed(CURL_POSES),
    "KIESELMOLCH_CURLED": ca.keyed(CURLED_POSES, step=4),
    "KIESELMOLCH_RAM_WINDUP": ca.keyed(RAM_WINDUP_POSES, step=4),
    "KIESELMOLCH_RAM": ca.keyed(RAM_POSES),
    "KIESELMOLCH_STOMP": ca.keyed(STOMP_POSES),
    "KIESELMOLCH_HURT": ca.keyed(HURT_POSES),
    "KIESELMOLCH_DEATH": ca.keyed(DEATH_POSES, step=4),
}


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, ACTION_KEYS, style)
