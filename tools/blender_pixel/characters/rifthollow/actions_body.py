"""Rifthollow body-state clips (user request 2026-09-30, second batch).

Wading and trudging gaits (in place, like the walk), stagger and knockback
for the fragment mobs' status effects, death and respawn, and the
breaststroke swim (character.json "extras" water_level and "submerged"). Stepped keys 3 timeline frames apart.
"""
from __future__ import annotations

import copy

from pose_kit import _arm, _foot, _limb, _walk_phase, spaced_keys


# --- WADE (shallow water): the walk's footfall, but the swing foot lifts high
# out of the water, short strides, arms held out for balance.
WADE_LIFT = 2.2          # swing-foot lift over the walk's
WADE_STRIDE = 0.8        # stride over the walk's
WADE_ARM_OUT = 32


def _wade_phase(plant: str, swing: str, i: int):
    pose = copy.deepcopy(_walk_phase(plant, swing, i))
    for side in (plant, swing):
        foot = pose[f"IK_FOOT.{side}"]
        x, y, z = foot["loc"]
        foot["loc"] = (x, y * WADE_STRIDE, z * WADE_LIFT if side == swing else z)
    arm_phase = (1.0, 0.5, 0.0, -0.5)[i]
    pose["SPINE"]["rot"] = (8, pose["SPINE"]["rot"][1], pose["SPINE"]["rot"][2])
    pose.update(_arm(plant, -10 * arm_phase, 40, WADE_ARM_OUT))
    pose.update(_arm(swing, 10 * arm_phase, 40, WADE_ARM_OUT))
    return pose


WADE_POSES = [_wade_phase("L", "R", i) for i in range(4)] + [_wade_phase("R", "L", i) for i in range(4)]


def _wade_idle(sway: float, bob: float):
    """Standing in water: arms out above the surface, weight shifting."""
    return {"COG": {"loc": (0.008 * sway, bob, 0)}, "SPINE": {"rot": (4, 0, -2 * sway)},
            "HEAD": {"rot": (0, 6 * sway, 2 * sway)},
            **_arm("L", 8, 40, WADE_ARM_OUT + 4 * sway), **_arm("R", 8, 40, WADE_ARM_OUT - 4 * sway)}


WADE_IDLE_POSES = [_wade_idle(1, -0.004), _wade_idle(0, 0.004), _wade_idle(-1, -0.004), _wade_idle(0, 0.006)]


# --- TRUDGE (deep snow, mud, swamp): heavy high-knee steps, forward lean,
# deeper bob, elbows bent and swinging wide.
TRUDGE_LIFT = 1.9
TRUDGE_STRIDE = 0.85


def _trudge_phase(plant: str, swing: str, i: int):
    pose = copy.deepcopy(_walk_phase(plant, swing, i))
    for side in (plant, swing):
        foot = pose[f"IK_FOOT.{side}"]
        x, y, z = foot["loc"]
        foot["loc"] = (x, y * TRUDGE_STRIDE, z * TRUDGE_LIFT if side == swing else z)
    cx, cy, cz = pose["COG"]["loc"]
    pose["COG"]["loc"] = (cx, cy * 1.6 - 0.012, cz)
    pose["SPINE"]["rot"] = (12, pose["SPINE"]["rot"][1] * 1.4, pose["SPINE"]["rot"][2])
    pose["HEAD"]["rot"] = (-8, pose["HEAD"]["rot"][1], pose["HEAD"]["rot"][2])
    arm_phase = (1.0, 0.5, 0.0, -0.5)[i]
    pose.update(_arm(plant, -30 * arm_phase, 55, 14))
    pose.update(_arm(swing, 30 * arm_phase, 55, 14))
    return pose


TRUDGE_POSES = [_trudge_phase("L", "R", i) for i in range(4)] + [_trudge_phase("R", "L", i) for i in range(4)]


# --- STAGGER (stunned, loop): the head wobbles round, arms paddle for
# balance, the feet shuffle; pixel stars circle over the head in the game.
def _stagger(side: float, nod: float):
    return {"COG": {"loc": (0.012 * side, -0.02, 0)}, "SPINE": {"rot": (4, 6 * side, 6 * side)},
            "HEAD": {"rot": (nod, -8 * side, 12 * side)},
            **_arm("L", 20 * side, 30, 34 - 10 * side), **_arm("R", -20 * side, 30, 34 + 10 * side),
            **_foot("L", y=0.03 * side, z=0.02 if side > 0 else 0.0), **_foot("R", y=-0.03 * side, z=0.02 if side < 0 else 0.0)}


STAGGER_POSES = [_stagger(1, 4), _stagger(0, 10), _stagger(-1, 4), _stagger(0, -6)]

# --- KNOCKBACK (shoved away by a hit): thrown back, skidding crouch, recover.
KNOCKBACK_POSES = [
    {"COG": {"loc": (0, 0.01, -0.04), "scale": (0.96, 1.04, 0.96)}, "SPINE": {"rot": (-18, 0, 0)},
     "HEAD": {"rot": (14, 0, 0)}, **_foot("L", y=0.06, z=0.03, pitch=16), **_foot("R", y=-0.02),
     **_arm("L", 60, 20, 30), **_arm("R", 60, 20, 30)},
    {"COG": {"loc": (0, -0.06, -0.02), "scale": (1.05, 0.94, 1.05)}, "SPINE": {"rot": (12, 0, 0)},
     "HEAD": {"rot": (-6, 0, 0)}, **_foot("L", y=0.10, pitch=18), **_foot("R", y=-0.05),
     **_arm("L", 25, 30, 40), **_arm("R", 25, 30, 40)},
    {"COG": {"loc": (0, -0.018, 0)}, "SPINE": {"rot": (3, 0, 0)}, **_foot("L", y=0.03),
     **_arm("L", 6, 12, 8), **_arm("R", 6, 12, 8)},
]

# --- DEATH (falls onto the back; the game dissolves the last pose into rift
# pixels). The ROOT tips the body backward round the feet, shifts it so the
# lying body is centred over the anchor and lifts it so the back of the head
# and the heels rest on the ground.
LIE_BACK_TILT = -75       # the big head keeps the chest a little off the ground
LIE_BACK_SHIFT = -0.55    # centres the lying body over the anchor (it tips away from the facing)
LIE_BACK_LIFT = 0.06
DEATH_POSES = [
    # hit: thrown back, a foot steps behind, arms jerk up
    {"ROOT": {"rot": (-8, 0, 0)}, "SPINE": {"rot": (-14, 0, 0)}, "HEAD": {"rot": (-12, 0, 0)},
     **_foot("L", y=-0.06), **_arm("L", 30, 30, 30), **_arm("R", 40, 20, 34)},
    # toppling backward, a leg kicks up, arms flail
    {"ROOT": {"loc": (0, LIE_BACK_SHIFT * 0.35, 0.02), "rot": (-40, 0, 0)}, "SPINE": {"rot": (-6, 0, 0)},
     "HEAD": {"rot": (-10, 0, 0)}, **_foot("R", y=0.08, z=0.06, pitch=20),
     **_arm("L", 80, 20, 40), **_arm("R", 60, 30, 46)},
    # impact on the back: squashed, legs and arms fly up, chin to the chest
    {"ROOT": {"loc": (0, LIE_BACK_SHIFT, LIE_BACK_LIFT - 0.01), "rot": (LIE_BACK_TILT - 3, 0, 0)},
     "COG": {"scale": (1.05, 0.94, 1.05)}, "HEAD": {"rot": (10, 0, 0)},
     **_foot("L", y=0.10, z=0.04, pitch=20), **_foot("R", y=0.12, z=0.05, pitch=20),
     **_arm("L", 60, 30, 50), **_arm("R", 70, 20, 50)},
    # settling: the legs drop, the arms fall out to the sides
    {"ROOT": {"loc": (0, LIE_BACK_SHIFT, LIE_BACK_LIFT + 0.01), "rot": (LIE_BACK_TILT, 0, 0)},
     "HEAD": {"rot": (2, 0, 0)}, **_foot("L", y=0.03, out=0.03), **_foot("R", y=0.04, out=0.03),
     **_limb("L", (20, 0, 70), (20, 0, 0)), **_limb("R", (20, 0, 70), (20, 0, 0))},
    # lying still on the back, limbs spread
    {"ROOT": {"loc": (0, LIE_BACK_SHIFT, LIE_BACK_LIFT), "rot": (LIE_BACK_TILT, 0, 0)},
     "HEAD": {"rot": (-6, 0, 4)}, **_foot("L", out=0.05, yaw=25), **_foot("R", out=0.05, yaw=25),
     **_limb("L", (0, 0, 75), (10, 0, 0)), **_limb("R", (0, 0, 68), (10, 0, 0))},
]

# --- RESPAWN (the figure assembles from rift pixels in the game): curled
# crouch, rising, arms open, settled.
RESPAWN_POSES = [
    {"COG": {"loc": (0, -0.22, 0), "scale": (1.04, 0.95, 1.04)}, "SPINE": {"rot": (42, 0, 0)}, "HEAD": {"rot": (22, 0, 0)},
     **_foot("L", y=0.04), **_foot("R", y=0.04), **_arm("L", 60, 100, -6), **_arm("R", 60, 100, -6)},
    {"COG": {"loc": (0, -0.10, 0)}, "SPINE": {"rot": (18, 0, 0)}, "HEAD": {"rot": (6, 0, 0)},
     **_foot("L", y=0.02), **_foot("R", y=0.02), **_arm("L", 30, 50, 24), **_arm("R", 30, 50, 24)},
    {"COG": {"loc": (0, 0.02, 0), "scale": (0.96, 1.05, 0.96)}, "CHEST": {"rot": (-8, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
     **_limb("L", (0, 0, 60), (0, 0, 20)), **_limb("R", (0, 0, 60), (0, 0, 20))},
    {"COG": {"loc": (0, -0.012, 0)}, "SPINE": {"rot": (2, 0, 0)}, **_arm("L", 4, 10, 8), **_arm("R", 4, 10, 8)},
]

# --- SWIM (breaststroke; character.json "extras" water_level puts a water
# surface at the anchor, "submerged" is the look of the body under it): the
# ROOT lays the body prone at the surface, the head looks ahead. Arms sweep from the glide out and back, tuck
# under the chest and shoot forward; the legs frog-kick. The chest rises on
# the pull and the body surges on the kick.
SWIM_SHIFT = 0.55         # centres the prone body over the anchor (it tips toward the facing)
SWIM_SINK = -0.16         # the back stays above the surface, the belly and the legs below
SWIM_HEAD = -74           # the head lifted to look ahead


def _stroke(tilt: float, lift: float, surge: float, arms: dict, legs: dict, head: float = 0.0):
    return {"ROOT": {"loc": (0, SWIM_SHIFT - surge, SWIM_SINK + lift), "rot": (tilt, 0, 0)},
            "SPINE": {"rot": (-10, 0, 0)}, "HEAD": {"rot": (SWIM_HEAD + head, 0, 0)}, **arms, **legs}


def _both(part) -> dict:
    return {**part("L"), **part("R")}


SWIM_POSES = [
    # glide: stretched out, arms ahead in a narrow V, legs together
    _stroke(76, 0.0, 0.0, _both(lambda s: _limb(s, (0, 0, 145), (5, 0, 0))),
            _both(lambda s: _foot(s, pitch=-60))),
    # outsweep: the hands part wide
    _stroke(74, 0.01, 0.0, _both(lambda s: _limb(s, (0, 0, 110), (10, 0, 0))),
            _both(lambda s: _foot(s, pitch=-60))),
    # pull: arms swept back past the shoulder line, the chest rises, knees start to bend
    _stroke(68, 0.02, 0.0, _both(lambda s: _limb(s, (0, 0, 60), (30, 0, 0))),
            _both(lambda s: _foot(s, y=-0.03, z=0.07, pitch=-40, out=0.02)), 8),
    # tuck: hands under the chin, heels to the seat
    _stroke(64, 0.03, 0.0, _both(lambda s: _limb(s, (30, 0, 30), (115, 0, 0))),
            _both(lambda s: _foot(s, y=-0.09, z=0.15, pitch=-20, out=0.04)), 12),
    # whip: arms shoot forward, feet turned out wide
    _stroke(70, 0.02, 0.0, _both(lambda s: _limb(s, (140, 0, 25), (40, 0, 0))),
            _both(lambda s: _foot(s, y=-0.05, z=0.13, pitch=10, out=0.17, yaw=55)), 5),
    # kick: legs snap together, the body surges ahead
    _stroke(77, 0.0, 0.04, _both(lambda s: _limb(s, (0, 0, 150), (5, 0, 0))),
            _both(lambda s: _foot(s, z=0.03, pitch=-40, out=0.09, yaw=20))),
]

# --- SWIM IDLE (treading water): leaning slightly ahead, sunk to the chest,
# the arms scull wide at the surface in turn, the legs pedal below.
TREAD_TILT = 22
TREAD_SINK = -0.40
TREAD_SHIFT = 0.16
TREAD_SCULL = 35          # arm sweep ahead / back at the surface
TREAD_ARM_OUT = 85
TREAD_PEDAL = 0.07        # foot travel ahead / back and up / down


def _tread(scull: float, bob: float):
    return {"ROOT": {"loc": (0, TREAD_SHIFT, TREAD_SINK + bob), "rot": (TREAD_TILT, 0, 0)},
            "SPINE": {"rot": (-6, 6 * scull, 0)}, "HEAD": {"rot": (-16, -6 * scull, 0)},
            **_limb("L", (TREAD_SCULL * scull, 0, TREAD_ARM_OUT), (15, 0, 0)),
            **_limb("R", (-TREAD_SCULL * scull, 0, TREAD_ARM_OUT), (15, 0, 0)),
            **_foot("L", y=TREAD_PEDAL * scull, z=TREAD_PEDAL * (1 + scull), pitch=-30, out=0.03),
            **_foot("R", y=-TREAD_PEDAL * scull, z=TREAD_PEDAL * (1 - scull), pitch=-30, out=0.03)}


SWIM_IDLE_POSES = [_tread(1, 0.0), _tread(0, 0.02), _tread(-1, 0.0), _tread(0, -0.015)]

KEYS = {
    "RIFTHOLLOW_WADE": spaced_keys(WADE_POSES, 2),
    "RIFTHOLLOW_WADE_IDLE": spaced_keys(WADE_IDLE_POSES),
    "RIFTHOLLOW_TRUDGE": spaced_keys(TRUDGE_POSES, 2),
    "RIFTHOLLOW_STAGGER": spaced_keys(STAGGER_POSES),
    "RIFTHOLLOW_KNOCKBACK": spaced_keys(KNOCKBACK_POSES),
    "RIFTHOLLOW_DEATH": spaced_keys(DEATH_POSES),
    "RIFTHOLLOW_RESPAWN": spaced_keys(RESPAWN_POSES),
    "RIFTHOLLOW_SWIM": spaced_keys(SWIM_POSES, 2),
    "RIFTHOLLOW_SWIM_IDLE": spaced_keys(SWIM_IDLE_POSES),
}
