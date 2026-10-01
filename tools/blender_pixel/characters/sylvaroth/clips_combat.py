"""Sylvaroth combat clips as functions of time (seconds): resonance awakening, ground slam, paw-swipe combo,
root spikes, thorn and spore volley, roar and hit reaction. Envelope key times are the clips' key-pose start
times (character.json frame_durations_ms); effects are the self-modelled FX objects of fx.py.
"""
from __future__ import annotations

import math

import fx
from creature_actions import envelope as env, ring
from poses import antlers, arms, body, burst, fall, feet, flutter, merge, moss, swirl
from poses import fx as fx_pose

CHEST = (0.0, -0.35, 1.75)       # the glowing chest core, where thorns and spores leave the body (m master)
TIP_DECAY = 1.2                  # the lower tabard segment rings out slower after a jolt (1/s)


def _shown(name: str, scale: float, **ch) -> dict:
    """An FX entry when it is visible at all."""
    return {name: {"scale": scale, **ch}} if scale > 0.01 else {}


def _leaves(entries: dict, t: float) -> dict:
    return flutter(entries, t, fx.LEAF_BONES)


# ---------------------------------------------------------------- the rigged shockwave (slam, stomp, roar)
SLAB_LIFT = 0.18          # how high the ground slabs burst up (m master)
SLAB_TILT = 34.0          # and how far they tip outward (deg)
SLAB_POP_SPEED = 1.6      # the slabs burst up within the first 1 / SLAB_POP_SPEED of the wave's life


def shock(t: float, t0: float, radius: float, life: float, centre: tuple) -> dict:
    """The rigged shockwave from t0 for `life` s: the ring bone widens the cracked ground ring to `radius`, the
    slab bones carry the slabs outward, burst them up and tip them outward, then let them settle."""
    u = (t - t0) / life
    if u < 0.0 or u > 1.0:
        return {}
    r = fx.SHOCK_RADIUS + (radius - fx.SHOCK_RADIUS) * (1.0 - (1.0 - u) ** 2)
    s = r / fx.SHOCK_RADIUS
    pop = math.sin(math.pi * min(u * SLAB_POP_SPEED, 1.0))
    bones = {"Ring": {"scale": (s, 1.0, s)}}
    for k, bone in enumerate(fx.SLAB_BONE_NAMES):
        jitter = 0.7 + 0.3 * ((k * 5) % 7) / 6          # every slab a little different
        # a slab bone points outward with local Z up: rot X - lifts its inner edge and tips its top outward
        bones[bone] = {"loc": (0.0, r - fx.SHOCK_RADIUS, SLAB_LIFT * pop * jitter),
                       "rot": (-SLAB_TILT * pop * jitter, 0, 0)}
    return {"Shockwave": {"loc": centre, "bones": bones}}


# ---------------------------------------------------------------- RESONANCE_AWAKEN
AW_PULSE = 2.2            # the resonance pulse leaves the body (s)
PULSE_RING = (1.1, 1.6)   # spring (frequency Hz, decay 1/s) of the dangling parts after the pulse
PULSE_HEIGHT = 1.6        # the pulse ring's height (m master)


def awaken_at(t: float) -> dict:
    """Dormant slump -> stirs -> rears back and opens wide (antlers swept, arms spread high) -> snaps forward
    and pulses the force outward in a glowing ring -> settles into a raised, alert stance."""
    bend = env(t, [(0.0, 10), (0.6, 7), (1.0, -8), (1.4, -18), (1.9, -22), (2.2, 14), (2.5, 10), (3.1, -2),
                   (3.6, -8), (4.3, -6)])
    rise = env(t, [(0.0, -0.04), (0.6, -0.03), (1.0, 0.0), (1.4, 0.03), (1.9, 0.04), (2.2, -0.08), (2.5, -0.07),
                   (3.1, 0.0), (3.6, 0.03), (4.3, 0.02)])
    look = env(t, [(0.0, 14), (0.6, 6), (1.0, -10), (1.4, -22), (1.9, -26), (2.2, 6), (2.5, 2), (3.1, -6),
                   (3.6, -10), (4.3, -8)])
    hit = ring(t, AW_PULSE, 1.0, *PULSE_RING)
    tip = ring(t, AW_PULSE, 1.0, PULSE_RING[0], TIP_DECAY)
    pulse = env(t, [(1.9, 0.0), (2.2, 0.6), (2.5, 1.6), (3.1, 3.0), (3.6, 0.0)])
    return merge(
        body(rise=rise, spine=(bend, 0, 0), neck=(look * 0.4, 0, 0), head=(look * 0.6, 0, 0)),
        arms(shrug=env(t, [(0.0, -4), (1.4, 8), (1.9, 12), (2.2, 2), (4.3, 6)]),
             raise_=env(t, [(0.0, 0), (0.6, 4), (1.0, 40), (1.4, 75), (1.9, 92), (2.2, 60), (2.5, 62), (3.1, 22),
                            (3.6, 14), (4.3, 10)]),
             swing=env(t, [(0.0, 8), (1.4, -8), (1.9, -12), (2.2, 45), (2.5, 40), (3.1, 12), (4.3, 6)]),
             elbow=env(t, [(0.0, 20), (1.4, 8), (1.9, 4), (2.2, 0), (3.1, 22), (4.3, 16)]),
             fingers=env(t, [(0.0, 10), (1.4, -10), (2.2, -24), (3.1, 0), (4.3, 4)])),
        antlers(fold=[-4 * hit * (1 + 0.3 * i) for i in range(3)],
                sweep=[env(t, [(0.0, 0), (1.0, 6), (1.4, 18), (1.9, 22), (2.2, 22), (3.1, 4), (4.3, 2)])
                       + 10 * hit * (1 + 0.4 * i) for i in range(3)],
                sway=[0, 0, 0]),
        moss(bend=bend, cape=env(t, [(0.0, 0), (1.4, 12), (1.9, 16), (2.2, 12), (3.1, 6), (4.3, 5)]) + 8 * hit,
             tabard=(env(t, [(0.0, 0), (1.4, -8), (2.2, 18), (3.1, 2)]) + 10 * hit,
                     env(t, [(0.0, 0), (1.4, -10), (2.2, 24), (3.1, 3)]) + 14 * tip)),
        feet(r=(env(t, [(0.0, 0.0), (0.6, 0.0), (1.0, -0.12)]), 0.0, 0.0)),
        fx_pose(**_shown("Pulse", pulse, loc=(0.0, 0.0, PULSE_HEIGHT)),
                **_leaves(swirl(fx.LEAF_NAMES[:6], t, AW_PULSE, 1.4, radius=(0.5, 2.2), height=(1.6, 2.4),
                                turns=0.3), t)),
    )


# ---------------------------------------------------------------- ATTACK_PRIMORDIAL: ground slam
SLAM_IMPACT = 2.1         # the fists hit the ground (s)
SLAM_RING = (1.4, 1.8)
SLAM_FISTS = (0.0, -0.75, 0.05)   # where the fists meet the ground (m master)
SLAM_WAVE_RADIUS = 3.2
SLAM_WAVE_LIFE = 1.0
SLAM_DEBRIS = dict(speed=1.8, lift=2.6, life=1.2)


def attack_at(t: float) -> dict:
    """Both fists swing up over the antlers, hold at the top (the telegraph), crash down into the ground in
    front; a shockwave ring of ground runs out and chunks fly, the moss and antlers whip, he rises again."""
    whip = ring(t, SLAM_IMPACT, 1.0, *SLAM_RING)
    tip = ring(t, SLAM_IMPACT, 1.0, SLAM_RING[0], TIP_DECAY)
    bend = env(t, [(0.0, 6), (0.5, -8), (0.9, -16), (1.2, -22), (1.9, 24), (2.1, 50), (2.3, 48), (2.9, 20),
                   (3.4, 6)])
    look = env(t, [(0.0, 2), (0.5, -8), (0.9, -14), (1.2, -16), (1.9, -4), (2.1, -12), (2.3, -12), (3.4, 2)])
    return merge(
        body(rise=env(t, [(0.0, -0.03), (0.5, 0.0), (0.9, 0.03), (1.2, 0.04), (1.9, -0.08), (2.1, -0.18),
                          (2.3, -0.16), (2.9, -0.1), (3.4, -0.03)]),
             spine=(bend, 0, 0), neck=(look * 0.4, 0, 0), head=(look * 0.6, 0, 0)),
        arms(shrug=env(t, [(0.0, 0), (1.2, 14), (2.1, -6), (3.4, 0)]),
             raise_=env(t, [(0.0, 0), (0.5, 20), (0.9, 40), (1.2, 45), (1.9, 30), (2.1, 13), (2.3, 13), (2.9, 6),
                            (3.4, 0)]),
             swing=env(t, [(0.0, 8), (0.5, 70), (0.9, 125), (1.2, 140), (1.9, 75), (2.1, 8), (2.3, 6), (2.9, 20),
                           (3.4, 8)]),
             elbow=env(t, [(0.0, 0), (0.5, 20), (0.9, 45), (1.2, 55), (1.9, 20), (2.1, -10), (2.3, -8), (2.9, 8),
                           (3.4, 0)]),
             wrist=env(t, [(0.0, 0), (1.2, -10), (2.1, 12), (3.4, 0)]), fingers=20),
        antlers(fold=[-6 * whip * (1 + 0.3 * i) for i in range(3)],
                sweep=[env(t, [(0.0, 0), (1.2, 14), (1.9, 20), (2.9, 2)]) - 16 * whip * (1 + 0.4 * i)
                       for i in range(3)],
                sway=[0, 0, 0]),
        moss(bend=bend, cape=env(t, [(0.0, 4), (1.2, 12), (1.9, 20), (2.9, 6)]) + 14 * whip,
             tabard=(env(t, [(0.0, 0), (1.2, -10), (2.1, 16), (3.4, 0)]) + 10 * whip,
                     env(t, [(0.0, 0), (1.2, -12), (2.1, 22), (3.4, 0)]) + 16 * tip)),
        feet(l=(env(t, [(0.0, 0.0), (1.2, 0.0), (1.9, 0.18)]), 0.0, 0.0),
             r=(env(t, [(0.0, 0.0), (1.2, 0.0), (1.9, -0.06)]), 0.0, 0.0)),
        fx_pose(**shock(t, SLAM_IMPACT, SLAM_WAVE_RADIUS, SLAM_WAVE_LIFE, SLAM_FISTS),
                **burst(fx.DEBRIS_NAMES, t, SLAM_IMPACT, SLAM_FISTS, **SLAM_DEBRIS)),
    )


# ---------------------------------------------------------------- SWIPE_COMBO
SWIPE_R = 0.7             # the right paw crosses (s)
SWIPE_L = 1.6             # the left paw crosses
ARC_OPEN = (-0.15, -0.1, 0.0)  # the trail starts, is half open and fully open at these times around a crossing
ARC_GONE = 0.25           # and is gone this long after it
ARC_HEIGHT = 1.35         # swipe trail height (m master)
ARC_TILT = (18, 25)       # the trail's bank and turn toward the swiping side (deg)
ARC_TAIL_SCALE = 0.25     # the whole tail's scale before it unrolls
ARC_TAIL_CURL = 14.0      # a not yet revealed tail bone's curl (deg)
SWIPE_LEAVES = dict(speed=1.6, lift=0.8, life=0.8, spread=60)
SWIPE_LEAF_AT = (0.6, -0.8)    # where the leaves tear off, sideways and forward of him (m master)
SWIPE_LEAF_HEADING = 70


def _arc_open(t: float, cross: float) -> float:
    """0 (hidden) .. 1 (fully open) for the trail of the paw crossing at `cross`."""
    start, half, full = (cross + d for d in ARC_OPEN)
    return env(t, [(start, 0.0), (half, 0.5), (full, 1.0)]) if start < t < cross + ARC_GONE else 0.0


def _arc(opened: float) -> dict:
    """Swipe-trail bones (A1 at the head ... the tail): the head shows first, the tail unrolls behind it. Scale
    is inherited down the chain, so each bone scales by its target over its parent's."""
    bones, parent = {}, 1.0
    for i, bone in enumerate(fx.ARC_BONE_NAMES):
        reveal = min(max(opened * len(fx.ARC_BONE_NAMES) - i, 0.0), 1.0)
        target = ARC_TAIL_SCALE + (1.0 - ARC_TAIL_SCALE) * reveal
        k = target / parent
        bones[bone] = {"rot": (0, 0, ARC_TAIL_CURL * (1.0 - reveal)), "scale": (k, k, k)}
        parent = target
    return bones


def _trail(name: str, opened: float, side: float) -> dict:
    return _shown(name, 1.0 if opened else 0.0, loc=(0.0, 0.0, ARC_HEIGHT),
                  rot=(0, side * ARC_TILT[0], -side * ARC_TILT[1]), bones=_arc(opened))


def swipe_at(t: float) -> dict:
    """Two wide paw swipes: the right arm winds back and sweeps across with the whole torso, then the left
    arm answers the other way; a glowing trail marks each sweep, leaves tear off."""
    turn = env(t, [(0.0, 0), (0.4, -28), (0.6, -8), (0.7, 26), (1.0, 30), (1.3, 30), (1.5, 8), (1.6, -26),
                   (1.9, -30), (2.3, 0)])
    swing_r = env(t, [(0.0, 0), (0.4, -45), (0.6, 30), (0.7, 70), (1.0, 60), (1.3, 20), (2.3, 0)])
    swing_l = env(t, [(0.0, 0), (1.0, 0), (1.3, -45), (1.5, 30), (1.6, 70), (1.9, 60), (2.3, 0)])
    raise_r = env(t, [(0.0, 0), (0.4, 40), (0.6, 30), (0.7, 22), (1.3, 8), (2.3, 0)])
    raise_l = env(t, [(0.0, 0), (1.0, 4), (1.3, 40), (1.5, 30), (1.6, 22), (2.3, 0)])
    leaves_r = burst(fx.LEAF_NAMES[:2], t, SWIPE_R, (-SWIPE_LEAF_AT[0], SWIPE_LEAF_AT[1], ARC_HEIGHT),
                     heading=-SWIPE_LEAF_HEADING, **SWIPE_LEAVES)
    leaves_l = burst(fx.LEAF_NAMES[2:4], t, SWIPE_L, (SWIPE_LEAF_AT[0], SWIPE_LEAF_AT[1], ARC_HEIGHT),
                     heading=SWIPE_LEAF_HEADING, **SWIPE_LEAVES)
    return merge(
        body(rise=-0.05, shift=0.04 * math.copysign(1.0, turn) if turn else 0.0, hips=(0, turn * 0.4, 0),
             spine=(10, turn * 0.8, 0), head=(0, -turn * 0.3, 0)),
        arms(swing_r=swing_r, swing_l=swing_l, raise_r=raise_r, raise_l=raise_l,
             elbow_r=env(t, [(0.0, 0), (0.4, 40), (0.7, 5), (1.3, 20), (2.3, 0)]),
             elbow_l=env(t, [(0.0, 0), (1.3, 40), (1.6, 5), (2.3, 0)]), fingers=-6),
        antlers(fold=[0, 0, 0], sweep=[4, 4, 4], sway=[-turn * 0.12 * (1 + 0.3 * i) for i in range(3)]),
        moss(bend=10, cape=6, cape_side=turn * 0.2, tabard=(4, 6), tabard_side=-turn * 0.15),
        feet(l=(0.1, 0.0, 0.0), r=(-0.1, 0.0, 0.0)),
        fx_pose(**_trail("Arc_R", _arc_open(t, SWIPE_R), -1.0), **_trail("Arc_L", _arc_open(t, SWIPE_L), 1.0),
                **_leaves({**leaves_r, **leaves_l}, t)),
    )


# ---------------------------------------------------------------- ROOT_SPIKES
SPIKE_STOMP = 1.2
SPIKE_LINE = (-0.9, -1.5, -2.1, -2.7, -3.3)  # spike distance in front of him (m master, -Y = facing)
SPIKE_ZIGZAG = 0.18       # spikes alternate this far to either side of the line (m master)
SPIKE_LEAN = 8.0          # and lean that way (deg)
SPIKE_TWIST = (6.0, 30.0)  # per spike: tilt forward and turn (deg), so no two look alike
SPIKE_CURL = 22.0         # deg per bone while a spike breaks out
SPIKE_SWAY = 6.0          # a risen spike's living sway (deg)
SPIKE_SWAY_RATE = 1.3     # sways per second
SPIKE_WAVE_RADIUS = 1.4
SPIKE_WAVE_LIFE = 0.6
SPIKE_STOMP_AT = (0.0, -0.3, 0.05)
SPIKE_DEBRIS_AT = (0.0, -1.4, 0.05)
SPIKE_DEBRIS = dict(speed=1.2, lift=2.4, life=1.1, spread=120)
STOMP_RING = (1.4, 1.8)
SPIKE_RISE = [((1.2, 0.0), (1.4, 1.0)), ((1.2, 0.0), (1.4, 0.55), (1.6, 1.0)), ((1.4, 0.0), (1.6, 1.0)),
              ((1.4, 0.0), (1.6, 0.5), (1.9, 1.0)), ((1.6, 0.0), (1.9, 1.0))]
SPIKE_SINK = [(2.2, 1.0), (2.5, 0.35), (3.0, 0.0)]


def _spike(i: int, t: float) -> dict:
    up = env(t, [*SPIKE_RISE[i], *SPIKE_SINK])
    if up <= 0.01:
        return {}
    side = 1 if i % 2 else -1
    curl = SPIKE_CURL * (1.0 - up)            # bent while breaking out, straight when risen
    sway = SPIKE_SWAY * up * math.sin(2 * math.pi * (SPIKE_SWAY_RATE * t + 0.2 * i))
    return {fx.SPIKE_NAMES[i]: {
        "loc": (SPIKE_ZIGZAG * side, SPIKE_LINE[i], -fx.SPIKE_HEIGHT[i] * (1.0 - up)),
        "rot": (SPIKE_LEAN * side, SPIKE_TWIST[0] * i, SPIKE_TWIST[1] * i),
        "bones": {bone: {"rot": (curl * (0.4 + 0.3 * j), 0, sway)} for j, bone in enumerate(fx.SPIKE_BONE_NAMES)}}}


def spikes_at(t: float) -> dict:
    """He lifts one foot high, stamps it down, and a line of glowing root spikes breaks out of the ground
    in front of him one after another; they hold, then sink back as he recovers."""
    bend = env(t, [(0.0, 4), (0.5, -6), (0.9, -12), (1.2, 18), (1.4, 16), (1.9, 12), (2.5, 8), (3.0, 4)])
    jolt = ring(t, SPIKE_STOMP, 1.0, *STOMP_RING)
    spikes = {}
    for i in range(fx.SPIKES):
        spikes.update(_spike(i, t))
    return merge(
        body(rise=env(t, [(0.0, 0.0), (0.5, 0.02), (0.9, 0.04), (1.2, -0.14), (1.4, -0.12), (1.9, -0.08),
                          (3.0, 0.0)]),
             shift=env(t, [(0.0, 0.0), (0.5, 0.08), (0.9, 0.1), (1.2, 0.0)]),
             spine=(bend, 0, env(t, [(0.0, 0), (0.9, -6), (1.2, 0)])),
             head=(env(t, [(0.0, 0), (1.2, 14), (3.0, 2)]), 0, 0)),
        arms(raise_=env(t, [(0.0, 0), (0.5, 30), (0.9, 45), (1.2, 12), (1.9, 16), (3.0, 0)]),
             swing=env(t, [(0.0, 0), (0.9, -10), (1.2, 35), (1.9, 30), (3.0, 0)]),
             elbow=env(t, [(0.0, 0), (0.9, 30), (1.2, 0), (3.0, 0)]),
             fingers=env(t, [(0.0, 10), (1.2, -20), (3.0, 10)])),
        antlers(fold=[-5 * jolt] * 3, sweep=[env(t, [(0.0, 0), (0.9, 10), (1.2, -6), (3.0, 0)])] * 3,
                sway=[0, 0, 0]),
        moss(bend=bend, cape=6 + 12 * jolt,
             tabard=(10 * ring(t, SPIKE_STOMP, 1.0, STOMP_RING[0], 1.5),
                     12 * ring(t, SPIKE_STOMP, 1.0, STOMP_RING[0], TIP_DECAY))),
        feet(r=(env(t, [(0.0, 0.0), (0.5, 0.05), (0.9, 0.12), (1.2, 0.15)]),
                env(t, [(0.0, 0.0), (0.5, 0.25), (0.9, 0.45), (1.2, 0.0)]),
                env(t, [(0.0, 0), (0.9, 15), (1.2, 0)]))),
        fx_pose(**spikes,
                **shock(t, SPIKE_STOMP, SPIKE_WAVE_RADIUS, SPIKE_WAVE_LIFE, SPIKE_STOMP_AT),
                **burst(fx.DEBRIS_NAMES, t, SPIKE_STOMP, SPIKE_DEBRIS_AT, **SPIKE_DEBRIS)),
    )


# ---------------------------------------------------------------- THORN_VOLLEY
THORN_FIRE = 1.2
THORN_SPEED = 3.6         # m/s master
THORN_FAN = 70.0          # the thorns fan out over this angle (deg)
THORN_FLIGHT = 0.9        # s until they leave the canvas
THORN_PITCH = 100.0       # a thorn (built along +Z) turned to point forward and dip 10 deg (deg)
THORN_DROP = (0.5, 0.3)   # m/s and m/s^2 the thorns sink while they fly
SPORE_FAN = 100.0
SPORE_DRIFT = 0.9         # m/s master
SPORE_LIFE = 1.3          # s; they shrink away over the last SPORE_FADE s
SPORE_FADE = 0.3


def _thorns(t: float) -> dict:
    dt = t - THORN_FIRE
    if not 0.0 <= dt < THORN_FLIGHT:
        return {}
    shot = {}
    for i, name in enumerate(fx.THORN_NAMES):
        a = math.radians(-THORN_FAN / 2 + THORN_FAN * (i + 0.5) / fx.THORNS)
        d = 0.3 + THORN_SPEED * dt * (0.85 + 0.3 * (i % 3) / 2)
        z = CHEST[2] + 0.12 * (i % 3) - THORN_DROP[0] * dt - THORN_DROP[1] * dt * dt
        shot[name] = {"loc": (CHEST[0] + math.sin(a) * d, CHEST[1] - math.cos(a) * d, z),
                      "rot": (THORN_PITCH, 0, math.degrees(a))}
    return shot


def _spores(t: float) -> dict:
    dt = t - THORN_FIRE
    if not 0.0 <= dt < SPORE_LIFE:
        return {}
    cloud = {}
    for i, name in enumerate(fx.SPORE_NAMES):
        a = math.radians(-SPORE_FAN / 2 + SPORE_FAN * (i + 0.5) / fx.SPORES)
        d = 0.2 + SPORE_DRIFT * dt * (0.7 + 0.3 * (i % 2))
        fade = min(1.0, (SPORE_LIFE - dt) / SPORE_FADE)
        cloud[name] = {"loc": (CHEST[0] + math.sin(a) * d, CHEST[1] - math.cos(a) * d,
                               CHEST[2] - 0.2 + 0.25 * math.sin(3 * a + dt)),
                       "scale": max(min(1.0, 0.4 + dt * 1.2) * fade, 0.0)}
    return cloud


def thorns_at(t: float) -> dict:
    """He draws breath and opens his arms wide (the chest core bared), then thrusts the chest forward: a fan
    of thorns shoots out and a cloud of glowing spores drifts after them."""
    bend = env(t, [(0.0, 2), (0.5, -10), (0.9, -16), (1.2, 16), (1.4, 14), (1.6, 12), (1.8, 8), (2.1, 4),
                   (2.5, 2)])
    return merge(
        body(rise=env(t, [(0.0, 0.0), (0.9, 0.04), (1.2, -0.06), (2.5, 0.0)]),
             back=env(t, [(0.0, 0.0), (0.9, 0.08), (1.2, -0.04), (2.5, 0.0)]), spine=(bend, 0, 0),
             neck=(env(t, [(0.0, 0), (0.9, -10), (1.2, 8), (2.5, 0)]), 0, 0),
             head=(env(t, [(0.0, 0), (0.9, -12), (1.2, 4), (2.5, 0)]), 0, 0)),
        arms(raise_=env(t, [(0.0, 0), (0.5, 35), (0.9, 55), (1.2, 40), (1.8, 30), (2.5, 0)]),
             swing=env(t, [(0.0, 0), (0.5, -15), (0.9, -25), (1.2, -40), (1.8, -30), (2.5, 0)]),
             elbow=env(t, [(0.0, 0), (0.9, 10), (1.2, 25), (2.5, 0)]),
             fingers=env(t, [(0.0, 10), (0.9, -20), (1.2, -24), (2.5, 10)])),
        antlers(fold=[0, 0, 0], sweep=[env(t, [(0.0, 0), (0.9, 12), (1.2, -8), (2.5, 0)])] * 3, sway=[0, 0, 0]),
        moss(bend=bend, cape=env(t, [(0.0, 2), (0.9, 6), (1.2, 18), (2.5, 4)]),
             tabard=(env(t, [(0.0, 0), (1.2, 12), (2.5, 0)]), env(t, [(0.0, 0), (1.2, 16), (2.5, 0)]))),
        feet(l=(0.12, 0.0, 0.0), r=(-0.12, 0.0, 0.0)),
        fx_pose(**_thorns(t), **_spores(t)),
    )


# ---------------------------------------------------------------- ROAR
ROAR_PEAK = 1.1
ROAR_HOLD_END = 2.2       # the roar shakes him until here (s)
ROAR_SHAKE = (3.0, 6.0)   # deg and Hz of the roaring shudder
ROAR_WAVE_RADIUS = 2.8
ROAR_WAVE_LIFE = 1.3
ROAR_GROUND = (0.0, 0.0, 0.03)


def roar_at(t: float) -> dict:
    """A threatening roar: he rears and fills the chest, then throws head and arms forward and roars; a ring
    of wind rolls out over the ground and leaves whirl around him."""
    bend = env(t, [(0.0, 0), (0.4, -8), (0.8, -14), (1.1, 12), (1.7, 14), (2.2, 10), (2.6, 4), (3.0, 0)])
    shaking = ROAR_PEAK <= t < ROAR_HOLD_END
    shake = ROAR_SHAKE[0] * math.sin(2 * math.pi * ROAR_SHAKE[1] * (t - ROAR_PEAK)) if shaking else 0.0
    return merge(
        body(rise=env(t, [(0.0, 0.0), (0.8, 0.04), (1.1, -0.06), (2.2, -0.04), (3.0, 0.0)]), spine=(bend, shake, 0),
             neck=(env(t, [(0.0, 0), (0.8, -10), (1.1, 14), (2.2, 12), (3.0, 0)]), 0, 0),
             head=(env(t, [(0.0, 0), (0.4, -10), (0.8, -24), (1.1, -6), (1.7, -8), (2.6, -2), (3.0, 0)]), shake, 0)),
        arms(raise_=env(t, [(0.0, 0), (0.4, 18), (0.8, 35), (1.1, 28), (2.2, 24), (3.0, 0)]),
             swing=env(t, [(0.0, 0), (0.8, -12), (1.1, -24), (2.2, -20), (3.0, 0)]),
             elbow=env(t, [(0.0, 0), (0.8, 20), (1.1, 35), (2.6, 10), (3.0, 0)]),
             fingers=env(t, [(0.0, 10), (1.1, 34), (3.0, 10)])),
        antlers(fold=[0, 0, 0], sweep=[env(t, [(0.0, 0), (0.8, 16), (1.1, -6), (2.2, -4), (3.0, 0)])] * 3,
                sway=[shake * 0.6] * 3),
        moss(bend=bend, cape=env(t, [(0.0, 2), (1.1, 16), (2.2, 14), (3.0, 3)]) + 2 * shake,
             tabard=(8 + shake, 10 + shake)),
        feet(l=(0.1, 0.0, 0.0), r=(-0.12, 0.0, 0.0)),
        fx_pose(**shock(t, ROAR_PEAK, ROAR_WAVE_RADIUS, ROAR_WAVE_LIFE, ROAR_GROUND),
                **_leaves(swirl(fx.LEAF_NAMES, t, ROAR_PEAK, 2.0, radius=(0.8, 2.6), height=(0.3, 2.0), turns=0.9),
                          t)),
    )


# ---------------------------------------------------------------- HIT_REACT
def hit_at(t: float) -> dict:
    """A short flinch from a blow: the chest jolts back, the head turns away, a few leaves shake loose."""
    jolt = env(t, [(0.0, 0.0), (0.1, 1.0), (0.3, 0.35), (0.6, 0.0)])
    return merge(
        body(back=0.05 * jolt, spine=(-10 * jolt, 6 * jolt, 0), head=(-8 * jolt, -10 * jolt, 0)),
        arms(raise_=10 * jolt, swing=-8 * jolt, fingers=-10 * jolt),
        antlers(fold=[-4 * jolt] * 3, sweep=[8 * jolt * (1 + 0.4 * i) for i in range(3)], sway=[0, 0, 0]),
        moss(bend=-10 * jolt, cape=-6 * jolt, tabard=(10 * jolt, 14 * jolt)),
        feet(),
        fx_pose(**_leaves(fall(fx.LEAF_NAMES[:3], t, 0.1, 0.8, top=2.3, spread=0.5), t)),
    )
