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


PELVIS = 0.37 * 1.13  # rest height of the COG (pelvis joint), master metres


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


# --- WALK (in place): 8 stepped poses, per leg contact / down / passing / up.
STRIDE = 0.095  # IK_FOOT local +Y = forward (the bone points toward -Y world = facing)
LIFT = 0.075     # >= 3 logical px so the step reads from the front (S/N) views too
ARM = 24
SWAY = 0.014     # hip shift toward the planted foot (COG local X = world X)


def _walk_phase(plant: str, swing: str, i: int):
    """Half cycle: `plant` travels +STRIDE -> -STRIDE on the ground, `swing` passes forward."""
    side = 1.0 if plant == "L" else -1.0
    y_plant = STRIDE * (1.0 - 0.5 * i)
    y_swing = -STRIDE + 0.5 * STRIDE * i
    z_swing = (0.0, 0.6, 1.0, 0.5)[i] * LIFT
    bob = (-0.014, -0.020, 0.006, 0.012)[i]
    arm_phase = (1.0, 0.5, 0.0, -0.5)[i]
    out_plant = 4 if plant == "L" else -4
    out_swing = 4 if swing == "L" else -4
    return _pose(**{
        "COG": {"loc": (SWAY * side * (0.0, 0.6, 1.0, 0.6)[i], bob, 0.0)},
        "SPINE": {"rot": (4, 5 * side * arm_phase, -3 * side * (0.0, 0.6, 1.0, 0.6)[i])},
        "HEAD": {"rot": (-3, -4 * side * arm_phase, 2 * side * (0.0, 0.6, 1.0, 0.6)[i])},
        f"IK_FOOT.{plant}": {"loc": (0.0, y_plant, 0.0), "rot": ((12, 0, -4, -10)[i], 0, 0)},
        f"IK_FOOT.{swing}": {"loc": (0.0, y_swing, z_swing), "rot": ((-18, -10, -4, 8)[i], 0, 0)},
        f"UPPERARM.{plant}": {"rot": (-ARM * arm_phase, 0, out_plant)},
        f"UPPERARM.{swing}": {"rot": (ARM * arm_phase, 0, out_swing)},
        f"FOREARM.{plant}": {"rot": (6 + 8 * max(0.0, -arm_phase), 0, 0)},
        f"FOREARM.{swing}": {"rot": (6 + 14 * max(0.0, arm_phase), 0, 0)},
    })


# --- RUN (in place): pixel-art 6-frame sprint (user 2026-09-24: 8 frames at
# ground speed read as frantic). Longer stride, calmer upper body; per leg:
# contact, passing (high knee), flight. Game contract: loop, scaled to speed.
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


# Timeline frames between two stepped keys (24 fps authoring, >= 2 apart).
KEY_SPACING = 3


def spaced_keys(poses: list, spacing: int = KEY_SPACING) -> dict:
    """Stepped keys, `spacing` timeline frames apart starting at 1."""
    return {1 + spacing * i: pose for i, pose in enumerate(poses)}
