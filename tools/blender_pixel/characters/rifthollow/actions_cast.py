"""Rifthollow cast clips (spells v1, user decisions 2026-10-16).

One body clip serves many spells; the element effect sits at the hand (character.json "hand_anchors" gives
the game each hand's pixel per runtime frame). Three archetypes, all in place (the game roots or slows the
body), stepped keys 3 timeline frames apart, one exported frame per key, style "deutlich" like the strike:

- cast_flick_left / cast_flick_right (element bolt): a one-hand palm thrust straight ahead at shoulder
  height, alternating hands like the strike: the hand pulled back to the hip, the thrust (contact: the bolt
  leaves the palm), the follow-through, the recovery (cancel). The front foot steps out in the air in the
  wind-up, stands through the thrust and steps back in the air in the recovery, so no foot slides; the
  other foot keeps its rest spot.
- cast_charge_in / cast_charge_hold (loop) / cast_charge_release (Rissentladung, Rissschild, Glutatem): a
  two-hand push. The hold has both hands forward, palms out like a barrier (charging, the shield's guard
  and the breath channel share it); cast_hold_walk (gaits.py) walks with the same arms. The feet keep their
  rest spots in all three, so the hold walk starts and stops out of the hold pose.
- cast_slam (Erdstoss, Bruchwelle): both fists swing up past the head (the arms cannot reach over it: the
  head is wider than their reach), the hold, the swing down, a deep crouch with the fists on the ground in
  front of the feet (contact), the recovery (cancel). The feet keep their rest spots (up on the toes in the
  hold).

Frame meaning and timing live in character.json ("phases", "frame_durations_ms").
"""
from __future__ import annotations

from pose_kit import _foot, _limb, spaced_keys

# --- FLICK: hand = the thrusting hand; the front foot is the other one (like the strike's lunge).
FLICK_STEP = 0.08      # master m the front foot stands ahead of its rest spot while the palm thrusts
FLICK_LIFT = 0.03      # its height in the air on the way out and back


def _flick(hand: str, phase: int) -> dict:
    twist = 1 if hand == "R" else -1      # the right hand winds the torso to the right, then drives it left
    front = "L" if hand == "R" else "R"
    if phase == 0:   # wind-up: torso turned away, the hand pulled back to the hip, the front foot stepping out
        return {"COG": {"loc": (0, -0.02, -0.01)}, "SPINE": {"rot": (0, -22 * twist, 0)},
                "CHEST": {"rot": (0, -10 * twist, 0)}, "HEAD": {"rot": (2, 26 * twist, 0)},
                **_foot(front, y=FLICK_STEP / 2, z=FLICK_LIFT, pitch=-8),
                **_limb(hand, (-35, 0, 18), (85, 0, 0)), **_limb(front, (35, 0, 12), (30, 0, 0))}
    if phase == 1:   # contact: the arm straight out ahead at shoulder height, the body drives into it
        return {"COG": {"loc": (0, -0.035, 0.02)}, "SPINE": {"rot": (8, 14 * twist, 0)},
                "CHEST": {"rot": (0, 8 * twist, 0)}, "HEAD": {"rot": (-4, -20 * twist, 0)},
                **_foot(front, y=FLICK_STEP),
                **_limb(hand, (70, 0, 4), (4, 0, 0), sweep=-16), **_limb(front, (-22, 0, 22), (50, 0, 0))}
    if phase == 2:   # follow-through: the body carries on over the front foot, the arm sinks and crosses a little
        return {"COG": {"loc": (0, -0.04, 0.03)}, "SPINE": {"rot": (12, 24 * twist, 0)},
                "CHEST": {"rot": (0, 10 * twist, 0)}, "HEAD": {"rot": (-6, -26 * twist, 0)},
                **_foot(front, y=FLICK_STEP),
                **_limb(hand, (62, 0, 2), (14, 0, 0), sweep=-2), **_limb(front, (-26, 0, 26), (56, 0, 0))}
    # recover (cancellable): the arm comes down, the front foot steps back in the air
    return {"COG": {"loc": (0, -0.012, 0)}, "SPINE": {"rot": (3, 6 * twist, 0)}, "HEAD": {"rot": (0, -4 * twist, 0)},
            **_foot(front, y=FLICK_STEP / 2, z=FLICK_LIFT * 0.8, pitch=-6),
            **_limb(hand, (18, 0, 10), (26, 0, 0)), **_limb(front, (4, 0, 8), (14, 0, 0))}


# --- CHARGE: both hands forward, palms out. `reach` 1 pushes them out a little further (the hold's pulse).
HOLD_SWEEP = -14.0     # deg the forward-raised arms swing out: the hands stand wide, out past the torso


def _hold_arms(reach: float) -> dict:
    return _both((44 + 4 * reach, 0, 4), (8 - 4 * reach, 0, 0), sweep=HOLD_SWEEP)


def _both(upper: tuple, fore: tuple, sweep: float = 0.0) -> dict:
    return {**_limb("L", upper, fore, sweep), **_limb("R", upper, fore, sweep)}


CHARGE_HOLD_POSES = [
    # pushed out: the hands a little further ahead, the chest full
    {"COG": {"loc": (0, -0.022, 0)}, "SPINE": {"rot": (6, 0, 0)}, "CHEST": {"rot": (2, 0, 0)},
     "HEAD": {"rot": (-5, 0, 0)}, **_hold_arms(1.0)},
    # drawn in: the elbows give a little, the chest sinks (the pulse the glow follows)
    {"COG": {"loc": (0, -0.016, 0)}, "SPINE": {"rot": (5, 0, 0)}, "CHEST": {"rot": (-2, 0, 0)},
     "HEAD": {"rot": (-4, 0, 0)}, **_hold_arms(0.0)},
]

CHARGE_IN_POSES = [
    # gather: both hands drawn back to the hips, the body coils back
    {"COG": {"loc": (0, -0.03, -0.012)}, "SPINE": {"rot": (-4, 0, 0)}, "CHEST": {"rot": (-4, 0, 0)},
     "HEAD": {"rot": (2, 0, 0)}, **_both((-28, 0, 16), (95, 0, 0))},
    # the push out into the hold, a little past it
    {"COG": {"loc": (0, -0.028, 0.012)}, "SPINE": {"rot": (8, 0, 0)}, "HEAD": {"rot": (-6, 0, 0)},
     **_both((50, 0, 4), (6, 0, 0), sweep=HOLD_SWEEP)},
]

CHARGE_RELEASE_POSES = [
    # contact: the push, arms straight, the body leans into it
    {"COG": {"loc": (0, -0.04, 0.035)}, "SPINE": {"rot": (14, 0, 0)}, "CHEST": {"rot": (4, 0, 0)},
     "HEAD": {"rot": (-10, 0, 0)}, **_both((62, 0, 2), (0, 0, 0), sweep=-8)},
    # the recoil: the arms give, the body rocks back
    {"COG": {"loc": (0, -0.026, -0.008)}, "SPINE": {"rot": (2, 0, 0)}, "HEAD": {"rot": (-2, 0, 0)},
     **_both((52, 0, 10), (34, 0, 0), sweep=HOLD_SWEEP)},
    # recover (cancellable)
    {"COG": {"loc": (0, -0.01, 0)}, "SPINE": {"rot": (2, 0, 0)}, **_both((14, 0, 10), (22, 0, 0))},
]

# --- SLAM: both fists, the feet keep their spots.
SLAM_POSES = [
    # wind-up: a small dip, the arms sweep up and out
    {"COG": {"loc": (0, -0.03, 0)}, "SPINE": {"rot": (4, 0, 0)}, "HEAD": {"rot": (-4, 0, 0)},
     **_both((20, 0, 60), (30, 0, 0))},
    # the hold: stretched, up on the toes, the fists up beside the head
    {"COG": {"loc": (0, 0.02, -0.01), "scale": (0.97, 1.04, 0.97)}, "SPINE": {"rot": (-8, 0, 0)},
     "CHEST": {"rot": (-4, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
     **_foot("L", z=0.015, pitch=-16), **_foot("R", z=0.015, pitch=-16), **_both((10, 0, 50), (0, 0, 40))},
    # the swing down: the body drops, the fists come down in front
    {"COG": {"loc": (0, -0.07, 0.02)}, "SPINE": {"rot": (20, 0, 0)}, "HEAD": {"rot": (-14, 0, 0)},
     **_both((50, 0, 18), (10, 0, 0), sweep=6)},
    # contact: a deep crouch, the fists on the ground in front of the feet
    {"COG": {"loc": (0, -0.14, 0.03), "scale": (1.05, 0.94, 1.05)}, "SPINE": {"rot": (32, 0, 0)},
     "CHEST": {"rot": (10, 0, 0)}, "HEAD": {"rot": (-26, 0, 0)}, **_both((56, 0, 6), (6, 0, 0), sweep=-6)},
    # recover (cancellable): rising, the arms come back
    {"COG": {"loc": (0, -0.05, 0.01)}, "SPINE": {"rot": (12, 0, 0)}, "HEAD": {"rot": (-8, 0, 0)},
     **_both((20, 0, 16), (20, 0, 0))},
]

KEYS = {
    "RIFTHOLLOW_CAST_FLICK_RIGHT": spaced_keys([_flick("R", p) for p in range(4)]),
    "RIFTHOLLOW_CAST_FLICK_LEFT": spaced_keys([_flick("L", p) for p in range(4)]),
    "RIFTHOLLOW_CAST_CHARGE_IN": spaced_keys(CHARGE_IN_POSES),
    "RIFTHOLLOW_CAST_CHARGE_HOLD": spaced_keys(CHARGE_HOLD_POSES),
    "RIFTHOLLOW_CAST_CHARGE_RELEASE": spaced_keys(CHARGE_RELEASE_POSES),
    "RIFTHOLLOW_CAST_SLAM": spaced_keys(SLAM_POSES),
}
