"""Glutkaefer pose parts (pure Python): the stance every clip stands on, the compact body pose of the keyed
clips, the body turned on the spot, the foot controls of a planned motion (creature_gait.py) and how far the
body has to come down so every leg reaches its foot.

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Bone axes (creature_rig.py aligns rolls; measured on the built rig):
- COG stands on the ground (local Y = up, Z = forward, X = +X world = the model's left): loc Y lifts/lowers the
  body, rot X + leans forward, rot Y + turns to its left, rot Z + banks to its right, scale squashes.
- Flat bones (local Z = up): THORAX / HEAD point forward (rot X + lifts the front, rot Z + turns it to the
  left), BODY / ABDOMEN point back (rot X + lifts the rear, rot Z + swings the rear to its right: the bone
  turns to the left like THORAX rot Z +). MANDIBLE.* / MANDIBLE_TIP.* / FORECLAW.* point forward-down: rot X +
  lifts the tip, rot Z + swings the tip to +X (.L outward, .R inward). ELYTRON.* point back: rot X + lifts the
  rear edge, rot Y rolls.
- IK_LEG_{F,M,H}.{L,R} own the feet (local X = the model's right, Y = forward, Z = up): loc (right, forward,
  up), rot Z + turns the foot to the left. LEG_*_FOOT.* (the last leg segment, down to the ground) hangs on
  its control: rot X swings its tip (FOOT_TRAIL). POLE_* (local X = left, Y = up, Z = forward).

The stance (user 2026-10-06, variant A of the stance test): the GLB's legs stand almost stretched at rest (96
to 98 % of their length), so a front foot reached 1.6 cm ahead of its rest spot and a hind foot 1.4 cm behind
it. Every clip therefore stands a little lower with the feet drawn in under the body (STANCE_DROP,
STANCE_FEET); pose values are offsets from that stance.
"""
from __future__ import annotations

import dataclasses
import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE.parents[1]) not in sys.path:
    sys.path.insert(0, str(HERE.parents[1]))
import creature_gait as cg  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())

PLAN = CHAR["rig_setup"]["plan"]
LIMBS = tuple(limb["name"] for limb in PLAN["limbs"])               # FL, FR, ML, MR, HL, HR (rig_setup.legs order)
CONTROLS = tuple(leg["ik"] for leg in CHAR["rig_setup"]["legs"])
POLES = tuple(leg["pole"] for leg in CHAR["rig_setup"]["legs"])
FOOT_BONES = tuple(leg["foot"] for leg in CHAR["rig_setup"]["legs"])
FEET = dict(zip(LIMBS, CONTROLS, strict=True))
GIRDLES = ("THORAX", "BODY")                                        # the front and middle legs, the hind legs
MAX_STRETCH = 0.985         # a leg is never longer than this share of its stretched length (the joints stay soft)
AIR_STRETCH = 0.99          # ... a leg carrying its foot through the air a little less (inside MAX_STRETCH)
AIR_MIN_UP = 0.01           # m a carried foot stays above its rest height (it is in the air, never a footfall)
STANCE_DROP = 0.03          # m the body stands below the rig's rest height
# m each foot stands off the rig's rest spot: (toward the body middle, forward)
STANCE_FEET = {"FL": (0.0, -0.06), "FR": (0.0, -0.06), "ML": (0.02, 0.0), "MR": (0.02, 0.0),
               "HL": (0.0, 0.05), "HR": (0.0, 0.05)}
FOOT_TRAIL = 22.0           # deg a foot segment's tip trails at the top of its swing
ELYTRA_ROLL_SHARE = 0.35    # the wing cases roll apart by this share of their lift


def _plane(point) -> tuple[float, float]:
    """A rig point (+X = left, -Y = forward) on the planner's ground plane (right, forward), or back: the
    mapping is its own inverse."""
    return (-point[0], -point[1])


def _side(limb: str) -> float:
    """+1 on the model's left (.L, +X), -1 on its right: toward the body middle is local +X of a left control."""
    return 1.0 if limb.endswith("L") else -1.0


# each control's stance offset in its own space (right, forward) and the feet's stance spots about the ground centre
_STANCE_LOC = tuple((STANCE_FEET[limb][0] * _side(limb), STANCE_FEET[limb][1]) for limb in LIMBS)
FOOT_REST = tuple((_plane(limb["paw"])[0] + off[0], _plane(limb["paw"])[1] + off[1])
                  for limb, off in zip(PLAN["limbs"], _STANCE_LOC))
_POLE_REST = tuple(_plane(limb["pole"]) for limb in PLAN["limbs"])
_COG_REST = _plane(PLAN["cog"])
_ANKLE_UP = tuple(limb["paw"][2] for limb in PLAN["limbs"])


def squash(k: float) -> tuple[float, float, float]:
    """Volume-keeping squash (k < 1) / stretch (k > 1) of the height (creature_actions.squash, which needs
    Blender; this module stays pure)."""
    w = 1.0 / math.sqrt(k)
    return (w, k, w)


def foot_offsets(offsets: dict[str, tuple] | None = None) -> dict:
    """All six foot controls on the stance, moved by {"FL": (forward, up) or (inward, forward, up)}; inward
    is toward the body middle."""
    offsets = offsets or {}
    unknown = set(offsets) - set(LIMBS)
    if unknown:
        raise ValueError(f"unknown limbs {sorted(unknown)}")
    pose = {}
    for limb, control, stance in zip(LIMBS, CONTROLS, _STANCE_LOC):
        value = offsets.get(limb, (0.0, 0.0))
        inward, fwd, up = value if len(value) == 3 else (0.0, *value)
        pose[control] = {"loc": (stance[0] + inward * _side(limb), stance[1] + fwd, up)}
    return pose


def mandibles(open_deg: float = 0.0, lift: float = 0.0, curl: float = 0.0, tip_lift: float = 0.0) -> dict:
    """Both mandibles: open_deg = the opening (- = shut), lift = their pitch, curl = the tips bent inward
    (- = spread), tip_lift = the tips' pitch."""
    pose = {}
    if open_deg or lift:
        pose.update({"MANDIBLE.L": {"rot": (lift, 0, open_deg)}, "MANDIBLE.R": {"rot": (lift, 0, -open_deg)}})
    if curl or tip_lift:
        pose.update({"MANDIBLE_TIP.L": {"rot": (tip_lift, 0, -curl)}, "MANDIBLE_TIP.R": {"rot": (tip_lift, 0, curl)}})
    return pose


def p(drop: float = 0.0, lean: float = 0.0, k: float = 1.0, thorax: tuple = (0, 0, 0), body: tuple = (0, 0, 0),
      head: tuple = (0, 0, 0), mand: float = 0.0, mand_lift: float = 0.0, claws: tuple = (0.0, 0.0),
      elytra: float = 0.0, roll: float = 0.0, feet: dict | None = None, abdomen: tuple = (0, 0, 0),
      curl: float = 0.0, tip_lift: float = 0.0, claw_l: tuple | None = None, claw_r: tuple | None = None,
      elytra_roll: float | None = None) -> dict:
    """Compact Glutkaefer pose on the stance: drop = COG down (m), lean = COG forward lean (deg), k = height
    squash, thorax / body / head / abdomen = rot (x pitch, y, z turn) deg, mand = mandible opening (deg,
    - = shut), mand_lift = mandible pitch, curl / tip_lift = the mandible tips bent inward / pitched, claws =
    (lift deg, spread deg) of both fore claws (claw_l / claw_r: one claw's own (lift, swing to +X)), elytra =
    wing-case lift (deg; elytra_roll: their roll, default ELYTRA_ROLL_SHARE of the lift), roll = COG bank (deg), feet =
    foot_offsets() offsets."""
    pose = {"COG": {"loc": (0, -(STANCE_DROP + drop), 0), "rot": (lean, 0, roll), "scale": squash(k)}}
    for bone, rot in (("THORAX", thorax), ("BODY", body), ("HEAD", head), ("ABDOMEN", abdomen)):
        if any(rot):
            pose[bone] = {"rot": rot}
    pose.update(mandibles(mand, mand_lift, curl, tip_lift))
    if any(claws):
        pose["FORECLAW.L"] = {"rot": (claws[0], 0, claws[1])}
        pose["FORECLAW.R"] = {"rot": (claws[0], 0, -claws[1])}
    for bone, claw in (("FORECLAW.L", claw_l), ("FORECLAW.R", claw_r)):
        if claw is not None:
            pose[bone] = {"rot": (claw[0], 0, claw[1])}
    if elytra or elytra_roll:
        spread = elytra * ELYTRA_ROLL_SHARE if elytra_roll is None else elytra_roll
        pose["ELYTRON.L"] = {"rot": (elytra, spread, 0)}
        pose["ELYTRON.R"] = {"rot": (elytra, -spread, 0)}
    pose.update(foot_offsets(feet))
    return pose


def turned(pose: dict, yaw: float) -> dict:
    """The pose with the whole body turned `yaw` degrees to its left about the ground centre (the sprite's
    pivot: the game turns the figure about it): the COG turns and is carried round the centre, the IK poles
    go round with it. The foot controls are not touched: a planned motion places them. A new dict (the bones
    it does not touch are shared: never write into a pose's bone)."""
    out = dict(pose)
    if not yaw:
        return out
    cog = dict(out.get("COG", {}))
    lean = cog.get("rot", (0, 0, 0))[0]
    drop = cog.get("loc", (0, 0, 0))[1]
    at = cg.rot(_COG_REST, yaw)
    moved = _plane((at[0] - _COG_REST[0], at[1] - _COG_REST[1]))
    cog["rot"] = (lean, yaw, 0.0)          # XYZ Euler: the lean about its own side axis, then the yaw about up
    cog["loc"] = (moved[0], drop, -moved[1])
    out["COG"] = cog
    for name, rest in zip(POLES, _POLE_REST):
        at = cg.rot(rest, yaw)
        moved = _plane((at[0] - rest[0], at[1] - rest[1]))
        out[name] = {"loc": (moved[0], 0.0, -moved[1])}
    return out


def planned_feet(planned: list) -> dict:
    """The foot controls of a planned motion (creature_gait.Foot per limb, in LIMBS order; its offsets are
    from the stance spots) and each foot segment's trail: the tip hangs back while the foot swings."""
    pose = {}
    for control, bone, stance, foot in zip(CONTROLS, FOOT_BONES, _STANCE_LOC, planned):
        pose[control] = {"loc": (stance[0] + foot.right, stance[1] + foot.forward, foot.up), "rot": (0.0, 0.0, foot.yaw)}
        if not foot.planted:
            pose[bone] = {"rot": (FOOT_TRAIL * math.sin(math.pi * foot.swing), 0.0, 0.0)}
    return pose


def _pitched(v: tuple[float, float, float], deg: float) -> tuple[float, float, float]:
    """A point (x, y, z about a pivot) pitched about the side axis: + raises what lies ahead (-Y)."""
    a = math.radians(deg)
    return (v[0], v[1] * math.cos(a) + v[2] * math.sin(a), v[2] * math.cos(a) - v[1] * math.sin(a))


def _yawed(v: tuple[float, float, float], deg: float) -> tuple[float, float, float]:
    """A point turned to the left about the up axis."""
    a = math.radians(deg)
    return (v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a), v[2])


def limb_roots(lean: float = 0.0, thorax: tuple = (0.0, 0.0, 0.0), body: tuple = (0.0, 0.0, 0.0),
               yaw: float = 0.0) -> list[tuple]:
    """Where each leg hangs on the body (rig space x, y, z) for a body pose: THORAX and BODY (rot x, y, z)
    pitched and turned about their shared pivot, the COG leaning about its foot, the whole turned about the
    ground centre. Without the COG's drop."""
    pivot, cog = PLAN["pivot"], PLAN["cog"]
    out = []
    for limb in PLAN["limbs"]:
        v = tuple(a - b for a, b in zip(limb["root"], pivot))
        if limb["girdle"] == "BODY":
            v = _yawed(_pitched(v, -body[0]), body[2])     # BODY rot X + lifts the rear
        else:
            v = _yawed(_pitched(v, thorax[0]), thorax[2])
        at = tuple(a + b - c for a, b, c in zip(v, pivot, cog))
        at = _pitched(at, -lean)                             # a forward lean lowers what lies ahead
        out.append(_yawed((at[0] + cog[0], at[1] + cog[1], at[2] + cog[2]), yaw))
    return out


def _foot_at(rest: tuple[float, float], foot) -> tuple[float, float]:
    """A planned foot's spot in rig space (x, y)."""
    return _plane((rest[0] + foot.right, rest[1] + foot.forward))


def limb_needs(planned: list, lean: float = 0.0, thorax: tuple = (0.0, 0.0, 0.0), body: tuple = (0.0, 0.0, 0.0),
               yaw: float = 0.0) -> list[float | None]:
    """Per leg, how far the body must be below the rig's rest height so the leg reaches its foot without
    stretching (negative: the leg has slack; None: the foot is out of the leg's reach at any height)."""
    needs = []
    roots = limb_roots(lean, thorax, body, yaw)
    for limb, rest, ankle, root, foot in zip(PLAN["limbs"], FOOT_REST, _ANKLE_UP, roots, planned):
        at = _foot_at(rest, foot)
        across = math.hypot(at[0] - root[0], at[1] - root[1])
        limit = limb["length"] * MAX_STRETCH
        needs.append(None if across >= limit else root[2] - ankle - foot.up - math.sqrt(limit ** 2 - across ** 2))
    return needs


def carried(planned: list, drop: float, lean: float = 0.0, thorax: tuple = (0.0, 0.0, 0.0),
            body: tuple = (0.0, 0.0, 0.0), yaw: float = 0.0) -> list:
    """The feet with every foot in the air that its leg cannot reach pulled toward its root until the leg
    reaches it (a trailing leg is carried along by the body; a planted foot is never moved). `drop`: how far
    the body is below the rig's rest height."""
    out = []
    roots = limb_roots(lean, thorax, body, yaw)
    for limb, rest, ankle, root, foot in zip(PLAN["limbs"], FOOT_REST, _ANKLE_UP, roots, planned):
        at = _foot_at(rest, foot)
        off = (at[0] - root[0], at[1] - root[1], ankle + foot.up - (root[2] - drop))
        length = math.sqrt(sum(v * v for v in off))
        limit = limb["length"] * MAX_STRETCH * AIR_STRETCH
        if foot.planted or length <= limit:
            out.append(foot)
            continue
        k = limit / length
        x, y, z = root[0] + off[0] * k, root[1] + off[1] * k, root[2] - drop + off[2] * k
        out.append(dataclasses.replace(foot, right=-x - rest[0], forward=-y - rest[1], up=max(z - ankle, AIR_MIN_UP)))
    return out
