"""Rifthollow sprint skids and strike clips (user request 2026-09-30).

The 180-degree run turn and the run stop (approved skids the planned sprint
keeps, gaits.py SKID, REVERSE) and the two-hit strike combo that carries the
rift tool's element slash. All in place (the game moves the body), stepped
keys 3 timeline frames apart, one exported frame per key. Frame meaning for
the game lives in character.json "phases". The other locomotion clips are
planned in gaits.py.
"""
from __future__ import annotations

from pose_kit import _arm, _foot, _limb, _run_phase, spaced_keys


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
    "RIFTHOLLOW_RUN_TURN": spaced_keys(RUN_TURN_POSES),
    "RIFTHOLLOW_RUN_STOP": spaced_keys(RUN_STOP_POSES),
    "RIFTHOLLOW_STRIKE_RIGHT": spaced_keys([_strike("R", p) for p in range(4)]),
    "RIFTHOLLOW_STRIKE_LEFT": spaced_keys([_strike("L", p) for p in range(4)]),
}
