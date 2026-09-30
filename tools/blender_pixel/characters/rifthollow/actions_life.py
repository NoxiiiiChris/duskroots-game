"""Rifthollow idle variants and small actions (user request 2026-09-30).

Idle variants play once after a while of standing (look around, stretch,
yawn, check the rift hand) or by context (shiver in snow and cold nights,
wipe the brow in the desert, shake off rain). Extras: the rift tool's channel
pose, the hit flinch, the reach for doors/chests/traces and the co-op wave.

The Rifthollow's head (radius ~0.34 m) is wider than its arm reach: a hand
never reaches the face. Hands that go "to the head" stay out beside it, just
below the head's widest point, so they read in every direction.
"""
from __future__ import annotations

from pose_kit import _arm, _foot, _limb, spaced_keys


def _look(head: float, spine: float, tilt: float = 0.0, bob: float = 0.0):
    return {"COG": {"loc": (0, bob, 0)}, "SPINE": {"rot": (2, spine, 0)}, "HEAD": {"rot": (-2, head, tilt)},
            **_arm("L", 0, 6, 5), **_arm("R", 0, 6, 5)}


IDLE_LOOK_POSES = [
    _look(26, 6),                    # glance left
    _look(38, 10, tilt=4, bob=0.004),  # look further, head tilted
    _look(0, 0, bob=-0.006),         # back to the front
    _look(-26, -6),                  # glance right
    _look(-44, -16, tilt=-4, bob=0.004),  # over the shoulder
    _look(-8, -2, bob=-0.004),       # settling back
]

IDLE_STRETCH_POSES = [
    # arms rising out sideways
    {"COG": {"loc": (0, 0.004, 0)}, "SPINE": {"rot": (-2, 0, 0)}, **_limb("L", (0, 0, 70), (0, 0, 10)),
     **_limb("R", (0, 0, 70), (0, 0, 10))},
    # full stretch: arms up and out, up on the toes
    {"COG": {"loc": (0, 0.025, 0), "scale": (0.96, 1.06, 0.96)}, "SPINE": {"rot": (-6, 0, 0)},
     "HEAD": {"rot": (-10, 0, 0)}, **_limb("L", (0, 0, 125), (0, 0, 35)), **_limb("R", (0, 0, 125), (0, 0, 35)),
     **_foot("L", z=0.02, pitch=-20), **_foot("R", z=0.02, pitch=-20)},
    # leaning into one side
    {"COG": {"loc": (0.01, 0.02, 0), "scale": (0.97, 1.04, 0.97)}, "SPINE": {"rot": (-4, 0, 10)},
     "HEAD": {"rot": (-8, 0, 6)}, **_limb("L", (0, 0, 110), (0, 0, 30)), **_limb("R", (0, 0, 135), (0, 0, 40)),
     **_foot("L", z=0.01, pitch=-12), **_foot("R", z=0.01, pitch=-12)},
    # arms drop, small squash
    {"COG": {"loc": (0, -0.02, 0), "scale": (1.04, 0.96, 1.04)}, "SPINE": {"rot": (6, 0, 0)},
     **_limb("L", (0, 0, 45), (0, 0, 10)), **_limb("R", (0, 0, 45), (0, 0, 10))},
    # shake out
    {"COG": {"loc": (0, -0.006, 0)}, "SPINE": {"rot": (2, 4, 0)}, **_arm("L", 8, 20, 18), **_arm("R", -6, 20, 18)},
]

IDLE_YAWN_POSES = [
    # shoulders up, head going back
    {"COG": {"loc": (0, 0.008, 0)}, "CHEST": {"rot": (-6, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
     **_arm("L", 10, 60, 30), **_arm("R", 10, 60, 30)},
    # the big yawn: chest up, head back, one hand up beside the head
    {"COG": {"loc": (0, 0.016, 0), "scale": (0.98, 1.03, 0.98)}, "CHEST": {"rot": (-10, 0, 0)},
     "HEAD": {"rot": (-20, 6, 0)}, **_limb("L", (10, 0, 115), (40, 0, 30)), **_arm("R", 6, 50, 30)},
    # slump
    {"COG": {"loc": (0, -0.022, 0), "scale": (1.03, 0.97, 1.03)}, "SPINE": {"rot": (12, 0, 0)},
     "HEAD": {"rot": (10, 0, 0)}, **_arm("L", 4, 4, 3), **_arm("R", 4, 4, 3)},
    # recover with a shake of the head
    {"COG": {"loc": (0, -0.008, 0)}, "SPINE": {"rot": (4, 0, 0)}, "HEAD": {"rot": (0, -10, 4)},
     **_arm("L", 2, 8, 5), **_arm("R", 2, 8, 5)},
]


def _hand(lift: float, fore: float, look: float, bob: float = 0.0):
    """Right forearm raised out in front (clear of the head's silhouette); the head looks at it."""
    return {"COG": {"loc": (0, bob, 0)}, "SPINE": {"rot": (4, -6, 0)}, "HEAD": {"rot": (look, -18, 0)},
            **_arm("R", lift, fore, 34), **_arm("L", -4, 10, 6)}


IDLE_HAND_POSES = [
    _hand(25, 60, 6),                 # the hand comes up
    _hand(45, 95, 14, bob=0.004),     # held in front, looking at it (glow pulse)
    _hand(55, 105, 18, bob=0.006),    # closer, the lines flare (glow pulse)
    _hand(30, 70, 8, bob=-0.004),     # closing the hand, lowering
    _hand(4, 14, 0),                  # back down
]


def _shiver(side: float, hunch: float):
    """Arms wrapped round the body, shoulders up, a small shake to one side."""
    return {"COG": {"loc": (0.008 * side, -0.02, 0), "scale": (1.02, 0.98, 1.02)},
            "SPINE": {"rot": (hunch, 0, 3 * side)}, "HEAD": {"rot": (4, 0, -3 * side)},
            **_foot("L", out=-0.015), **_foot("R", out=-0.015),
            **_limb("L", (45, 0, -6), (95, 0, 0)), **_limb("R", (40, 0, -6), (100, 0, 0))}


IDLE_SHIVER_POSES = [_shiver(1, 10), _shiver(-1, 12), _shiver(1, 12), _shiver(-1, 14)]

IDLE_WIPE_POSES = [
    # the right hand goes up beside the head
    {"COG": {"loc": (0, -0.006, 0)}, "HEAD": {"rot": (2, -6, -6)}, **_limb("R", (20, 0, 110), (0, 0, 60)),
     **_arm("L", 0, 10, 6)},
    # sweeping across the brow line
    {"COG": {"loc": (0, -0.008, 0)}, "SPINE": {"rot": (4, -4, 0)}, "HEAD": {"rot": (8, -4, -8)},
     **_limb("R", (40, 0, 95), (0, 0, 85)), **_arm("L", 0, 10, 6)},
    # flicking the sweat off to the side
    {"COG": {"loc": (0, -0.004, 0)}, "HEAD": {"rot": (0, -10, 0)}, **_limb("R", (10, 0, 85), (0, 0, 5)),
     **_arm("L", 0, 10, 6)},
    # a tired slump
    {"COG": {"loc": (0, -0.024, 0), "scale": (1.03, 0.97, 1.03)}, "SPINE": {"rot": (10, 0, 0)},
     "HEAD": {"rot": (8, 0, 0)}, **_arm("L", 0, 4, 3), **_arm("R", 0, 4, 3)},
]


def _shake(side: float, bob: float):
    return {"COG": {"loc": (0.006 * side, bob, 0)}, "SPINE": {"rot": (2, 16 * side, 0)},
            "HEAD": {"rot": (0, -12 * side, 4 * side)},
            **_arm("L", 10 * side, 20, 30), **_arm("R", -10 * side, 20, 30)}


IDLE_SHAKE_POSES = [_shake(1, -0.01), _shake(-1, 0.0), _shake(1, -0.006),
                    {"COG": {"loc": (0, -0.014, 0), "scale": (1.02, 0.98, 1.02)}, **_arm("L", 0, 8, 10),
                     **_arm("R", 0, 8, 10)}]

# --- CHANNEL (rift tool, standing while a Shape/Dissolve stroke is drawn):
# the right hand reaches up toward the focus crystal, the body leans into it.
CHANNEL_POSES = [
    {"COG": {"loc": (0, -0.01, 0)}, "SPINE": {"rot": (-4, -8, 0)}, "HEAD": {"rot": (-8, 6, 0)},
     **_arm("R", 105, 10, 18), **_arm("L", -12, 20, 24), **_foot("L", y=0.04), **_foot("R", y=-0.03)},
    {"COG": {"loc": (0, -0.002, 0), "scale": (0.98, 1.02, 0.98)}, "SPINE": {"rot": (-6, -10, 0)},
     "HEAD": {"rot": (-10, 8, 0)}, **_arm("R", 115, 4, 20), **_arm("L", -16, 24, 28),
     **_foot("L", y=0.04), **_foot("R", y=-0.03)},
]

# --- HURT: recoil from a hit, hunch, recover.
HURT_POSES = [
    {"COG": {"loc": (0, -0.01, -0.03)}, "SPINE": {"rot": (-14, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
     **_foot("L", y=-0.02), **_foot("R", y=-0.07, pitch=-8), **_arm("L", 30, 30, 40), **_arm("R", 30, 30, 40)},
    {"COG": {"loc": (0, -0.04, -0.01), "scale": (1.04, 0.95, 1.04)}, "SPINE": {"rot": (14, 0, 0)},
     "HEAD": {"rot": (8, 0, 0)}, **_foot("R", y=-0.05), **_arm("L", 20, 60, 8), **_arm("R", 20, 60, 8)},
    {"COG": {"loc": (0, -0.012, 0)}, "SPINE": {"rot": (4, 0, 0)}, **_foot("R", y=-0.02),
     **_arm("L", 4, 12, 6), **_arm("R", 4, 12, 6)},
]

# --- INTERACT (E at a door, chest, core or Ancient trace): reach, touch, back.
INTERACT_POSES = [
    {"COG": {"loc": (0, -0.012, 0)}, "SPINE": {"rot": (10, -6, 0)}, "HEAD": {"rot": (-4, 4, 0)},
     **_foot("L", y=0.05), **_foot("R", y=-0.03), **_arm("R", 80, 10, 10), **_arm("L", -10, 16, 8)},
    {"COG": {"loc": (0, -0.02, 0)}, "SPINE": {"rot": (14, -8, 0)}, "HEAD": {"rot": (-6, 6, 0)},
     **_foot("L", y=0.07, pitch=6), **_foot("R", y=-0.04), **_arm("R", 72, 24, 8), **_arm("L", -14, 20, 10)},
    {"COG": {"loc": (0, -0.008, 0)}, "SPINE": {"rot": (4, -2, 0)},
     **_foot("L", y=0.02), **_arm("R", 20, 30, 8), **_arm("L", 0, 10, 6)},
]


# --- WAVE (co-op emote): the right arm out sideways, the forearm swinging
# up-out and back so the hand waves BESIDE the head (user review 2026-09-30:
# the first version's hand went up into the head). Checked against the head
# silhouette at the "deutlich" style (arms x1.5 + 8 deg spread): the upper arm
# ends near horizontal, the hand stays >= 0.13 m outside the head's width.
def _wave(upper: float, fore: float):
    return {"SPINE": {"rot": (0, 0, 4)}, "HEAD": {"rot": (-2, 0, -6)},
            **_limb("R", (20, 0, upper), (0, 0, fore)), **_arm("L", 0, 10, 8)}


WAVE_POSES = [_wave(35, 15), _wave(50, 20), _wave(50, 55), _wave(50, 20), _wave(50, 55), _wave(30, 10)]

KEYS = {
    "RIFTHOLLOW_IDLE_LOOK": spaced_keys(IDLE_LOOK_POSES),
    "RIFTHOLLOW_IDLE_STRETCH": spaced_keys(IDLE_STRETCH_POSES),
    "RIFTHOLLOW_IDLE_YAWN": spaced_keys(IDLE_YAWN_POSES),
    "RIFTHOLLOW_IDLE_HAND": spaced_keys(IDLE_HAND_POSES),
    "RIFTHOLLOW_IDLE_SHIVER": spaced_keys(IDLE_SHIVER_POSES),
    "RIFTHOLLOW_IDLE_WIPE": spaced_keys(IDLE_WIPE_POSES),
    "RIFTHOLLOW_IDLE_SHAKE": spaced_keys(IDLE_SHAKE_POSES),
    "RIFTHOLLOW_CHANNEL": spaced_keys(CHANNEL_POSES),
    "RIFTHOLLOW_HURT": spaced_keys(HURT_POSES),
    "RIFTHOLLOW_INTERACT": spaced_keys(INTERACT_POSES),
    "RIFTHOLLOW_WAVE": spaced_keys(WAVE_POSES),
}
