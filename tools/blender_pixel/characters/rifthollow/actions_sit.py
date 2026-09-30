"""Rifthollow sitting clips (user request 2026-09-30): four variants.

- Ground sit (key Y, 8 directions): one leg out, one knee up, leaning back
  on the hands. `sit_down`, loop `sit`, `sit_up`.
- Rest (key Y at night or after a long sprint, 8 directions): knees pulled
  up and hugged, looking up. `rest_down`, loop `rest`; up again via `sit_up`
  (both start from feet drawn in).
- Edge sit (key Y at a drop, 8 directions): hips on the edge, the legs
  dangle below the ground line. The anchor is the edge point.
  `sit_edge_down`, loop `sit_edge`, `sit_edge_up`.
- Chair (E at a chair, the four diagonals like the bed): `sit_chair_down`,
  loop `sit_chair`, `sit_chair_up`.
The pelvis joint sits PELVIS_REST above the seat in every seated pose, so the
seat of the mesh (thigh radius below the hip joints) touches the ground.
"""
from __future__ import annotations

from pose_kit import PELVIS, _arm, _foot, spaced_keys

PELVIS_REST = 0.13                 # the pelvis joint above the seat when sitting
SEATED = -PELVIS + PELVIS_REST     # COG drop onto a seat at the anchor's height
# Chair seat (furniture_props.py chair) in master metres, via the frame
# heights: the 192-px master frame shows 1.92 m (ortho 2.56 m per 256 px), the
# game draws the same frame 3.4 m tall (player.gd VISUAL_LOGICAL_HEIGHT).
CHAIR_SEAT_GAME_M = 0.5
MASTER_FRAME_M = 1.92
GAME_FRAME_M = 3.4
CHAIR_SEAT = CHAIR_SEAT_GAME_M * MASTER_FRAME_M / GAME_FRAME_M
# The short legs do not reach the floor from that seat: the feet dangle this
# far below the seat (IK reach).
CHAIR_LEG = 0.16
SIT_BACK = 0.10                    # the ground sit's hips behind the anchor (legs reach forward)
# The transitions sit half as far back: the hips settle the last 5 cm as the
# legs stretch out into the held pose.
SIT_BACK_TRANSITION = SIT_BACK * 0.5
STAND_END_POSE = {"COG": {"loc": (0, -0.018, 0)}, "SPINE": {"rot": (3, 0, 0)}, **_arm("L", 4, 8, 5), **_arm("R", 4, 8, 5)}
SQUAT_RISE = {"COG": {"loc": (0, -0.12, 0)}, "SPINE": {"rot": (18, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
              **_arm("L", 30, 20, 12), **_arm("R", 30, 20, 12)}


def _ground_sit(back: float, lean: float, bob: float = 0.0):
    """Leaning back on both hands, left leg stretched out, right knee up."""
    return {"ROOT": {"loc": (0, SIT_BACK, 0)}, "COG": {"loc": (0, SEATED + bob, 0), "rot": (back, 0, 0)},
            "SPINE": {"rot": (lean, 0, 0)}, "HEAD": {"rot": (-lean * 0.4 - back * 0.4, 0, 0)},
            **_arm("L", -40, 6, 26), **_arm("R", -40, 6, 26),
            **_foot("L", y=0.36, pitch=80), **_foot("R", y=0.22, pitch=20)}


SIT_DOWN_POSES = [
    # squat down, arms forward for balance
    {"COG": {"loc": (0, -0.15, 0)}, "SPINE": {"rot": (22, 0, 0)}, "HEAD": {"rot": (-12, 0, 0)},
     **_foot("L", y=0.04), **_foot("R", y=0.04), **_arm("L", 40, 20, 12), **_arm("R", 40, 20, 12)},
    # hands behind, the hips drop to the ground
    {"ROOT": {"loc": (0, SIT_BACK_TRANSITION, 0)}, "COG": {"loc": (0, SEATED + 0.05, 0), "rot": (-12, 0, 0)},
     "SPINE": {"rot": (10, 0, 0)}, "HEAD": {"rot": (-4, 0, 0)},
     **_foot("L", y=0.20, pitch=30), **_foot("R", y=0.16, pitch=20), **_arm("L", -35, 10, 24), **_arm("R", -35, 10, 24)},
]
SIT_POSES = [_ground_sit(-22, 4), _ground_sit(-24, 2, bob=0.006)]
SIT_UP_POSES = [
    # feet drawn in, leaning forward, hands push off
    {"ROOT": {"loc": (0, SIT_BACK_TRANSITION, 0)}, "COG": {"loc": (0, SEATED + 0.02, 0)}, "SPINE": {"rot": (26, 0, 0)},
     "HEAD": {"rot": (-14, 0, 0)}, **_foot("L", y=0.14, pitch=10), **_foot("R", y=0.12, pitch=10),
     **_arm("L", 20, 30, 20), **_arm("R", 20, 30, 20)},
    {**SQUAT_RISE, **_foot("L", y=0.03), **_foot("R", y=0.03)},   # rising out of the squat
    STAND_END_POSE,
]


def _rest(bob: float, look: float):
    """Knees pulled up and hugged, the head raised to the sky."""
    return {"ROOT": {"loc": (0, SIT_BACK_TRANSITION, 0)}, "COG": {"loc": (0, SEATED + bob, 0)},
            "SPINE": {"rot": (16, 0, 0)}, "HEAD": {"rot": (look, 0, 0)},
            **_foot("L", y=0.17, pitch=10, out=-0.01), **_foot("R", y=0.17, pitch=10, out=-0.01),
            **_arm("L", 55, 70, 6), **_arm("R", 55, 70, 6)}


REST_DOWN_POSES = [
    SIT_DOWN_POSES[0],
    {"ROOT": {"loc": (0, SIT_BACK_TRANSITION, 0)}, "COG": {"loc": (0, SEATED + 0.03, 0)}, "SPINE": {"rot": (20, 0, 0)},
     "HEAD": {"rot": (-8, 0, 0)}, **_foot("L", y=0.18, pitch=10), **_foot("R", y=0.18, pitch=10),
     **_arm("L", 40, 50, 14), **_arm("R", 40, 50, 14)},
]
REST_POSES = [_rest(0.0, -22), _rest(0.006, -26)]

# --- EDGE SIT: the hips on the edge (anchor), the lower legs hang over it.
EDGE_DROP = 0.30   # how far the feet hang below the edge


def _edge(swing: float, lean: float, bob: float = 0.0):
    return {"COG": {"loc": (0, SEATED + bob, 0)}, "SPINE": {"rot": (lean, 0, 0)}, "HEAD": {"rot": (-lean * 0.5 + 4, 0, 0)},
            **_arm("L", -12, 10, 30), **_arm("R", -12, 10, 30),
            **_foot("L", y=0.12 + 0.05 * swing, z=-EDGE_DROP + 0.03 * max(0.0, swing), pitch=10 * swing),
            **_foot("R", y=0.12 - 0.05 * swing, z=-EDGE_DROP + 0.03 * max(0.0, -swing), pitch=-10 * swing)}


SIT_EDGE_DOWN_POSES = [
    SIT_DOWN_POSES[0],
    {"COG": {"loc": (0, SEATED + 0.04, 0)}, "SPINE": {"rot": (14, 0, 0)}, "HEAD": {"rot": (-6, 0, 0)},
     **_arm("L", -20, 12, 30), **_arm("R", -20, 12, 30),
     **_foot("L", y=0.18, z=-0.10, pitch=20), **_foot("R", y=0.16, z=-0.14, pitch=16)},
]
SIT_EDGE_POSES = [_edge(1.0, 6), _edge(0.0, 5, bob=0.004), _edge(-1.0, 6), _edge(0.0, 5, bob=0.004)]
SIT_EDGE_UP_POSES = [
    # hands push, one knee comes up onto the edge
    {"COG": {"loc": (0, SEATED + 0.06, 0)}, "SPINE": {"rot": (28, 0, 0)}, "HEAD": {"rot": (-14, 0, 0)},
     **_arm("L", 10, 30, 24), **_arm("R", 10, 30, 24),
     **_foot("L", y=0.04, z=0.02, pitch=-10), **_foot("R", y=0.14, z=-0.18, pitch=10)},
    {**SQUAT_RISE, **_foot("L", y=0.02), **_foot("R", y=-0.02, z=0.04, pitch=-10)},   # rising on the edge
    STAND_END_POSE,
]


# --- CHAIR: the seat is CHAIR_SEAT above the floor, the feet dangle CHAIR_LEG below it.
def _chair(lean: float, arm: float, bob: float = 0.0):
    return {"ROOT": {"loc": (0, 0, CHAIR_SEAT)}, "COG": {"loc": (0, SEATED + bob, 0)},
            "SPINE": {"rot": (lean, 0, 0)}, "HEAD": {"rot": (-lean * 0.5, 0, 0)},
            **_arm("L", arm, 50, 10), **_arm("R", arm, 50, 10),
            **_foot("L", y=0.16, z=-CHAIR_LEG), **_foot("R", y=0.14, z=-CHAIR_LEG)}


SIT_CHAIR_DOWN_POSES = [
    {"COG": {"loc": (0, -0.08, 0)}, "SPINE": {"rot": (18, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
     **_foot("L", y=0.04), **_foot("R", y=0.04), **_arm("L", 30, 20, 16), **_arm("R", 30, 20, 16)},
    {"ROOT": {"loc": (0, 0, CHAIR_SEAT)}, "COG": {"loc": (0, SEATED + 0.03, 0)}, "SPINE": {"rot": (14, 0, 0)},
     "HEAD": {"rot": (-6, 0, 0)}, **_arm("L", 20, 30, 16), **_arm("R", 20, 30, 16),
     **_foot("L", y=0.10, z=-CHAIR_LEG), **_foot("R", y=0.10, z=-CHAIR_LEG)},
]
SIT_CHAIR_POSES = [_chair(4, 30), _chair(2, 28, bob=0.005)]
SIT_CHAIR_UP_POSES = [
    {"ROOT": {"loc": (0, 0, CHAIR_SEAT)}, "COG": {"loc": (0, SEATED + 0.04, 0)}, "SPINE": {"rot": (26, 0, 0)},
     "HEAD": {"rot": (-14, 0, 0)}, **_arm("L", 30, 40, 16), **_arm("R", 30, 40, 16),
     **_foot("L", y=0.06, z=-CHAIR_LEG), **_foot("R", y=0.06, z=-CHAIR_LEG)},
    STAND_END_POSE,
]

KEYS = {
    "RIFTHOLLOW_SIT_DOWN": spaced_keys(SIT_DOWN_POSES),
    "RIFTHOLLOW_SIT": spaced_keys(SIT_POSES),
    "RIFTHOLLOW_SIT_UP": spaced_keys(SIT_UP_POSES),
    "RIFTHOLLOW_REST_DOWN": spaced_keys(REST_DOWN_POSES),
    "RIFTHOLLOW_REST": spaced_keys(REST_POSES),
    "RIFTHOLLOW_SIT_EDGE_DOWN": spaced_keys(SIT_EDGE_DOWN_POSES),
    "RIFTHOLLOW_SIT_EDGE": spaced_keys(SIT_EDGE_POSES),
    "RIFTHOLLOW_SIT_EDGE_UP": spaced_keys(SIT_EDGE_UP_POSES),
    "RIFTHOLLOW_SIT_CHAIR_DOWN": spaced_keys(SIT_CHAIR_DOWN_POSES),
    "RIFTHOLLOW_SIT_CHAIR": spaced_keys(SIT_CHAIR_POSES),
    "RIFTHOLLOW_SIT_CHAIR_UP": spaced_keys(SIT_CHAIR_UP_POSES),
}
