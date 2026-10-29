"""Shared Rifthollow key-pose builders (used by actions.py and the clip modules).

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Axes (build_master aligns the rolls, verified by renders):
- SPINE/CHEST/NECK/HEAD: rot X bends forward, rot Y turns toward the character's
  left (+X, the .L side), rot Z bends sideways.
- COG: loc Y = up, loc X = world X (+ = the .L side); rot X negative leans back.
- ROOT: rot Z turns the whole character (feet included) toward its left;
  loc Y moves it backward (away from the facing), loc Z up.
- UPPERARM: rot X swings forward, rot Z spreads out (mirrored per side in the
  helpers below). A forward-raised arm (X ~ 90) sweeps with rot Y: + toward the
  character's right (-X), - toward its left.
- IK_FOOT: loc Y forward, loc Z up, loc X toward the character's RIGHT (-X world);
  rot X lifts the toe, rot Z yaws the toe toward the character's left.
"""
from __future__ import annotations

import math

PELVIS = 0.37 * 1.13  # rest height of the COG (pelvis joint), master metres
# The legs as build_master builds them (master metres; actions.build_all checks them against the rig): how
# far each ankle (IK_FOOT) and each hip stand beside the centre line, their heights in the rest pose and the
# length of a stretched leg (thigh and shin).
FOOT_OUT = 0.118 * 1.13
HIP_OUT = 0.100 * 1.13
HIP_UP = 0.30 * 1.13
ANKLE_UP = 0.058 * 1.13
LEG = 0.2756
SIDES = ("L", "R")   # the feet in the planner's order (creature_gait.py)
DEFAULT_STYLE = {"arms": 1.0, "arm_out": 0.0, "stride": 1.0, "body": 1.0, "squash": 1.0}


def _pose(**bones):
    return bones


def _arm(side: str, swing: float, bend: float, out: float = 4.0):
    return {f"UPPERARM.{side}": {"rot": (swing, 0, out if side == "L" else -out)},
            f"FOREARM.{side}": {"rot": (bend, 0, 0)}}


def _limb(side: str, upper: tuple, fore: tuple, sweep: float = 0.0):
    """Upper arm and forearm rotations for the .L side; .R is mirrored (Z).
    `sweep` swings a forward-raised arm across toward the body's other side."""
    m = 1 if side == "L" else -1
    return {f"UPPERARM.{side}": {"rot": (upper[0], sweep * m, upper[2] * m)},
            f"FOREARM.{side}": {"rot": (fore[0], 0, fore[2] * m)}}


def _feet(z, y=0.0, rot=0.0, zr=None, yr=None, rotr=None):
    return {"IK_FOOT.L": {"loc": (0, y, z), "rot": (rot, 0, 0)},
            "IK_FOOT.R": {"loc": (0, y if yr is None else yr, z if zr is None else zr),
                          "rot": (rot if rotr is None else rotr, 0, 0)}}


def _foot(side: str, y: float = 0.0, z: float = 0.0, pitch: float = 0.0, out: float = 0.0, yaw: float = 0.0):
    """One IK foot: `out` steps away from the body's centre line, `yaw` turns the toe outward."""
    m = 1 if side == "L" else -1
    return {f"IK_FOOT.{side}": {"loc": (-out * m, y, z), "rot": (pitch, 0, yaw * m)}}


def stylize(pose: dict, style: dict) -> dict:
    """Exaggerate a key pose: limb angles, arm spread (negative space), stride, body, squash. A pose with the
    key "_fixed" is keyed as it is (planned locomotion, gaits.py: the body's travel is measured on it)."""
    if "_fixed" in pose:
        return {bone: ch for bone, ch in pose.items() if bone != "_fixed"}
    out = {}
    for bone, ch in pose.items():
        ch = dict(ch)
        if bone.startswith("UPPERARM"):
            x, y, z = ch.get("rot", (0, 0, 0))
            spread = style["arm_out"] if bone.endswith(".L") else -style["arm_out"]
            # Clamped: raised arms (climbing, stretching) must not swing over the head.
            # Raised arms go up sideways (z): past 90 deg forward (x) the side axis flips.
            ch["rot"] = (max(-175.0, min(175.0, x * style["arms"])), y, max(-175.0, min(175.0, z * style["arms"] + spread)))
        elif bone.startswith("FOREARM"):
            x, y, z = ch.get("rot", (0, 0, 0))
            ch["rot"] = (x * (1.0 + (style["arms"] - 1.0) * 0.5), y, z)
        elif bone.startswith("IK_FOOT"):
            lx, ly, lz = ch.get("loc", (0, 0, 0))
            ch["loc"] = (lx, ly * style["stride"], lz * style["stride"])
            if "rot" in ch:
                rx, ry, rz = ch["rot"]
                ch["rot"] = (rx * min(style["stride"], 1.5), ry, rz)
        elif bone in ("SPINE", "CHEST", "HEAD", "NECK"):
            ch["rot"] = tuple(a * style["body"] for a in ch.get("rot", (0, 0, 0)))
        if bone == "COG":
            lx, ly, lz = ch.get("loc", (0, 0, 0))
            ch["loc"] = (lx * style["body"], ly * style["body"], lz)
            if "scale" in ch:
                ch["scale"] = tuple(1.0 + (v - 1.0) * style["squash"] for v in ch["scale"])
        out[bone] = ch
    return out


# --- IDLE: 6 stepped breathing poses (exhaled, rise, rise, inhaled, fall, fall), keys 3 apart.
def _idle(bob, chest, head, arm_out, fore):
    return _pose(COG={"loc": (0.0, bob, 0.0)}, CHEST={"rot": (chest, 0, 0)}, HEAD={"rot": (head, 0, 0)},
                 **{"UPPERARM.L": {"rot": (0, 0, arm_out)}, "UPPERARM.R": {"rot": (0, 0, -arm_out)},
                    "FOREARM.L": {"rot": (fore, 0, 0)}, "FOREARM.R": {"rot": (fore, 0, 0)}})


IDLE_POSES = [
    _idle(-0.016, 3, -2, 2, 4),    # exhaled
    _idle(-0.006, 1, -1, 4, 2),    # rising
    _idle(0.004, -1, 1, 6, 0),     # rising
    _idle(0.010, -3, 2, 7, -2),    # inhaled (head leads)
    _idle(0.002, -1, 1, 5, 1),     # falling
    _idle(-0.010, 2, -1, 3, 3),    # falling
]


SIDE_SIGNS = (-1.0, 1.0)   # the left foot stands to the left (planner coordinates: right, forward)


def ankles(feet: list, yaw: float) -> list[tuple[float, float]]:
    """Where each ankle of a planned motion (creature_gait.Foot per foot, in SIDES order) stands, (right,
    forward) from the ground centre, as a body turned `yaw` degrees to its left has it (ROOT carries the
    foot controls round with it)."""
    a = math.radians(-yaw)
    out = []
    for sign, foot in zip(SIDE_SIGNS, feet):
        right, forward = sign * FOOT_OUT + foot.right, foot.forward
        out.append((right * math.cos(a) - forward * math.sin(a), right * math.sin(a) + forward * math.cos(a)))
    return out


def planned_feet(feet: list, yaw: float, pitch: list[float]) -> dict:
    """The foot controls of a planned motion under a body turned `yaw` degrees to its left (set in ROOT's
    turned frame, see ankles); `pitch` lifts each toe (degrees)."""
    return {f"IK_FOOT.{side}": {"loc": (at[0] - sign * FOOT_OUT, at[1], foot.up), "rot": (toe, 0.0, foot.yaw - yaw)}
            for side, sign, foot, at, toe in zip(SIDES, SIDE_SIGNS, feet, ankles(feet, yaw), pitch)}


# --- RUN contact pose of the in-place sprint of 2026-09-24: the approved skid turn
# (actions_moves RUN_TURN_POSES) ends on its first phase.
R_STRIDE = 0.17
R_LIFT = 0.14
R_ARM = 30


def _run_phase(a: str, b: str, phase: int):
    """a = leg that lands at phase 0; b = the other one. Arms swing opposite to the legs."""
    sign = 1 if a == "L" else -1
    cog = {0: (0.0, -0.022, 0.0), 1: (0.0, -0.006, 0.0), 2: (0.0, 0.016, 0.0)}[phase]
    feet = {
        0: ({"loc": (0, R_STRIDE, 0.0), "rot": (10, 0, 0)}, {"loc": (0, -R_STRIDE, 0.05), "rot": (-30, 0, 0)}),
        1: ({"loc": (0, 0.0, 0.0)}, {"loc": (0, 0.0, R_LIFT), "rot": (-10, 0, 0)}),
        2: ({"loc": (0, -0.9 * R_STRIDE, 0.04), "rot": (-32, 0, 0)}, {"loc": (0, 0.9 * R_STRIDE, 0.06), "rot": (8, 0, 0)}),
    }[phase]
    swing = {0: 1.0, 1: 0.0, 2: -0.8}[phase]
    pose = {
        "COG": {"loc": cog},
        "SPINE": {"rot": (13, 4 * sign * swing, 0)},
        "CHEST": {"rot": (3, 0, 0)},
        "HEAD": {"rot": (-10, -3 * sign * swing, 0)},
        f"IK_FOOT.{a}": feet[0],
        f"IK_FOOT.{b}": feet[1],
    }
    pose.update(_arm(a, -R_ARM * swing, 70))  # arm on the landing-leg side swings back
    pose.update(_arm(b, R_ARM * swing, 78))
    return pose


def between(a: dict, b: dict, t: float) -> dict:
    """The pose `t` (0..1) of the way from pose `a` to pose `b`: every channel of every bone mixed, a channel
    one pose leaves out taken at rest (loc and rot 0, scale 1), as a key leaves it (pull-up poses at the
    100 ms beat, user 2026-10-29)."""
    out = {}
    for bone in set(a) | set(b):
        ca, cb = a.get(bone, {}), b.get(bone, {})
        mixed = {}
        for chan in set(ca) | set(cb):
            rest = (1.0, 1.0, 1.0) if chan == "scale" else (0.0, 0.0, 0.0)
            va, vb = ca.get(chan, rest), cb.get(chan, rest)
            mixed[chan] = tuple(x + (y - x) * t for x, y in zip(va, vb))
        out[bone] = mixed
    return out


# Timeline frames between two stepped keys (24 fps authoring, >= 2 apart).
KEY_SPACING = 3


def spaced_keys(poses: list, spacing: int = KEY_SPACING) -> dict:
    """Stepped keys, `spacing` timeline frames apart starting at 1."""
    return {1 + spacing * i: pose for i, pose in enumerate(poses)}
