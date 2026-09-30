"""Sylvaroth Blender Actions: procedural motion stepped into key poses (keying in creature_actions.py).

Every clip is a function of time (harmonic loops, eased phase envelopes, lagged follow-through down the
antler / moss chains, damped springs after impacts), sampled at each key pose's start time from
character.json "frame_durations_ms" and keyed CONSTANT (the pipeline's stepped style).

Bone axes (measured on the rig, creature_rig.py aligns rolls; .L = +X = the model's left):
- Hips, Spine_01..03, Chest, Neck, Head point up, local Z forward: rot X + bends forward, rot Y + turns to
  its left (+X), rot Z + leans to its right (-X). Hips loc Y lifts the body, loc X shifts it to +X.
- Shoulder / Elbow / Wrist: rot X + raises the arm out and up (both sides); rot Z swings it, forward is
  - on _L and + on _R (arm() hides that). Clavicle rot X + shrugs.
- Antler chains: rot X + folds a tine inward (both sides); rot Z sweeps it back on _L, forward on _R.
- Dangle_Cape_L/R hang down, local Z forward: rot X - flares the cape away from the back, rot Z + swings
  it to +X. Dangle_Tabard_01/02: rot X + flicks the front moss forward, rot Z + to +X.
- Root_Foot_L/R (foot IK): loc (to -X, forward, up) m; rot X + lifts the toes.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402
from creature_actions import envelope as env, ring, wave  # noqa: E402
from master_common import smoothstep  # noqa: E402

ANIMS = json.loads((HERE / "character.json").read_text())["animations"]

SPINE = ("Spine_01", "Spine_02", "Spine_03", "Chest")
SPINE_SHARE = (0.2, 0.25, 0.25, 0.3)       # how a spine bend spreads from the hips to the chest
ANTLER_LAG = 0.12                          # follow-through delay per antler segment (periods)
CAPE_HANG = 0.8                            # share of the chest's forward bend the cape gives back (it hangs)
SIDES = ("L", "R")


# ---------------------------------------------------------------- pose parts
def body(rise: float = 0.0, shift: float = 0.0, hips: tuple = (0, 0, 0), spine: tuple = (0, 0, 0),
         neck: tuple = (0, 0, 0), head: tuple = (0, 0, 0)) -> dict:
    """rise / shift = Hips loc up / to +X (m); hips = Hips rot; spine = total (bend, turn, lean) spread over
    Spine_01..Chest; neck / head = rot (bend, turn, lean) degrees."""
    pose = {"Hips": {"loc": (shift, rise, 0.0), "rot": hips}}
    for bone, share in zip(SPINE, SPINE_SHARE):
        pose[bone] = {"rot": tuple(a * share for a in spine)}
    pose["Neck"] = {"rot": neck}
    pose["Head"] = {"rot": head}
    return pose


def arm(side: str, shrug: float = 0.0, raise_: float = 0.0, swing: float = 0.0, twist: float = 0.0,
        elbow: float = 0.0, wrist: float = 0.0, fingers: float = 0.0) -> dict:
    """One arm in body terms: raise_ = out and up, swing = forward (+) / back (-), elbow = forearm lift."""
    fwd = -1.0 if side == "L" else 1.0
    return {f"Clavicle_{side}": {"rot": (shrug, 0, 0)},
            f"Shoulder_{side}": {"rot": (raise_, twist, swing * fwd)},
            f"Elbow_{side}": {"rot": (elbow, 0, 0)},
            f"Wrist_{side}": {"rot": (wrist, 0, 0)},
            f"Fingers_{side}": {"rot": (fingers, 0, 0)}}


def arms(**kw) -> dict:
    """Both arms alike; a key ending in _l / _r only applies to that side (e.g. swing_l=20)."""
    pose = {}
    for side in SIDES:
        own = {k[:-2]: v for k, v in kw.items() if k.endswith("_" + side.lower())}
        common = {k: v for k, v in kw.items() if not k.endswith(("_l", "_r"))}
        pose.update(arm(side, **{**common, **own}))
    return pose


def antlers(fold: list[float], sweep: list[float], sway: list[float]) -> dict:
    """Per segment 1-3: fold inward, sweep back, sway to +X (degrees)."""
    pose = {}
    for side in SIDES:
        s = 1.0 if side == "L" else -1.0
        for i in range(3):
            pose[f"Antler_{side}_0{i + 1}"] = {"rot": (fold[i] - s * sway[i], 0, s * sweep[i])}
    return pose


def moss(cape: float = 0.0, cape_side: float = 0.0, tabard: tuple = (0.0, 0.0), tabard_side: float = 0.0,
         bend: float = 0.0) -> dict:
    """cape = flare away from the back, tabard = (upper, lower) forward flick, *_side = swing to +X (deg);
    bend = the chest's forward bend (spine total), which the cape mostly gives back so it keeps hanging."""
    cape_x = -cape + CAPE_HANG * bend
    return {"Dangle_Cape_L": {"rot": (cape_x, 0, cape_side)},
            "Dangle_Cape_R": {"rot": (cape_x, 0, cape_side)},
            "Dangle_Tabard_01": {"rot": (tabard[0], 0, tabard_side)},
            "Dangle_Tabard_02": {"rot": (tabard[1], 0, tabard_side * 1.3)}}


def feet(**offsets) -> dict:
    """l / r = (forward, up, toe lift deg) of the foot IK controls (m, m, deg)."""
    unknown = set(offsets) - {"l", "r"}
    if unknown:
        raise ValueError(f"feet(): unknown sides {sorted(unknown)}")
    pose = {}
    for side in SIDES:
        fwd, up, toe = offsets.get(side.lower(), (0.0, 0.0, 0.0))
        pose[f"Root_Foot_{side}"] = {"loc": (0.0, fwd, up), "rot": (toe, 0, 0)}
    return pose


def merge(*parts: dict) -> dict:
    out = {}
    for p in parts:
        out.update(p)
    return out


def _clip_seconds(name: str) -> float:
    return sum(ANIMS[name]["frame_durations_ms"]) / 1000.0


# ---------------------------------------------------------------- RIG STRESS (rig gate only)
STRESS_POSES = [
    {},
    arms(raise_=70, elbow=20),                                                           # arms out and up
    merge(arms(swing=80, elbow=30), body(spine=(10, 0, 0))),                              # both arms forward
    merge(body(rise=-0.22, spine=(25, 0, 0)), feet(l=(0.3, 0.0, 0.0), r=(-0.25, 0.0, 0.0))),  # crouch + stride
    body(neck=(-10, 20, 0), head=(-20, 25, 0)),                                          # look up, turn left
    antlers(fold=[15, 10, 10], sweep=[20, 15, 10], sway=[0, 0, 0]),                      # antlers fold + sweep
    moss(cape=25, tabard=(25, 20)),                                                     # cape + tabard flare
    merge(body(spine=(0, 25, 12), hips=(0, -8, 0)), arms(swing_l=40, swing_r=-40)),      # twist + lean
    merge(body(rise=-0.2, spine=(35, 0, 0), head=(10, 0, 0)), arms(swing=55, raise_=-10, elbow=5),
          feet(l=(0.1, 0, 0), r=(-0.05, 0, 0))),                                         # slam impact
]


# ---------------------------------------------------------------- IDLE_AMBIENT
IDLE_PERIOD = _clip_seconds("idle_ambient")  # one slow breath per loop


def idle_at(t: float) -> dict:
    """Primordial breathing: the body rises and the chest opens on the inhale, the stone weight shifts from
    foot to foot, the head drifts; antlers, cape and moss follow late."""
    T = IDLE_PERIOD
    b = wave(t, T)
    return merge(
        body(rise=0.03 * b, shift=0.025 * wave(t, T, 0.25), spine=(-4 * b, 3 * wave(t, T, 0.4), 0),
             neck=(1.5 * wave(t, T, 0.1), 0, 0), head=(3 * wave(t, T, 0.2), 6 * wave(t, T, 0.35), 0)),
        arms(shrug=4 * b, raise_=4 * b, elbow=6 + 3 * wave(t, T, 0.15), fingers=4 * wave(t, T, 0.3)),
        antlers(fold=[2 * wave(t, T, 0.2 + ANTLER_LAG * i) for i in range(3)], sweep=[0, 0, 0],
                sway=[3 * wave(t, T, 0.35 + ANTLER_LAG * i) for i in range(3)]),
        moss(cape=4 + 4 * wave(t, T, 0.3), cape_side=3 * wave(t, T, 0.5),
             tabard=(3 * wave(t, T, 0.3), 4 * wave(t, T, 0.45)), tabard_side=3 * wave(t, T, 0.55)),
    )


# ---------------------------------------------------------------- WALK_HEAVY
WALK_PERIOD = _clip_seconds("walk_heavy")    # two heavy strides
STRIDE = 0.36             # foot travel in front of / behind the hip (m master)
LIFT = 0.12               # swing foot height (m master)
CROUCH = 0.05             # knees kept bent through the walk (m)
IMPACT_DROP = 0.06        # extra hip drop at each foot strike (m)
TOE_STRIKE = 10.0         # toes up at the heel strike (deg)
TOE_PUSH = -15.0          # toes down at the push-off (deg)
TOE_REACH = 12.0          # toes up as the swing foot reaches forward (deg)
HEAD_LAG = 0.08           # walk follow-through delays (cycle phases): head bob, antlers, moss
ANTLER_WALK_LAG = 0.06
MOSS_LAG = 0.1
TABARD_LAG = 0.12


def _foot(p: float) -> tuple[float, float, float]:
    """(forward, up, toe) of one foot at cycle phase p: stance 0-0.5 slides back, swing 0.5-1 arcs forward."""
    p %= 1.0
    if p < 0.5:
        u = p / 0.5
        return (STRIDE * (1.0 - 2.0 * u), 0.0, TOE_STRIKE * (1.0 - u) ** 3 + TOE_PUSH * u ** 3)  # strike -> push
    u = (p - 0.5) / 0.5
    s = float(smoothstep(0.0, 1.0, u))
    return (-STRIDE + 2.0 * STRIDE * s, LIFT * math.sin(math.pi * u), TOE_PUSH * (1.0 - u) + TOE_REACH * u)


def walk_at(t: float) -> dict:
    """Tremendous slow strides: the hips crash down at every strike and roll over the stance foot, the chest
    counter-turns, the arms swing like pendulums, antlers and moss bounce behind."""
    p = t / WALK_PERIOD
    strike = 0.5 + 0.5 * math.cos(4.0 * math.pi * p)          # 1 at each foot strike
    stride = math.cos(2.0 * math.pi * p)                     # +1: left foot in front
    return merge(
        body(rise=-CROUCH - IMPACT_DROP * strike, shift=0.05 * math.sin(2.0 * math.pi * p),
             hips=(0, 7 * stride, -3 * math.sin(2.0 * math.pi * p)),
             spine=(8 + 4 * strike, -12 * stride, 4 * math.sin(2.0 * math.pi * p)),
             neck=(-3 * strike, 3 * stride, 0), head=(-4 + 5 * math.cos(4.0 * math.pi * (p - HEAD_LAG)), 2 * stride, 0)),
        arms(swing_l=-22 * stride, swing_r=22 * stride, raise_=3 + 3 * strike, shrug=-3 * strike,
             elbow_l=10 + 10 * max(0.0, -stride), elbow_r=10 + 10 * max(0.0, stride), fingers=6),
        antlers(fold=[4 * math.cos(4.0 * math.pi * (p - ANTLER_WALK_LAG - ANTLER_LAG * i / 2)) for i in range(3)],
                sweep=[3, 3, 3], sway=[3 * math.sin(2.0 * math.pi * (p - ANTLER_LAG * i)) for i in range(3)]),
        moss(bend=8 + 4 * strike, cape=8 + 6 * math.cos(4.0 * math.pi * (p - MOSS_LAG)),
             cape_side=-6 * math.sin(2.0 * math.pi * (p - TABARD_LAG)),
             tabard=(8 * stride, 10 * math.cos(2.0 * math.pi * (p - TABARD_LAG))),
             tabard_side=-5 * math.sin(2.0 * math.pi * (p - TABARD_LAG))),
        feet(l=_foot(p), r=_foot(p + 0.5)),
    )


# ---------------------------------------------------------------- RESONANCE_AWAKEN (one-shot)
AW_PULSE = 2.2        # the resonance pulse leaves the body (s)
PULSE_RING = (1.1, 1.6)   # spring (frequency Hz, decay 1/s) of the dangling parts after the pulse
SLAM_RING = (1.4, 1.8)    # after the slam impact
TIP_DECAY = 1.2           # the lower tabard segment rings out slower


def awaken_at(t: float) -> dict:
    """Dormant slump -> stirs -> rears back and opens wide (antlers swept, arms spread) -> snaps forward
    and pulses the force outward -> settles into a raised, alert stance."""
    bend = env(t, [(0.0, 10), (0.6, 7), (1.0, -8), (1.4, -18), (1.9, -22), (2.2, 14), (2.5, 10), (3.1, -2),
                   (3.6, -8), (4.3, -6)])
    rise = env(t, [(0.0, -0.04), (0.6, -0.03), (1.0, 0.0), (1.4, 0.03), (1.9, 0.04), (2.2, -0.08), (2.5, -0.07),
                   (3.1, 0.0), (3.6, 0.03), (4.3, 0.02)])
    look = env(t, [(0.0, 14), (0.6, 6), (1.0, -10), (1.4, -22), (1.9, -26), (2.2, 6), (2.5, 2), (3.1, -6),
                   (3.6, -10), (4.3, -8)])
    raise_ = env(t, [(0.0, -4), (0.6, 0), (1.0, 18), (1.4, 40), (1.9, 55), (2.2, 30), (2.5, 32), (3.1, 16),
                     (3.6, 12), (4.3, 10)])
    swing = env(t, [(0.0, 0), (1.4, -10), (1.9, -15), (2.2, 45), (2.5, 40), (3.1, 12), (4.3, 8)])
    spread = env(t, [(0.0, -4), (1.4, 0), (1.9, -10), (2.2, -18), (2.5, -16), (3.1, 0), (4.3, 4)])  # fingers open
    sweep = env(t, [(0.0, 0), (1.0, 6), (1.4, 18), (1.9, 22), (2.2, 22), (3.1, 4), (4.3, 2)])
    hit = ring(t, AW_PULSE, 1.0, *PULSE_RING)  # the pulse shakes the dangling parts
    return merge(
        body(rise=rise, spine=(bend, 0, 0), neck=(look * 0.4, 0, 0), head=(look * 0.6, 0, 0)),
        arms(shrug=env(t, [(0.0, -4), (1.4, 8), (1.9, 12), (2.2, 2), (4.3, 6)]), raise_=raise_, swing=swing,
             elbow=env(t, [(0.0, 8), (1.4, 18), (1.9, 12), (2.2, 6), (3.1, 20), (4.3, 22)]), wrist=-spread,
             fingers=spread),
        antlers(fold=[-4 * hit * (1 + 0.3 * i) for i in range(3)],
                sweep=[sweep + 10 * hit * (1 + 0.4 * i) for i in range(3)],
                sway=[0, 0, 0]),
        moss(bend=bend, cape=env(t, [(0.0, 0), (1.4, 12), (1.9, 16), (2.2, 12), (3.1, 6), (4.3, 5)]) + 8 * hit,
             tabard=(env(t, [(0.0, 0), (1.4, -8), (2.2, 18), (3.1, 2)]) + 10 * hit,
                     env(t, [(0.0, 0), (1.4, -10), (2.2, 24), (3.1, 3)]) + 14 * ring(t, AW_PULSE, 1.0, PULSE_RING[0], TIP_DECAY))),
        feet(r=(env(t, [(0.0, 0.0), (0.6, 0.0), (1.0, -0.12)]), 0.0, 0.0)),  # steps a foot back to brace
    )


# ---------------------------------------------------------------- ATTACK_PRIMORDIAL: ground slam
SLAM_IMPACT = 2.1     # the fists hit the ground (s)


def attack_at(t: float) -> dict:
    """Both fists swing up over the antlers, hold at the top (the telegraph), crash down into the ground in
    front; the hips drop deep, the moss and antlers whip on, then the colossus rises back to ready."""
    swing = env(t, [(0.0, 10), (0.5, 70), (0.9, 125), (1.2, 140), (1.9, 75), (2.1, 8), (2.3, 6), (2.9, 20),
                    (3.4, 10)])
    raise_ = env(t, [(0.0, 0), (0.5, 15), (0.9, 20), (1.2, 22), (1.9, 0), (2.1, -25), (2.3, -25), (2.9, -8),
                     (3.4, 0)])
    elbow = env(t, [(0.0, 12), (0.5, 30), (0.9, 45), (1.2, 50), (1.9, 20), (2.1, 0), (2.3, 2), (2.9, 14),
                    (3.4, 12)])
    bend = env(t, [(0.0, 6), (0.5, -8), (0.9, -16), (1.2, -22), (1.9, 24), (2.1, 50), (2.3, 48), (2.9, 20),
                   (3.4, 6)])
    rise = env(t, [(0.0, -0.03), (0.5, 0.0), (0.9, 0.03), (1.2, 0.04), (1.9, -0.08), (2.1, -0.18), (2.3, -0.16),
                   (2.9, -0.1), (3.4, -0.03)])
    look = env(t, [(0.0, 2), (0.5, -8), (0.9, -14), (1.2, -16), (1.9, -4), (2.1, -12), (2.3, -12), (3.4, 2)])
    whip = ring(t, SLAM_IMPACT, 1.0, *SLAM_RING)
    return merge(
        body(rise=rise, spine=(bend, 0, 0), neck=(look * 0.4, 0, 0), head=(look * 0.6, 0, 0)),
        arms(shrug=env(t, [(0.0, 0), (1.2, 14), (2.1, -6), (3.4, 0)]), raise_=raise_, swing=swing, elbow=elbow,
             wrist=env(t, [(0.0, 0), (1.2, -10), (2.1, 12), (3.4, 0)]), fingers=20),
        antlers(fold=[-6 * whip * (1 + 0.3 * i) for i in range(3)],
                sweep=[env(t, [(0.0, 0), (1.2, 14), (1.9, 20), (2.9, 2)]) - 16 * whip * (1 + 0.4 * i)
                       for i in range(3)],
                sway=[0, 0, 0]),
        moss(bend=bend, cape=env(t, [(0.0, 4), (1.2, 12), (1.9, 20), (2.9, 6)]) + 14 * whip,
             tabard=(env(t, [(0.0, 0), (1.2, -10), (2.1, 16), (3.4, 0)]) + 10 * whip,
                     env(t, [(0.0, 0), (1.2, -12), (2.1, 22), (3.4, 0)]) + 16 * ring(t, SLAM_IMPACT, 1.0, SLAM_RING[0], TIP_DECAY))),
        feet(l=(env(t, [(0.0, 0.0), (1.2, 0.0), (1.9, 0.18)]), 0.0, 0.0),  # stomps a step into the slam
             r=(env(t, [(0.0, 0.0), (1.2, 0.0), (1.9, -0.06)]), 0.0, 0.0)),
    )


ACTION_KEYS = {
    "Rig_Stress": ca.keyed(STRESS_POSES, step=4),
    "Idle_Ambient": ca.keyed(ca.sampled(idle_at, ANIMS["idle_ambient"]["frame_durations_ms"]), step=4),
    "Resonance_Awaken": ca.keyed(ca.sampled(awaken_at, ANIMS["resonance_awaken"]["frame_durations_ms"]), step=4),
    "Attack_Primordial": ca.keyed(ca.sampled(attack_at, ANIMS["attack_primordial"]["frame_durations_ms"]), step=4),
    "Walk_Heavy": ca.keyed(ca.sampled(walk_at, ANIMS["walk_heavy"]["frame_durations_ms"]), step=4),
}


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, ACTION_KEYS, style)
