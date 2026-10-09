"""Rifthollow at a rift gate (A4.8 caves, user 2026-10-09): stepping through a rift, the figure is visibly
"spaghettified" and pulled into the rift and, on the other side, thrown out of it; its form is that of a
genie drawn into its lamp (user 2026-10-09, on the first mockup).

Both clips play in place over the sprite's ground point; the game carries the figure to the rift's centre
while RIFT_PULL plays and from the rift to where it lands while RIFT_THROW plays (WorldSpaces). The pull
catches the feet first: the legs run together into a thin tail that stands in the rift, the body above it
stays full, sways from side to side as the tail draws it down and goes in last, the head as the final
puff. The throw is that genie rising again: a wisp, the body billowing out on top of its swaying tail,
then it snaps free in the air, lands and recovers.

The tail is the COG's scale (thin across, long along the legs) with the hips lifted out of the legs'
reach, so both legs run straight down to the feet in the rift; SPINE's scale gives what hangs on it
(chest, arms, head) its own proportions back, so the figure tapers toward the rift. ROOT rolls the whole
figure to one side and the other: the sway.
"""
from __future__ import annotations

from pose_kit import ANKLE_UP, HIP_UP, LEG, PELVIS, SIDES, _arm, _foot, _limb, spaced_keys

# The feet's size at the tail's tip, and how far the hips stand over the reach of the drawn legs (m), so
# both legs run straight down to the rift as one strand.
TIP = 0.2
OVER_REACH = 0.01
# The hips' height over the ankles at rest and below the COG (pose_kit).
_HIP_OVER_ANKLE = HIP_UP - ANKLE_UP
_HIP_BELOW_COG = PELVIS - HIP_UP


def _genie(thin: float, long: float, body: float, sway: float, arms: float, head: float = 0.0, turn: float = 0.0):
    """The figure as a genie over its tail: the legs `thin` across and `long` times their length, the
    body from the waist up at `body` times its own size and in its own proportions; the whole swayed
    `sway` degrees to its left about the rift, arms thrown up by `arms` degrees, turned `turn` degrees.
    The hips are lifted just out of the drawn legs' reach, so the legs point straight at the feet in the
    rift and never bend."""
    lift = (LEG + _HIP_BELOW_COG) * long - _HIP_OVER_ANKLE - _HIP_BELOW_COG + OVER_REACH
    return {"ROOT": {"rot": (0, sway, turn)},
            "COG": {"loc": (0, lift, 0), "scale": (thin, long, thin)},
            "SPINE": {"scale": (body / thin, body / long, body / thin)},
            "HEAD": {"rot": (head, 0, 0)},
            **{f"IK_FOOT.{side}": {"scale": (TIP, TIP, TIP)} for side in SIDES},
            **_limb("L", (0, 0, arms), (0, 0, 25)), **_limb("R", (0, 0, arms), (0, 0, 25))}


RIFT_PULL_POSES = [
    # caught: the feet snap together, the body jerks back, arms up
    {"COG": {"loc": (0, -0.02, -0.03)}, "SPINE": {"rot": (-12, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
     **_foot("L", out=-0.04), **_foot("R", out=-0.04), **_limb("L", (0, 0, 70), (0, 0, 30)),
     **_limb("R", (0, 0, 70), (0, 0, 30))},
    _genie(0.6, 1.4, 1.0, 12, 105, head=-12),               # the legs run into a tail, the body tips
    _genie(0.35, 1.9, 0.95, -16, 130, head=-16, turn=-15),  # swaying the other way over a thin tail
    _genie(0.22, 2.0, 0.85, 16, 150, head=-20, turn=15),    # drawn down, the body still full
    _genie(0.16, 1.3, 0.6, -12, 160, head=-20, turn=-20),   # going in, the head on top
    _genie(0.1, 0.6, 0.3, 6, 165, turn=20),                 # the last puff
]

RIFT_THROW_POSES = [
    _genie(0.12, 0.9, 0.3, -6, 165, turn=20),               # a wisp rises out of the rift
    _genie(0.2, 2.0, 0.75, 14, 150, head=-14, turn=-15),    # the body billows out on its tail
    _genie(0.4, 1.7, 0.95, -12, 125, head=-10, turn=10),    # filling out, swaying back
    # snapping free: thrown, limbs flung out
    {"ROOT": {"scale": (1.05, 1.05, 0.95)}, "COG": {"loc": (0, 0.02, 0)}, "SPINE": {"rot": (10, 0, 0)},
     "HEAD": {"rot": (6, 0, 0)}, **_foot("L", y=0.05, z=0.05, pitch=-10), **_foot("R", y=-0.03, z=0.07, pitch=10),
     **_limb("L", (0, 0, 80), (0, 0, 35)), **_limb("R", (0, 0, 80), (0, 0, 35))},
    # landing: deep crouch
    {"COG": {"loc": (0, -0.10, 0), "scale": (1.09, 0.89, 1.09)}, "SPINE": {"rot": (18, 0, 0)},
     "HEAD": {"rot": (8, 0, 0)}, **_limb("L", (0, 0, 45), (0, 0, 20)), **_limb("R", (0, 0, 45), (0, 0, 20))},
    # coming up, shaking it off
    {"COG": {"loc": (0, -0.03, 0), "scale": (1.02, 0.98, 1.02)}, "SPINE": {"rot": (6, 6, 0)},
     "HEAD": {"rot": (0, -10, 4)}, **_arm("L", 4, 14, 10), **_arm("R", -4, 14, 10)},
]

KEYS = {
    "RIFTHOLLOW_RIFT_PULL": spaced_keys(RIFT_PULL_POSES),
    "RIFTHOLLOW_RIFT_THROW": spaced_keys(RIFT_THROW_POSES),
}
