"""Eisschnepfe Blender Actions (key poses only; keying in tools/blender_pixel/creature_actions.py).

Bone axes (creature_master aligns rolls):
- COG stands on the ground (local Y = up): loc Y lifts/lowers the body, rot X leans, scale squashes.
- BODY / NECK / HEAD point forward (local Z = up): rot X + lifts the front, rot Z turns.
- TAIL.1-2 and TAIL_LOW point back: rot X + lifts the tip, rot Z swings it sideways.
- Wings (WING_UPPER / WING_FORE / WING_HAND . L/R) point outward: rot X + raises the wing on both sides;
  rot Z sweeps it (see _wing: the side sign is folded in, + = back).
- IK_LEG.{L,R} own the feet (local Y = forward, Z = up): loc (0, forward, up); rot X tips the foot and its
  claws (the foot bones hang from the IK control).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

SEGMENTS = ("WING_UPPER", "WING_FORE", "WING_HAND")


def _wing(upper=(0.0, 0.0), fore=(0.0, 0.0), hand=(0.0, 0.0), sides="LR") -> dict:
    """(raise deg, sweep back deg) per wing segment, mirrored on both sides."""
    pose = {}
    for side in sides:
        sign = 1.0 if side == "L" else -1.0
        for seg, (lift, sweep) in zip(SEGMENTS, (upper, fore, hand)):
            if lift or sweep:
                pose[f"{seg}.{side}"] = {"rot": (lift, 0, sweep * -sign)}
    return pose


def _feet(fwd: float, up: float, tip: float = 0.0) -> dict:
    return {f"IK_LEG.{s}": {"loc": (0, fwd, up), **({"rot": (tip, 0, 0)} if tip else {})} for s in "LR"}


# --- RIG STRESS (rig gate only, never exported to the game)
STRESS_POSES = [
    {},                                                                                  # rest (wings raised)
    _wing(upper=(-70, 65), fore=(-15, 70), hand=(-10, 45)),                              # wings folded (perch)
    _wing(upper=(-35, 0)),                                                               # wings level (glide)
    _wing(upper=(-75, -10), fore=(-10, 0)),                                              # down-stroke
    {"BODY": {"rot": (-30, 0, 0)}, "NECK": {"rot": (-10, 0, 0)}, **_wing(upper=(-20, 45), fore=(0, 20))},  # dive
    {"HEAD": {"rot": (0, 0, 35)}, "NECK": {"rot": (8, 0, 10)}},                           # head turn
    {**_feet(-0.06, 0.1), "TAIL_LOW": {"rot": (35, 0, 0)}},                              # legs + lower tail tucked
    {**_wing(upper=(-30, -35), fore=(0, -25), sides="L"), "BODY": {"rot": (0, 0, 15)}},  # frost wing sweep (one side)
    {"TAIL.1": {"rot": (15, 0, 12)}, "TAIL.2": {"rot": (10, 0, 12)}, "COG": {"loc": (0, -0.05, 0)}},  # tail + crouch
]

# Flight clips hold the body above the ground anchor by character.json "flight_lift_m" per frame (the
# game subtracts it again through height_px and adds its own altitude), so spread and down-stroke wings
# stay inside the frame. Read here, never duplicated.
CHAR = json.loads((HERE / "character.json").read_text())


def _lifts(clip: str) -> list[float]:
    return CHAR["animations"][clip].get("flight_lift_m", [0.0] * len(CHAR["animations"][clip]["sample_frames"]))


FOLDED = dict(upper=(-70, 65), fore=(-15, 70), hand=(-10, 45))
LEVEL = dict(upper=(-35, 0))
TUCKED = {**_feet(-0.08, 0.16), "TAIL_LOW": {"rot": (35, 0, 0)}}


def _p(drop: float = 0.0, lean: float = 0.0, k: float = 1.0, body: tuple = (0, 0, 0),
       neck: tuple = (0, 0, 0), head: tuple = (0, 0, 0), wings: dict | None = None, tail: tuple = (0.0, 0.0),
       tail_low: float = 0.0, feet: tuple | None = None, tucked: bool = False) -> dict:
    """Compact Eisschnepfe pose: drop = crouch (m, the flight lift comes from _flight),
    lean = COG forward lean (deg, + = nose down), k = height squash, body / neck / head = rot (x pitch,
    y, z turn) deg, wings = _wing kwargs, tail = (TAIL.1-2 lift, sideways) deg, tail_low = lower tail
    lift (deg), feet = (forward, up[, tip deg]) of both feet (m), tucked = legs and lower tail folded for flight."""
    pose = {"COG": {"loc": (0, -drop, 0), "rot": (lean, 0, 0), "scale": ca.squash(k)}}
    for bone, rot in (("BODY", body), ("NECK", neck), ("HEAD", head)):
        if any(rot):
            pose[bone] = {"rot": rot}
    if wings:
        pose.update(_wing(**wings))
    if any(tail):
        pose["TAIL.1"] = {"rot": (tail[0], 0, tail[1])}
        pose["TAIL.2"] = {"rot": (tail[0] * 0.6, 0, tail[1])}
    if tucked:
        pose.update(TUCKED)
    if tail_low:
        pose["TAIL_LOW"] = {"rot": (tail_low, 0, 0)}
    if feet:
        pose.update(_feet(*feet))
    return pose


def _flight(clip: str, poses: list[dict]) -> list[dict]:
    """Adds each frame's flight lift to the COG and the foot controls after the pose style (poses are written
    at lift 0), so the lift stays exactly what height_px compensates and the feet fly with the body (feet
    left on the ground hung straight and stiff, user review 2026-09-29)."""
    return [{**pose, "_add": {"COG": {"loc": (0, lift, 0)},
                              **{f"IK_LEG.{s}": {"loc": (0, 0, lift)} for s in "LR"}}}
            for pose, lift in zip(poses, _lifts(clip))]


# --- PERCH: 6 poses x 300 ms = 1.8 s. Wings folded down like icicles, almost motionless: the crest
# shivers, the head turns a little and back.
PERCH_POSES = [
    _p(k=0.995, wings=FOLDED),
    _p(k=1.0, wings=FOLDED, head=(0, 0, 5)),
    _p(k=1.005, wings=FOLDED, head=(3, 0, 8)),
    _p(k=1.003, wings=FOLDED, head=(2, 0, 3)),
    _p(k=1.0, wings=FOLDED, head=(0, 0, -5)),
    _p(k=0.997, wings=FOLDED, head=(0, 0, -2)),
]

# --- HOP: 6 poses x 100 ms (loop), a two-footed hop on the ground with half-open wings for balance.
HALF = dict(upper=(-45, 40), fore=(-10, 40), hand=(-5, 25))
HOP_POSES = [
    _p(drop=0.03, k=0.96, lean=6, wings=HALF),
    _p(drop=0.0, k=1.04, lean=-4, wings=dict(upper=(-30, 30), fore=(-5, 30), hand=(0, 20)), feet=(-0.02, 0.0)),
    _p(k=1.02, wings=HALF, feet=(0.02, 0.05), tail_low=10),
    _p(k=1.0, wings=HALF, feet=(0.03, 0.03), tail_low=6),
    _p(drop=0.02, k=0.97, lean=4, wings=HALF),
    _p(drop=0.01, k=0.99, wings=HALF),
]

# --- TAKEOFF: 6 poses (0.6 s): crouch, spring with the wings high, two beats up to the flight lift.
TAKEOFF_POSES = _flight("takeoff", [
    _p(drop=0.04, k=0.95, lean=10, wings=FOLDED),
    _p(drop=0.0, k=1.05, lean=-6, body=(10, 0, 0), wings=dict(upper=(15, -5), fore=(5, 0)), feet=(-0.02, 0.0)),
    _p(wings=dict(upper=(-65, 5), fore=(-15, 0), hand=(-10, 0)), feet=(-0.04, -0.06, -15), tail_low=15),
    _p(wings=dict(upper=(-10, 25), fore=(-10, 30), hand=(0, 15)), tucked=True),
    _p(wings=dict(upper=(-75, 10), fore=(-15, 5), hand=(-15, 5)), tucked=True),
    _p(wings=LEVEL, tucked=True),
])

# --- FLAP: 6 poses x 100 ms (loop): top, early down, level, bottom, folded recovery, up.
FLAP_POSES = _flight("flap", [
    _p(wings=dict(upper=(10, -5), fore=(5, 0), hand=(5, 0)), tucked=True, feet=(-0.08, 0.16, 0)),
    _p(wings=dict(upper=(-20, 0), fore=(-5, 0)), tucked=True, feet=(-0.09, 0.14, -10)),
    _p(drop=-0.01, wings=dict(upper=(-45, 5), fore=(-10, 0), hand=(-10, 0)), tucked=True, feet=(-0.1, 0.12, -15)),
    _p(drop=-0.02, wings=dict(upper=(-75, 10), fore=(-15, 5), hand=(-15, 5)), tucked=True, feet=(-0.11, 0.11, -20)),
    _p(drop=-0.01, wings=dict(upper=(-40, 35), fore=(-20, 45), hand=(-10, 30)), tucked=True, feet=(-0.09, 0.14, -10)),
    _p(wings=dict(upper=(-10, 20), fore=(-5, 20), hand=(0, 10)), tucked=True, feet=(-0.07, 0.17, 5)),
])

# --- GLIDE: 4 poses x 200 ms (loop): wings level, the hands flex, a slow bank.
GLIDE_POSES = _flight("glide", [
    _p(wings=dict(upper=(-35, 0), hand=(0, 0)), tucked=True, body=(0, 0, 2), feet=(-0.12, 0.15, -15)),
    _p(wings=dict(upper=(-37, 2), hand=(-5, 3)), tucked=True, body=(0, 0, 4), feet=(-0.125, 0.14, -20)),
    _p(wings=dict(upper=(-35, 0), hand=(0, 0)), tucked=True, body=(0, 0, -2), feet=(-0.12, 0.15, -15)),
    _p(wings=dict(upper=(-33, -2), hand=(5, -3)), tucked=True, body=(0, 0, -4), feet=(-0.115, 0.16, -10)),
])

# --- DIVE (Sturzflug-Stoss): 7 poses (0.8 s). Wings sweep back, the body tips 45 deg nose down, the claws
# reach forward for the strike (the hit), impact, pull up, level.
DIVE_POSES = _flight("dive", [
    _p(wings=LEVEL, tucked=True),
    _p(body=(-30, 0, 0), wings=dict(upper=(-20, 55), fore=(0, 45), hand=(0, 20)), tucked=True,
       feet=(-0.12, 0.18, -20)),
    _p(body=(-45, 0, 0), neck=(-8, 0, 0), wings=dict(upper=(-15, 70), fore=(5, 55), hand=(5, 30)), tucked=True,
       feet=(-0.13, 0.18, -25)),
    _p(body=(-35, 0, 0), head=(-10, 0, 0), wings=dict(upper=(5, -5), fore=(5, 0)), feet=(0.2, 0.02, 25), tail_low=30),
    _p(body=(-25, 0, 0), head=(-12, 0, 0), wings=dict(upper=(0, -10), fore=(5, -5)), feet=(0.18, 0.0, 30), tail_low=30),
    _p(body=(5, 0, 0), wings=dict(upper=(-70, 5), fore=(-15, 0), hand=(-15, 0)), tucked=True, feet=(-0.06, 0.14, -5)),
    _p(wings=LEVEL, tucked=True),
])

# --- FROSTFIEDER (Frostfieder-Hieb): 8 poses (0.8 s) hovering close: rear back, both wings high and
# back, a fast forward sweep that fans the ice shards (the hit), follow through, recover.
FROSTFIEDER_POSES = _flight("frostfieder", [
    _p(wings=LEVEL, tucked=True),
    _p(body=(20, 0, 0), wings=dict(upper=(10, 30), fore=(5, 25), hand=(5, 15)), tucked=True),
    _p(body=(28, 0, 0), wings=dict(upper=(15, 45), fore=(10, 35), hand=(5, 25)), tucked=True),
    _p(body=(-4, 0, 0), wings=dict(upper=(-50, -35), fore=(-10, -30), hand=(-5, -20)), tucked=True),
    _p(body=(-14, 0, 0), wings=dict(upper=(-70, -40), fore=(-15, -35), hand=(-10, -25)), tucked=True),
    _p(body=(-10, 0, 0), wings=dict(upper=(-65, -35), fore=(-15, -30), hand=(-10, -20)), tucked=True),
    _p(body=(-2, 0, 0), wings=dict(upper=(-40, 10), fore=(-10, 10)), tucked=True),
    _p(wings=LEVEL, tucked=True),
])

# --- LAND: 5 poses (0.7 s): level approach, flare with the body up and the feet forward, touch down in a
# crouch, wings folding, perched.
LAND_POSES = _flight("land", [
    _p(wings=LEVEL, tucked=True),
    _p(body=(28, 0, 0), wings=dict(upper=(5, -10), fore=(5, -5)), feet=(0.08, -0.14, 15)),
    _p(drop=0.04, k=0.95, lean=-4, wings=dict(upper=(0, -5), fore=(5, 0))),
    _p(drop=0.02, k=0.98, wings=dict(upper=(-35, 50), fore=(-10, 55), hand=(-5, 35))),
    _p(wings=FOLDED),
])

# --- HURT: 3 poses (0.3 s): jolt back with the wings flung up, flinch, recover (ground-anchored; the game
# lifts it to the current altitude).
HURT_POSES = [
    _p(lean=-15, body=(12, 0, 10), head=(10, 0, 0), wings=dict(upper=(15, -10), fore=(10, 0))),
    _p(drop=0.02, lean=-5, body=(4, 0, -6), wings=dict(upper=(-40, 30), fore=(-10, 30))),
    _p(drop=0.01, wings=HALF),
]

# --- DEATH: 8 poses (1.4 s): a crack of ice, the wings flail, the body tips and crumples on the ground,
# the wings spread limp. From the fall on the bird lies on the ground: those poses are measured so the
# body and the near wing stay on the ground plane (lowest mesh point >= -0.03 m) and are never exaggerated
# by the pose style (a scaled droop pushed the near wing 0.8 m into the ground and out of the frame).
def _grounded(pose: dict) -> dict:
    return {**pose, "_fixed": {}}


DEATH_POSES = [
    _p(lean=-12, body=(10, 0, 8), head=(12, 0, 0), wings=dict(upper=(15, -10), fore=(10, 0))),
    _p(lean=-4, body=(4, 0, -8), wings=dict(upper=(-60, 10), fore=(-20, 0), hand=(-10, 0))),
    _p(drop=0.04, lean=6, body=(-6, 0, 12), wings=dict(upper=(-20, 20), fore=(-5, 20))),
    _grounded(_p(drop=0.06, lean=10, body=(-10, 0, 8), neck=(-15, 0, 0), wings=dict(upper=(-35, 30), fore=(-10, 20)))),
    _grounded(_p(drop=0.06, lean=14, body=(-12, 0, 8), neck=(-25, 0, 0), head=(-15, 0, 10),
                 wings=dict(upper=(-28, 40), fore=(-8, 20)))),
    _grounded(_p(drop=0.07, lean=15, body=(-12, 0, 8), neck=(-30, 0, 0), head=(-20, 0, 12),
                 wings=dict(upper=(-26, 45), fore=(-8, 25)))),
    _grounded(_p(drop=0.07, lean=16, body=(-12, 0, 8), neck=(-32, 0, 0), head=(-22, 0, 12),
                 wings=dict(upper=(-25, 48), fore=(-8, 28)))),
    _grounded(_p(drop=0.07, lean=16, body=(-12, 0, 8), neck=(-32, 0, 0), head=(-22, 0, 12),
                 wings=dict(upper=(-25, 48), fore=(-8, 28)))),
]

ACTION_KEYS = {
    "EISSCHNEPFE_RIG_STRESS": ca.keyed(STRESS_POSES),
    "EISSCHNEPFE_PERCH": ca.keyed(PERCH_POSES, step=4),
    "EISSCHNEPFE_HOP": ca.keyed(HOP_POSES),
    "EISSCHNEPFE_TAKEOFF": ca.keyed(TAKEOFF_POSES),
    "EISSCHNEPFE_FLAP": ca.keyed(FLAP_POSES),
    "EISSCHNEPFE_GLIDE": ca.keyed(GLIDE_POSES, step=4),
    "EISSCHNEPFE_DIVE": ca.keyed(DIVE_POSES),
    "EISSCHNEPFE_FROSTFIEDER": ca.keyed(FROSTFIEDER_POSES),
    "EISSCHNEPFE_LAND": ca.keyed(LAND_POSES, step=4),
    "EISSCHNEPFE_HURT": ca.keyed(HURT_POSES),
    "EISSCHNEPFE_DEATH": ca.keyed(DEATH_POSES, step=4),
}


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, ACTION_KEYS, style)
