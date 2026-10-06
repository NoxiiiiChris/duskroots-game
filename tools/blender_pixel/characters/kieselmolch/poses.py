"""Kiesel-Molch pose parts (pure Python): the compact body pose of the keyed clips, the tail's wave, the body
turned on the spot, the foot controls of a planned motion (creature_gait.py) and how far the body has to come
down so every leg reaches its foot.

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Bone axes (creature_rig.py aligns rolls; measured on the built rig):
- COG stands on the ground (local Y = up, Z = forward, X = +X world = the model's left): loc Y lifts/lowers the
  body, rot X + leans forward, rot Y + turns to its left, rot Z + banks to its right, scale squashes.
- CHEST / NECK point forward (local Z = up): rot X + lifts the front, rot Z + turns it to the left. HEAD points
  down to the snout (a steep bone, local Z forward): rot X pitches it. HIPS points back: rot X + lifts the rump,
  rot Z + swings the rump to its right (the hips turn to the left, like CHEST rot Z +).
- TAIL.1-3 point back: rot X + lifts the tip, rot Z + swings it to -X (the model's right).
- IK_{FRONT,HIND}.{L,R} own the feet (local X = the model's right, Y = forward, Z = up): loc (right, forward,
  up), rot Z + turns the foot to the left. POLE_* (local X = left, Y = up, Z = forward).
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
LIMBS = tuple(limb["name"] for limb in PLAN["limbs"])               # FL, FR, HL, HR (rig_setup.legs order)
CONTROLS = tuple(leg["ik"] for leg in CHAR["rig_setup"]["legs"])
POLES = tuple(leg["pole"] for leg in CHAR["rig_setup"]["legs"])
FEET = dict(zip(LIMBS, CONTROLS, strict=True))
TAIL_BONES = tuple(f"TAIL.{i + 1}" for i in range(len(PLAN["tail"])))
MAX_STRETCH = 0.985         # a leg is never longer than this share of its stretched length (the joints stay soft)
AIR_STRETCH = 0.99          # ... a leg carrying its foot through the air a little less (inside MAX_STRETCH)
AIR_MIN_UP = 0.01           # m a carried foot stays above its rest height (it is in the air, never a footfall)
# Airborne (the hop turn): the feet tucked under the body, lifted relative to the ground.
TUCK = {"FL": (0.04, -0.03, 0.06), "FR": (0.04, -0.03, 0.06), "HL": (0.04, 0.03, 0.06), "HR": (0.04, 0.03, 0.06)}


def _plane(point) -> tuple[float, float]:
    """A rig point (+X = left, -Y = forward) on the planner's ground plane (right, forward), or back: the
    mapping is its own inverse."""
    return (-point[0], -point[1])


FOOT_REST = tuple(_plane(limb["paw"]) for limb in PLAN["limbs"])   # the feet's rest spots, about the ground centre
_POLE_REST = tuple(_plane(limb["pole"]) for limb in PLAN["limbs"])
_COG_REST = _plane(PLAN["cog"])
_ANKLE_UP = tuple(limb["paw"][2] for limb in PLAN["limbs"])


def squash(k: float) -> tuple[float, float, float]:
    """Volume-keeping squash (k < 1) / stretch (k > 1) of the height (creature_actions.squash, which needs
    Blender; this module stays pure)."""
    w = 1.0 / math.sqrt(k)
    return (w, k, w)


def foot_offsets(offsets: dict[str, tuple]) -> dict:
    """{"FL": (forward, up) or (inward, forward, up)}; inward is toward the body middle. The IK controls
    point forward (-Y) with Z up, so their local +X is world -X: inward is local +X on the .L (+X) side."""
    pose = {}
    for key, value in offsets.items():
        inward, fwd, up = value if len(value) == 3 else (0.0, *value)
        sign = 1.0 if key.endswith("L") else -1.0
        pose[FEET[key]] = {"loc": (inward * sign, fwd, up)}
    return pose


def tail_bends(*rz: float, lift: tuple = ()) -> dict:
    """TAIL.1-3 sideways swings (deg, + = to -X) and lifts (deg)."""
    return {name: {"rot": (lift[i] if i < len(lift) else 0.0, 0, rz[i] if i < len(rz) else 0.0)}
            for i, name in enumerate(TAIL_BONES)}


def p(drop: float = 0.0, lean: float = 0.0, k: float = 1.0, roll: float = 0.0, chest: tuple = (0, 0, 0),
      hips: tuple = (0, 0, 0), neck: tuple = (0, 0, 0), head: tuple = (0, 0, 0), tail: tuple = (),
      tail_lift: tuple = (), feet: dict | None = None) -> dict:
    """Compact Kiesel-Molch pose: drop = COG down (m), lean = forward lean (deg), k = height squash,
    roll = COG bank (deg), chest / hips / neck / head = rot (x pitch, y, z turn) deg, tail = TAIL.1-3
    sideways swings (deg, + = to -X), tail_lift = TAIL.1-3 lifts (deg), feet = foot_offsets() offsets."""
    pose = {"COG": {"loc": (0, -drop, 0), "rot": (lean, 0, roll), "scale": squash(k)}}
    for bone, rot in (("CHEST", chest), ("HIPS", hips), ("NECK", neck), ("HEAD", head)):
        if any(rot):
            pose[bone] = {"rot": rot}
    if tail or tail_lift:
        pose.update(tail_bends(*tail, lift=tail_lift))
    if feet:
        pose.update(foot_offsets(feet))
    return pose


def tail_wave(phase: float, side: float = 0.0, pitch: float = 0.0, cycles: float = 1.0, pitch_cycles: float = 2.0,
              lag: float = 0.5, root: float = 0.4) -> dict:
    """The tail as a chain that follows the body: a wave runs from the root to the tip, each bone a little
    later than the one before (`lag` cycles from root to tip) and swinging further (`root` = the root's share
    of the tip's swing). side / pitch = the bend of a bone of a third of the tail (deg; longer or shorter
    bones bend in proportion), swinging `cycles` / `pitch_cycles` times per cycle of `phase`."""
    lengths = PLAN["tail"]
    total = sum(lengths)
    out, before = {}, 0.0
    for name, length in zip(TAIL_BONES, lengths):
        s = (before + length / 2.0) / total
        before += length
        share = length / total * len(lengths)
        gain = root + (1.0 - root) * s
        out[name] = {"rot": (pitch * gain * share * math.sin(2.0 * math.pi * (pitch_cycles * phase - lag * s)), 0.0,
                             side * gain * share * math.sin(2.0 * math.pi * (cycles * phase - lag * s)))}
    return out


def waved(pose: dict, wave: dict) -> dict:
    """The pose with a tail wave added to its tail bends. A new dict (the bones it does not touch are shared:
    never write into a pose's bone)."""
    out = dict(pose)
    for bone, ch in wave.items():
        was = out.get(bone, {}).get("rot", (0.0, 0.0, 0.0))
        out[bone] = {**out.get(bone, {}), "rot": tuple(a + b for a, b in zip(was, ch["rot"]))}
    return out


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
    """The foot controls of a planned motion (creature_gait.Foot per limb, in LIMBS order)."""
    return {control: {"loc": (foot.right, foot.forward, foot.up), "rot": (0.0, 0.0, foot.yaw)}
            for control, foot in zip(CONTROLS, planned)}


def _pitched(v: tuple[float, float, float], deg: float) -> tuple[float, float, float]:
    """A point (x, y, z about a pivot) pitched about the side axis: + raises what lies ahead (-Y)."""
    a = math.radians(deg)
    return (v[0], v[1] * math.cos(a) + v[2] * math.sin(a), v[2] * math.cos(a) - v[1] * math.sin(a))


def _yawed(v: tuple[float, float, float], deg: float) -> tuple[float, float, float]:
    """A point turned to the left about the up axis."""
    a = math.radians(deg)
    return (v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a), v[2])


def limb_roots(lean: float = 0.0, chest: tuple = (0.0, 0.0, 0.0), hips: tuple = (0.0, 0.0, 0.0),
               yaw: float = 0.0) -> list[tuple]:
    """Where each leg hangs on the body (shoulder or hip; rig space x, y, z) for a body pose: CHEST and HIPS
    (rot x, y, z) pitched and turned about their shared pivot (a newt's girdles swing with its legs), the COG
    leaning about its foot, the whole turned about the ground centre. Without the COG's drop."""
    pivot, cog = PLAN["pivot"], PLAN["cog"]
    out = []
    for limb in PLAN["limbs"]:
        v = tuple(a - b for a, b in zip(limb["root"], pivot))
        if limb["girdle"] == "HIPS":
            v = _yawed(_pitched(v, -hips[0]), hips[2])     # HIPS rot X + lifts the rump
        else:
            v = _yawed(_pitched(v, chest[0]), chest[2])
        at = tuple(a + b - c for a, b, c in zip(v, pivot, cog))
        at = _pitched(at, -lean)                             # a forward lean lowers what lies ahead
        out.append(_yawed((at[0] + cog[0], at[1] + cog[1], at[2] + cog[2]), yaw))
    return out


def limb_needs(planned: list, lean: float = 0.0, chest: tuple = (0.0, 0.0, 0.0), hips: tuple = (0.0, 0.0, 0.0),
               yaw: float = 0.0) -> list[float | None]:
    """Per leg, how far the body must be below its rest height so the leg reaches its foot without
    stretching (negative: the leg has slack; None: the foot is out of the leg's reach at any height)."""
    needs = []
    roots = limb_roots(lean, chest, hips, yaw)
    for limb, rest, ankle, root, foot in zip(PLAN["limbs"], FOOT_REST, _ANKLE_UP, roots, planned):
        at = _plane((rest[0] + foot.right, rest[1] + foot.forward))
        across = math.hypot(at[0] - root[0], at[1] - root[1])
        limit = limb["length"] * MAX_STRETCH
        needs.append(None if across >= limit else root[2] - ankle - foot.up - math.sqrt(limit ** 2 - across ** 2))
    return needs


def carried(planned: list, drop: float, lean: float = 0.0, chest: tuple = (0.0, 0.0, 0.0),
            hips: tuple = (0.0, 0.0, 0.0), yaw: float = 0.0) -> list:
    """The feet with every foot in the air that its leg cannot reach pulled toward its shoulder or hip until
    the leg reaches it (a trailing leg is carried along by the body; a planted foot is never moved). `drop`:
    how far the body is below its rest height."""
    out = []
    roots = limb_roots(lean, chest, hips, yaw)
    for limb, rest, ankle, root, foot in zip(PLAN["limbs"], FOOT_REST, _ANKLE_UP, roots, planned):
        at = _plane((rest[0] + foot.right, rest[1] + foot.forward))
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
