"""Gaiathyr pose parts (pure Python): body, head, the four limbs on their ground controls, arms swung free,
the body turned on the spot and the limbs of a planned motion (creature_gait.py).

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z) m}}. Bone axes, measured on the rig
(creature_rig.py aligns the rolls; +X = his left, -Y = the facing):
- Body (control at the ground centre): loc X to his left, Y up, Z forward; rot Y + turns him to his left.
- Pelvis, Lower_Spine, Upper_Spine point up and forward: rot X + bends forward (- rears up), rot Y + turns
  to his left, rot Z + leans to his right. Rearing pivots at the pelvis, which stands over the feet.
- Broad_Head points forward: rot X + lifts the face, rot Z + turns it to his left, rot Y + tilts it to his
  right. Jaw: rot X - opens it.
- Clavicle_L/R point outward: rot X + shrugs; rot Z brings the shoulder forward with - on _L and + on _R.
- Shoulder_L/R (upper arm) hang down: rot X + swings the arm forward and up, rot Z raises it outward with
  + on _L and - on _R, rot Y turns the forearm's bend inward with + on _L and - on _R. Elbow_L/R (forearm):
  rot X + bends it forward.
- Root_Fist_L/R, Root_Foot_L/R (the limbs' ground controls): loc X to his right, Y forward, Z up; rot X +
  lifts the knuckles / toes, rot Z + turns the limb to his left.
- Elbow_Pole_L/R, Knee_Pole_L/R: loc X to his left, Y up, Z forward.

All four limbs are on IK: a fist or foot stays on its control while the body moves. An arm swung free of the
ground is authored as joint angles (arm()); creature_limbs.py turns that into the control's place when the
clip is keyed, so the fist follows the body like a hanging arm.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE.parents[1]) not in sys.path:
    sys.path.insert(0, str(HERE.parents[1]))
import creature_gait as cg  # noqa: E402
from clip_motion import FK_KEY, merge, per_side  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())
_MEASURED = CHAR["rig_setup"]["measured"]
SIDES = ("L", "R")
LIMBS = tuple(leg["ik"] for leg in CHAR["rig_setup"]["legs"])       # fist L, fist R, foot L, foot R
POLES = tuple(leg["pole"] for leg in CHAR["rig_setup"]["legs"])
FISTS, FEET = LIMBS[:2], LIMBS[2:]
SPINE_SHARE = (0.4, 0.6)        # how a spine bend spreads over Lower_Spine and Upper_Spine
STANCE_DROP = 0.1               # the stance crouches this much below the rig's rest (m): slack for the limbs
PELVIS_SHARE = 0.7              # the pelvis' share of a rearing trunk (the rest bends the spine)
CURL_SHARE = 0.4                # and of a trunk curled forward: that comes mostly from the spine
STEP_LIFT = 0.12                # a fist or foot stepping to a new spot rises this high (m)
REST_SPOT = (0.0, 0.0, 0.0)     # fists() / feet() offsets of a limb on its rest spot


def _plan(point: list[float]) -> tuple[float, float]:
    """A rig point (+X = left, -Y = forward) on the planner's ground plane (right, forward)."""
    return (-point[0], -point[1])


LIMB_REST = tuple(_plan(_MEASURED["limb_rest"][name]) for name in LIMBS)
LIMB_AT = {name: tuple(_MEASURED["limb_rest"][name]) for name in LIMBS}   # (x, y, z) of each control at rest
POLE_REST = tuple(_plan(_MEASURED["pole_rest"][name]) for name in POLES)


def body(rise: float = 0.0, sway: float = 0.0, ahead: float = 0.0, yaw: float = 0.0, pelvis: tuple = (0, 0, 0),
         spine: tuple = (0, 0, 0), head: tuple = (0, 0, 0), jaw: float = 0.0) -> dict:
    """rise / sway / ahead = the whole body up / to his left / forward (m, on top of the stance's crouch);
    yaw = turned to his left; pelvis = (bend forward, turn left, lean right); spine = the same spread over the
    two spine bones; head = (nod down, turn left, tilt right); jaw = opened (degrees)."""
    return {"Body": {"loc": (sway, rise - STANCE_DROP, ahead), "rot": (0, yaw, 0)},
            "Pelvis": {"rot": pelvis},
            "Lower_Spine": {"rot": tuple(a * SPINE_SHARE[0] for a in spine)},
            "Upper_Spine": {"rot": tuple(a * SPINE_SHARE[1] for a in spine)},
            "Broad_Head": {"rot": (-head[0], head[2], head[1])},
            "Jaw": {"rot": (-jaw, 0, 0)}}


def shoulders(shrug: float = 0.0, fwd: float = 0.0, shrug_l: float = 0.0, shrug_r: float = 0.0,
              fwd_l: float = 0.0, fwd_r: float = 0.0) -> dict:
    """The clavicles: shrugged up and brought forward (degrees), both alike and / or one side more."""
    return {"Clavicle_L": {"rot": (shrug + shrug_l, 0, -(fwd + fwd_l))},
            "Clavicle_R": {"rot": (shrug + shrug_r, 0, fwd + fwd_r)}}


def _limb(offsets: tuple) -> dict:
    right, fwd, up, yaw, pitch = (*offsets, 0.0, 0.0, 0.0, 0.0, 0.0)[:5]
    return {"loc": (right, fwd, up), "rot": (pitch, 0, yaw)}


def fists(l: tuple = (), r: tuple = ()) -> dict:
    """The fists on their ground controls: (to his right, forward, up m[, turned left deg[, knuckles up deg]])
    from the rest spot."""
    return {FISTS[0]: _limb(l), FISTS[1]: _limb(r)}


def held(name: str, at: tuple, yaw: float = 0.0, pitch: float = 0.0) -> tuple:
    """fists() / feet() offsets that put a limb's control at the point `at` (x, y, z in the effects' space:
    +X his left, -Y forward), e.g. a fist on something it carries."""
    x, y, z = LIMB_AT[name]
    return (x - at[0], y - at[1], at[2] - z, yaw, pitch)


def feet(l: tuple = (), r: tuple = ()) -> dict:
    """The feet on their ground controls, like fists()."""
    return {FEET[0]: _limb(l), FEET[1]: _limb(r)}


def arm(side: str, swing: float = 0.0, raise_: float = 0.0, twist: float = 0.0, elbow: float = 0.0,
        fist: tuple = (0, 0, 0), pin: float = 0.0, at: tuple = ()) -> dict:
    """One arm swung free: swing = forward and up, raise_ = outward, twist = the upper arm turned so the
    forearm bends inward across the body, elbow = the forearm bent forward (degrees from the rest pose),
    fist = the fist's own turn against the forearm. pin 0..1 pulls the fist toward its ground control at `at`
    (fists() offsets; 1 = planted there), so an arm leaves the ground and lands on it without a jump."""
    out = 1.0 if side == "L" else -1.0
    return {FK_KEY: {FISTS[SIDES.index(side)]: {
        "angles": {f"Shoulder_{side}": (swing, twist * out, raise_ * out), f"Elbow_{side}": (elbow, 0, 0)},
        "end": fist, "pin": pin, "at": _limb(at)}}}


def trunk(pitch: float, share: float = PELVIS_SHARE, **kw: float | tuple) -> dict:
    """body() with the trunk pitched as a whole (- rears up, + curls forward), `share` of it in the pelvis and
    the rest in the spine; a spine turn or lean may be added with spine=(0, turn, lean)."""
    spine = kw.pop("spine", (0, 0, 0))
    return body(pelvis=(pitch * share, 0, 0), spine=(pitch * (1.0 - share), spine[1], spine[2]), **kw)


def swung(side: str, pitch: float, angle: float, **kw: float | tuple) -> dict:
    """An arm swung free under a trunk pitched by `pitch` (trunk()), given by its angle in the world: 0 =
    hanging straight down, 90 = pointing ahead, 180 = straight up. A reared trunk carries the arms with it;
    this takes the trunk's pitch off again. Further arm() values pass through."""
    return arm(side, swing=angle + pitch, **kw)


def arms(**kw: float | tuple) -> dict:
    """Both arms swung free alike; a key ending in _l / _r only applies to that side (e.g. swing_l=40)."""
    pose: dict = {FK_KEY: {}}
    for side in SIDES:
        pose[FK_KEY].update(arm(side, **per_side(kw, side))[FK_KEY])
    return pose


def turned(pose: dict, yaw: float) -> dict:
    """The pose with the whole body turned `yaw` degrees to his left about the ground centre: the Body control
    turns and the four poles go round with it. The limb controls are not touched: a planned motion places
    them. Always a new dict."""
    out = dict(pose)
    if not yaw:
        return out
    control = dict(out.get("Body", {}))
    rot = control.get("rot", (0, 0, 0))
    control["rot"] = (rot[0], rot[1] + yaw, rot[2])
    out["Body"] = control
    for name, rest in zip(POLES, POLE_REST):
        at = cg.rot(rest, yaw)
        out[name] = {"loc": (rest[0] - at[0], 0.0, at[1] - rest[1])}   # pole loc X = his left, Z = forward
    return out


def planned_limbs(limbs: list[cg.Foot], toes: tuple[float, float] = (0.0, 0.0)) -> dict:
    """The limb controls of a planned motion (creature_gait.Foot per limb, in LIMBS order). toes = how far a
    swinging limb tips down as it lifts and up as it reaches (degrees)."""
    out = {}
    for name, limb in zip(LIMBS, limbs):
        pitch = 0.0 if limb.planted else toes[0] * (1.0 - limb.swing) + toes[1] * limb.swing
        out[name] = {"loc": (limb.right, limb.forward, limb.up), "rot": (pitch, 0.0, limb.yaw)}
    return out


def stance() -> dict:
    """The natural knuckle stance every clip stands on (a new dict each time)."""
    return merge(body(), shoulders(), fists(), feet())
