"""Hohlspinne pose parts (pure Python; keyed by actions.py, planned by gaits.py).

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Bone axes of the rig as built (creature_rig.roll_bone; .L = +X, the spider faces -Y):
- COG stands on the ground under the fore body (local Y = up, Z = forward): loc y lifts or lowers the body,
  loc z pushes it forward, rot x + leans it forward, rot z + banks it to its right. It is never scaled (see p).
- PROSOMA points forward (rot x + lifts the front, rot z + turns it to the left); ABDOMEN points back and up
  (rot x + lifts the rear, rot z + swings the rear to its right).
- CHELICERA.* / FANG.* hang down in front: rot x + swings the tip forward and up (a bite opens with it).
  PALP.* point forward (rot x + lifts the tip, rot z + swings it to +X), PALP_TIP.* hang from them (rot x +
  swings the tip forward).
- IK_LEG_{1..4}.{L,R} own the feet (local X = the model's right, Y = forward, Z = up): loc (right, forward,
  up); the pointed foot hangs on its control from the second joint down to the ground: rot x + swings its
  tip forward, rot y swings it sideways (+ = to +X), rot z + turns it to the left.

The spider stands as it is modelled (its legs are 63 to 66 % stretched at rest): the stance is the rig's
rest pose, pose values are offsets from it.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE.parents[1]) not in sys.path:
    sys.path.insert(0, str(HERE.parents[1]))
import creature_reach as cr  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())
FOOT_TRAIL = -14.0                      # deg a foot's tip hangs back at the top of its swing
LEGS = cr.Legs.of(CHAR, forward_girdles=("PROSOMA",), foot_trail=FOOT_TRAIL)
PLAN = LEGS.plan
LIMBS = LEGS.names                      # L1, R1, L2, R2, L3, R3, L4, R4 (rig_setup.legs order)
FEET = dict(zip(LIMBS, LEGS.controls, strict=True))
BELLY_DROP = 0.17                       # m the body comes down until its belly lies on the ground


def tips(angles: dict[str, tuple[float, float]]) -> dict:
    """Foot segments swung on their controls: {limb: (forward, outward)} degrees (outward = away from the
    body middle)."""
    return {FEET[limb]: {"rot": (fwd, out * LEGS.side(LIMBS.index(limb)), 0.0)} for limb, (fwd, out) in angles.items()}


def p(drop: float = 0.0, lean: float = 0.0, roll: float = 0.0, shift: float = 0.0,
      prosoma: tuple = (0, 0, 0), abdomen: tuple = (0, 0, 0), jaws: float = 0.0, fangs: float = 0.0,
      palps: tuple = (0.0, 0.0), palp_tips: float = 0.0, palp_l: tuple | None = None, palp_r: tuple | None = None,
      feet: dict | None = None, foot_tips: dict | None = None) -> dict:
    """Compact Hohlspinne pose on the stance: drop = COG down (m), lean = COG forward lean (deg), roll = COG
    bank (deg), shift = COG forward (m), prosoma / abdomen = rot (x pitch, y, z turn) deg (no squash: a
    scaled COG takes every IK leg off its foot),
    jaws / fangs = the chelicerae and the fangs swung forward (deg), palps = (lift, spread) of both feelers
    (palp_l / palp_r: one feeler's own (lift, swing to +X)), palp_tips = their tips swung forward, feet =
    LEGS.foot_offsets() offsets, foot_tips = tips() angles."""
    pose = {"COG": {"loc": (0.0, -drop, shift), "rot": (lean, 0.0, roll)}}
    for bone, rot in (("PROSOMA", prosoma), ("ABDOMEN", abdomen)):
        if any(rot):
            pose[bone] = {"rot": rot}
    for side in (".L", ".R"):
        if jaws:
            pose["CHELICERA" + side] = {"rot": (jaws, 0.0, 0.0)}
        if fangs:
            pose["FANG" + side] = {"rot": (fangs, 0.0, 0.0)}
        if palp_tips:
            pose["PALP_TIP" + side] = {"rot": (palp_tips, 0.0, 0.0)}
    if any(palps):
        pose["PALP.L"] = {"rot": (palps[0], 0.0, palps[1])}
        pose["PALP.R"] = {"rot": (palps[0], 0.0, -palps[1])}
    for bone, palp in (("PALP.L", palp_l), ("PALP.R", palp_r)):
        if palp is not None:
            pose[bone] = {"rot": (palp[0], 0.0, palp[1])}
    pose.update(LEGS.foot_offsets(feet))
    for control, channels in tips(foot_tips or {}).items():
        pose[control] = {**pose[control], **channels}
    return pose


def hung(pose: dict, pitch: float, lift: float, roll: float = 0.0, back: float = 0.0) -> dict:
    """The pose off the ground: the whole spider pitched head down by `pitch` degrees and rolled onto its left
    side by `roll` about its fore body, held `lift` m higher and `back` m further back; its legs keep the
    shape the pose gave them. Off the ground, the pose is keyed without the ground guards."""
    return {**LEGS.rigid(pose, cr.world_rotation(pitch, roll), tuple(PLAN["pivot"]), (0.0, back, lift)),
            cr.OFF_GROUND: True}


def on_wall(pose: dict, lift: float) -> dict:
    """The pose set on a wall behind the spider: the ground it stands on becomes the wall (head down, its
    back toward the way it faces), `lift` m up the wall from the sprite's pivot."""
    return {**LEGS.rigid(pose, cr.world_rotation(90.0), (0.0, 0.0, 0.0), (0.0, 0.0, lift)), cr.OFF_GROUND: True}
