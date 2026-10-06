"""Fadenfuchs pose parts (pure Python): the compact body pose of the keyed clips, the tail's wave, the body
turned on the spot, the paw controls of a planned motion (creature_gait.py) and how far the body has to come
down so every leg reaches its paw.

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Bone axes (build_master aligns rolls):
- COG stands on the ground (local Y = up, Z = forward, X = +X world = the model's left): loc Y lifts/lowers the
  body, rot X + leans forward, rot Y + turns to its left, scale (width, height, depth) squashes about the ground.
- Flat bones (local Z = up): HIPS points back (rot X + lifts the rump, rot Z + swings the rump to its right),
  SPINE points forward (rot X + lifts the chest, rot Z + turns the chest to its left), NECK/HEAD point
  forward-up (rot X + lifts the nose, rot Z turns).
- Steep bones (local Z = forward): TAIL.* (rot X + bends toward the head, rot Z + swings the tip to its right),
  EAR.* (rot X + tips forward), leg bones.
- IK_FRONT.* / IK_HIND.* own the paws (local X = the model's right, Y = forward, Z = up): loc (right, forward,
  up), rot Z + turns the paw to the left. POLE_* (local X = left, Y = up, Z = forward).
Keep head + body pitch small (Moosling lesson: the face must stay visible at the 25 deg camera).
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

PLAN = CHAR["rig_setup"]["plan"]
LIMBS = tuple(limb["name"] for limb in PLAN["limbs"])               # HL, FL, HR, FR (rig_setup.legs order)
CONTROLS = tuple(leg["ik"] for leg in CHAR["rig_setup"]["legs"])
POLES = tuple(leg["pole"] for leg in CHAR["rig_setup"]["legs"])
PAWS = {"FL": "IK_FRONT.L", "FR": "IK_FRONT.R", "HL": "IK_HIND.L", "HR": "IK_HIND.R"}
HIND = tuple(name.startswith("H") for name in LIMBS)
TAIL_BONES = tuple(f"TAIL.{i + 1}" for i in range(len(PLAN["tail"])))
TAIL_KEYED = 5              # the keyed clips bend the tail bone by bone (tail_bends())
TAIL_BACK_REACH = 0.5       # the share of the tail from its root over which it is laid back
GLIDE_SHARE = 0.5           # a shoulder glides this share of its paw's way ahead of the rest spot
GLIDE_AHEAD = 0.05          # ... at most this far forward (m)
GLIDE_BACK = 0.03           # ... and this far back
MAX_STRETCH = 0.985         # a leg is never longer than this share of its stretched length (the joints stay soft)
# Airborne clips animate in place: tucked paws are lifted relative to the ground.
TUCK = {"FL": (0.02, 0.07), "FR": (0.02, 0.07), "HL": (-0.02, 0.06), "HR": (-0.02, 0.06)}


def _plane(point) -> tuple[float, float]:
    """A rig point (+X = left, -Y = forward) on the planner's ground plane (right, forward), or back: the
    mapping is its own inverse."""
    return (-point[0], -point[1])


PAW_REST = tuple(_plane(limb["paw"]) for limb in PLAN["limbs"])    # the paws' rest spots, about the ground centre
_POLE_REST = tuple(_plane(limb["pole"]) for limb in PLAN["limbs"])
_COG_REST = _plane(PLAN["cog"])
_ANKLE_UP = tuple(limb["paw"][2] for limb in PLAN["limbs"])


def squash(k: float) -> tuple[float, float, float]:
    """Volume-keeping squash (k < 1) / stretch (k > 1) of the height."""
    w = 1.0 / math.sqrt(k)
    return (w, k, w)


def tail_bends(*rx: float, side: float | tuple = 0.0) -> dict:
    """TAIL.1..5 bends (deg, + = toward the head) plus a sideways swing: one value for every bone,
    or a tuple per bone (a large TAIL.1 swing lays the tail on its side; the following bends then
    curl it forward along the ground)."""
    sides = side if isinstance(side, tuple) else (side,) * TAIL_KEYED
    return {f"TAIL.{i + 1}": {"rot": (rx[i] if i < len(rx) else 0.0, 0, sides[i] if i < len(sides) else 0.0)}
            for i in range(TAIL_KEYED)}


def p(k: float = 1.0, drop: float = 0.0, lean: float = 0.0, spine: float = 0.0, hips: float = 0.0,
      head: tuple = (0, 0, 0), ears: tuple = (0.0, 0.0), ear_side: tuple = (0.0, 0.0),
      tail: tuple = (), tail_side: float | tuple = 0.0, paws: dict | None = None) -> dict:
    """Compact Fadenfuchs pose: k = height squash/stretch about the ground (volume kept),
    drop = COG down (m, + = lower), lean = COG forward lean (deg), spine = SPINE pitch (deg, + = chest
    up), hips = HIPS pitch (deg, + = rump up), head = HEAD rot (deg: x + = nose up, z = turn),
    ears = (L, R) forward tip (deg, - = laid back), ear_side = (L, R) sideways (deg),
    tail = TAIL.1.. bends (deg, + = toward the head), tail_side = sideways swing on every tail bone
    or a tuple per bone (deg), paws = {"FL"|"FR"|"HL"|"HR": (forward m, up m)} on the paw IK controls."""
    pose = {"COG": {"scale": squash(k), "loc": (0, -drop, 0), "rot": (lean, 0, 0)}}
    if spine:
        pose["SPINE"] = {"rot": (spine, 0, 0)}
    if hips:
        pose["HIPS"] = {"rot": (hips, 0, 0)}
    if any(head):
        pose["HEAD"] = {"rot": head}
    for i, side in enumerate("LR"):
        if ears[i] or ear_side[i]:
            pose[f"EAR.{side}"] = {"rot": (ears[i], 0, ear_side[i])}
    if tail or tail_side:
        pose.update(tail_bends(*tail, side=tail_side))
    for paw, (fwd, up) in (paws or {}).items():
        pose[PAWS[paw]] = {"loc": (0, fwd, up)}
    return pose


def tail_wave(phase: float, side: float = 0.0, pitch: float = 0.0, back: float = 0.0, cycles: float = 1.0,
              pitch_cycles: float = 2.0, lag: float = 0.6, root: float = 0.35) -> dict:
    """The tail as a chain that follows the body: a wave runs from the root to the tip, each bone a little
    later than the one before (`lag` cycles from root to tip) and swinging further (`root` = the root's share
    of the tip's swing). side / pitch = the bend per bone of the keyed five-bone chain (deg; longer or shorter
    bones bend in proportion), swinging `cycles` / `pitch_cycles` times per gait cycle; back = the whole tail
    laid back (deg, shared by the first bones). Works for any number of tail bones."""
    lengths = PLAN["tail"]
    total = sum(lengths)
    mids = [(sum(lengths[:i]) + length / 2.0) / total for i, length in enumerate(lengths)]
    laid = [max(0.0, 1.0 - s / TAIL_BACK_REACH) for s in mids]     # the root bends most, the tip follows
    out = {}
    for name, length, s, share_back in zip(TAIL_BONES, lengths, mids, laid):
        share = length / total * TAIL_KEYED
        gain = root + (1.0 - root) * s
        rx = -back * share_back / sum(laid)
        rx += pitch * gain * share * math.sin(2.0 * math.pi * (pitch_cycles * phase - lag * s))
        rz = side * gain * share * math.sin(2.0 * math.pi * (cycles * phase - lag * s))
        out[name] = {"rot": (rx, 0.0, rz)}
    return out


def turned(pose: dict, yaw: float) -> dict:
    """The pose with the whole body turned `yaw` degrees to its left about the ground centre (the sprite's
    pivot: the game turns the figure about it): the COG turns and is carried round the centre, the IK poles
    go round with it. The paw controls are not touched: a planned motion places them. Always a new dict."""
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


def shoulder_glide(feet: list) -> list[float]:
    """How far each leg's root glides forward with its paw (m; only the front legs have a gliding shoulder):
    the shoulder goes ahead with a reaching paw and back with a pushing one."""
    return [min(max(GLIDE_SHARE * foot.forward, -GLIDE_BACK), GLIDE_AHEAD) if "glide" in limb else 0.0
            for limb, foot in zip(PLAN["limbs"], feet)]


def planned_paws(feet: list) -> dict:
    """The paw controls of a planned motion (creature_gait.Foot per limb, in LIMBS order) and the shoulders
    gliding with the front paws."""
    out = {control: {"loc": (foot.right, foot.forward, foot.up), "rot": (0.0, 0.0, foot.yaw)}
           for control, foot in zip(CONTROLS, feet)}
    for limb, glide in zip(PLAN["limbs"], shoulder_glide(feet)):
        if "glide" in limb:
            out[limb["root_bone"]] = {"loc": (0.0, 0.0, glide)}
    return out


def _pitched(v: tuple[float, float, float], deg: float, lifts_front: bool) -> tuple[float, float, float]:
    """A point (x, y, z about a pivot) pitched about the side axis: lifts_front raises what lies ahead (-Y)."""
    a = math.radians(deg if lifts_front else -deg)
    return (v[0], v[1] * math.cos(a) + v[2] * math.sin(a), v[2] * math.cos(a) - v[1] * math.sin(a))


def limb_roots(lean: float = 0.0, spine: float = 0.0, hips: float = 0.0, yaw: float = 0.0,
               glide: list[float] | None = None) -> list[tuple]:
    """Where each leg hangs on the body (hip or shoulder; rig space x, y, z) for a body pose: the shoulders
    glided, SPINE and HIPS pitched about their shared pivot, the COG leaning about its foot, the whole turned
    about the ground centre. Without the COG's drop."""
    pivot, cog = PLAN["pivot"], PLAN["cog"]
    out = []
    for limb, hind, slid in zip(PLAN["limbs"], HIND, glide or [0.0] * len(LIMBS)):
        v = tuple(a + slid * g - b for a, g, b in zip(limb["root"], limb.get("glide", (0.0, 0.0, 0.0)), pivot))
        v = _pitched(v, hips, False) if hind else _pitched(v, spine, True)
        at = tuple(a + b - c for a, b, c in zip(v, pivot, cog))
        at = _pitched(at, -lean, True)                          # a forward lean lowers what lies ahead
        x, y = at[0] + cog[0], at[1] + cog[1]
        a = math.radians(yaw)
        out.append((x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a), at[2] + cog[2]))
    return out


def body_drop(feet: list, lean: float = 0.0, spine: float = 0.0, hips: float = 0.0, yaw: float = 0.0
              ) -> float | None:
    """How far the body must be below its rest height so every leg reaches its paw without stretching (the
    front legs stand almost stretched at rest: a paw ahead or behind pulls the body down, which is the
    gait's bob). Negative: the legs have slack. None: a paw is out of a leg's reach."""
    need = -math.inf
    roots = limb_roots(lean, spine, hips, yaw, shoulder_glide(feet))
    for limb, rest, ankle, root, foot in zip(PLAN["limbs"], PAW_REST, _ANKLE_UP, roots, feet):
        paw = _plane((rest[0] + foot.right, rest[1] + foot.forward))
        across = math.hypot(paw[0] - root[0], paw[1] - root[1])
        limit = limb["length"] * MAX_STRETCH
        if across >= limit:
            return None
        need = max(need, root[2] - ankle - foot.up - math.sqrt(limit ** 2 - across ** 2))
    return need
