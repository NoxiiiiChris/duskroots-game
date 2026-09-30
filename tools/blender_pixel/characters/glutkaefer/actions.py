"""Glutkaefer Blender Actions (key poses only; keying in tools/blender_pixel/creature_actions.py).

Bone axes (creature_master aligns rolls):
- COG stands on the ground (local Y = up): loc Y lifts/lowers the body, rot X leans, scale squashes.
- Flat bones (local Z = up): BODY points back (rot X + lifts the abdomen), THORAX / HEAD point forward
  (rot X + lifts the front), rot Z turns. MANDIBLE.* / FORECLAW.* point forward-down: rot X + lifts the
  tip, rot Z + swings the tip to +X (.L outward, .R inward). ELYTRON.* point back: rot X + lifts the rear
  edge, rot Y rolls.
- IK_LEG_{F,M,H}.{L,R} own the feet (local Y = forward, Z = up): loc (0, forward, up).
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

LEGS = [f"IK_LEG_{p}.{s}" for p in "FMH" for s in "LR"]
TRIPOD_A = ["IK_LEG_F.L", "IK_LEG_M.R", "IK_LEG_H.L"]


def _mandibles(open_deg: float, lift: float = 0.0) -> dict:
    return {"MANDIBLE.L": {"rot": (lift, 0, open_deg)}, "MANDIBLE.R": {"rot": (lift, 0, -open_deg)}}


def _feet(offsets: dict[str, tuple[float, float]]) -> dict:
    return {ik: {"loc": (0, fwd, up)} for ik, (fwd, up) in offsets.items()}


# --- RIG STRESS (rig gate only, never exported to the game)
STRESS_POSES = [
    {},                                                                                    # rest
    _feet({ik: (0.06, 0.05) for ik in TRIPOD_A}),                                          # tripod step
    {"COG": {"loc": (0, -0.08, 0)}},                                                       # crouch (feet planted)
    {"THORAX": {"rot": (14, 0, 0)}, "HEAD": {"rot": (10, 0, 0)}, **_mandibles(18, 10)},    # rear up, hiss
    {"ELYTRON.L": {"rot": (22, 8, 0)}, "ELYTRON.R": {"rot": (22, -8, 0)}},                 # wing cases lifted
    {"FORECLAW.L": {"rot": (40, 0, -10)}, "FORECLAW.R": {"rot": (40, 0, 10)}},             # fore claws raised
    {"HEAD": {"rot": (-10, 0, 0)}, **_mandibles(-10, -6), "COG": {"rot": (-6, 0, 0)}},     # bite, mandibles shut
    {"COG": {"loc": (0, -0.16, 0)}, **_feet({ik: (0.0, 0.12) for ik in LEGS})},            # death: legs curled
    {"COG": {"rot": (-10, 0, 0)}, "THORAX": {"rot": (10, 0, 12)}, "BODY": {"rot": (0, 0, -8)}},  # hurt recoil
]


def _p(drop: float = 0.0, lean: float = 0.0, k: float = 1.0, thorax: tuple = (0, 0, 0), body: tuple = (0, 0, 0),
       head: tuple = (0, 0, 0), mand: float = 0.0, mand_lift: float = 0.0, claws: tuple = (0.0, 0.0),
       elytra: float = 0.0, roll: float = 0.0, feet: dict | None = None) -> dict:
    """Compact Glutkaefer pose: drop = COG down (m), lean = COG forward lean (deg), k = height squash,
    thorax / body / head = rot (x pitch, y, z turn) deg, mand = mandible opening (deg, - = shut),
    mand_lift = mandible pitch, claws = (lift deg, spread deg) of both fore claws, elytra = wing-case lift
    (deg), roll = COG bank (deg), feet = {IK control: (forward, up)} (m, master scale)."""
    pose = {"COG": {"loc": (0, -drop, 0), "rot": (lean, 0, roll), "scale": ca.squash(k)}}
    for bone, rot in (("THORAX", thorax), ("BODY", body), ("HEAD", head)):
        if any(rot):
            pose[bone] = {"rot": rot}
    if mand or mand_lift:
        pose.update(_mandibles(mand, mand_lift))
    if any(claws):
        pose["FORECLAW.L"] = {"rot": (claws[0], 0, claws[1])}
        pose["FORECLAW.R"] = {"rot": (claws[0], 0, -claws[1])}
    if elytra:
        pose["ELYTRON.L"] = {"rot": (elytra, elytra * 0.35, 0)}
        pose["ELYTRON.R"] = {"rot": (elytra, -elytra * 0.35, 0)}
    if feet:
        pose.update(_feet(feet))
    return pose


# --- IDLE: 6 poses x 200 ms = 1.2 s. A restless breath: the shell rises and settles, the mandibles
# twitch open on the full breath, the wing cases tick up once (the glow breathes with it in the game).
IDLE_POSES = [
    _p(drop=0.006, k=0.99),
    _p(k=1.0, mand=3),
    _p(drop=-0.006, k=1.012, mand=8, elytra=3),
    _p(drop=-0.004, k=1.008, mand=5, elytra=3),
    _p(k=1.0, mand=-2),
    _p(drop=0.004, k=0.994),
]

# --- WALK: tripod gait (F.L + M.R + H.L alternate with F.R + M.L + H.R), 8 poses x 100 ms, in place.
# A stance foot slides from +A to -A over four poses (planted when the playback follows
# ground_cycle_m), then swings forward over four lifted poses. The body rocks toward the stance side.
# Doubled 2026-09-29 (user): the walk carries the patrol at 0.3 m/s and the chase at ~12 fps.
A = 0.12
LIFT = 0.05
TRIPODS = (["IK_LEG_F.L", "IK_LEG_M.R", "IK_LEG_H.L"], ["IK_LEG_F.R", "IK_LEG_M.L", "IK_LEG_H.R"])
_STANCE = [A, A / 3, -A / 3, -A]
_SWING = [(-A / 2, LIFT * 0.6), (0.0, LIFT), (A / 2, LIFT * 0.6), (A, LIFT * 0.15)]


def _tripod_feet(i: int) -> dict:
    feet = {}
    for t, group in enumerate(TRIPODS):
        j = (i + 4 * t) % 8
        for ik in group:
            feet[ik] = (_STANCE[j], 0.0) if j < 4 else _SWING[j - 4]
    return feet


WALK_POSES = [_p(drop=(0.004 if i % 4 == 1 else 0.0), roll=(3 if i < 4 else -3), head=(0, 0, (2 if i < 4 else -2)),
                 mand=(2 if i % 2 else 0), feet=_tripod_feet(i)) for i in range(8)]

# --- SCRATCH: 6 poses (0.8 s). Leans in and rakes the ash with the front legs, left then right.
SCRATCH_POSES = [
    _p(drop=0.02, lean=6, head=(-6, 0, 0)),
    _p(drop=0.03, lean=9, head=(-9, 0, 0), feet={"IK_LEG_F.L": (0.07, 0.04)}),
    _p(drop=0.03, lean=9, head=(-9, 0, 4), feet={"IK_LEG_F.L": (-0.05, 0.0)}),
    _p(drop=0.03, lean=9, head=(-9, 0, -4), feet={"IK_LEG_F.R": (0.07, 0.04)}),
    _p(drop=0.03, lean=9, head=(-9, 0, -4), feet={"IK_LEG_F.R": (-0.05, 0.0)}),
    _p(drop=0.015, lean=4, head=(-4, 0, 0)),
]

# --- HISS: 4 poses (0.9 s, one shot on aggro). Gathers, rears the front, mandibles and wing cases wide.
HISS_POSES = [
    _p(drop=0.03, lean=4, head=(-5, 0, 0), mand=-4),
    _p(drop=-0.01, lean=-8, thorax=(10, 0, 0), head=(8, 0, 0), mand=12, elytra=8),
    _p(drop=-0.02, lean=-12, thorax=(14, 0, 0), head=(10, 0, 0), mand=22, mand_lift=8, elytra=16, claws=(25, 12)),
    _p(drop=-0.015, lean=-11, thorax=(13, 0, 0), head=(9, 0, 0), mand=18, mand_lift=6, elytra=13, claws=(20, 10)),
]

# --- GLUTSPORN: 7 poses (0.8 s). Crouch, coil back with the mandibles wide, lunge and snap shut with a
# claw stab (the hit), hold, recoil, settle.
GLUTSPORN_POSES = [
    _p(drop=0.025, lean=3, mand=6),
    _p(drop=0.035, lean=-7, thorax=(6, 0, 0), mand=24, mand_lift=10, claws=(30, 8), feet={f"IK_LEG_H.{s}": (-0.02, 0.0) for s in "LR"}),
    _p(drop=0.0, lean=14, thorax=(-6, 0, 0), head=(-6, 0, 0), mand=16, claws=(10, 4),
       feet={"IK_LEG_F.L": (0.06, 0.03), "IK_LEG_F.R": (0.06, 0.03)}),
    _p(drop=0.01, lean=16, thorax=(-8, 0, 0), head=(-10, 0, 0), mand=-12, mand_lift=-8, claws=(-25, -6),
       feet={"IK_LEG_F.L": (0.08, 0.0), "IK_LEG_F.R": (0.08, 0.0)}),
    _p(drop=0.012, lean=12, thorax=(-6, 0, 0), head=(-8, 0, 0), mand=-10, claws=(-20, -4),
       feet={"IK_LEG_F.L": (0.08, 0.0), "IK_LEG_F.R": (0.08, 0.0)}),
    _p(drop=0.005, lean=2, mand=4, feet={"IK_LEG_F.L": (0.03, 0.02), "IK_LEG_F.R": (0.03, 0.02)}),
    _p(),
]

# --- MAGMA_SPIT: 10 poses (1.7 s). Telegraph (1.0 s standing still): plants itself, the wing cases rise
# step by step and the body swells (the glow rises in the game). Spit: rears back, heaves the head down
# and spits the slag forward, holds, recovers.
MAGMA_SPIT_POSES = [
    _p(drop=0.02),
    _p(drop=0.025, k=1.01, elytra=8, mand=4),
    _p(drop=0.025, k=1.02, elytra=16, mand=6, body=(4, 0, 0)),
    _p(drop=0.025, k=1.03, elytra=24, mand=8, body=(6, 0, 0)),
    _p(drop=0.02, k=1.035, elytra=28, mand=10, body=(7, 0, 0), thorax=(3, 0, 0)),
    _p(drop=-0.01, lean=-12, k=1.04, thorax=(12, 0, 0), head=(10, 0, 0), elytra=30, mand=22, mand_lift=10, body=(8, 0, 0)),
    _p(drop=0.02, lean=12, k=0.97, thorax=(-10, 0, 0), head=(-14, 0, 0), elytra=26, mand=26, mand_lift=-6, body=(4, 0, 0)),
    _p(drop=0.02, lean=10, k=0.98, thorax=(-8, 0, 0), head=(-12, 0, 0), elytra=22, mand=22, mand_lift=-4),
    _p(drop=0.01, lean=3, elytra=10, mand=6),
    _p(),
]

# --- HURT: 3 poses (0.3 s). Knocked back, flinch with the wing cases pinched, recover.
HURT_POSES = [
    _p(drop=0.01, lean=-10, roll=5, thorax=(9, 0, 8), head=(6, 0, 0), mand=14, elytra=6),
    _p(drop=0.025, lean=-4, roll=-3, thorax=(3, 0, -4), mand=-6),
    _p(drop=0.008, lean=-1),
]

# --- DEATH: 8 poses (1.5 s). A last hiss, the legs buckle, the body tips onto its side and the legs curl.
DEATH_POSES = [
    _p(lean=-10, thorax=(10, 0, 0), head=(8, 0, 0), mand=20, elytra=10),
    _p(drop=0.03, lean=-4, roll=6, mand=10, elytra=14),
    _p(drop=0.07, lean=4, roll=12, mand=4, elytra=16, feet={"IK_LEG_F.L": (0.0, 0.04), "IK_LEG_M.L": (0.0, 0.04)}),
    _p(drop=0.1, lean=6, roll=14, mand=2, elytra=12, feet={ik: (0.0, 0.06) for ik in LEGS}),
    _p(drop=0.12, lean=6, roll=18, mand=-2, elytra=8, feet={ik: (0.0, 0.1) for ik in LEGS}),
    _p(drop=0.13, lean=5, roll=20, mand=-4, elytra=6, feet={ik: (0.0, 0.12) for ik in LEGS}),
    _p(drop=0.13, lean=5, roll=20, mand=-4, elytra=6, feet={ik: (0.01, 0.13) for ik in LEGS}),
    _p(drop=0.135, lean=5, roll=20, mand=-5, elytra=5, feet={ik: (0.01, 0.13) for ik in LEGS}),
]

ACTION_KEYS = {
    "GLUTKAEFER_RIG_STRESS": ca.keyed(STRESS_POSES),
    "GLUTKAEFER_IDLE": ca.keyed(IDLE_POSES, step=4),
    "GLUTKAEFER_WALK": ca.keyed(WALK_POSES),
    "GLUTKAEFER_SCRATCH": ca.keyed(SCRATCH_POSES, step=4),
    "GLUTKAEFER_HISS": ca.keyed(HISS_POSES, step=4),
    "GLUTKAEFER_GLUTSPORN": ca.keyed(GLUTSPORN_POSES),
    "GLUTKAEFER_MAGMA_SPIT": ca.keyed(MAGMA_SPIT_POSES, step=4),
    "GLUTKAEFER_HURT": ca.keyed(HURT_POSES),
    "GLUTKAEFER_DEATH": ca.keyed(DEATH_POSES, step=4),
}


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, ACTION_KEYS, style)
