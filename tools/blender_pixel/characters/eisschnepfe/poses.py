"""Eisschnepfe pose parts (pure Python): the stance every clip stands on, the compact body pose of the keyed
clips, the wings with their feather groups, the flight lift, the body turned on the spot, the foot controls
of a planned motion (creature_gait.py) and how far the body has to come down so both legs reach their feet.

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Bone axes (creature_rig.py aligns rolls; measured on the built rig):
- COG stands on the ground (local Y = up, Z = forward, X = +X world = the model's left): loc Y lifts/lowers the
  body, rot X + leans forward (nose down), rot Y + turns to its left, rot Z + banks to its right, scale squashes.
- BODY / NECK / HEAD point forward (local Z = up): rot X + lifts the front, rot Z turns.
- TAIL.1-2 and TAIL_LOW point back: rot X + lifts the tip, rot Z swings it sideways.
- Wings point outward, from the body: WING_UPPER (the shoulder) > WING_ARM (the upper arm) > WING_FORE >
  WING_HAND, on the hand ALULA (the thumb feather) and the crystal feather groups FEATHER_INNER / _MID / _TIP,
  each with its _END segment. rot X + raises a segment on both sides; rot Z sweeps it (wing(): the side sign
  is folded in, + = back; feathers(): + = the groups fan apart).
- IK_LEG.{L,R} own the feet (local X = the model's right, Y = forward, Z = up): loc (right, forward, up); rot X
  tips the foot and its claws (the foot bones hang from the IK control), rot Z + turns it to the left.
  POLE_LEG.* (local X = left, Y = up, Z = forward).

The stance (user 2026-10-08, variant B of the stance test): the GLB's feet stand staggered and its left leg
93 % stretched, so the left foot reached 1.3 cm (game) ahead of its rest spot. Every clip therefore stands
with the feet side by side and a little lower (STANCE_FEET, STANCE_DROP); pose values are offsets from that
stance.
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
LIMBS = tuple(limb["name"] for limb in PLAN["limbs"])               # L, R (rig_setup.legs order)
CONTROLS = tuple(leg["ik"] for leg in CHAR["rig_setup"]["legs"])
POLES = tuple(leg["pole"] for leg in CHAR["rig_setup"]["legs"])
MAX_STRETCH = 0.985         # a leg is never longer than this share of its stretched length (the joints stay soft)
AIR_STRETCH = 0.95          # ... a leg carrying its foot through the air a little less (inside MAX_STRETCH)
FOLD_SLACK = 1.08           # ... and never folded closer than this share over its shortest (plan "fold")
AIR_MIN_UP = 0.01           # m a carried foot stays above its rest height (it is in the air, never a footfall)
STANCE_DROP = 0.03          # m the body stands below the rig's rest height
# m each foot stands off the rig's rest spot: (toward the body middle, forward)
STANCE_FEET = {"L": (0.0, -0.0375), "R": (0.0, 0.0375)}
FOOT_TRAIL = 28.0           # deg a foot's claws hang at the top of its swing
WING_SEGMENTS = ("WING_UPPER", "WING_ARM", "WING_FORE", "WING_HAND")
FEATHER_GROUPS = (("FEATHER_INNER", -1.0), ("FEATHER_MID", 0.0), ("FEATHER_TIP", 1.0))   # its share of the fan
FEATHER_END_FAN = 0.5       # an end segment fans on by this share of its group's fan
ALULA_SHARE = 0.5           # the thumb feather follows the feathers' lift and closes against their fan by this share

# wing shapes several clips share (wing() keywords)
FOLDED = dict(upper=(-70, 65), fore=(-15, 70), hand=(-10, 45), fan=-12, lift=-4, end=-6)
HALF = dict(upper=(-45, 40), fore=(-10, 40), hand=(-5, 25), fan=-4)
LEVEL = dict(upper=(-35, 0), arm=(4, -6), fan=12, lift=6, end=8)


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


def wing(upper: tuple = (0.0, 0.0), arm: tuple = (0.0, 0.0), fore: tuple = (0.0, 0.0), hand: tuple = (0.0, 0.0),
         fan: float = 0.0, lift: float = 0.0, end: float = 0.0, sides: str = "LR") -> dict:
    """One or both wings: (raise deg, sweep back deg) per segment from the shoulder out; fan = the feather
    groups spread apart (deg, - = laid together), lift = the feathers' tips raised against the hand, end =
    their end segments bent on (a feather that lags its wing bends against the stroke)."""
    pose = {}
    for side in sides:
        sign = 1.0 if side == "L" else -1.0
        for seg, (rise, sweep) in zip(WING_SEGMENTS, (upper, arm, fore, hand)):
            if rise or sweep:
                pose[f"{seg}.{side}"] = {"rot": (rise, 0, sweep * -sign)}
        if fan or lift or end:
            for group, share in FEATHER_GROUPS:
                pose[f"{group}.{side}"] = {"rot": (lift, 0, fan * share * -sign)}
                pose[f"{group}_END.{side}"] = {"rot": (end, 0, fan * share * FEATHER_END_FAN * -sign)}
            pose[f"ALULA.{side}"] = {"rot": (lift * ALULA_SHARE, 0, fan * -ALULA_SHARE * -sign)}
    return pose


def foot_offsets(feet: tuple | dict | None = None) -> dict:
    """Both foot controls on the stance, moved by (forward, up[, tip deg]) for both or {"L": ..., "R": ...}
    for each; tip + points the claws down."""
    if feet is None:
        feet = {}
    elif not isinstance(feet, dict):
        feet = {limb: feet for limb in LIMBS}
    pose = {}
    for limb, control, stance in zip(LIMBS, CONTROLS, _STANCE_LOC):
        fwd, up, *tip = feet.get(limb, (0.0, 0.0))
        pose[control] = {"loc": (stance[0], stance[1] + fwd, up)}
        if tip and tip[0]:
            pose[control]["rot"] = (tip[0], 0, 0)
    return pose


TUCKED_FEET = (-0.08, 0.16)     # the feet drawn up under the body in flight
TUCKED_TAIL = 35.0              # ... and the lower tail lifted


def p(drop: float = 0.0, lean: float = 0.0, k: float = 1.0, body: tuple = (0, 0, 0), neck: tuple = (0, 0, 0),
      head: tuple = (0, 0, 0), wings: dict | None = None, wing_l: dict | None = None, wing_r: dict | None = None,
      tail: tuple = (0.0, 0.0), tail_low: float = 0.0, feet: tuple | dict | None = None, tucked: bool = False,
      roll: float = 0.0) -> dict:
    """Compact Eisschnepfe pose on the stance: drop = crouch (m), lean = COG forward lean (deg, + = nose
    down), roll = COG bank (deg, + = to its right), k = height squash, body / neck / head = rot (x pitch, y, z
    turn) deg, wings = wing() keywords for both wings (wing_l / wing_r: one wing's own), tail = (TAIL.1-2 lift,
    sideways) deg, tail_low = lower tail lift (deg), feet = foot_offsets() offsets, tucked = legs and lower
    tail folded for flight. A new dict each call."""
    pose = {"COG": {"loc": (0, -(STANCE_DROP + drop), 0), "rot": (lean, 0, roll), "scale": squash(k)}}
    for bone, rot in (("BODY", body), ("NECK", neck), ("HEAD", head)):
        if any(rot):
            pose[bone] = {"rot": tuple(rot)}
    if wings:
        pose.update(wing(**wings))
    for side, own in (("L", wing_l), ("R", wing_r)):
        if own:
            pose.update(wing(**own, sides=side))
    if any(tail):
        pose["TAIL.1"] = {"rot": (tail[0], 0, tail[1])}
        pose["TAIL.2"] = {"rot": (tail[0] * 0.6, 0, tail[1])}
    if tucked and not tail_low:
        tail_low = TUCKED_TAIL
    if tail_low:
        pose["TAIL_LOW"] = {"rot": (tail_low, 0, 0)}
    pose.update(foot_offsets(TUCKED_FEET if tucked and feet is None else feet))
    return pose


def lifted(pose: dict, lift: float) -> dict:
    """The pose held `lift` m above the ground anchor (a flight clip: the game subtracts the lift again through
    height_px and adds its own altitude), the feet flying with the body. Added after the pose style, so the
    lift stays exactly what height_px compensates. With the stance's drop taken back: a flier does not crouch.
    Call it after turned(): it reads the pose's bank."""
    # a bank rolls the COG about its foot on the ground: carried back so the bird rolls about its own middle,
    # and the feet (which hang on the root, not on the body) are carried round with it. The knee poles stay
    # where they stand on the ground as in every flight clip since v1 (they only aim the knees ahead); in a
    # bank they swing by the same roll from there, so the knees keep pointing along the body
    deg = pose.get("COG", {}).get("rot", (0, 0, 0))[2]
    roll = math.radians(deg)
    arm = PLAN["pivot"][2] + lift
    rise = lift + STANCE_DROP
    out = dict(pose)
    add = {"COG": {"loc": (arm * math.sin(roll), rise + arm * (1.0 - math.cos(roll)), 0)}}

    def swung(x: float, z: float) -> tuple[float, float]:
        """How a point (rig x, height) moves when the bird rolls about its middle (+ banks to its right)."""
        dx, dz = x - PLAN["cog"][0], z - arm
        return (dx * math.cos(roll) - dz * math.sin(roll) - dx, dx * math.sin(roll) + dz * math.cos(roll) - dz)

    for limb, control, pole in zip(PLAN["limbs"], CONTROLS, POLES):
        loc = pose.get(control, {}).get("loc", (0.0, 0.0, 0.0))
        mx, mz = swung(limb["paw"][0] - loc[0], limb["paw"][2] + loc[2] + rise)
        add[control] = {"loc": (-mx, 0, rise + mz)}
        if deg:
            tip, _, turn = pose.get(control, {}).get("rot", (0.0, 0.0, 0.0))
            out[control] = {**pose.get(control, {}), "rot": (tip, deg, turn)}
            px, pz = swung(limb["pole"][0], limb["pole"][2])
            add[pole] = {"loc": (px, pz, 0)}
    return {**out, "_add": add}


def turned(pose: dict, yaw: float, feet: bool = False) -> dict:
    """The pose with the whole body turned `yaw` degrees to its left about the ground centre (the sprite's
    pivot: the game turns the figure about it): the COG turns and is carried round the centre, the IK poles
    go round with it. The foot controls are not touched (a planned motion places them) unless `feet` is set:
    then they go round with the body (a flier's feet hang under it). A new dict (the bones it does not touch
    are shared: never write into a pose's bone)."""
    out = dict(pose)
    if not yaw:
        return out
    cog = dict(out.get("COG", {}))
    lean, _, roll = cog.get("rot", (0, 0, 0))
    drop = cog.get("loc", (0, 0, 0))[1]
    at = cg.rot(_COG_REST, yaw)
    moved = _plane((at[0] - _COG_REST[0], at[1] - _COG_REST[1]))
    cog["rot"] = (lean, yaw, roll)         # XYZ Euler: the lean about its own side axis, then the yaw about up
    cog["loc"] = (moved[0], drop, -moved[1])
    out["COG"] = cog
    for name, rest in zip(POLES, _POLE_REST):
        at = cg.rot(rest, yaw)
        moved = _plane((at[0] - rest[0], at[1] - rest[1]))
        out[name] = {"loc": (moved[0], 0.0, -moved[1])}
    if feet:
        for control, rest in zip(CONTROLS, (_plane(limb["paw"]) for limb in PLAN["limbs"])):
            loc = out.get(control, {}).get("loc", (0.0, 0.0, 0.0))
            tip = out.get(control, {}).get("rot", (0.0, 0.0, 0.0))[0]
            at = cg.rot((rest[0] + loc[0], rest[1] + loc[1]), yaw)
            out[control] = {"loc": (at[0] - rest[0], at[1] - rest[1], loc[2]), "rot": (tip, 0.0, yaw)}
    return out


def planned_feet(planned: list) -> dict:
    """The foot controls of a planned motion (creature_gait.Foot per limb, in LIMBS order; its offsets are
    from the stance spots); the claws hang while the foot is in the air."""
    pose = {}
    for control, stance, foot in zip(CONTROLS, _STANCE_LOC, planned):
        hang = 0.0 if foot.planted else FOOT_TRAIL * math.sin(math.pi * foot.swing)
        pose[control] = {"loc": (stance[0] + foot.right, stance[1] + foot.forward, foot.up),
                         "rot": (hang, 0.0, foot.yaw)}
    return pose


def _pitched(v: tuple[float, float, float], deg: float) -> tuple[float, float, float]:
    """A point (x, y, z about a pivot) pitched about the side axis: + raises what lies ahead (-Y)."""
    a = math.radians(deg)
    return (v[0], v[1] * math.cos(a) + v[2] * math.sin(a), v[2] * math.cos(a) - v[1] * math.sin(a))


def _yawed(v: tuple[float, float, float], deg: float) -> tuple[float, float, float]:
    """A point turned to the left about the up axis."""
    a = math.radians(deg)
    return (v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a), v[2])


def limb_roots(lean: float = 0.0, body: tuple = (0.0, 0.0, 0.0), yaw: float = 0.0) -> list[tuple]:
    """Where each leg hangs on the body (rig space x, y, z) for a body pose: BODY (rot x, y, z) pitched and
    turned about its head, the COG leaning about its foot, the whole turned about the ground centre. Without
    the COG's drop."""
    pivot, cog = PLAN["pivot"], PLAN["cog"]
    out = []
    for limb in PLAN["limbs"]:
        v = tuple(a - b for a, b in zip(limb["root"], pivot))
        v = _yawed(_pitched(v, body[0]), body[2])          # BODY rot X + lifts the front
        at = tuple(a + b - c for a, b, c in zip(v, pivot, cog))
        at = _pitched(at, -lean)                             # a forward lean lowers what lies ahead
        out.append(_yawed((at[0] + cog[0], at[1] + cog[1], at[2] + cog[2]), yaw))
    return out


def _foot_at(rest: tuple[float, float], foot) -> tuple[float, float]:
    """A planned foot's spot in rig space (x, y)."""
    return _plane((rest[0] + foot.right, rest[1] + foot.forward))


def limb_needs(planned: list, lean: float = 0.0, body: tuple = (0.0, 0.0, 0.0), yaw: float = 0.0) -> list[float | None]:
    """Per leg, how far the body must be below the rig's rest height so the leg reaches its foot without
    stretching (negative: the leg has slack; None: the foot is out of the leg's reach at any height)."""
    needs = []
    roots = limb_roots(lean, body, yaw)
    for limb, rest, ankle, root, foot in zip(PLAN["limbs"], FOOT_REST, _ANKLE_UP, roots, planned):
        at = _foot_at(rest, foot)
        across = math.hypot(at[0] - root[0], at[1] - root[1])
        limit = limb["length"] * MAX_STRETCH
        needs.append(None if across >= limit else root[2] - ankle - foot.up - math.sqrt(limit ** 2 - across ** 2))
    return needs


def carried(planned: list, drop: float, lean: float = 0.0, body: tuple = (0.0, 0.0, 0.0), yaw: float = 0.0) -> list:
    """The feet with every foot in the air that its leg cannot reach pulled toward its root until the leg
    reaches it, or let down where it was drawn up closer than the leg folds (a bird's feet hang under it
    through a hop; a planted foot is never moved). `drop`: how far
    the body is below the rig's rest height (negative: above it)."""
    out = []
    roots = limb_roots(lean, body, yaw)
    for limb, rest, ankle, root, foot in zip(PLAN["limbs"], FOOT_REST, _ANKLE_UP, roots, planned):
        at = _foot_at(rest, foot)
        off = (at[0] - root[0], at[1] - root[1], ankle + foot.up - (root[2] - drop))
        length = math.sqrt(sum(v * v for v in off))
        limit = limb["length"] * MAX_STRETCH * AIR_STRETCH
        fold = limb["fold"] * FOLD_SLACK
        if not foot.planted and length < fold and math.hypot(off[0], off[1]) < fold:
            # drawn up closer than the leg folds (its thigh is short): the foot hangs that much lower
            z = root[2] - drop - math.sqrt(fold ** 2 - off[0] ** 2 - off[1] ** 2)
            out.append(dataclasses.replace(foot, up=max(z - ankle, AIR_MIN_UP)))
            continue
        if foot.planted or length <= limit:
            out.append(foot)
            continue
        k = limit / length
        x, y, z = root[0] + off[0] * k, root[1] + off[1] * k, root[2] - drop + off[2] * k
        out.append(dataclasses.replace(foot, right=-x - rest[0], forward=-y - rest[1], up=max(z - ankle, AIR_MIN_UP)))
    return out
