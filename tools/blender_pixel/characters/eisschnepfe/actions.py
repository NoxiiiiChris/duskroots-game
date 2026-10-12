"""Eisschnepfe Blender Actions (keying in tools/blender_pixel/creature_actions.py).

On the ground the bird hops: those clips (the hops with their starts, stops and curves, the turns on the spot)
are planned in gaits.py as functions of time and keyed as they are (locomotion quality rule, user
2026-10-01/02). In the air no foot stands, so nothing can slide: the flight clips are written here, the wing
beat as a function of its phase (stroke) sampled at the world's 100 ms beat, with their own transitions
(takeoff, climb, sink, land, flap <-> glide), banked curves and turns in the hover. The perch and its
variants, the attacks, hurt and death are keyed pose by pose.
Pose parts, bone axes, the wing's feather groups and the stance every clip stands on: poses.py.

Flight clips hold the body above the ground anchor by character.json "flight_lift_m" per frame (the game
subtracts it again through height_px and adds its own altitude), so spread and down-stroke wings stay inside
the frame. Read here, never duplicated.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

# its own helpers, loaded fresh from this folder (another character's poses may be cached in a live session)
poses, gaits = ca.local_modules(HERE, ["poses", "gaits"])
_p, FOLDED, HALF, LEVEL = poses.p, poses.FOLDED, poses.HALF, poses.LEVEL
ANIMS = poses.CHAR["animations"]
TWO_PI = 2.0 * math.pi
OCTANT = 45.0


def _raw_wing(upper=(0.0, 0.0), fore=(0.0, 0.0), hand=(0.0, 0.0), sides="LR") -> dict:
    return poses.wing(upper=upper, fore=fore, hand=hand, sides=sides)


def _raw_feet(fwd: float, up: float) -> dict:
    """Foot controls moved from the rig's rest pose (the rig gate's stress poses do not stand on the stance)."""
    return {control: {"loc": (0, fwd, up)} for control in poses.CONTROLS}


# --- RIG STRESS (rig gate only, never exported to the game)
STRESS_POSES = [
    {},                                                                                  # rest (wings raised)
    _raw_wing(upper=(-70, 65), fore=(-15, 70), hand=(-10, 45)),                          # wings folded (perch)
    _raw_wing(upper=(-35, 0)),                                                           # wings level (glide)
    _raw_wing(upper=(-75, -10), fore=(-10, 0)),                                          # down-stroke
    {"BODY": {"rot": (-30, 0, 0)}, "NECK": {"rot": (-10, 0, 0)}, **_raw_wing(upper=(-20, 45), fore=(0, 20))},  # dive
    {"HEAD": {"rot": (0, 0, 35)}, "NECK": {"rot": (8, 0, 10)}},                           # head turn
    {**_raw_feet(-0.06, 0.1), "TAIL_LOW": {"rot": (35, 0, 0)}},                          # legs + lower tail tucked
    {**_raw_wing(upper=(-30, -35), fore=(0, -25), sides="L"), "BODY": {"rot": (0, 0, 15)}},  # frost wing sweep
    {"TAIL.1": {"rot": (15, 0, 12)}, "TAIL.2": {"rot": (10, 0, 12)}, "COG": {"loc": (0, -0.05, 0)}},  # tail + crouch
    poses.wing(upper=(-35, 0), arm=(10, -12), fan=26, lift=14, end=14),                  # feathers fanned, bent up
    poses.wing(upper=(-70, 65), arm=(-10, 15), fore=(-15, 70), hand=(-10, 45), fan=-14, lift=-12, end=-14),  # laid together
]


def _lifts(clip: str) -> list[float]:
    return ANIMS[clip].get("flight_lift_m", [0.0] * len(ANIMS[clip]["sample_frames"]))


def _flight(clip: str, clip_poses: list[dict]) -> list[dict]:
    """Each frame held at its flight lift (poses are written at lift 0, the feet fly with the body)."""
    lifts = _lifts(clip)
    if len(lifts) != len(clip_poses):
        raise ValueError(f"{clip}: {len(clip_poses)} poses, character.json has {len(lifts)}")
    return [poses.lifted(pose, lift) if lift else pose for pose, lift in zip(clip_poses, lifts)]


# --- the wing beat as a function of its phase (0 = the top of the stroke): half the cycle down with the
# wing spread and the feathers bending up against the air, half up with the wrist folded and the feathers
# laid together and hanging.
def stroke(ph: float, amp: float = 1.0, reach: float = 0.0) -> dict:
    """poses.wing keywords at beat phase `ph`; amp scales the stroke's depth, reach sweeps the whole wing
    forward (deg; a hover or a braking beat reaches ahead)."""
    ph %= 1.0
    if ph < 0.5:
        u = ph / 0.5
        s = math.sin(math.pi * u)
        rise = 10.0 - 85.0 * amp * ca_smooth(u)
        return dict(upper=(rise, -5.0 + 15.0 * u - reach), arm=(-6.0 * s, 0.0), fore=(5.0 - 20.0 * u, 5.0 * u),
                    hand=(5.0 - 20.0 * u, 5.0 * u), fan=10.0 + 4.0 * s, lift=14.0 * s, end=12.0 * s)
    u = (ph - 0.5) / 0.5
    fold = math.sin(math.pi * u)
    rise = 10.0 - 85.0 * amp * (1.0 - ca_smooth(u))
    return dict(upper=(rise, 10.0 + 25.0 * fold - 15.0 * u - reach), arm=(-8.0 * fold, 15.0 * fold),
                fore=(-15.0 + 20.0 * u - 5.0 * fold, 5.0 + 40.0 * fold - 5.0 * u),
                hand=(-15.0 + 20.0 * u, 5.0 + 25.0 * fold - 5.0 * u),
                fan=10.0 - 18.0 * fold, lift=-10.0 * fold, end=-12.0 * fold)


def ca_smooth(u: float) -> float:
    u = min(max(u, 0.0), 1.0)
    return u * u * (3.0 - 2.0 * u)


def _fly_feet(ph: float, hang: float = 0.0) -> tuple:
    """The tucked feet lagging the beat (forward, up, tip); hang lets them dangle (a hover, a landing)."""
    lag = math.sin(TWO_PI * (ph - 0.15))
    return (-0.09 - 0.02 * lag + 0.05 * hang, 0.14 - 0.03 * lag - 0.12 * hang, -8.0 - 12.0 * lag + 20.0 * hang)


def flap_pose(ph: float, pitch: float = 0.0, amp: float = 1.0, reach: float = 0.0, hang: float = 0.0,
              roll: float = 0.0, head: tuple = (0, 0, 0), bob: float = 0.02) -> dict:
    """The whole bird at beat phase `ph`: the body rises on the down-stroke, the tail answers it."""
    beat = math.sin(TWO_PI * (ph - 0.1))
    return _p(drop=-bob * beat, body=(pitch, 0, 0), neck=(-0.4 * pitch, 0, 0), head=(head[0] - 0.4 * pitch, 0, head[2]),
              wings=stroke(ph, amp, reach), tail=(-4.0 * beat + 0.3 * pitch, 0.0),
              tail_low=poses.TUCKED_TAIL - 25.0 * hang - 6.0 * beat, feet=_fly_feet(ph, hang), roll=roll)


def glide_pose(u: float, roll: float = 0.0, head: tuple = (0, 0, 0)) -> dict:
    """The glide at phase u of its slow flex: the wings level, the feather tips breathing, a slight bank."""
    w = math.sin(TWO_PI * u)
    return _p(body=(0, 0, 3.0 * w), head=head, roll=roll,
              wings=dict(upper=(-35.0 + 2.0 * w, 2.0 * w), arm=(4.0, -6.0), hand=(4.0 * w, -3.0 * w),
                         fan=12.0 + 3.0 * math.cos(TWO_PI * u), lift=6.0 + 4.0 * w, end=8.0 + 5.0 * w),
              tail=(2.0 * w, -2.0 * w), feet=(-0.12 - 0.005 * w, 0.15 - 0.01 * w, -15.0 - 5.0 * w), tail_low=poses.TUCKED_TAIL)


def _banked(pose_at, count: int, side: float, bank: float, head_turn: float) -> list[dict]:
    """A curve in the air: `count` poses that turn an octant to the left (side +1) or right (-1); the bird
    banks into it, the head leads, and the body has turned a little further with each pose (the next clip
    shows it in the new direction)."""
    out = []
    for i in range(count):
        share = math.sin(math.pi * (i + 0.5) / count)
        pose = pose_at(i / count, roll=-side * bank * share, head=(0, 0, side * head_turn * share))
        out.append(poses.turned(pose, side * OCTANT * i / count, feet=True))
    return out


# --- PERCH: 6 poses x 300 ms = 1.8 s. Wings folded down like icicles, almost motionless: it breathes, the
# crest shivers, the head turns a little and back, the feather tips settle.
def _perch(k: float = 1.0, head: tuple = (0, 0, 0), neck: tuple = (0, 0, 0), settle: float = 0.0,
           tail: tuple = (0.0, 0.0), **more) -> dict:
    wings = {**FOLDED, "fan": FOLDED["fan"] + settle, "end": FOLDED["end"] - settle}
    return _p(k=k, head=head, neck=neck, wings=more.pop("wings", wings), tail=tail, **more)


PERCH_POSES = [
    _perch(k=0.995),
    _perch(k=1.0, head=(0, 0, 5), settle=1.0, tail=(1, 0)),
    _perch(k=1.006, head=(3, 0, 9), neck=(2, 0, 2), settle=2.0, tail=(2, 1)),
    _perch(k=1.004, head=(2, 0, 3), neck=(1, 0, 0), settle=1.0, tail=(1, 1)),
    _perch(k=1.0, head=(0, 0, -6), neck=(0, 0, -2), tail=(0, -1)),
    _perch(k=0.997, head=(-1, 0, -2), settle=-1.0),
]

# --- PERCH_PREEN: 8 poses x 200 ms. It turns its head back over the left shoulder, lifts that wing a little
# and draws the beak through the feathers twice, then folds it again.
_PREEN_WING = dict(upper=(-58, 48), arm=(6, -6), fore=(-10, 52), hand=(-4, 30), fan=6, lift=4)
PERCH_PREEN_POSES = [
    _perch(head=(0, 0, 14), neck=(0, 0, 8)),
    _perch(head=(-6, 0, 34), neck=(2, 0, 20), body=(0, 0, 5), wing_l=_PREEN_WING),
    _perch(head=(-14, 0, 48), neck=(-4, 0, 28), body=(0, 0, 8), wing_l={**_PREEN_WING, "fan": 12, "lift": 8}),
    _perch(head=(-4, 0, 44), neck=(4, 0, 26), body=(0, 0, 8), wing_l={**_PREEN_WING, "fan": 16, "lift": 2, "end": 6}),
    _perch(head=(-16, 0, 50), neck=(-6, 0, 28), body=(0, 0, 8), wing_l={**_PREEN_WING, "fan": 10, "lift": 9}),
    _perch(head=(-2, 0, 40), neck=(4, 0, 22), body=(0, 0, 6), wing_l={**_PREEN_WING, "fan": 14, "end": 5}),
    _perch(head=(2, 0, 18), neck=(2, 0, 10), body=(0, 0, 2), wing_l=dict(upper=(-66, 58), fore=(-13, 62), hand=(-8, 38))),
    _perch(k=0.997),
]

# --- PERCH_SHAKE: 6 poses x 100 ms. It shakes the rime off: the body twists left and right, the wings lift
# off the flanks and their feathers rattle, then everything settles.
_SHAKE_WING = dict(upper=(-58, 50), fore=(-10, 56), hand=(-6, 34), fan=8, lift=6, end=4)
PERCH_SHAKE_POSES = [
    _perch(drop=0.01, k=0.985, head=(-4, 0, 0)),
    _perch(k=1.01, body=(0, 0, 9), head=(2, 0, -12), roll=4, wings={**_SHAKE_WING, "lift": 10, "end": 10}, tail=(6, 8)),
    _perch(k=1.015, body=(0, 0, -9), head=(2, 0, 12), roll=-4, wings={**_SHAKE_WING, "fan": 14, "lift": -4, "end": -8}, tail=(6, -8)),
    _perch(k=1.01, body=(0, 0, 7), head=(0, 0, -9), roll=3, wings={**_SHAKE_WING, "fan": 10, "lift": 8, "end": 8}, tail=(4, 6)),
    _perch(k=1.0, body=(0, 0, -4), head=(0, 0, 5), roll=-1, wings=dict(upper=(-64, 58), fore=(-12, 62), hand=(-8, 40), fan=-2), tail=(2, -3)),
    _perch(k=0.992, settle=-1.0),
]

# --- PERCH_STRETCH: 8 poses x 200 ms. The right wing and the right foot stretch out and back together, the
# feathers fan wide, the body leans away; then it folds up again.
PERCH_STRETCH_POSES = [
    _perch(body=(0, 0, 3), head=(0, 0, 6)),
    _perch(body=(0, 0, 6), roll=-3, head=(2, 0, 10), wing_r=dict(upper=(-52, 44), arm=(4, 6), fore=(-6, 40), hand=(-2, 22), fan=4)),
    _perch(body=(0, 0, 8), roll=-6, head=(4, 0, 12), feet={"R": (-0.05, 0.03, 20)},
           wing_r=dict(upper=(-46, 34), arm=(8, 16), fore=(0, 14), hand=(4, 4), fan=14, lift=4)),
    _perch(body=(0, 0, 9), roll=-8, head=(6, 0, 12), neck=(4, 0, 0), feet={"R": (-0.09, 0.05, 32)},
           wing_r=dict(upper=(-50, 30), arm=(10, 22), fore=(4, 2), hand=(6, -4), fan=24, lift=8, end=8), tail=(4, -6)),
    _perch(body=(0, 0, 9), roll=-8, head=(7, 0, 10), neck=(5, 0, 0), feet={"R": (-0.1, 0.05, 36)},
           wing_r=dict(upper=(-52, 30), arm=(10, 24), fore=(4, 0), hand=(6, -6), fan=27, lift=10, end=11), tail=(5, -7)),
    _perch(body=(0, 0, 6), roll=-5, head=(3, 0, 8), feet={"R": (-0.05, 0.04, 18)},
           wing_r=dict(upper=(-50, 38), arm=(6, 12), fore=(-4, 26), hand=(0, 12), fan=12, lift=2)),
    _perch(body=(0, 0, 2), roll=-1, head=(0, 0, 3), wing_r=dict(upper=(-62, 56), fore=(-12, 58), hand=(-7, 36), fan=-4)),
    _perch(k=0.997),
]

# --- PERCH_LISTEN: 6 poses x 200 ms. Something stirs: the neck stretches, the head cocks to one side, then
# to the other, the wings lift a finger's width, and it sinks back into the icicle.
_ALERT_WING = dict(upper=(-66, 60), fore=(-14, 64), hand=(-9, 40), fan=-8)
PERCH_LISTEN_POSES = [
    _perch(drop=-0.01, k=1.01, neck=(6, 0, 0), head=(4, 0, 0)),
    _perch(drop=-0.015, k=1.02, neck=(10, 0, 8), head=(6, 12, 16), wings=_ALERT_WING, tail=(3, 0)),
    _perch(drop=-0.015, k=1.02, neck=(10, 0, 10), head=(4, 16, 20), wings=_ALERT_WING, tail=(3, 0)),
    _perch(drop=-0.015, k=1.02, neck=(10, 0, -8), head=(6, -12, -18), wings=_ALERT_WING, tail=(3, 0)),
    _perch(drop=-0.005, k=1.01, neck=(5, 0, -3), head=(2, -4, -6)),
    _perch(k=0.997),
]

# --- TAKEOFF: 6 poses (0.6 s): crouch, spring with the wings thrown high (the feet leave the ground on this
# pose), then two deep beats that carry it up to the flight lift, the body steep, the feet drawn up.
TAKEOFF_POSES = _flight("takeoff", [
    _p(drop=0.05, lean=10, head=(6, 0, 0), wings=dict(upper=(-50, 44), fore=(-10, 46), hand=(-6, 28), fan=2), tail_low=-6),
    _p(drop=-0.03, lean=-8, body=(14, 0, 0), wings=dict(upper=(18, -8), arm=(4, -4), fore=(6, 0), hand=(6, 0), fan=16, lift=-8, end=-8),
       feet=(-0.02, 0.0, 16), tail_low=8),
    flap_pose(0.42, pitch=24, amp=1.05, hang=0.8),
    flap_pose(0.8, pitch=26, amp=1.05, hang=0.4),
    flap_pose(0.2, pitch=24, amp=1.05, hang=0.1),
    flap_pose(0.42, pitch=22, amp=1.05),
])

# --- CLIMB: 6 poses x 100 ms (loop): the takeoff's beat held, body steep, strokes deep.
CLIMB_POSES = _flight("climb", [flap_pose(0.42 + (i + 1) / 6.0, pitch=22, amp=1.05, bob=0.03) for i in range(6)])

# --- FLAP: 6 poses x 100 ms (loop): top, early down, level, bottom, folded recovery, up.
FLAP_POSES = _flight("flap", [flap_pose(i / 6.0) for i in range(6)])

# --- GLIDE: 8 poses x 100 ms (loop): wings level, the feather tips breathe, a slow bank from side to side.
GLIDE_POSES = _flight("glide", [glide_pose(i / 8.0) for i in range(8)])

# --- HOVER: 4 poses x 100 ms (loop): standing in the air in front of its prey, the body upright, short
# fast beats that reach forward, the feet and the lower tail hanging.
HOVER_POSES = _flight("hover", [flap_pose(i / 4.0, pitch=34, amp=0.75, reach=18, hang=0.7, bob=0.015) for i in range(4)])

# --- SINK: 4 poses x 100 ms (loop): the way down to its perch, wings held high in a V, the feathers
# spilling the air, the feet let down.
SINK_POSES = _flight("sink", [
    _p(drop=0.01 * math.sin(TWO_PI * i / 4.0), body=(10, 0, 0), head=(-8, 0, 0),
       wings=dict(upper=(-8 + 3 * math.sin(TWO_PI * i / 4.0), 6), arm=(6, -4), fore=(4, 8), hand=(6, 4), fan=18,
                  lift=-8 - 4 * math.cos(TWO_PI * i / 4.0), end=-8 - 5 * math.cos(TWO_PI * i / 4.0)),
       feet=(-0.02, 0.05 + 0.01 * math.sin(TWO_PI * i / 4.0), 14), tail_low=14, tail=(8, 0))
    for i in range(4)])

# --- LAND: 6 poses (0.6 s) out of the sink: flare with the body up and the feet reaching forward, a braking
# beat, touch down in a crouch (the feet meet the ground on this pose), the wings fold in two steps, perched.
LAND_POSES = _flight("land", [
    _p(body=(22, 0, 0), head=(-14, 0, 0), wings=dict(upper=(4, -14), arm=(8, -8), fore=(6, -6), hand=(8, 0), fan=20, lift=-6, end=-6),
       feet=(0.03, 0.02, -14), tail_low=4, tail=(12, 0)),
    _p(body=(30, 0, 0), head=(-20, 0, 0), wings=dict(upper=(-34, -20), arm=(-4, -8), fore=(-6, -4), hand=(-6, 0), fan=22, lift=12, end=12),
       feet=(0.06, 0.0, -18), tail_low=-4, tail=(16, 0)),
    _p(body=(24, 0, 0), head=(-16, 0, 0), wings=dict(upper=(-6, -6), arm=(6, -4), fore=(4, 4), hand=(6, 4), fan=18, lift=-8, end=-8),
       feet=(0.04, 0.0, -8), tail_low=-6, tail=(12, 0)),
    _p(drop=0.05, lean=-3, k=0.96, body=(6, 0, 0), wings=dict(upper=(-10, 4), fore=(2, 14), hand=(4, 8), fan=10, lift=-10, end=-10),
       tail_low=-8, tail=(6, 0)),
    _p(drop=0.02, k=0.985, wings=dict(upper=(-42, 44), fore=(-10, 50), hand=(-5, 32), fan=-2), tail=(2, 0)),
    _p(wings=FOLDED),
])

# --- curves in the air (an octant each): banked into the turn, the head leading.
FLAP_LEFT_POSES = _flight("flap_left", _banked(flap_pose, 6, 1.0, 22.0, 14.0))
FLAP_RIGHT_POSES = _flight("flap_right", _banked(flap_pose, 6, -1.0, 22.0, 14.0))
GLIDE_LEFT_POSES = _flight("glide_left", _banked(lambda u, **kw: glide_pose(u * 0.5, **kw), 4, 1.0, 28.0, 12.0))
GLIDE_RIGHT_POSES = _flight("glide_right", _banked(lambda u, **kw: glide_pose(u * 0.5, **kw), 4, -1.0, 28.0, 12.0))


def _hover_turn(side: float) -> list[dict]:
    """An octant in the hover, in a fight: one beat, the head snaps round first, the body follows."""
    return [poses.turned(flap_pose(0.0, pitch=34, amp=0.75, reach=18, hang=0.7, roll=-side * 8, head=(0, 0, side * 26)), 0.0, feet=True),
            poses.turned(flap_pose(0.5, pitch=34, amp=0.75, reach=18, hang=0.7, roll=-side * 12, head=(0, 0, side * 14)),
                         side * OCTANT * 0.5, feet=True)]


HOVER_TURN_LEFT_POSES = _flight("hover_turn_left", _hover_turn(1.0))
HOVER_TURN_RIGHT_POSES = _flight("hover_turn_right", _hover_turn(-1.0))

# --- FLAP_TO_GLIDE / GLIDE_TO_FLAP: 3 poses each: the last beat runs out into the level wing; out of the
# glide the wings lift and the first stroke comes down.
FLAP_TO_GLIDE_POSES = _flight("flap_to_glide", [
    flap_pose(0.0, amp=0.8),
    flap_pose(0.22, amp=0.7),
    _p(wings=dict(upper=(-40, 2), arm=(2, -4), fan=14, lift=12, end=12), tucked=True, feet=(-0.11, 0.15, -14)),
])
GLIDE_TO_FLAP_POSES = _flight("glide_to_flap", [
    _p(wings=dict(upper=(-24, -2), arm=(6, -6), fan=12, lift=-2, end=-4), tucked=True, feet=(-0.11, 0.15, -12)),
    flap_pose(0.9, amp=0.9),
    flap_pose(0.97),
])

# --- flight variants (now and then while it circles; each starts and ends on the glide)
# FLY_DIP: 5 poses: it sags, the wings flung up, and catches itself with one deep beat.
FLY_DIP_POSES = _flight("fly_dip", [
    _p(drop=0.03, body=(-6, 0, 0), wings=dict(upper=(-10, 4), arm=(8, -4), fan=16, lift=-10, end=-10), tucked=True, feet=(-0.1, 0.1, 6)),
    _p(drop=0.07, body=(-10, 0, 4), head=(8, 0, 0), wings=dict(upper=(6, 8), arm=(8, 0), fore=(4, 6), fan=18, lift=-14, end=-14),
       tucked=True, feet=(-0.08, 0.07, 14), tail=(10, 0)),
    flap_pose(0.3, amp=1.1, pitch=6),
    flap_pose(0.5, amp=1.1, pitch=8),
    _p(drop=-0.01, wings=dict(upper=(-40, 4), fan=13, lift=10, end=10), tucked=True, feet=(-0.11, 0.15, -14)),
])
# FLY_CRY: 6 poses: the neck stretches forward and down, the crest up, the wings held stiff: its call.
_CRY_WING = dict(upper=(-30, -4), arm=(6, -8), fan=16, lift=8, end=10)
FLY_CRY_POSES = _flight("fly_cry", [
    _p(neck=(4, 0, 0), head=(6, 0, 0), wings=LEVEL, tucked=True),
    _p(body=(-4, 0, 0), neck=(-10, 0, 0), head=(-12, 0, 0), wings=_CRY_WING, tucked=True, tail=(6, 0)),
    _p(body=(-6, 0, 0), neck=(-16, 0, 0), head=(-6, 0, 0), k=1.02, wings={**_CRY_WING, "fan": 20}, tucked=True, tail=(8, 0)),
    _p(body=(-6, 0, 0), neck=(-14, 0, 3), head=(-10, 0, 4), k=1.02, wings={**_CRY_WING, "fan": 18, "lift": 10}, tucked=True, tail=(8, 0)),
    _p(body=(-3, 0, 0), neck=(-6, 0, 0), head=(-4, 0, 0), wings=_CRY_WING, tucked=True, tail=(4, 0)),
    _p(wings=LEVEL, tucked=True),
])
# FLY_SHAKE: 5 poses: a shiver runs out through the crystal feathers, wing after wing.
FLY_SHAKE_POSES = _flight("fly_shake", [
    _p(wings=LEVEL, tucked=True, roll=3),
    _p(roll=6, body=(0, 0, 4), wing_l=dict(upper=(-30, 0), arm=(6, -6), fan=22, lift=14, end=14),
       wing_r=dict(upper=(-38, 2), arm=(2, -4), fan=6, lift=-4, end=-8), tucked=True, tail=(0, 6)),
    _p(roll=-6, body=(0, 0, -4), wing_r=dict(upper=(-30, 0), arm=(6, -6), fan=22, lift=14, end=14),
       wing_l=dict(upper=(-38, 2), arm=(2, -4), fan=6, lift=-4, end=-8), tucked=True, tail=(0, -6)),
    _p(roll=3, body=(0, 0, 2), wings=dict(upper=(-34, 0), arm=(4, -6), fan=18, lift=-2, end=-10), tucked=True, tail=(0, 3)),
    _p(wings=LEVEL, tucked=True),
])

# --- DIVE (Sturzflug-Stoss): 7 poses (0.8 s). Wings sweep back with the feathers laid together, the body
# tips 45 deg nose down, the claws reach forward for the strike (the hit) while the wings snap open to
# brake, impact, pull up, level.
_STOOP_1 = dict(upper=(-20, 55), arm=(-4, 10), fore=(0, 45), hand=(0, 20), fan=-10, lift=-4, end=-6)
_STOOP_2 = dict(upper=(-15, 70), arm=(-6, 14), fore=(5, 55), hand=(5, 30), fan=-14, lift=-6, end=-10)
_STRIKE_WING = dict(upper=(8, -8), arm=(6, -6), fore=(5, 0), hand=(4, 0), fan=22, lift=-10, end=-12)
_PULL_UP = dict(upper=(-70, 5), arm=(-6, 0), fore=(-15, 0), hand=(-15, 0), fan=14, lift=14, end=14)


def _dive(rolls: tuple) -> list[dict]:
    """The dive with the body rolled by `rolls` degrees through its approach (a twist), level again for
    the strike."""
    return [
        _p(wings=LEVEL, tucked=True, roll=rolls[0]),
        _p(body=(-30, 0, 0), wings=_STOOP_1, tucked=True, feet=(-0.12, 0.18, -20), roll=rolls[1], tail=(-6, 0)),
        _p(body=(-45, 0, 0), neck=(-8, 0, 0), wings=_STOOP_2, tucked=True, feet=(-0.13, 0.18, -25), roll=rolls[2], tail=(-10, 0)),
        _p(body=(-35, 0, 0), head=(-10, 0, 0), wings=_STRIKE_WING, feet=(0.2, 0.02, 25), tail_low=30, tail=(10, 0)),
        _p(body=(-25, 0, 0), head=(-12, 0, 0), wings={**_STRIKE_WING, "upper": (0, -12), "lift": 4, "end": 6}, feet=(0.18, 0.0, 30),
           tail_low=30, tail=(6, 0)),
        _p(body=(5, 0, 0), wings=_PULL_UP, tucked=True, feet=(-0.06, 0.14, -5)),
        _p(wings=LEVEL, tucked=True),
    ]


DIVE_POSES = _flight("dive", _dive((0, 0, 0)))
# DIVE_SPIRAL: the same stoop with a twist: it rolls onto its left wing, then whips over onto the right
# before it strikes (a full corkscrew does not read in two poses, and the legs' controls do not follow one).
DIVE_SPIRAL_POSES = _flight("dive_spiral", _dive((-25, -60, 45)))

# --- FROSTFIEDER (Frostfieder-Hieb): 8 poses (0.8 s) hovering close: rear back, the wings high and back with
# the feathers laid together, a fast forward sweep in which they fan wide (the hit), follow through, recover.
_WIND_1 = dict(upper=(10, 30), arm=(4, 8), fore=(5, 25), hand=(5, 15), fan=-6, lift=-6, end=-8)
_WIND_2 = dict(upper=(15, 45), arm=(6, 12), fore=(10, 35), hand=(5, 25), fan=-12, lift=-8, end=-12)
_SWEEP_1 = dict(upper=(-50, -35), arm=(-4, -10), fore=(-10, -30), hand=(-5, -20), fan=20, lift=14, end=16)
_SWEEP_2 = dict(upper=(-70, -40), arm=(-6, -12), fore=(-15, -35), hand=(-10, -25), fan=27, lift=6, end=4)
_SWEEP_3 = dict(upper=(-65, -35), arm=(-4, -10), fore=(-15, -30), hand=(-10, -20), fan=24, lift=-4, end=-8)
_RECOVER = dict(upper=(-40, 10), fore=(-10, 10), fan=12, lift=4, end=4)
FROSTFIEDER_POSES = _flight("frostfieder", [
    _p(wings=LEVEL, tucked=True),
    _p(body=(20, 0, 0), wings=_WIND_1, tucked=True),
    _p(body=(28, 0, 0), head=(-8, 0, 0), wings=_WIND_2, tucked=True, tail=(8, 0)),
    _p(body=(-4, 0, 0), wings=_SWEEP_1, tucked=True, tail=(-4, 0)),
    _p(body=(-14, 0, 0), head=(6, 0, 0), wings=_SWEEP_2, tucked=True, tail=(-8, 0)),
    _p(body=(-10, 0, 0), head=(4, 0, 0), wings=_SWEEP_3, tucked=True, tail=(-6, 0)),
    _p(body=(-2, 0, 0), wings=_RECOVER, tucked=True),
    _p(wings=LEVEL, tucked=True),
])


def _one_wing(side: str) -> list[dict]:
    """The frost beat with one wing: the body winds up away from it, the wing comes round flat like a blade,
    the other wing thrown back for balance. `side`: the striking wing."""
    turn = 1.0 if side == "L" else -1.0          # + turns the body to its left
    blow, other = ("wing_l", "wing_r") if side == "L" else ("wing_r", "wing_l")
    back = dict(upper=(-30, 20), arm=(0, 6), fore=(-4, 16), hand=(0, 8), fan=6)
    return [
        _p(wings=LEVEL, tucked=True),
        _p(body=(12, 0, 10 * turn), roll=6 * turn, head=(0, 0, -8 * turn), tucked=True, **{blow: _WIND_1, other: LEVEL}),
        _p(body=(16, 0, 20 * turn), roll=10 * turn, head=(-4, 0, -16 * turn), tucked=True, tail=(6, -8 * turn),
           **{blow: _WIND_2, other: dict(upper=(-38, -10), arm=(4, -8), fan=14, lift=6, end=6)}),
        _p(body=(0, 0, -8 * turn), roll=-8 * turn, head=(2, 0, 6 * turn), tucked=True, tail=(-2, 6 * turn),
           **{blow: {**_SWEEP_1, "upper": (-34, -40)}, other: back}),
        _p(body=(-8, 0, -22 * turn), roll=-14 * turn, head=(4, 0, 12 * turn), tucked=True, tail=(-6, 12 * turn),
           **{blow: {**_SWEEP_2, "upper": (-44, -52)}, other: {**back, "upper": (-26, 32)}}),
        _p(body=(-6, 0, -18 * turn), roll=-10 * turn, head=(2, 0, 10 * turn), tucked=True, tail=(-4, 9 * turn),
           **{blow: {**_SWEEP_3, "upper": (-46, -44)}, other: {**back, "upper": (-28, 26)}}),
        _p(body=(-2, 0, -6 * turn), roll=-3 * turn, tucked=True, **{blow: _RECOVER, other: _RECOVER}),
        _p(wings=LEVEL, tucked=True),
    ]


FROSTFIEDER_LEFT_POSES = _flight("frostfieder_left", _one_wing("L"))
FROSTFIEDER_RIGHT_POSES = _flight("frostfieder_right", _one_wing("R"))

# --- EISSPLITTER (Eissplitter-Salve): 10 poses (1.0 s) hovering at a distance. Telegraph (0.6 s): it rears,
# the wings rise and draw back and their feathers fan out one step after the other, a quiver; then both wings
# whip forward and fling the shards (the hit), follow through, recover.
EISSPLITTER_POSES = _flight("eissplitter", [
    _p(wings=LEVEL, tucked=True),
    _p(body=(10, 0, 0), wings=dict(upper=(-10, 10), arm=(6, 4), fore=(4, 8), hand=(4, 4), fan=14, lift=4, end=4), tucked=True),
    _p(body=(18, 0, 0), head=(-6, 0, 0), wings=dict(upper=(6, 22), arm=(8, 8), fore=(6, 14), hand=(6, 8), fan=19, lift=8, end=8), tucked=True, tail=(6, 0)),
    _p(body=(24, 0, 0), head=(-10, 0, 0), wings=dict(upper=(16, 32), arm=(10, 10), fore=(8, 18), hand=(8, 10), fan=24, lift=12, end=12), tucked=True, tail=(10, 0)),
    _p(body=(26, 0, 0), head=(-12, 0, 0), k=1.02, wings=dict(upper=(18, 36), arm=(10, 12), fore=(8, 20), hand=(8, 12), fan=27, lift=14, end=16), tucked=True, tail=(12, 0)),
    _p(body=(25, 0, 0), head=(-12, 0, 0), k=1.03, wings=dict(upper=(17, 34), arm=(10, 12), fore=(8, 20), hand=(8, 12), fan=25, lift=10, end=10), tucked=True, tail=(12, 0)),
    _p(body=(-8, 0, 0), head=(8, 0, 0), wings=dict(upper=(-36, -30), arm=(-6, -12), fore=(-10, -24), hand=(-8, -18), fan=27, lift=-12, end=-16), tucked=True, tail=(-6, 0)),
    _p(body=(-16, 0, 0), head=(10, 0, 0), wings=dict(upper=(-58, -38), arm=(-6, -12), fore=(-14, -30), hand=(-10, -22), fan=20, lift=-6, end=-8), tucked=True, tail=(-10, 0)),
    _p(body=(-6, 0, 0), wings=_RECOVER, tucked=True),
    _p(wings=LEVEL, tucked=True),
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
# body and the near wing stay on the ground plane (lowest mesh point >= -0.03 m; their drop is the old
# one less the stance's) and are never exaggerated by the pose style.
def _grounded(pose: dict) -> dict:
    return {**pose, "_fixed": {}}


_LIE = 0.03 - poses.STANCE_DROP      # the lying poses keep the height they were measured at
DEATH_POSES = [
    _p(lean=-12, body=(10, 0, 8), head=(12, 0, 0), wings=dict(upper=(15, -10), fore=(10, 0))),
    _p(lean=-4, body=(4, 0, -8), wings=dict(upper=(-60, 10), fore=(-20, 0), hand=(-10, 0))),
    _p(drop=0.04, lean=6, body=(-6, 0, 12), wings=dict(upper=(-20, 20), fore=(-5, 20))),
    _grounded(_p(drop=0.03 + _LIE, lean=10, body=(-10, 0, 8), neck=(-15, 0, 0), wings=dict(upper=(-35, 30), fore=(-10, 20)))),
    _grounded(_p(drop=0.03 + _LIE, lean=14, body=(-12, 0, 8), neck=(-25, 0, 0), head=(-15, 0, 10),
                 wings=dict(upper=(-28, 40), fore=(-8, 20)))),
    _grounded(_p(drop=0.04 + _LIE, lean=15, body=(-12, 0, 8), neck=(-30, 0, 0), head=(-20, 0, 12),
                 wings=dict(upper=(-26, 45), fore=(-8, 25)))),
    _grounded(_p(drop=0.04 + _LIE, lean=16, body=(-12, 0, 8), neck=(-32, 0, 0), head=(-22, 0, 12),
                 wings=dict(upper=(-25, 48), fore=(-8, 28)))),
    _grounded(_p(drop=0.04 + _LIE, lean=16, body=(-12, 0, 8), neck=(-32, 0, 0), head=(-22, 0, 12),
                 wings=dict(upper=(-25, 48), fore=(-8, 28)))),
]

_CLIPS = {"PERCH": PERCH_POSES, "PERCH_PREEN": PERCH_PREEN_POSES, "PERCH_SHAKE": PERCH_SHAKE_POSES,
          "PERCH_STRETCH": PERCH_STRETCH_POSES, "PERCH_LISTEN": PERCH_LISTEN_POSES, "TAKEOFF": TAKEOFF_POSES,
          "CLIMB": CLIMB_POSES, "FLAP": FLAP_POSES, "GLIDE": GLIDE_POSES, "HOVER": HOVER_POSES, "SINK": SINK_POSES,
          "LAND": LAND_POSES, "FLAP_LEFT": FLAP_LEFT_POSES, "FLAP_RIGHT": FLAP_RIGHT_POSES,
          "GLIDE_LEFT": GLIDE_LEFT_POSES, "GLIDE_RIGHT": GLIDE_RIGHT_POSES, "HOVER_TURN_LEFT": HOVER_TURN_LEFT_POSES,
          "HOVER_TURN_RIGHT": HOVER_TURN_RIGHT_POSES, "FLAP_TO_GLIDE": FLAP_TO_GLIDE_POSES,
          "GLIDE_TO_FLAP": GLIDE_TO_FLAP_POSES, "FLY_DIP": FLY_DIP_POSES, "FLY_CRY": FLY_CRY_POSES,
          "FLY_SHAKE": FLY_SHAKE_POSES, "DIVE": DIVE_POSES, "DIVE_SPIRAL": DIVE_SPIRAL_POSES,
          "FROSTFIEDER": FROSTFIEDER_POSES, "FROSTFIEDER_LEFT": FROSTFIEDER_LEFT_POSES,
          "FROSTFIEDER_RIGHT": FROSTFIEDER_RIGHT_POSES, "EISSPLITTER": EISSPLITTER_POSES, "HURT": HURT_POSES,
          "DEATH": DEATH_POSES}
# timeline frames between two keys (default creature_gait.KEY_GAP)
KEY_STEP = {"PERCH": 4, "PERCH_PREEN": 4, "PERCH_STRETCH": 4, "PERCH_LISTEN": 4, "DEATH": 4}


def action_keys() -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}: the keyed clips and the planned hops (gaits.py)."""
    keys = {f"{gaits.PREFIX}_{name}": ca.keyed(clip, KEY_STEP.get(name, gaits.KEY_GAP)) for name, clip in _CLIPS.items()}
    keys[f"{gaits.PREFIX}_RIG_STRESS"] = ca.keyed(STRESS_POSES)
    for name, clip in gaits.CLIPS.items():
        if len(ANIMS.get(name, {}).get("frame_durations_ms", [])) != clip.poses:
            raise ValueError(f"{name}: character.json is stale, run tools/blender_pixel/gait_specs.py eisschnepfe")
        keys[ANIMS[name]["action"]] = ca.keyed([{**gaits.pose_at(name, t), "_fixed": True} for t in clip.starts()])
    return keys


def planned_frames() -> dict[str, list[int]]:
    """Action name -> key frames of the planned clips (the legs' reach is checked on them after the build)."""
    return {ANIMS[name]["action"]: ANIMS[name]["sample_frames"] for name, clip in gaits.CLIPS.items() if clip.motion}


def travel(anim: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right], so the planted
    feet of a planned clip stay put (creature_motion.py measures the feet against it)."""
    return gaits.travel(anim)


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, action_keys(), style)
