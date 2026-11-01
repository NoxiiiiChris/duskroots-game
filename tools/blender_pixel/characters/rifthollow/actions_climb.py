"""Rifthollow pull-up and glide clips (movement package II, user 2026-10-24).

In place: the game lifts the body (PlayerLedge, PlayerGlide). The pull-ups face the wall and render in the
four world-axis diagonals a wall can face (as the ladder); the glides render in all eight directions, one pose
set per effect variant (threads: arms raised to hold an umbrella of rift threads; wings: arms spread back
under wings of rift energy); the user picks one and the other goes. The head (centre 0.94 m, radius 0.34 m)
is wider than the arms reach: hands that grip above stand out sideways beside it (the ladder's lesson).
Stepped keys 3 timeline frames apart; phases in character.json. The pull-ups run at the 100 ms beat
(LOW_STEPS, HIGH_STEPS: in-betweens mixed from the approved poses, user 2026-10-29).
"""
from __future__ import annotations

from pose_kit import _arm, _foot, _limb, between, spaced_keys

# --- PULL-UP LOW (tier 1, edges up to 1.5 m): hands on the edge, the push up, a knee on the edge, standing.
# The feet hang off the ground while the hands carry the body (the game lifts it).
LOW_POSES = [
    # 0 grab: hands on the edge at chest height, the body pressed in, one knee against the wall
    {"COG": {"loc": (0, 0.04, -0.02)}, "SPINE": {"rot": (24, 0, 0)}, "HEAD": {"rot": (-18, 0, 0)},
     **_limb("L", (82, 0, 34), (18, 0, 0)), **_limb("R", (82, 0, 34), (18, 0, 0)),
     **_foot("L", y=0.08, z=0.14, pitch=-10), **_foot("R", y=-0.02, z=0.03, pitch=-24)},
    # 1 push up: the body rises over its hands, elbows bent, the knee drawn high
    {"COG": {"loc": (0, 0.11, 0.0), "scale": (0.97, 1.04, 0.97)}, "SPINE": {"rot": (30, 0, 0)}, "HEAD": {"rot": (-12, 0, 0)},
     **_limb("L", (38, 0, 34), (74, 0, 0)), **_limb("R", (38, 0, 34), (74, 0, 0)),
     **_foot("L", y=0.12, z=0.20, pitch=-6), **_foot("R", y=-0.04, z=0.06, pitch=-20)},
    # 2 knee on the edge: the weight goes forward over the knee, the hands push off
    {"COG": {"loc": (0, 0.02, 0)}, "SPINE": {"rot": (34, 0, 0)}, "HEAD": {"rot": (-12, 0, 0)},
     **_arm("L", 58, 40, 16), **_arm("R", 58, 40, 16),
     **_foot("L", y=0.12, z=0.16, pitch=-6), **_foot("R", y=-0.03, z=0.04, pitch=6)},
    # 3 standing up on the edge
    {"COG": {"loc": (0, -0.01, 0)}, "SPINE": {"rot": (6, 0, 0)}, **_arm("L", 10, 8, 6), **_arm("R", 10, 8, 6),
     **_foot("L", y=0.06), **_foot("R", y=-0.04)},
]

# --- PULL-UP HIGH (tiers 2 and 3): the grab out of the jump, the hang (two poses of a small swing), the pull
# with the feet walking up the wall, the chin over the edge, a knee on it, standing.
# Hanging: the upper arms stand out sideways a little over the shoulders, the forearms bent up, so the hands
# grip beside the head (raised over it they vanish in its silhouette: review 1 of 2026-10-24).
HANG_ARM = (20, 0, 96)
HANG_FORE = (0, 0, 46)


def _hang(swing: float):
    """Hanging from the edge by both hands; `swing` (-1..1) carries the legs toward (+) or from the wall."""
    return {"COG": {"loc": (0, 0.10, 0.0), "scale": (0.97, 1.05, 0.97)}, "SPINE": {"rot": (-4 + 6 * swing, 0, 0)},
            "HEAD": {"rot": (-14, 0, 0)},
            **_limb("L", HANG_ARM, HANG_FORE), **_limb("R", HANG_ARM, HANG_FORE),
            **_foot("L", y=0.03 + 0.06 * swing, z=0.10 + 0.04 * max(swing, 0.0), pitch=-28),
            **_foot("R", y=0.01 + 0.05 * swing, z=0.08 + 0.03 * max(swing, 0.0), pitch=-32)}


HIGH_POSES = [
    # 0 grab: reaching out and up beside the head out of the jump, the body stretched
    {"COG": {"loc": (0, 0.12, 0), "scale": (0.95, 1.07, 0.95)}, "SPINE": {"rot": (-6, 0, 0)}, "HEAD": {"rot": (-18, 0, 0)},
     **_limb("L", (34, 0, 104), (0, 0, 30)), **_limb("R", (34, 0, 104), (0, 0, 30)),
     **_foot("L", y=0.02, z=0.06, pitch=-34), **_foot("R", y=-0.03, z=0.04, pitch=-30)},
    # 1-2 the hang, a small swing toward the wall and back
    _hang(1.0),
    _hang(-0.6),
    # 3 the pull: elbows bend down, the feet walk up the wall
    {"COG": {"loc": (0, 0.14, 0.0)}, "SPINE": {"rot": (14, 0, 0)}, "HEAD": {"rot": (-14, 0, 0)},
     **_limb("L", (30, 0, 96), (0, 0, 70)), **_limb("R", (30, 0, 96), (0, 0, 70)),
     **_foot("L", y=0.12, z=0.22, pitch=-6), **_foot("R", y=0.08, z=0.10, pitch=-14)},
    # 4 the chin over the edge: forearms on the top, one knee high
    {"COG": {"loc": (0, 0.12, 0.0), "scale": (0.97, 1.04, 0.97)}, "SPINE": {"rot": (30, 0, 0)}, "HEAD": {"rot": (-12, 0, 0)},
     **_limb("L", (70, 0, 40), (60, 0, 0)), **_limb("R", (70, 0, 40), (60, 0, 0)),
     **_foot("L", y=0.12, z=0.22, pitch=-4), **_foot("R", y=-0.02, z=0.06, pitch=-22)},
    # 5 knee on the edge (the low pull-up's)
    LOW_POSES[2],
    # 6 standing up on the edge
    LOW_POSES[3],
]

# --- GLIDE, variant threads: the arms out beside the head, forearms up, hold the threads of an umbrella over
# the figure (review 1: raised over the head they vanished);
# the legs hang together, the body sways a little under it. In: two poses into the hold; loop: four.
def _threads(sway: float, lift: float):
    return {"COG": {"loc": (0.010 * sway, 0.04 + lift, 0)}, "SPINE": {"rot": (-4, 0, -3 * sway)},
            "HEAD": {"rot": (-10, 4 * sway, 2 * sway)},
            **_limb("L", (8, 0, 100 + 6 * sway), (0, 0, 48)), **_limb("R", (8, 0, 100 - 6 * sway), (0, 0, 48)),
            **_foot("L", y=0.02, z=0.08 + 0.02 * max(sway, 0.0), pitch=-30), **_foot("R", y=0.0, z=0.06 + 0.02 * max(-sway, 0.0), pitch=-34)}


THREADS_IN_POSES = [
    # the arms sweep up from the fall, the knees draw in
    {"COG": {"loc": (0, 0.03, 0)}, "SPINE": {"rot": (6, 0, 0)}, "HEAD": {"rot": (-6, 0, 0)},
     **_limb("L", (30, 0, 80), (20, 0, 10)), **_limb("R", (30, 0, 80), (20, 0, 10)),
     **_foot("L", y=0.04, z=0.14, pitch=-16), **_foot("R", y=0.02, z=0.12, pitch=-20)},
    _threads(0.0, 0.02),
]
THREADS_POSES = [_threads(1.0, 0.0), _threads(0.0, 0.012), _threads(-1.0, 0.0), _threads(0.0, -0.008)]


# --- GLIDE, variant wings: the upper body leans into the glide, the arms spread out and back beneath the
# wings, the legs trail; the arms lift and fall a little like a wing's slow beat.
def _wings(beat: float):
    return {"COG": {"loc": (0, 0.03 + 0.008 * beat, -0.02)}, "SPINE": {"rot": (22, 0, 0)}, "CHEST": {"rot": (6, 0, 0)},
            "HEAD": {"rot": (-26, 0, 0)},
            **_limb("L", (-34 + 4 * beat, 0, 78 + 10 * beat), (0, 0, -6)), **_limb("R", (-34 + 4 * beat, 0, 78 + 10 * beat), (0, 0, -6)),
            **_foot("L", y=-0.08, z=0.10, pitch=-40), **_foot("R", y=-0.12, z=0.12, pitch=-44)}


WINGS_IN_POSES = [
    # the arms open out of the fall, the body tips forward
    {"COG": {"loc": (0, 0.02, 0)}, "SPINE": {"rot": (10, 0, 0)}, "HEAD": {"rot": (-12, 0, 0)},
     **_limb("L", (-10, 0, 56), (10, 0, 0)), **_limb("R", (-10, 0, 56), (10, 0, 0)),
     **_foot("L", y=-0.02, z=0.10, pitch=-24), **_foot("R", y=-0.05, z=0.10, pitch=-28)},
    _wings(0.5),
]
WINGS_POSES = [_wings(1.0), _wings(0.0), _wings(-1.0), _wings(0.0)]

# --- The pull-ups at the world's 100 ms beat (user 2026-10-29 after the play test, variant A: the approved poses
# above with in-betweens mixed from them, reviewed on a mock render and in the game): low 10 poses (grab 2, pull 4,
# mantle 4), high 13 (grab 1, hang 3, pull 5, mantle 4); the approved poses stay as they were.
L, H = LOW_POSES, HIGH_POSES
LOW_STEPS = [L[0], between(L[0], L[1], 0.2), between(L[0], L[1], 0.4), between(L[0], L[1], 0.6),
             between(L[0], L[1], 0.8), L[1], between(L[1], L[2], 0.5), L[2], between(L[2], L[3], 0.5), L[3]]
HIGH_STEPS = [H[0], H[1], between(H[1], H[2], 0.5), H[2], between(H[2], H[3], 0.5), H[3], between(H[3], H[4], 1 / 3),
              between(H[3], H[4], 2 / 3), H[4], between(H[4], H[5], 0.5), H[5], between(H[5], H[6], 0.5), H[6]]
KEYS = {
    "RIFTHOLLOW_PULLUP_LOW": spaced_keys(LOW_STEPS),
    "RIFTHOLLOW_PULLUP_HIGH": spaced_keys(HIGH_STEPS),
    "RIFTHOLLOW_GLIDE_THREADS_IN": spaced_keys(THREADS_IN_POSES),
    "RIFTHOLLOW_GLIDE_THREADS": spaced_keys(THREADS_POSES),
    "RIFTHOLLOW_GLIDE_WINGS_IN": spaced_keys(WINGS_IN_POSES),
    "RIFTHOLLOW_GLIDE_WINGS": spaced_keys(WINGS_POSES),
}
