"""The elementals' four shared attacks and their free hands (pure Python; user 2026-10-09/10).

- blow: a fist is wound up and thrown. From the launch pose on the game leads that hand as an actor
  of its own (it seeks the player, sticks in the ground, flies back in a bow), so the clip ends with
  the body's follow-through; `blow_catch` takes the hand back. The hand's own pictures are the free
  hand clips at the end of this module (the hand layer alone).
- slam: both fists come down on the ground in front of it (a shock wave).
- rush: it rams through in a line inside its whirl (start, loop, stop).
- throw: it gathers three of its chips over its left hand and flings them (the game's projectiles).

Hand values are written for the left hand and mirrored; `to` is (out from the body, forward, up).
"""
from __future__ import annotations

import math

from elementals import layout
from elementals import poses as ps
from elementals.clips_life import JOLT
from elementals.clips_move import lean

FIST = 72.0                 # the claws' curl of a clenched fist (degrees)
# --- blow: wound up over four poses, thrown in one, two poses of follow-through.
BLOW = 0.7
LAUNCH_POSE = 4             # from this pose on the hand is the game's
WOUND_KEYS = [(0.0, 0.3), (0.1, 0.72, "lin"), (0.2, 1.0, "lin"), (0.3, 1.1, "lin"), (0.4, 0.0, "snap")]
THROWN_KEYS = [(0.3, 0.0), (0.4, 1.0, "snap"), (0.5, 0.85, "lin"), (0.6, 0.4, "lin"), (BLOW, 0.0, "lin")]
WOUND_HAND = ((-0.06, -0.44, 0.44), (-32.0, 0.0, 22.0))        # where the fist is drawn back to, its turn
THROWN_HAND = ((-0.46, 0.7, 0.16), (12.0, 0.0, -10.0))       # where it leaves the body
BLOW_CATCH = 0.4
CATCH_HAND = ((-0.3, 0.72, 0.1), (-20.0, 0.0, -8.0))          # where the returning hand is handed back
REACH_KEYS = [(0.0, 1.0), (0.1, 0.0, "snap")]
RECOIL_KEYS = [(0.0, 0.0), (0.1, 1.0, "snap"), (0.2, 0.45, "lin"), (0.3, 0.12, "lin"), (BLOW_CATCH, 0.0, "lin")]
# --- slam: both fists rise over its head, come down in one beat, hold in the ground and lift again.
SLAM = 1.4
SLAM_POSE = 6               # the pose the fists meet the ground on
RISE_KEYS = [(0.0, 0.25), (0.1, 0.6, "lin"), (0.2, 0.85, "lin"), (0.3, 1.0, "lin"), (0.5, 1.08, "lin"), (0.6, 0.0, "snap")]
DOWN_KEYS = [(0.5, 0.0), (0.6, 1.0, "snap"), (0.9, 0.92, "lin"), (1.0, 0.6, "lin"), (1.1, 0.3, "lin"), (1.2, 0.12, "lin"), (SLAM, 0.0, "lin")]
RAISED_HAND = ((-0.3, -0.06, 0.7), (-42.0, 0.0, 0.0))
FISTS_LAND = (0.36, -0.86, 0.12)        # where the left fist meets the ground: x, back, up from the ground under it
SLAM_SHAKE = 0.012
# --- rush: it gathers itself, then rams ahead bent low inside its widened whirl.
RUSH_START, RUSH, RUSH_STOP = 0.5, 0.6, 0.6
RUSH_START_KEYS = [(0.0, -0.3), (0.1, -0.5, "lin"), (0.2, 0.4, "lin"), (0.3, 1.15, "lin"), (0.4, 1.03, "lin"), (RUSH_START, 1.0, "lin")]
RUSH_STOP_KEYS = [(0.0, 0.65), (0.1, -0.5, "lin"), (0.2, -0.36, "lin"), (0.3, 0.16, "lin"), (0.4, -0.06, "lin"), (RUSH_STOP, 0.0, "lin")]
RUSH_LEAN = 2.6             # the rush's lean as a multiple of the glide's
RUSH_WIDE, RUSH_SHUDDER = 1.22, 0.012
RUSH_HAND = ((-0.14, -0.34, 0.16), (48.0, 0.0, 26.0), 34.0)
# --- throw: chips gather over the left hand, it draws back and flings them.
THROW = 1.2
THROW_POSE = 7              # the pose the chips leave the hand on
THROWN_CHIPS = (1, 2, 5)    # which chips it throws
GATHER_KEYS = [(0.0, 0.2), (0.1, 0.5, "lin"), (0.2, 0.8, "lin"), (0.3, 1.0, "lin"), (0.4, 1.0), (0.5, 0.0, "smooth")]
COCK_KEYS = [(0.4, 0.0), (0.5, 0.7, "lin"), (0.6, 1.0, "lin"), (0.7, 0.0, "snap")]
FLING_KEYS = [(0.6, 0.0), (0.7, 1.0, "snap"), (0.8, 0.8, "lin"), (0.9, 0.45, "lin"), (1.0, 0.2, "lin"), (1.1, 0.06, "lin"), (THROW, 0.0, "lin")]
GATHER_HAND = ((-0.16, 0.12, 0.5), (-15.0, 165.0, 0.0), -22.0)
COCK_HAND = ((-0.1, -0.4, 0.5), (-40.0, 120.0, 20.0), 10.0)
FLING_HAND = ((-0.4, 0.7, 0.3), (30.0, 0.0, -15.0), -34.0)
CHIP_OVER_HAND, CHIP_RING = 0.2, 0.09      # the gathered chips float this far above the palm, on a ring this wide
CHIPS_BACK = (0.8, THROW)   # when new chips rise out of the whirl to their places
# --- the free hand (the hand layer alone): how high the fist flies and the open hand returns (m).
FLY_HEIGHT, STUCK_HEIGHT = 0.9, 0.08
FIST_FLY, FIST_HIT, FIST_PULL, HAND_RETURN = 0.2, 0.5, 0.3, 0.2
FLY_TURN = (14.0, 0.0, 0.0)
STUCK_TURN = (68.0, 0.0, 0.0)


def _weigh(hand: tuple, share: float) -> tuple:
    return tuple(tuple(v * share for v in value) if isinstance(value, tuple) else value * share for value in hand)


def _sum(*hands: tuple) -> tuple:
    return tuple(tuple(sum(vs) for vs in zip(*values)) if isinstance(values[0], tuple) else sum(values) for values in zip(*hands))


def _jolt(pose: dict, share: float) -> None:
    ps.spread(pose, JOLT * share)


def blow_at(t: float, phase: int = 1, side: str = ".L") -> dict:
    """The fist of `side` is drawn back with the torso wound up, then thrown forward in one beat; the
    body lunges after it and comes back."""
    wound, thrown = ps.track(t, WOUND_KEYS), ps.track(t, THROWN_KEYS)
    left: dict = {}     # written for the left fist, mirrored for the right one
    ps.put(left, "COG", loc=(0.0, 0.03 * wound - 0.04 * thrown, -0.07 * wound + 0.17 * thrown))
    ps.put(left, "BODY", rot=(-8.0 * wound + 15.0 * thrown, 0.0, 18.0 * wound - 26.0 * thrown))
    ps.part(left, "head", rot=(-5.0 * wound + 8.0 * thrown, 0.0, -10.0 * wound + 12.0 * thrown))
    ps.part(left, "jaw", loc=(0.0, 0.0, -0.03 * thrown), rot=(10.0 * thrown, 0.0, 0.0))
    for brow, sign in (("brow.L", 1.0), ("brow.R", -1.0)):
        ps.part(left, brow, rot=(0.0, sign * 10.0 * max(wound, thrown), 0.0))
    held = 1.0 if t >= LAUNCH_POSE * ps.BEAT_MS / 1000.0 else wound
    to, rot = _sum(_weigh(WOUND_HAND, wound), _weigh(THROWN_HAND, 1.0 if thrown and t >= 0.4 else 0.0))
    ps.hand(left, ".L", to=to, rot=rot, curl=FIST * min(1.0, held + 0.4), thumb=FIST * 0.6 * min(1.0, held + 0.4))
    ps.hand(left, ".R", to=(-0.1 * wound + 0.1 * thrown, 0.22 * wound - 0.3 * thrown, 0.1 * wound + 0.12 * thrown),
            rot=(-20.0 * wound + 22.0 * thrown, 0.0, -12.0 * wound - 20.0 * thrown), curl=12.0 * wound - 20.0 * thrown)
    ps.spread(left, JOLT * ps.track(t, [(0.3, 0.0), (0.4, 0.5, "snap"), (0.5, 1.0, "snap"), (0.6, 0.3, "lin"), (BLOW, 0.0, "lin")]))
    engaged = max(min(1.0, wound * 1.5), 1.0 if t >= 0.4 else 0.0)
    pose = ps.drift(0.0, phase, hands=1.0 - engaged * 0.8)
    ps.add(pose, left if side == ".L" else ps.mirrored(left))
    ps.whirl(pose, t, BLOW, ps.BUSY if phase == 2 else ps.CALM, lean=(0.0, 0.1 * thrown - 0.04 * wound),
             **{k: v for k, v in ps.funnel(phase).items() if k != "table"})
    return pose


def blow_catch_at(t: float, phase: int = 1, side: str = ".L") -> dict:
    """The hand comes back: the body reaches for it, takes it with a recoil and settles."""
    reach, recoil = ps.track(t, REACH_KEYS), ps.track(t, RECOIL_KEYS)
    left: dict = {}
    ps.put(left, "COG", loc=(0.0, -0.02 * reach + 0.02 * recoil, 0.08 * reach - 0.06 * recoil))
    ps.put(left, "BODY", rot=(8.0 * reach - 9.0 * recoil, 0.0, -14.0 * reach + 11.0 * recoil))
    ps.part(left, "head", rot=(4.0 * reach - 6.0 * recoil, 0.0, 6.0 * reach))
    ps.hand(left, ".L", to=_sum(_weigh(CATCH_HAND[0], reach), (0.04 * recoil, -0.18 * recoil, 0.08 * recoil)),
            rot=_sum(_weigh(CATCH_HAND[1], reach), (20.0 * recoil, 0.0, 10.0 * recoil)), curl=-14.0 * reach + 18.0 * recoil)
    ps.hand(left, ".R", to=(0.05 * recoil, -0.06 * recoil, 0.03 * recoil))
    ps.spread(left, JOLT * 0.7 * recoil)
    pose = ps.drift(0.0, phase)
    ps.add(pose, left if side == ".L" else ps.mirrored(left))
    ps.whirl(pose, t, BLOW_CATCH, lean=(0.0, 0.05 * reach - 0.05 * recoil), **ps.funnel(phase))
    return pose


def slam_at(t: float, phase: int = 1) -> dict:
    """Both fists rise over its head while it rears up, come down on the ground in front of it in one
    beat, hold there trembling and lift again."""
    rise, down = ps.track(t, RISE_KEYS), ps.track(t, DOWN_KEYS)
    struck = t >= SLAM_POSE * ps.BEAT_MS / 1000.0 - 1e-9
    pose = ps.drift(0.0, phase, hands=1.0 - max(min(rise * 2.0, 1.0), down))
    shake = SLAM_SHAKE * (rise if not struck else ps.ramp(t, 1.0, 0.6))
    jitter = ps.wobble(5, t + 0.05)
    ps.put(pose, "COG", loc=(jitter[0] * shake, 0.08 * rise - 0.14 * down, -0.06 * rise + 0.22 * down))
    ps.put(pose, "BODY", rot=(-17.0 * rise + 30.0 * down, 0.0, 0.0))
    ps.part(pose, "head", rot=(-10.0 * rise + 6.0 * down, 0.0, 0.0))
    ps.part(pose, "jaw", loc=(0.0, 0.0, -0.04 * down), rot=(13.0 * down, 0.0, 0.0))
    for name, trail in (("tail_1", 0.03), ("tail_2", 0.07)):
        ps.part(pose, name, loc=(0.0, trail * down, 0.0))
    ps.spread(pose, JOLT * (0.3 * rise + ps.track(t, [(0.5, 0.0), (0.6, 1.3, "snap"), (0.7, 0.8, "lin"), (1.0, 0.3, "lin"), (SLAM, 0.0, "lin")])))
    for side, sign in ((".L", 1.0), (".R", -1.0)):
        to, rot = _weigh(RAISED_HAND, rise)
        ps.hand(pose, side, to=to, rot=rot, curl=FIST * max(min(rise * 1.6, 1.0), min(down * 1.4, 1.0)),
                thumb=FIST * 0.6 * max(min(rise * 1.6, 1.0), min(down * 1.4, 1.0)))
        ps.part(pose, "brow" + side, rot=(0.0, sign * 12.0 * max(rise, down), 0.0))
        if struck:
            now = ps.hand_spot(pose, side)
            land = (sign * FISTS_LAND[0], FISTS_LAND[1], FISTS_LAND[2])
            ps.hand_to(pose, side, tuple(a + (b - a) * down for a, b in zip(now, land)))
            ps.part(pose, "hand" + side, rot=(72.0 * down, 0.0, sign * 12.0 * down))
    for index in range(len(layout.CHIPS)):
        ps.part(pose, f"chip_{index + 1}", loc=(0.0, 0.0, 0.05 * ps.track(t, [(0.5, 0.0), (0.6, 0.4, "snap"), (0.7, 1.0, "lin"), (1.0, 0.2, "lin"), (SLAM, 0.0, "lin")])))
    look = ps.funnel(phase)
    ps.whirl(pose, t, SLAM, look["table"], wide=look.get("wide", 1.0) * (1.0 - 0.08 * rise + 0.14 * down),
             tall=look.get("tall", 1.0) * (1.0 + 0.1 * rise - 0.12 * down), lean=(0.0, 0.14 * down - 0.04 * rise))
    return pose


def _rush(pose: dict, t: float, length: float, share: float, phase: int) -> None:
    """The rush's pose at `share` (below 0: reared back against the way) and its whirl."""
    foot = lean(pose, RUSH_LEAN * share)     # the same lean in both phases: the second stance's would leave the frame
    ps.put(pose, "COG", loc=(0.0, -0.06 * abs(share), 0.0))
    ps.part(pose, "head", rot=(-9.0 * share, 0.0, 0.0))
    to, rot, curl = _weigh(RUSH_HAND, share)
    for side in (".L", ".R"):
        ps.hand(pose, side, to=to, rot=rot, curl=curl)
    look = ps.funnel(phase)
    ps.whirl(pose, t, length, ps.BUSY, wide=look.get("wide", 1.0) * (1.0 + (RUSH_WIDE - 1.0) * abs(share)),
             tall=look.get("tall", 1.0) * (1.0 - 0.08 * abs(share)), trail=foot)


def rush_start_at(t: float, phase: int = 1) -> dict:
    pose = ps.drift(0.0, phase)
    _rush(pose, t, RUSH_START, ps.track(t, RUSH_START_KEYS), phase)
    return pose


def rush_at(t: float, phase: int = 1) -> dict:
    """The loop: bent low it rams ahead and shudders in its whirl."""
    w = math.tau * t / RUSH
    pose = ps.drift(w, phase)
    ps.put(pose, "COG", loc=(RUSH_SHUDDER * math.sin(2.0 * w), 0.0, 0.0))
    ps.put(pose, "BODY", rot=(0.0, 3.0 * math.sin(w), 0.0))
    _rush(pose, t, RUSH, 1.0, phase)
    return pose


def rush_stop_at(t: float, phase: int = 1) -> dict:
    pose = ps.drift(0.0, phase)
    _rush(pose, t, RUSH_STOP, ps.track(t, RUSH_STOP_KEYS), phase)
    return pose


def throw_at(t: float, phase: int = 1) -> dict:
    """Three chips gather over its raised left hand, it draws back and flings them; new chips rise out
    of the whirl to their places."""
    gather, cock, fling = ps.track(t, GATHER_KEYS), ps.track(t, COCK_KEYS), ps.track(t, FLING_KEYS)
    flown = t >= THROW_POSE * ps.BEAT_MS / 1000.0 - 1e-9
    busy = max(gather, cock, fling)
    pose = ps.drift(0.0, phase, hands=1.0 - 0.8 * busy)
    ps.put(pose, "COG", loc=(0.0, 0.03 * cock - 0.03 * fling, -0.05 * cock + 0.12 * fling))
    ps.put(pose, "BODY", rot=(-6.0 * cock + 12.0 * fling, 0.0, 6.0 * gather + 16.0 * cock - 22.0 * fling))
    ps.part(pose, "head", rot=(-4.0 * cock + 6.0 * fling, 0.0, -8.0 * cock + 10.0 * fling))
    ps.part(pose, "jaw", loc=(0.0, 0.0, -0.03 * fling), rot=(9.0 * fling, 0.0, 0.0))
    to, rot, curl = _sum(_weigh(GATHER_HAND, gather), _weigh(COCK_HAND, cock), _weigh(FLING_HAND, fling))
    ps.hand(pose, ".L", to=to, rot=rot, curl=curl)
    ps.hand(pose, ".R", to=(-0.06 * cock + 0.08 * fling, 0.16 * cock - 0.2 * fling, 0.06 * busy), rot=(0.0, 0.0, -14.0 * cock - 10.0 * fling))
    ps.spread(pose, JOLT * 0.6 * fling)
    palm = ps.hand_spot(pose, ".L")
    back = ps.smooth(ps.ramp(t, *CHIPS_BACK))
    for order, number in enumerate(THROWN_CHIPS):
        name = f"chip_{number}"
        rest = layout.rest(name)
        if flown:   # a new chip rises out of the whirl's top to its place
            rise = (0.0, 0.0, layout.WHIRL_TIERS[-1])
            floats = pose.get(layout.rig_name(name), {})
            now, turned = floats.get("loc", (0.0, 0.0, 0.0)), floats.get("rot", (0.0, 0.0, 0.0))
            pose[layout.rig_name(name)] = {
                "loc": tuple((r - q) * (1.0 - back) + n * back for r, q, n in zip(rise, rest, now)),
                "rot": (0.0, 0.0, turned[2] * back + 200.0 * (1.0 - back)), "scale": (max(back, ps.HIDDEN),) * 3}
            continue
        angle = math.tau * (order / len(THROWN_CHIPS) + 1.4 * t)
        over = (palm[0] + CHIP_RING * math.cos(angle), palm[1] + CHIP_RING * math.sin(angle), palm[2] + CHIP_OVER_HAND)
        held = max(gather, 1.0 if cock > 0.0 else 0.0)
        ps.part(pose, name, loc=tuple((o - r) * held for o, r in zip(over, rest)), rot=(0.0, 0.0, 360.0 * t))
    look = ps.funnel(phase)
    ps.whirl(pose, t, THROW, lean=(0.0, 0.07 * fling - 0.03 * cock), **look)
    return pose


# ---------------------------------------------------------------- the free hand
def alone(side: str, spot: tuple, rot: tuple, curl: float, thumb: float | None = None) -> dict:
    """Only the hand of `side`, its palm at `spot` (x, back, up over the frame's ground point), every
    other part folded away: a picture of the hand the game leads itself."""
    pose: dict = {}
    ps.gone(pose, "BODY", "WHIRL", layout.rig_name("hand" + (".R" if side == ".L" else ".L")),
            *(f"CHIP_{index + 1}" for index in range(len(layout.CHIPS))))
    sign = 1.0 if side == ".L" else -1.0
    ps.hand(pose, side, rot=rot, curl=curl, thumb=thumb)
    ps.hand_to(pose, side, (sign * spot[0], spot[1], spot[2]))
    return pose


def fist_fly_at(t: float, phase: int = 1, side: str = ".L") -> dict:
    """The thrown fist in flight: clenched, knuckles ahead, rocking from pose to pose."""
    w = math.tau * t / FIST_FLY
    return alone(side, (0.0, 0.0, FLY_HEIGHT + 0.015 * math.cos(w)), (FLY_TURN[0], 9.0 * math.cos(w), 0.0), FIST, FIST * 0.6)


def fist_hit_at(t: float, phase: int = 1, side: str = ".L") -> dict:
    """The fist strikes the ground on its second pose and sticks in it (the last pose holds while it
    is stuck; the poses between let its dust and stones settle)."""
    height = ps.track(t, [(0.0, 0.34), (0.1, STUCK_HEIGHT - 0.03, "snap"), (0.2, STUCK_HEIGHT, "snap")])
    pitch = ps.track(t, [(0.0, 40.0), (0.1, STUCK_TURN[0] + 8.0, "snap"), (0.2, STUCK_TURN[0], "snap")])
    return alone(side, (0.0, 0.0, height), (pitch, 0.0, 0.0), FIST, FIST * 0.6)


def fist_pull_at(t: float, phase: int = 1, side: str = ".L") -> dict:
    """It works itself loose: a twist to one side, to the other, then it pops out and opens."""
    twist = ps.track(t, [(0.0, 14.0), (0.1, -12.0, "snap"), (0.2, 0.0, "snap")])
    height = ps.track(t, [(0.0, STUCK_HEIGHT + 0.02), (0.1, STUCK_HEIGHT + 0.07, "snap"), (0.2, 0.5, "snap")])
    pitch = ps.track(t, [(0.0, STUCK_TURN[0]), (0.1, STUCK_TURN[0] - 10.0, "snap"), (0.2, 8.0, "snap")])
    curl = ps.track(t, [(0.0, FIST), (0.1, FIST, "snap"), (0.2, -10.0, "snap")])
    return alone(side, (0.0, 0.0, height), (pitch, 0.0, twist), curl, curl * 0.6)


def hand_return_at(t: float, phase: int = 1, side: str = ".L") -> dict:
    """The open hand flying back to its body, its claws trailing."""
    w = math.tau * t / HAND_RETURN
    return alone(side, (0.0, 0.0, FLY_HEIGHT + 0.02 * math.cos(w)), (-22.0 + 6.0 * math.cos(w), 0.0, 0.0), -20.0 + 8.0 * math.cos(w))
