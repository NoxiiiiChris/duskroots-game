"""Rifthollow at a rift gate (A4.8 caves, user 2026-10-09): stepping through a rift, the figure is visibly
"spaghettified" and pulled into the rift and, on the other side, thrown out of it; its form is that of a
genie drawn into its lamp (user 2026-10-09, on the first mockup).

Both clips play in place over the sprite's ground point; the game carries the figure to the rift's centre
while RIFT_PULL plays and from the rift to where it lands while RIFT_THROW plays (WorldSpaces). The pull
catches the feet first: the legs run together into a thin tail that stands in the rift, the body above it
stays full, sways from side to side as the tail draws it down and goes in last, the head as the final
puff. The throw is that genie rising again: a wisp, the body billowing out on top of its swaying tail,
then it snaps free in the air, lands and recovers.

The tail is built from even scales only, because the legs' IK does not solve under an uneven parent
scale (the legs miss the feet and shear, the tail's tip reads as an arrowhead): the COG shrinks evenly to
a waist between the body and the tail, each thigh thins and stretches along its own axes (the shin
follows it), the hips stand just
out of the stretched legs' reach over the feet, which stand together in the rift's middle, so both legs
run straight down to one point. SPINE's scale gives what hangs on it (chest, arms, head) its size back, so the
figure tapers toward the rift. ROOT rolls the whole figure to one side and the other, the spine leans
back against it: the sway.
"""
from __future__ import annotations

from pose_kit import ANKLE_UP, FOOT_OUT, HIP_UP, LEG, PELVIS, SIDES, _arm, _foot, _limb, spaced_keys

# The feet's size against the tail's width: the tail runs out into a point.
TIP = 0.6
# How far the hips stand over the reach of the drawn legs (m), so the IK stretches both legs straight.
OVER_REACH = 0.01
# The share of the sway the spine leans back against, so the body stays over the rift.
COUNTER = 0.5
# The waist's width from the tail's: the hips keep more of their size than the legs, so the body runs
# into the tail as a funnel.
WAIST = 0.5
# The hips' depth below the COG at rest (pose_kit).
_HIP_BELOW_COG = PELVIS - HIP_UP


def _genie(thin: float, long: float, body: float, sway: float, arms: float, head: float = 0.0, turn: float = 0.0):
    """The figure as a genie over its tail: the legs `thin` across and `long` times their length, the
    body from the waist up at `body` times its own size; the whole swayed `sway` degrees to its left
    about the rift, arms thrown up by `arms` degrees, turned `turn` degrees. The hips stand just out of
    the drawn legs' reach over the feet, so the legs point straight at the rift's middle and never bend."""
    waist = thin ** WAIST
    lift = ANKLE_UP + LEG * long + OVER_REACH + _HIP_BELOW_COG * waist - PELVIS
    legs = {}
    for side in SIDES:
        foot = _foot(side, out=-FOOT_OUT)[f"IK_FOOT.{side}"]
        legs[f"IK_FOOT.{side}"] = {**foot, "scale": (thin * TIP,) * 3}
        legs[f"THIGH.{side}"] = {"scale": (thin / waist, long / waist, thin / waist)}
    return {"ROOT": {"rot": (0, sway, turn)},
            "COG": {"loc": (0, lift, 0), "scale": (waist,) * 3},
            "SPINE": {"rot": (0, 0, -sway * COUNTER), "scale": (body / waist,) * 3},
            "HEAD": {"rot": (head, 0, 0)}, **legs,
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
