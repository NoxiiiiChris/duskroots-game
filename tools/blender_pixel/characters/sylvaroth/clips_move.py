"""Sylvaroth movement clips as functions of time (seconds): stance, idle, gaits, charge, turns, emerge,
submerge, stagger and the calming at the end of a boss fight. Envelope key times are the clips' key-pose
start times (character.json frame_durations_ms); loops repeat with the clip length.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

import fx
from creature_actions import FX_KEY, envelope as env, ring, wave
from master_common import smoothstep
from poses import (ANTLER_LAG, antlers, arms, body, burst, fall, feet, flutter, merge, moss, still_antlers,
                   swirl, turned_foot)
from poses import fx as fx_pose

STEP_LIFT = 0.08          # a single weight-shifting step lifts the foot this high (m master)


def _stepping(t: float, window: tuple[float, float], lift: float = STEP_LIFT) -> float:
    """The foot's lift while a step is in the air (between the window's times), else 0."""
    return lift if window[0] < t < window[1] else 0.0


def _step_arc(t: float, window: tuple[float, float], lift: float = STEP_LIFT) -> float:
    """A step as an arc: the foot rises from the window's start and sets down at its end (densely sampled clips)."""
    u = (t - window[0]) / (window[1] - window[0])
    return lift * math.sin(math.pi * u) if 0.0 < u < 1.0 else 0.0


def stance_at(t: float) -> dict:
    """The natural standing pose every clip starts from (the rest reference of the review page)."""
    return merge(body(), arms(), still_antlers(), moss(), feet())


# ---------------------------------------------------------------- IDLE_AMBIENT (loop)
def idle_at(t: float, T: float) -> dict:
    """Primordial breathing: the body rises and the chest opens on the inhale, the stone weight shifts from
    foot to foot, the head drifts; antlers, cape and moss follow late."""
    b = wave(t, T)
    return merge(
        body(rise=0.03 * b, shift=0.025 * wave(t, T, 0.25), spine=(-4 * b, 3 * wave(t, T, 0.4), 0),
             neck=(1.5 * wave(t, T, 0.1), 0, 0), head=(3 * wave(t, T, 0.2), 6 * wave(t, T, 0.35), 0)),
        arms(shrug=4 * b, raise_=3 * b, swing=2 * wave(t, T, 0.3), elbow=4 * wave(t, T, 0.15),
             fingers=5 * wave(t, T, 0.3)),
        antlers(fold=[2 * wave(t, T, 0.2 + ANTLER_LAG * i) for i in range(3)], sweep=[0, 0, 0],
                sway=[3 * wave(t, T, 0.35 + ANTLER_LAG * i) for i in range(3)]),
        moss(cape=4 + 4 * wave(t, T, 0.3), cape_side=3 * wave(t, T, 0.5),
             tabard=(3 * wave(t, T, 0.3), 4 * wave(t, T, 0.45)), tabard_side=3 * wave(t, T, 0.55)),
        feet(),
    )


# ---------------------------------------------------------------- strides (gaits and charge)
TOE_STRIKE = 10.0         # toes up at the heel strike (deg)
TOE_PUSH = -15.0          # toes down at the push-off (deg)
TOE_REACH = 12.0          # toes up as the swing foot reaches forward (deg)


def _foot(p: float, stride: float, lift: float, stance: float = 0.5) -> tuple[float, float, float]:
    """(forward, up, toe) of one foot at cycle phase p: on the ground for the first `stance` of the cycle
    (sliding back from +stride to -stride), then an arc forward."""
    p %= 1.0
    if p < stance:
        u = p / stance
        return (stride * (1.0 - 2.0 * u), 0.0, TOE_STRIKE * (1.0 - u) ** 3 + TOE_PUSH * u ** 3)
    u = (p - stance) / (1.0 - stance)
    s = float(smoothstep(0.0, 1.0, u))
    return (-stride + 2.0 * stride * s, lift * math.sin(math.pi * u), TOE_PUSH * (1.0 - u) + TOE_REACH * u)


HEAD_LAG = 0.08           # gait follow-through delays (cycle phases): head bob, antlers, moss
ANTLER_WALK_LAG = 0.06
MOSS_LAG = 0.1
TABARD_LAG = 0.12


@dataclass(frozen=True)
class Gait:
    """One walking gait (master m and degrees). The walk's values are the reviewed Walk_Heavy; the slow stride
    and the march (user 2026-10-01) vary stride, weight and swing around it."""
    period: float             # seconds per cycle (two steps)
    stride: float = 0.36      # foot travel in front of / behind the hip
    lift: float = 0.12        # swing foot height
    stance: float = 0.5       # share of the cycle a foot is on the ground
    crouch: float = 0.05      # knees kept bent
    impact: float = 0.06      # extra hip drop at each foot strike
    shift: float = 0.05       # hips over the stance foot
    hip_turn: float = 7.0
    hip_roll: float = 3.0
    lean: float = 8.0         # forward bend of the spine
    lean_impact: float = 4.0
    chest_turn: float = 12.0  # counter-turn of the chest
    chest_roll: float = 4.0
    arm_swing: float = 22.0
    elbow: float = 8.0
    head_bob: float = 5.0
    antler_bounce: float = 4.0
    antler_sweep: float = 3.0
    cape: tuple = (8.0, 6.0)  # flare, bounce
    tabard: tuple = (8.0, 10.0)


WALK = Gait(period=3.2)
# a deliberate stride for quiet scenes: short steps, both feet long on the ground, the body upright and calm
SLOW = Gait(period=4.0, stride=0.26, lift=0.09, stance=0.6, crouch=0.04, impact=0.04, shift=0.065, hip_turn=5.0,
            lean=4.0, lean_impact=2.0, chest_turn=8.0, arm_swing=13.0, elbow=5.0, head_bob=3.0, antler_bounce=3.0,
            cape=(6.0, 4.0), tabard=(6.0, 7.0))
# a brisk march between the walk and the charge: long strides, the body leaning into them, the arms driving
MARCH = Gait(period=2.0, stride=0.46, lift=0.17, stance=0.5, crouch=0.06, impact=0.08, shift=0.045, hip_turn=9.0,
             hip_roll=4.0, lean=14.0, lean_impact=5.0, chest_turn=15.0, arm_swing=30.0, elbow=16.0, head_bob=6.0,
             antler_bounce=5.0, antler_sweep=-2.0, cape=(11.0, 8.0), tabard=(10.0, 12.0))
GAITS = {"walk": WALK, "slow": SLOW, "march": MARCH}


def gait_at(p: float, g: Gait) -> dict:
    """A gait at cycle phase p (0 = the left foot strikes): the hips crash down at every strike and roll over
    the stance foot, the chest counter-turns, the arms swing like pendulums, antlers and moss bounce behind."""
    strike = 0.5 + 0.5 * math.cos(4.0 * math.pi * p)          # 1 at each foot strike
    stride = math.cos(2.0 * math.pi * p)                     # +1: left foot in front
    side = math.sin(2.0 * math.pi * p)
    bend = g.lean + g.lean_impact * strike
    return merge(
        body(rise=-g.crouch - g.impact * strike, shift=g.shift * side, hips=(0, g.hip_turn * stride, -g.hip_roll * side),
             spine=(bend, -g.chest_turn * stride, g.chest_roll * side), neck=(-3 * strike, 3 * stride, 0),
             head=(-4 + g.head_bob * math.cos(4.0 * math.pi * (p - HEAD_LAG)), 2 * stride, 0)),
        arms(swing_l=-g.arm_swing * stride, swing_r=g.arm_swing * stride, raise_=2 + 3 * strike, shrug=-3 * strike,
             elbow_l=g.elbow * max(0.0, stride), elbow_r=g.elbow * max(0.0, -stride), fingers=4),
        antlers(fold=[g.antler_bounce * math.cos(4.0 * math.pi * (p - ANTLER_WALK_LAG - ANTLER_LAG * i / 2))
                      for i in range(3)],
                sweep=[g.antler_sweep] * 3, sway=[3 * math.sin(2.0 * math.pi * (p - ANTLER_LAG * i)) for i in range(3)]),
        moss(bend=bend, cape=g.cape[0] + g.cape[1] * math.cos(4.0 * math.pi * (p - MOSS_LAG)),
             cape_side=-6 * math.sin(2.0 * math.pi * (p - TABARD_LAG)),
             tabard=(g.tabard[0] * stride, g.tabard[1] * math.cos(2.0 * math.pi * (p - TABARD_LAG))),
             tabard_side=-5 * math.sin(2.0 * math.pi * (p - TABARD_LAG))),
        feet(l=_foot(p, g.stride, g.lift, g.stance), r=_foot(p + 0.5, g.stride, g.lift, g.stance)),
    )


def walk_at(t: float, g: Gait) -> dict:
    """A gait loop (the clip length is the gait's period)."""
    return gait_at(t / g.period, g)


# ---------------------------------------------------------------- gait start / stop (one-shots)
SETTLE = 0.5              # s between the stance and a gait's mid-step pose (the weight shifts, a foot lifts or lands)


def _mid_step(g: Gait) -> float:
    """Cycle phase after a strike at which the stance foot is under the hip and the other at the top of its swing."""
    return g.stance / 2.0


def _blend(a: dict, b: dict, w: float) -> dict:
    """Pose a toward pose b (w 0..1), channel by channel."""
    out = {}
    for bone in {**a, **b}:
        if bone == FX_KEY:
            continue
        from_, to = a.get(bone, {}), b.get(bone, {})
        out[bone] = {ch: tuple(x + (y - x) * w for x, y in zip(from_.get(ch, (0, 0, 0)), to.get(ch, (0, 0, 0))))
                     for ch in {**from_, **to}}
    return out


def gait_start_seconds(g: Gait) -> float:
    return SETTLE + (0.5 - _mid_step(g)) * g.period


def gait_stop_seconds(g: Gait) -> float:
    return _mid_step(g) * g.period + SETTLE


def gait_start_at(t: float, g: Gait) -> dict:
    """From the stance into the gait: the weight rolls onto the right foot as the left lifts, then the gait's
    own half step carries the body over the right foot to the left strike (the loop's first pose)."""
    entry = 0.5 + _mid_step(g)                     # the left foot at the top of its swing, the right under the hip
    if t < SETTLE:
        return _blend(stance_at(0.0), gait_at(entry, g), float(smoothstep(0.0, SETTLE, t)))
    return gait_at(min(entry + (t - SETTLE) / g.period, 1.0), g)


def gait_stop_at(t: float, g: Gait, strike: float) -> dict:
    """Out of the gait after a foot strike (`strike` = its cycle phase: 0 left, 0.5 right): the body rolls over
    the striking foot, the other swings up beside it and sets down into the stance."""
    roll = _mid_step(g) * g.period
    if t < roll:
        return gait_at(strike + t / g.period, g)
    return _blend(gait_at(strike + _mid_step(g), g), stance_at(0.0), float(smoothstep(roll, roll + SETTLE, t)))


# ---------------------------------------------------------------- CHARGE (loop)
CHARGE_STRIDE = 0.5
CHARGE_LIFT = 0.24
CHARGE_STANCE = 0.4       # share of the cycle a foot is on the ground (a heavy run, no flight)
CHARGE_LEAN = 24          # forward lean (deg), the antlers lowered like a battering ram
CHARGE_DROP = 0.1
KICK_AT = (0.3, 0.3, 0.05)     # where a striking foot kicks soil up behind it (x per side, back, up; m master)
KICK = dict(speed=1.0, lift=1.6, spread=70, heading=180)


def charge_at(t: float, T: float) -> dict:
    """The antlers lowered, a heavy run: long strides, the body pounding down on each strike, the arms
    pumping; ground kicks up behind each striking foot."""
    p = t / T
    strike = 0.5 + 0.5 * math.cos(4.0 * math.pi * p)
    stride = math.cos(2.0 * math.pi * p)
    side = math.sin(2.0 * math.pi * p)
    bend = CHARGE_LEAN + 5 * strike
    kick = {}
    for names, foot_side, t_strike in ((fx.DEBRIS_NAMES[:2], 1.0, 0.0), (fx.DEBRIS_NAMES[2:4], -1.0, T / 2)):
        centre = (KICK_AT[0] * foot_side, KICK_AT[1], KICK_AT[2])     # left strikes at 0, right at T/2
        kick.update(burst(names, t % T, t_strike, centre, life=T / 2, **KICK))
    return merge(
        body(rise=-0.08 - CHARGE_DROP * strike, shift=0.06 * side, hips=(6, 10 * stride, -4 * side),
             spine=(bend, -16 * stride, 5 * side), neck=(-6, 4 * stride, 0), head=(14 - 4 * strike, 0, 0)),
        arms(swing_l=-35 * stride, swing_r=35 * stride, raise_=8, elbow=30 + 10 * strike, fingers=16),
        antlers(fold=[3 * strike] * 3, sweep=[-6, -6, -4],
                sway=[4 * math.sin(2 * math.pi * (p - 0.1 * i)) for i in range(3)]),
        moss(bend=bend, cape=14 + 8 * math.cos(4.0 * math.pi * (p - MOSS_LAG)), cape_side=-8 * side,
             tabard=(-6 + 10 * stride, -8 + 12 * math.cos(2.0 * math.pi * (p - TABARD_LAG)))),
        feet(l=_foot(p, CHARGE_STRIDE, CHARGE_LIFT, CHARGE_STANCE),
             r=_foot(p + 0.5, CHARGE_STRIDE, CHARGE_LIFT, CHARGE_STANCE)),
        fx_pose(**kick),
    )


# ---------------------------------------------------------------- TURN_LEFT_90 / TURN_RIGHT_90
TURN_ANGLE = 90.0
TURN_END = 1.7            # the turn is complete (s); the clip settles after it
TURN_STEP_LIFT = 0.1
# four steps of an eighth turn each: the leading foot, the other, and again; a foot only turns in the air
TURN_STEPS = ((0.1, 0.45), (0.5, 0.85), (0.9, 1.25), (1.3, 1.65))


def _turn_share(t: float, first: tuple[float, float], second: tuple[float, float]) -> float:
    """Share of the turn a foot has made: half in each of its two steps, held while it stands."""
    return env(t, [(first[0], 0.0), (first[1], 0.5), (second[0], 0.5), (second[1], 1.0)])


def turn_at(t: float, direction: float) -> dict:
    """A heavy quarter turn in four steps (direction +1 = left, counter-clockwise): the chest and head lead,
    the hips follow, the feet step round one after the other and never turn on the ground."""
    a = TURN_ANGLE * direction
    hips = a * env(t, [(0.0, 0.0), (TURN_STEPS[0][0], 0.02), (TURN_STEPS[1][1], 0.45), (TURN_STEPS[3][0], 0.9),
                       (TURN_END, 1.0)])
    lead = a * env(t, [(0.0, 0.0), (TURN_STEPS[0][1], 0.3), (TURN_STEPS[2][0], 0.75), (TURN_STEPS[3][0], 1.0)])
    first, second = ("l", "r") if direction > 0 else ("r", "l")
    foot_a = a * _turn_share(t, TURN_STEPS[0], TURN_STEPS[2])
    foot_b = a * _turn_share(t, TURN_STEPS[1], TURN_STEPS[3])
    up_a = _step_arc(t, TURN_STEPS[0], TURN_STEP_LIFT) + _step_arc(t, TURN_STEPS[2], TURN_STEP_LIFT)
    up_b = _step_arc(t, TURN_STEPS[1], TURN_STEP_LIFT) + _step_arc(t, TURN_STEPS[3], TURN_STEP_LIFT)
    arc = math.sin(math.pi * min(t / TURN_END, 1.0))       # 0 at both ends, 1 mid-turn
    sway = math.sin(2.0 * math.pi * min(t / TURN_END, 1.0) * 2.0)  # the weight leaves each stepping foot
    return merge(
        body(rise=-0.04 * arc - 0.02 * abs(sway), shift=-0.04 * direction * sway * arc, hips=(0, hips, 0),
             spine=(6 * arc, (lead - hips) * 0.8, 0), neck=(0, (lead - hips) * 0.3, 0),
             head=(0, (lead - hips) * 0.2, 0)),
        arms(swing_l=-10 * direction * arc, swing_r=10 * direction * arc, raise_=4 * arc, elbow=6 * arc),
        antlers(fold=[0, 0, 0], sweep=[0, 0, 0], sway=[-4 * direction * arc] * 3),
        moss(bend=6 * arc, cape=6 * arc, cape_side=-8 * direction * arc),
        feet(**{first: turned_foot(first.upper(), foot_a, up=up_a),
                second: turned_foot(second.upper(), foot_b, up=up_b)}),
    )


# ---------------------------------------------------------------- EMERGE / SUBMERGE (one-shots)
ROOT_WRITHE = 18.0        # deg the mound's roots writhe per bone
ROOT_WRITHE_RATE = 0.9    # writhes per second
EMERGE_BURST = dict(speed=1.2, lift=2.2, life=1.2)
SUBMERGE_BURST = dict(speed=1.0, lift=1.8, life=1.0)
MOUND_CENTRE = (0.0, 0.0, 0.1)


def _mound(scale: float, t: float) -> dict:
    """The heaved-up earth mound, its rigged roots writhing out of it."""
    if scale <= 0.01:
        return {}
    bones = {bone: {"rot": (ROOT_WRITHE * math.sin(2 * math.pi * (ROOT_WRITHE_RATE * t + 0.25 * j) + 0.8 * i), 0, 0)}
             for j, chain in enumerate(fx.ROOT_BONE_NAMES) for i, bone in enumerate(chain)}
    return {"Mound": {"scale": scale, "bones": bones}}


def _sunk(depth: float, pose: dict) -> dict:
    """The whole figure `depth` m below the ground (hips and both foot controls), under the ground mask."""
    x, y, z = pose["Hips"]["loc"]
    pose["Hips"]["loc"] = (x, y - depth, z)
    for side in ("L", "R"):
        x, y, z = pose[f"Root_Foot_{side}"]["loc"]
        pose[f"Root_Foot_{side}"]["loc"] = (x, y, z - depth)
    return pose


def emerge_at(t: float) -> dict:
    """He grows out of the forest floor: the ground heaves into a mound, the antler crown breaks through, then
    head and shoulders; the arms push free and brace on the ground, he steps out and stands up."""
    depth = env(t, [(0.0, 2.9), (0.4, 2.3), (0.7, 1.8), (1.0, 1.35), (1.3, 0.95), (1.6, 0.6), (1.9, 0.3),
                    (2.3, 0.1), (2.7, 0.0)])
    bend = env(t, [(0.0, 10), (1.0, 18), (1.6, 28), (1.9, 30), (2.3, 18), (2.7, 6), (3.2, 0)])
    reach = env(t, [(0.0, 0), (0.7, 0), (1.0, 60), (1.3, 95), (1.6, 55), (1.9, 30), (2.3, 18), (3.2, 0)])
    mound = env(t, [(0.0, 0.35), (0.4, 0.8), (0.7, 1.0), (2.3, 1.0), (2.7, 0.7), (3.2, 0.0)])
    pose = merge(
        body(spine=(bend, 0, 0), neck=(-6, 0, 0), head=(-10 + bend * 0.2, 0, 0)),
        arms(swing=reach, raise_=10 + reach * 0.15, elbow=env(t, [(0.0, 30), (1.3, 10), (1.9, 40), (3.2, 0)]),
             fingers=10),
        antlers(fold=[-3, -3, -3], sweep=[8 + 6 * ring(t, 0.4, 1.0, 1.2, 1.4)] * 3, sway=[0, 0, 0]),
        moss(bend=bend, cape=4, tabard=(6, 8)),
        feet(l=(env(t, [(0.0, 0.0), (2.3, 0.0), (2.7, 0.15), (3.2, 0.0)]), 0.0, 0.0),
             r=(env(t, [(0.0, 0.0), (1.9, 0.0), (2.3, 0.25), (2.7, 0.0)]), 0.0, 0.0)),
        fx_pose(**_mound(mound, t),
                **burst(fx.DEBRIS_NAMES, t, 0.4, MOUND_CENTRE, **EMERGE_BURST),
                **flutter(swirl(fx.LEAF_NAMES[:8], t, 0.7, 2.0, radius=(0.6, 1.4), height=(0.4, 2.2), turns=0.8),
                          t, fx.LEAF_BONES)),
    )
    return _sunk(depth, pose)


def submerge_at(t: float) -> dict:
    """He withdraws into the roots: crouches, folds the arms in, the ground opens and he sinks, the antler
    tips last; the mound settles behind him."""
    depth = env(t, [(0.0, 0.0), (0.4, 0.0), (0.7, 0.15), (1.0, 0.55), (1.3, 1.1), (1.6, 1.7), (2.0, 2.4),
                    (2.4, 3.0)])
    bend = env(t, [(0.0, 0), (0.4, 12), (0.7, 24), (1.3, 30), (2.4, 30)])
    mound = env(t, [(0.0, 0.0), (0.4, 0.5), (0.7, 1.0), (2.0, 1.0), (2.4, 0.6)])
    pose = merge(
        body(rise=env(t, [(0.0, 0.0), (0.4, -0.1), (0.7, -0.15)]), spine=(bend, 0, 0), head=(12, 0, 0)),
        arms(swing=env(t, [(0.0, 0), (0.4, 20), (1.0, 35)]), raise_=-6, elbow=env(t, [(0.0, 0), (0.7, 50)]),
             fingers=20),
        antlers(fold=[2, 2, 2], sweep=[-4, -4, -4], sway=[0, 0, 0]),
        moss(bend=bend, cape=6, tabard=(4, 6)),
        feet(),
        fx_pose(**_mound(mound, t),
                **burst(fx.DEBRIS_NAMES[:6], t, 0.7, MOUND_CENTRE, **SUBMERGE_BURST),
                **flutter(swirl(fx.LEAF_NAMES[:6], t, 1.0, 1.4, radius=(1.2, 0.5), height=(1.8, 0.1), turns=-0.7),
                          t, fx.LEAF_BONES)),
    )
    return _sunk(depth, pose)


# ---------------------------------------------------------------- STAGGER / CALM (one-shots)
STAGGER_STEP = (0.15, 0.35)   # the rear foot is in the air (s)
STAGGER_RING = (1.6, 2.0)     # spring (Hz, 1/s) of the whipping antlers and moss after the blow
CALM_SWAY = 0.9               # s of the first unsteady sway
CALM_STEP = (0.85, 1.25)      # the front foot steps out before he kneels (s)


def stagger_at(t: float) -> dict:
    """Hit hard from the front: rocks back onto a braced rear foot, the arms fling out, the antlers whip,
    then he pulls himself forward into the stance again."""
    back = env(t, [(0.0, 0.0), (0.2, 0.12), (0.4, 0.2), (0.7, 0.14), (1.0, 0.04), (1.4, 0.0)])
    bend = env(t, [(0.0, 0), (0.2, -14), (0.4, -18), (0.7, -6), (1.0, 6), (1.4, 0)])
    whip = ring(t, 0.2, 1.0, *STAGGER_RING)
    return merge(
        body(back=back, rise=-env(t, [(0.0, 0.0), (0.4, 0.06), (0.7, 0.1), (1.4, 0.0)]), spine=(bend, 8 * whip, 0),
             neck=(-8 * whip, 0, 0), head=(-14 * env(t, [(0.0, 0), (0.2, 1), (0.7, 0.3), (1.4, 0)]), 6 * whip, 0)),
        arms(raise_=env(t, [(0.0, 0), (0.2, 25), (0.4, 32), (0.7, 12), (1.4, 0)]),
             swing=env(t, [(0.0, 0), (0.4, -15), (1.0, 8), (1.4, 0)]), elbow=10, fingers=-10 * whip),
        antlers(fold=[-8 * whip * (1 + 0.3 * i) for i in range(3)],
                sweep=[12 * whip * (1 + 0.4 * i) for i in range(3)], sway=[0, 0, 0]),
        moss(bend=bend, cape=-10 * whip, tabard=(14 * whip, 18 * whip)),
        feet(r=(env(t, [(0.0, 0.0), (0.2, 0.0), (0.4, -0.28), (1.4, -0.28)]), _stepping(t, STAGGER_STEP), 0.0)),
    )


def calm_at(t: float) -> dict:
    """The end of a boss fight: the force leaves him, he sways, sinks onto one knee, one hand on the knee and
    one on the ground, the head and antlers bow; leaves drift down around him."""
    kneel = env(t, [(0.0, 0.0), (0.5, 0.05), (0.9, 0.2), (1.3, 0.42), (1.8, 0.52), (2.3, 0.55), (4.4, 0.55)])
    bow = env(t, [(0.0, 4), (0.5, 8), (0.9, 12), (1.3, 18), (1.8, 22), (2.3, 26), (2.9, 30), (3.6, 32)])
    return merge(
        body(rise=-kneel, shift=0.04 * math.sin(2 * math.pi * min(t, CALM_SWAY) / CALM_SWAY), spine=(bow, 0, 0),
             neck=(bow * 0.3, 0, 0), head=(bow * 0.5, 0, 0)),
        arms(swing_l=env(t, [(0.0, 0), (1.3, 30), (2.3, 40)]), elbow_l=env(t, [(0.0, 0), (1.3, 40), (2.3, 55)]),
             swing_r=env(t, [(0.0, 0), (1.3, 15), (2.3, 22)]), raise_r=-4, elbow_r=5, fingers=18),
        antlers(fold=[4, 4, 6], sweep=[-8, -6, -6], sway=[0, 0, 0]),
        moss(bend=bow, cape=2, tabard=(-4, -6)),
        feet(l=(env(t, [(0.0, 0.0), (0.9, 0.0), (1.3, 0.25)]), _stepping(t, CALM_STEP), 0.0),
             r=(env(t, [(0.0, 0.0), (0.9, -0.1), (1.3, -0.42)]), 0.0, env(t, [(0.0, 0), (1.3, -40)]))),
        fx_pose(**flutter(fall(fx.LEAF_NAMES[:6], t, 1.8, 2.6, top=2.6), t, fx.LEAF_BONES)),
    )
