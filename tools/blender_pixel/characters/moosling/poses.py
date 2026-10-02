"""Moosling pose parts (pure Python): the compact body pose, the body turned on the spot and the foot controls
from a planned motion (creature_gait.py).

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Head + body forward pitch beyond ~8 deg hides the face mask under the moss cap (25 deg sprite camera):
upright clips stay below it, the ducked flight and the sprint lean further on purpose. Bone axes (build_master aligns rolls): COG/BODY/HEAD point up (local Y = up, local
Z = forward, local X = +X world = the model's left); rot X + leans forward, rot Y + turns to its left, rot Z
swings sideways. ANTLER.* point outward-up, MOSS.* hang down (local Z = forward). IK_FOOT.* and POLE_KNEE.*
point forward with local Z = up and local X = the model's right: loc X moves to the right, loc Y forward, loc Z
up; rot Z + turns the foot to the left.
COG scale (x, y, z) = (width, height, depth), about the ground.
Jumps happen in place; the game lifts the sprite (user decision 2026-09-26, like the
Slime's height_px). Stretch stays <= ~+8 % so the side-view antlers keep inside the
112 px frame (they reach row 11 at rest).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE.parents[1]) not in sys.path:
    sys.path.insert(0, str(HERE.parents[1]))
import creature_gait as cg  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())
SIDES = ("L", "R")          # the feet in the order of character.json rig_setup.legs
POLE_AHEAD = CHAR["rig_setup"]["pole_ahead_m"]   # each knee pole stands this far in front of its knee
TUCK = {"L": (0.0, 0.045), "R": (0.0, 0.045)}    # both feet drawn up in a jump (p(feet=...))


def _plan(point: list[float]) -> tuple[float, float]:
    """A character.json joint (+X = left, -Y = forward) on the planner's ground plane (right, forward)."""
    return (-point[0], -point[1])


def _mirrored(joint: str) -> tuple[tuple[float, float], tuple[float, float]]:
    left = CHAR["rig_setup"]["joints"][joint]
    return _plan(left), _plan([-left[0], left[1], left[2]])


FOOT_REST = _mirrored("ankle.L")
_KNEE = CHAR["rig_setup"]["joints"]["knee.L"]
POLE_REST = (_plan([_KNEE[0], _KNEE[1] - POLE_AHEAD]), _plan([-_KNEE[0], _KNEE[1] - POLE_AHEAD]))


def squash(k: float) -> tuple[float, float, float]:
    """Volume-keeping squash (k < 1) / stretch (k > 1) of the height."""
    w = 1.0 / math.sqrt(k)
    return (w, k, w)


def p(k: float = 1.0, head: tuple = (0, 0, 0), moss: float = 0.0, moss_b: float | None = None,
      roll: float = 0.0, feet: dict | None = None, lean: float = 0.0,
      drop: float = 0.0, moss_back: float = 0.0, antler: float = 0.0, head_loc: tuple = (0, 0, 0)) -> dict:
    """Compact Moosling pose: k = height squash/stretch about the ground (volume kept),
    head = HEAD rot (deg), moss = sideways moss swing (deg, + = L out / R in),
    moss_b = back moss swing (deg, - = out), moss_back = every moss bone swings back (deg, - = back),
    roll = COG side roll (deg), drop = COG down (m, + = lower),
    lean = BODY forward lean (deg), antler = antlers tip inward (deg, + = in),
    head_loc = HEAD offset (m, local: Y up, Z forward),
    feet = {"L": (forward m, up m), "R": ...} on IK_FOOT."""
    pose = {"COG": {"scale": squash(k)}}
    if roll or drop:
        pose["COG"]["rot"] = (0, 0, roll)
        pose["COG"]["loc"] = (0, -drop, 0)
    if lean:
        pose["BODY"] = {"rot": (lean, 0, 0)}
    if any(head) or any(head_loc):
        pose["HEAD"] = {"rot": head, "loc": head_loc}
    if moss or moss_back:
        pose["MOSS.L"] = {"rot": (moss_back, 0, moss)}
        pose["MOSS.R"] = {"rot": (moss_back, 0, moss)}
    if moss_b or moss_back:
        pose["MOSS.B"] = {"rot": ((moss_b or 0.0) + moss_back, 0, 0)}
    if antler:
        pose["ANTLER.L"] = {"rot": (0, 0, antler)}
        pose["ANTLER.R"] = {"rot": (0, 0, -antler)}
    for side, (fwd, up) in (feet or {}).items():
        pose[f"IK_FOOT.{side}"] = {"loc": (0, fwd, up)}
    return pose


def turned(pose: dict, yaw: float) -> dict:
    """The pose with the whole body turned `yaw` degrees to its left about the ground centre: the COG turns
    (its roll stays about the body's own forward axis) and the knee poles go round with it. The foot controls
    are not touched: a planned motion places them. Always a new dict."""
    out = dict(pose)
    if not yaw:
        return out
    cog = dict(out.get("COG", {}))
    roll = math.radians(cog.get("rot", (0, 0, 0))[2])
    a = math.radians(yaw)
    # local rotation = yaw about the up axis (Y) after the roll about the forward axis (Z), as XYZ Euler
    cog["rot"] = (math.degrees(math.atan2(math.sin(a) * math.sin(roll), math.cos(a))),
                  math.degrees(math.asin(math.sin(a) * math.cos(roll))),
                  math.degrees(math.atan2(math.sin(roll), math.cos(a) * math.cos(roll))))
    out["COG"] = cog
    for side, rest in zip(SIDES, POLE_REST):
        at = cg.rot(rest, yaw)
        out[f"POLE_KNEE.{side}"] = {"loc": (at[0] - rest[0], at[1] - rest[1], 0.0)}
    return out


def planned_feet(feet: list) -> dict:
    """The foot controls of a planned motion (creature_gait.Foot per foot, in SIDES order)."""
    return {f"IK_FOOT.{side}": {"loc": (foot.right, foot.forward, foot.up), "rot": (0.0, 0.0, foot.yaw)}
            for side, foot in zip(SIDES, feet)}
