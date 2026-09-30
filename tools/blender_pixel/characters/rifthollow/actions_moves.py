"""Rifthollow locomotion feel and strike clips (user request 2026-09-30).

Turn steps between facings, the 180-degree run turn, the start/stop and
walk<->run transitions, and the two-hit strike combo that carries the rift
tool's element slash. All in place (the game moves the body), stepped keys
3 timeline frames apart, one exported frame per key. Frame meaning for the
game lives in character.json "phases".
"""
from __future__ import annotations

from pose_kit import _arm, _foot, _limb, _run_phase, spaced_keys


# --- TURN: shown on each intermediate octant while the facing swings by 90
# degrees or more (the game steps through the octants). Frames 0-1 turn left
# (toward the character's .L side, counter-clockwise on screen), 2-3 right.
# Step 0: the head leads and the inner foot steps out; step 1: the torso
# follows and the outer foot catches up.
def _turn(left: bool, step: int):
    s = 1 if left else -1
    inner, outer = ("L", "R") if left else ("R", "L")
    if step == 0:
        return {"COG": {"loc": (-0.012 * s, -0.012, 0)}, "SPINE": {"rot": (4, 12 * s, 0)},
                "HEAD": {"rot": (0, 22 * s, 0)},
                **_foot(inner, y=0.02, z=0.05, pitch=-10, out=0.03, yaw=20),
                **_foot(outer),
                **_arm(inner, -14, 20, 16), **_arm(outer, 18, 24, 6)}
    return {"COG": {"loc": (0.006 * s, -0.016, 0), "scale": (1.02, 0.98, 1.02)}, "SPINE": {"rot": (3, 6 * s, 0)},
            "HEAD": {"rot": (0, 12 * s, 0)},
            **_foot(inner, y=0.01, out=0.02, yaw=15),
            **_foot(outer, y=-0.02, z=0.04, pitch=-8, yaw=-10),
            **_arm(inner, -6, 14, 10), **_arm(outer, 8, 16, 6)}


TURN_POSES = [_turn(True, 0), _turn(True, 1), _turn(False, 0), _turn(False, 1)]

# --- RUN TURN (180 degrees from a sprint): rendered in the NEW facing. The
# ROOT carries the whole body round (still facing the old way while braking,
# side-on in the pivot, then the push-off), ending in the run contact pose.
RUN_TURN_POSES = [
    # 0 brake: still facing the old way, leaning back, the front heel skids, arms thrown out
    {"ROOT": {"rot": (0, 0, 180)}, "COG": {"loc": (0, -0.05, 0)}, "SPINE": {"rot": (-12, 0, 0)},
     "HEAD": {"rot": (6, 0, 0)}, **_foot("L", y=0.15, pitch=22), **_foot("R", y=-0.06, z=0.02, pitch=-10),
     **_arm("L", 30, 30, 55), **_arm("R", 10, 30, 60)},
    # 1 pivot: side-on, low, leaning into the turn, head already looking the new way
    {"ROOT": {"rot": (0, 0, 100)}, "COG": {"loc": (0.02, -0.08, 0), "scale": (1.05, 0.93, 1.05)},
     "SPINE": {"rot": (14, 0, 10)}, "HEAD": {"rot": (-8, -24, 0)},
     **_foot("L", y=0.05), **_foot("R", y=-0.10, z=0.04, pitch=-20),
     **_arm("L", -20, 40, 40), **_arm("R", 40, 50, 20)},
    # 2 push-off into the new direction
    {"ROOT": {"rot": (0, 0, 30)}, "COG": {"loc": (0, -0.02, 0)}, "SPINE": {"rot": (18, -6, 0)},
     "HEAD": {"rot": (-12, 8, 0)}, **_foot("L", y=0.08, z=0.06, pitch=-6), **_foot("R", y=-0.16, z=0.02, pitch=-34),
     **_arm("L", -34, 70), **_arm("R", 36, 78)},
    # 3 first sprint stride (the run's contact pose)
    _run_phase("L", "R", 0),
]

# --- WALK START (standing -> walk): weight forward, then the first stride
# into the walk's first contact pose.
WALK_START_POSES = [
    {"COG": {"loc": (0, -0.012, 0)}, "SPINE": {"rot": (7, 0, 0)}, "HEAD": {"rot": (-4, 0, 0)},
     **_foot("L", y=-0.02, z=0.035, pitch=-16), **_foot("R", y=0.01),
     **_arm("L", 12, 10, 4), **_arm("R", -10, 8, 4)},
    {"COG": {"loc": (0, -0.016, 0)}, "SPINE": {"rot": (5, 3, 0)}, "HEAD": {"rot": (-3, -2, 0)},
     **_foot("L", y=0.075, z=0.02, pitch=4), **_foot("R", y=-0.05, pitch=-8),
     **_arm("L", -18, 12, 4), **_arm("R", 18, 20, 4)},
]

# --- WALK STOP (walk -> standing): the back foot closes up, weight settles.
WALK_STOP_POSES = [
    {"COG": {"loc": (0, -0.012, 0)}, "SPINE": {"rot": (-2, 0, 0)}, "HEAD": {"rot": (2, 0, 0)},
     **_foot("L", y=0.06, pitch=8), **_foot("R", y=-0.02, z=0.03, pitch=-8),
     **_arm("L", -8, 10, 5), **_arm("R", 8, 12, 5)},
    {"COG": {"loc": (0, -0.018, 0), "scale": (1.03, 0.97, 1.03)}, "SPINE": {"rot": (2, 0, 0)},
     **_foot("L", y=0.01), **_foot("R"), **_arm("L", 4, 8, 4), **_arm("R", 4, 8, 4)},
]

# --- RUN START (standing or walking -> sprint): low push-off, then the knee
# drives up into the run's first contact pose.
RUN_START_POSES = [
    {"COG": {"loc": (0, -0.035, 0)}, "SPINE": {"rot": (20, 0, 0)}, "HEAD": {"rot": (-12, 0, 0)},
     **_foot("L", y=0.04, pitch=6), **_foot("R", y=-0.13, z=0.02, pitch=-30),
     **_arm("L", -35, 60), **_arm("R", 40, 75)},
    {"COG": {"loc": (0, 0.01, 0), "scale": (0.96, 1.05, 0.96)}, "SPINE": {"rot": (16, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
     **_foot("L", y=0.10, z=0.11, pitch=-10), **_foot("R", y=-0.15, z=0.03, pitch=-34),
     **_arm("L", 40, 75), **_arm("R", -35, 70)},
]

# --- RUN STOP (sprint -> standing): the braking skid, the catch, upright.
RUN_STOP_POSES = [
    {"COG": {"loc": (0, -0.05, 0)}, "SPINE": {"rot": (-10, 0, 0)}, "HEAD": {"rot": (4, 0, 0)},
     **_foot("L", y=0.16, pitch=22), **_foot("R", y=-0.08, z=0.02, pitch=-12),
     **_arm("L", 35, 25, 40), **_arm("R", 35, 25, 40)},
    {"COG": {"loc": (0, -0.075, 0), "scale": (1.06, 0.92, 1.06)}, "SPINE": {"rot": (14, 0, 0)}, "HEAD": {"rot": (-8, 0, 0)},
     **_foot("L", y=0.08, pitch=6), **_foot("R", y=-0.05),
     **_arm("L", 20, 30, 24), **_arm("R", 20, 30, 24)},
    {"COG": {"loc": (0, -0.02, 0)}, "SPINE": {"rot": (3, 0, 0)},
     **_foot("L", y=0.03), **_foot("R", y=-0.02), **_arm("L", 6, 10, 6), **_arm("R", 6, 10, 6)},
]

# --- RUN TO WALK (sprint released while moving): the body straightens, the
# arms drop out of the pump, then the walk loop picks up.
RUN_TO_WALK_POSES = [
    {"COG": {"loc": (0, -0.01, 0)}, "SPINE": {"rot": (9, 0, 0)}, "HEAD": {"rot": (-6, 0, 0)},
     **_foot("L", y=0.10, pitch=10), **_foot("R", y=-0.10, z=0.04, pitch=-20),
     **_arm("L", -26, 45), **_arm("R", 26, 50)},
    {"COG": {"loc": (0, 0.004, 0)}, "SPINE": {"rot": (5, 0, 0)}, "HEAD": {"rot": (-4, 0, 0)},
     **_foot("L", y=0.0), **_foot("R", y=0.0, z=0.07, pitch=-6),
     **_arm("L", -4, 20), **_arm("R", 4, 24)},
]


# --- STRIKE (two-hit combo, alternating hands; the rift tool's element slash
# leaves the hand in the contact frame 1). Wind-up, contact, follow-through,
# recover. The lunge foot is the one opposite the striking hand.
def _upper(side: str, swing: float, sweep: float, out: float, bend: float):
    return _limb(side, (swing, 0, out), (bend, 0, 0), sweep)


def _strike(hand: str, phase: int):
    twist = 1 if hand == "R" else -1      # the right hand twists the body right, then swings left
    guard = "L" if hand == "R" else "R"
    if phase == 0:   # wind-up: torso twisted away, striking arm cocked out and back
        return {"COG": {"loc": (0, -0.02, 0)}, "SPINE": {"rot": (4, -24 * twist, 0)}, "CHEST": {"rot": (0, -12 * twist, 0)},
                "HEAD": {"rot": (0, 28 * twist, 0)}, **_foot(guard, y=0.06), **_foot(hand, y=-0.04, pitch=-6),
                **_upper(hand, -40, 0, 85, 50), **_upper(guard, 35, 0, 10, 50)}
    if phase == 1:   # contact: lunge, the arm sweeps straight out in front
        return {"COG": {"loc": (0, -0.04, 0), "scale": (1.03, 0.97, 1.03)}, "SPINE": {"rot": (12, 18 * twist, 0)},
                "CHEST": {"rot": (0, 10 * twist, 0)}, "HEAD": {"rot": (-6, -24 * twist, 0)},
                **_foot(guard, y=0.12, pitch=10), **_foot(hand, y=-0.08, z=0.02, pitch=-18),
                **_upper(hand, 95, 0, 12, 0), **_upper(guard, -30, 0, 30, 40)}
    if phase == 2:   # follow-through: the arm carries across the body
        return {"COG": {"loc": (0, -0.035, 0)}, "SPINE": {"rot": (12, 30 * twist, 0)}, "CHEST": {"rot": (0, 12 * twist, 0)},
                "HEAD": {"rot": (-4, -36 * twist, 0)},
                **_foot(guard, y=0.12, pitch=10), **_foot(hand, y=-0.08, z=0.02, pitch=-18),
                **_upper(hand, 85, 30, 5, 20), **_upper(guard, -35, 0, 40, 40)}
    return {"COG": {"loc": (0, -0.015, 0)}, "SPINE": {"rot": (4, 8 * twist, 0)}, "HEAD": {"rot": (0, -4 * twist, 0)},
            **_foot(guard, y=0.05), **_foot(hand, y=-0.03),
            **_upper(hand, 20, 0, 20, 30), **_upper(guard, 0, 0, 10, 15)}


KEYS = {
    "RIFTHOLLOW_TURN": spaced_keys(TURN_POSES),
    "RIFTHOLLOW_RUN_TURN": spaced_keys(RUN_TURN_POSES),
    "RIFTHOLLOW_WALK_START": spaced_keys(WALK_START_POSES),
    "RIFTHOLLOW_WALK_STOP": spaced_keys(WALK_STOP_POSES),
    "RIFTHOLLOW_RUN_START": spaced_keys(RUN_START_POSES),
    "RIFTHOLLOW_RUN_STOP": spaced_keys(RUN_STOP_POSES),
    "RIFTHOLLOW_RUN_TO_WALK": spaced_keys(RUN_TO_WALK_POSES),
    "RIFTHOLLOW_STRIKE_RIGHT": spaced_keys([_strike("R", p) for p in range(4)]),
    "RIFTHOLLOW_STRIKE_LEFT": spaced_keys([_strike("L", p) for p in range(4)]),
}
