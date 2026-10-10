"""Erzknacker pose parts (pure Python; keyed by actions.py, planned by gaits.py).

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Bone axes of the rig as built (creature_rig.roll_bone; .L = +X, the beetle faces -Y):
- COG stands on the ground (local Y = up, Z = forward): loc y lifts or lowers the body, loc z pushes it
  forward, rot x + leans it forward, rot z + banks it to its right. It is never scaled (see p).
- Flat bones (local Z = up): THORAX / HEAD point forward (rot x + lifts the front, rot z + turns it to the
  left; HEAD loc y - pulls the head in under the neck shield), BODY / ABDOMEN point back (rot x + lifts the
  rear, rot z + swings the rear to its right). ELYTRON.* point back: rot x + lifts the rear edge, rot y rolls.
- MANDIBLE.* / MANDIBLE_TIP.* / ANTENNA.* point forward: rot x + lifts the tip, rot z + swings the tip to +X
  (.L outward, .R inward).
- IK_LEG_{F,M,H}.{L,R} own the feet (local X = the model's right, Y = forward, Z = up): loc (right, forward,
  up), rot z + turns the foot to the left. LEG_*_FOOT.* (the flat foot with its claws) lies on its control:
  rot x + lifts its tip.

The beetle stands as it is modelled (its legs are 64 % stretched at rest): the stance is the rig's rest
pose, pose values are offsets from it.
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
FOOT_TRAIL = -16.0                      # deg the toes droop at the top of a foot's swing
LEGS = cr.Legs.of(CHAR, forward_girdles=("THORAX",), foot_trail=FOOT_TRAIL)
LIMBS = LEGS.names                      # FL, FR, ML, MR, HL, HR (rig_setup.legs order)
FOOT_BONES = dict(zip(LIMBS, LEGS.foot_bones, strict=True))
BELLY_DROP = 0.06                       # m the body comes down until its belly lies on the ground
MANDIBLES_SHUT = (-4.0, 7.0)            # the mandibles' opening and their tips' curl with the hooks closed
ELYTRA_ROLL_SHARE = 0.4                 # the wing cases roll apart by this share of their lift


def mandibles(open_deg: float = 0.0, lift: float = 0.0, curl: float = 0.0, tip_lift: float = 0.0) -> dict:
    """Both mandibles: open_deg = the opening (- = shut), lift = their pitch, curl = the hooked tips bent
    inward (- = spread), tip_lift = the tips' pitch."""
    pose = {}
    if open_deg or lift:
        pose.update({"MANDIBLE.L": {"rot": (lift, 0, open_deg)}, "MANDIBLE.R": {"rot": (lift, 0, -open_deg)}})
    if curl or tip_lift:
        pose.update({"MANDIBLE_TIP.L": {"rot": (tip_lift, 0, -curl)}, "MANDIBLE_TIP.R": {"rot": (tip_lift, 0, curl)}})
    return pose


def toes(angles: dict[str, float]) -> dict:
    """Feet tipped on their controls: {limb: degrees the claws lift (+) or droop (-)}."""
    return {FOOT_BONES[limb]: {"rot": (angle, 0.0, 0.0)} for limb, angle in angles.items()}


def p(drop: float = 0.0, lean: float = 0.0, roll: float = 0.0, shift: float = 0.0,
      thorax: tuple = (0, 0, 0), body: tuple = (0, 0, 0), head: tuple = (0, 0, 0), abdomen: tuple = (0, 0, 0),
      pull: float = 0.0, mand: float = 0.0, mand_lift: float = 0.0, curl: float = 0.0, tip_lift: float = 0.0,
      feelers: tuple = (0.0, 0.0), feeler_l: tuple | None = None, feeler_r: tuple | None = None,
      elytra: float = 0.0, elytra_roll: float | None = None, feet: dict | None = None,
      foot_tips: dict | None = None) -> dict:
    """Compact Erzknacker pose on the stance: drop = COG down (m), lean = COG forward lean (deg), roll = COG
    bank (deg), shift = COG forward (m), thorax / body / head / abdomen = rot (x pitch, y, z turn) deg (no
    squash: a scaled COG takes every IK leg up to 3 px off its foot, and stone armour does not give),
    pull = the head drawn in under the neck shield (m), mand = mandible opening (deg, - = shut),
    mand_lift = mandible pitch, curl / tip_lift = the mandible tips bent inward / pitched, feelers = (lift,
    spread) of both antennae (feeler_l / feeler_r: one antenna's own (lift, swing to +X)), elytra = wing-case
    lift (deg; elytra_roll: their roll, default ELYTRA_ROLL_SHARE of the lift), feet = LEGS.foot_offsets()
    offsets, foot_tips = toes() angles."""
    pose = {"COG": {"loc": (0.0, -drop, shift), "rot": (lean, 0.0, roll)}}
    for bone, rot in (("THORAX", thorax), ("BODY", body), ("ABDOMEN", abdomen)):
        if any(rot):
            pose[bone] = {"rot": rot}
    if any(head) or pull:
        pose["HEAD"] = {"rot": head, "loc": (0.0, -pull, 0.0)}
    pose.update(mandibles(mand, mand_lift, curl, tip_lift))
    if any(feelers):
        pose["ANTENNA.L"] = {"rot": (feelers[0], 0, feelers[1])}
        pose["ANTENNA.R"] = {"rot": (feelers[0], 0, -feelers[1])}
    for bone, feeler in (("ANTENNA.L", feeler_l), ("ANTENNA.R", feeler_r)):
        if feeler is not None:
            pose[bone] = {"rot": (feeler[0], 0, feeler[1])}
    if elytra or elytra_roll:
        spread = elytra * ELYTRA_ROLL_SHARE if elytra_roll is None else elytra_roll
        pose["ELYTRON.L"] = {"rot": (elytra, spread, 0)}
        pose["ELYTRON.R"] = {"rot": (elytra, -spread, 0)}
    pose.update(LEGS.foot_offsets(feet))
    pose.update(toes(foot_tips or {}))
    return pose
