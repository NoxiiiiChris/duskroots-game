"""Slime key poses (pure Python: read by actions.py inside Blender and by gaits.py outside it).

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Keep BODY + TOP lean below ~30 deg combined (x1.6 at "stark"): more folds the cap
over the front into a pinched knob.
Bone axes (build_master aligns rolls): COG/BASE/BODY/TOP/CAP point up, local Y = up,
local Z = forward (South at facing S), local X = right; rot X + leans forward,
rot Z + tips toward -X, rot Y turns about the upright. Scale (x, y, z) = (width, height, depth).
LOBE.* and SKIRT.* point outward horizontally (local Y = outward, local Z = up); loc Y pushes out.
"""
from __future__ import annotations

import math


def squash(k: float) -> tuple[float, float, float]:
    """Volume-keeping squash (k < 1) / stretch (k > 1) of the height."""
    w = 1.0 / math.sqrt(k)
    return (w, k, w)


def p(k: float = 1.0, lean: float = 0.0, top: float | None = None, spread: float = 0.0, front: float = 0.0,
      fixed_scale: tuple | None = None, top_k: float = 1.0, yaw: float = 0.0, twist: float = 0.0,
      cap: float = 0.0, cap_side: float = 0.0, foot: float = 0.0, back: float = 0.0, side: float = 0.0,
      cap_k: float = 1.0) -> dict:
    """Compact slime pose: k = height squash/stretch about the ground (volume kept), lean = forward
    lean in degrees (BODY, TOP follows with `top`), spread = side lobes out (m), front = front lobe
    out (m, negative pulls back), fixed_scale = explicit COG scale (melt/puddle), top_k = cap squash.
    Since the locomotion rework: yaw = the whole blob turned about the upright (degrees, + to its left),
    twist = the body turned over the standing base, cap / cap_side = the tip swinging after (degrees
    forward / to its left), cap_k = the tip's own squash, foot = the base's rim out all round (m),
    back = the back lobe alone, side = the body leaning to its left (degrees)."""
    pose = {"COG": {"scale": fixed_scale or squash(k)}}
    if yaw:
        pose["COG"]["rot"] = (0.0, yaw, 0.0)
    if lean or twist or side:
        pose["BODY"] = {"rot": (lean, twist, -side)}
        pose["TOP"] = {"rot": (lean if top is None else top, 0.5 * twist, -0.5 * side)}
    if top_k != 1.0:
        pose.setdefault("TOP", {})["scale"] = squash(top_k)
    if cap or cap_side or cap_k != 1.0:
        pose["CAP"] = {"rot": (cap, 0.0, -cap_side)}
        if cap_k != 1.0:
            pose["CAP"]["scale"] = squash(cap_k)
    if spread:
        for s in ("L", "R", "B"):
            pose[f"LOBE.{s}"] = {"loc": (0, spread, 0)}
    if back:
        pose["LOBE.B"] = {"loc": (0, back, 0)}
    if front:
        pose["LOBE.F"] = {"loc": (0, front, 0)}
    if foot:
        for s in ("F", "B", "L", "R"):
            pose[f"SKIRT.{s}"] = {"loc": (0, foot, 0)}
    return pose


def fixed(pose: dict) -> dict:
    """Mark a pose as exempt from pose_style exaggeration (melt/puddle extremes)."""
    return {**pose, "_fixed": {}}


# --- IDLE: 6 held breathing poses (settle, rise, rise, tallest, fall, settle), 200 ms each.
IDLE_POSES = [
    p(0.95, spread=0.006),
    p(0.99),
    p(1.03, top_k=1.02),
    p(1.06, top_k=1.04),
    p(1.01),
    p(0.97, spread=0.004),
]

# --- ATTACK (leap strike, in place): 11 poses, 100 ms each. Events: takeoff 400 (pose 4),
# active 600-800 (poses 6-7), impact 700 (pose 7), recovery end 1100.
ATTACK_POSES = [
    p(1.05),                                   # 0 notice
    p(0.90, lean=-8),                          # 1 wind back
    p(0.70, lean=-6, front=-0.010, spread=0.008),   # 2 crouch
    p(0.65, lean=-4, spread=0.014),            # 3 coiled (held tension)
    p(1.30, lean=10, top=6),                   # 4 takeoff
    p(1.18, lean=12, top=8),                   # 5 flight
    p(1.10, lean=14, top=12, front=0.012),     # 6 strike (active)
    p(0.80, lean=8, top=6, front=0.016),       # 7 impact
    p(0.70, spread=0.014),                     # 8 land
    p(1.10),                                   # 9 recoil overshoot
    p(0.97),                                   # 10 settle
]

# --- DEATH: 8 poses (100,100,200 x 6 ms): recoil, wobble, sag, melt into a puddle (held).
DEATH_POSES = [
    p(1.15, lean=-8),                                          # 0 recoil
    p(0.85, lean=6),                                            # 1 wobble
    p(0.72, spread=0.010),                                      # 2 sag
    p(0.58, spread=0.016),                                      # 3 sag deeper
    fixed(p(fixed_scale=(1.35, 0.45, 1.35), top_k=0.8)),        # 4 melt
    fixed(p(fixed_scale=(1.50, 0.30, 1.50), top_k=0.7)),        # 5 puddle
    fixed(p(fixed_scale=(1.58, 0.20, 1.58), top_k=0.6)),        # 6 puddle spreads
    fixed(p(fixed_scale=(1.62, 0.14, 1.62), top_k=0.6)),        # 7 thin puddle (hold)
]

# --- HURT: 3 poses, 100 ms each: squash back, overshoot forward, settle.
HURT_POSES = [
    p(0.82, lean=-10, front=-0.008),
    p(1.10, lean=8),
    p(0.97),
]

# --- SPAWN: 5 poses (100,100,100,200,200 ms): puddle, pinched swell, stretch up, squash, rest.
SPAWN_POSES = [
    fixed(p(fixed_scale=(1.55, 0.22, 1.55), top_k=0.6)),
    {**p(fixed_scale=(1.05, 0.70, 1.05)), "BASE": {"scale": (0.82, 1.0, 0.82)}, "_fixed": {}},
    p(1.30, top_k=1.1),
    p(0.82, spread=0.010),
    p(1.00),
]

# --- the lunge's two looks (user 2026-10-09): the same 11 poses, timing and events as ATTACK_POSES.
# ATTACK_LOW: a flat thrust, the body drawn out along its way.
ATTACK_LOW_POSES = [
    p(1.05),                                              # 0 notice
    p(0.90, lean=-8),                                     # 1 wind back
    p(0.68, lean=-6, front=-0.012, spread=0.010),         # 2 crouch
    p(0.62, lean=-2, spread=0.016, foot=0.010),           # 3 coiled, low
    p(1.14, lean=12, top=9, front=0.012, cap=-8),         # 4 takeoff, thrown ahead
    p(1.08, lean=12, top=9, front=0.018, cap=-10),        # 5 flight, long
    p(1.04, lean=12, top=9, front=0.022, cap=-6),         # 6 strike (active)
    p(0.82, lean=8, top=6, front=0.018, cap=6),           # 7 impact
    p(0.72, spread=0.014, foot=0.012, front=0.010),       # 8 land
    p(1.08, cap=-5),                                      # 9 recoil overshoot
    p(0.97),                                              # 10 settle
]
# ATTACK_HIGH: a high arc, a ball at the apex, flat where it comes down.
ATTACK_HIGH_POSES = [
    p(1.05),                                              # 0 notice
    p(0.90, lean=-8),                                     # 1 wind back
    p(0.68, lean=-6, front=-0.010, spread=0.010),         # 2 crouch
    p(0.60, lean=-4, spread=0.016, foot=0.012),           # 3 coiled, deep
    p(1.36, lean=5, top=3, cap=-9),                       # 4 takeoff, straight up
    p(1.16, lean=3, cap=-10),                             # 5 flight
    p(0.94, lean=6, spread=0.008, cap=4),                 # 6 strike (active): a ball at the apex
    p(0.90, lean=10, top=6, front=0.010, spread=0.010, cap=8),   # 7 impact: coming down
    p(0.60, spread=0.018, foot=0.016, front=0.012, cap_k=0.9),   # 8 land, flat
    p(1.14, cap=-7),                                      # 9 recoil overshoot
    p(0.97),                                              # 10 settle
]

# --- IDLE VARIANTS (user 2026-10-09): one-shots shown in a pause, each back to the idle's first pose.
# idle_look: the body turns over the standing base, to one side, then the other.
IDLE_LOOK_POSES = [
    p(1.00, twist=14, cap_side=-4),
    p(1.03, twist=24, cap_side=3),
    p(0.98, twist=4),
    p(1.00, twist=-16, cap_side=4),
    p(1.03, twist=-24, cap_side=-3),
    p(0.97, spread=0.004),
]
# idle_bubble: a bulge wanders up through the gel and pops at the tip.
IDLE_BUBBLE_POSES = [
    p(0.94, spread=0.012, foot=0.006),
    p(1.00, spread=0.006, top_k=1.06),
    p(1.05, top_k=1.12, cap_k=1.10),
    p(1.06, top_k=1.04, cap_k=1.28),
    p(0.96, cap_k=0.82, cap=3),
    p(0.99),
]
# idle_melt: it lets itself run flat and pulls itself up again.
IDLE_MELT_POSES = [
    p(0.86, spread=0.008, foot=0.008),
    p(0.72, spread=0.014, foot=0.014, cap_k=0.94),
    p(0.62, spread=0.018, foot=0.018, cap_k=0.9),
    p(0.88, spread=0.006),
    p(1.10, top_k=1.04, cap=-4),
    p(0.97),
]
# idle_shiver: a short tremble from side to side.
IDLE_SHIVER_POSES = [
    p(0.98, side=6, cap_side=-4),
    p(1.00, side=-6, cap_side=4),
    p(0.98, side=5, cap_side=-4),
    p(1.00, side=-4, cap_side=3),
    p(0.99, side=2),
    p(0.97),
]

# --- REST (user 2026-10-09: the leaf slime rests at night; the clips are every Slime's). It nods and sinks
# down (sleep_start), breathes slowly lying low with its eyes shut (sleep, a loop) and rights itself with a
# stretch (sleep_stop). A form's sprout hangs meanwhile: the tuft tilts forward and runs flat and wide.
SPROUT_HANG_DEG, SPROUT_HANG_FLAT, SPROUT_HANG_WIDE = 14.0, 0.5, 0.12


def resting(pose: dict, hang: float = 1.0, shut: bool = True) -> dict:
    """A pose of the rest: the eyes shut (the control bone LID) and a form's sprout hanging by `hang`
    (0: carried as in any pose, 1: flat). Bones a body does not have are skipped by the action builder."""
    out = dict(pose)
    if shut:
        out["LID"] = {"loc": (0.0, 1.0, 0.0)}
    if hang:
        wide = 1.0 + SPROUT_HANG_WIDE * hang
        out["SPROUT"] = {"rot": (SPROUT_HANG_DEG * hang, 0.0, 0.0), "scale": (wide, 1.0 - SPROUT_HANG_FLAT * hang, wide)}
    return out


# sleep_start: 4 poses (200, 200, 200, 300 ms): nod, sink (the eyes fall shut), low, down.
SLEEP_START_POSES = [
    resting(p(0.90, lean=4, spread=0.006, cap=6), hang=0.25, shut=False),
    resting(p(0.78, lean=5, spread=0.012, foot=0.008, cap=9), hang=0.5),
    resting(p(0.68, lean=3, spread=0.016, foot=0.014, cap=11, cap_k=0.94), hang=0.8),
    resting(p(0.62, spread=0.018, foot=0.018, cap=12, cap_k=0.9)),
]
# sleep: 6 poses of 300 ms, a slow breath (out, in, in, full, out, out): (height, lobes out, rim out).
_BREATH = [(0.62, 0.018, 0.018), (0.64, 0.016, 0.017), (0.67, 0.014, 0.015),
           (0.69, 0.012, 0.013), (0.67, 0.014, 0.015), (0.64, 0.016, 0.017)]
SLEEP_POSES = [resting(p(k, spread=spread, foot=foot, cap=12, cap_k=0.9)) for k, spread, foot in _BREATH]
# sleep_stop: 5 poses (200, 100, 300, 100, 200 ms): stir, rise (the eyes open), stretch, squash back, settle.
SLEEP_STOP_POSES = [
    resting(p(0.70, spread=0.012, foot=0.010, cap=8), hang=0.7),
    resting(p(0.86, lean=-4, cap=-3), hang=0.3, shut=False),
    p(1.16, top_k=1.06, cap=-8),
    p(0.92, spread=0.008, cap=4),
    p(0.97),
]

# --- SPIT (user 2026-10-09, the second attack): it swells (0.5 s to read), snaps forward and flings a
# lump of gel. Events: release 500 (pose 4), recovery end 1000.
SPIT_POSES = [
    p(1.05),                                                        # 0 notice
    p(1.10, lean=-4, spread=0.012),                                 # 1 swell
    p(1.16, lean=-8, spread=0.018, top_k=1.06),                     # 2 swell more
    p(1.20, lean=-10, spread=0.020, top_k=1.08, cap=-8),            # 3 held full (200 ms)
    p(0.84, lean=14, top=10, front=0.018, cap=9),                   # 4 snap (release)
    p(0.92, lean=9, top=6, front=0.010, cap=4),                     # 5 follow
    p(1.08, lean=-6, cap=-5),                                       # 6 recoil
    p(0.94, spread=0.006),                                          # 7 wobble
    p(0.98),                                                        # 8 settle
]
