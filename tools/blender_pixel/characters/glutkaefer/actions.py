"""Glutkaefer Blender Actions (keying in tools/blender_pixel/creature_actions.py).

The standing clips, the attacks, hurt and death are keyed pose by pose (below). Every clip in which the beetle
moves (the gaits with their starts, stops, curves and changes, the turns on the spot) is planned in gaits.py
as a function of time and sampled at the 100 ms beat (locomotion quality rule, user 2026-10-01/02); those
poses are keyed as they are (no pose_style: the body's travel is measured on them).
Pose parts, bone axes and the stance every clip stands on: poses.py.
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

# its own helpers, loaded fresh from this folder (another character's poses may be cached in a live session)
poses, gaits = ca.local_modules(HERE, ["poses", "gaits"])
_p, LIMBS = poses.p, poses.LIMBS
TRIPOD_A = ("FL", "MR", "HL")


def _raw_feet(offsets: dict[str, tuple[float, float]]) -> dict:
    """Foot controls moved from the rig's rest pose (the rig gate's stress poses do not stand on the stance)."""
    return {poses.FEET[limb]: {"loc": (0, fwd, up)} for limb, (fwd, up) in offsets.items()}


def _raw_mandibles(open_deg: float, lift: float = 0.0) -> dict:
    return {"MANDIBLE.L": {"rot": (lift, 0, open_deg)}, "MANDIBLE.R": {"rot": (lift, 0, -open_deg)}}


# --- RIG STRESS (rig gate only, never exported to the game)
STRESS_POSES = [
    {},                                                                                    # rest
    _raw_feet({limb: (0.06, 0.05) for limb in TRIPOD_A}),                                          # tripod step
    {"COG": {"loc": (0, -0.08, 0)}},                                                       # crouch (feet planted)
    {"THORAX": {"rot": (14, 0, 0)}, "HEAD": {"rot": (10, 0, 0)}, **_raw_mandibles(18, 10)},    # rear up, hiss
    {"ELYTRON.L": {"rot": (22, 8, 0)}, "ELYTRON.R": {"rot": (22, -8, 0)}},                 # wing cases lifted
    {"FORECLAW.L": {"rot": (40, 0, -10)}, "FORECLAW.R": {"rot": (40, 0, 10)}},             # fore claws raised
    {"HEAD": {"rot": (-10, 0, 0)}, **_raw_mandibles(-10, -6), "COG": {"rot": (-6, 0, 0)}},     # bite, mandibles shut
    {"COG": {"loc": (0, -0.16, 0)}, **_raw_feet({limb: (0.0, 0.12) for limb in LIMBS})},            # death: legs curled
    {"COG": {"rot": (-10, 0, 0)}, "THORAX": {"rot": (10, 0, 12)}, "BODY": {"rot": (0, 0, -8)}},  # hurt recoil
]


# --- IDLE: 6 poses x 200 ms = 1.2 s (reworked 2026-10-06 with the extended rig). A restless breath: the
# shell rises and settles, the abdomen pumps under the wing cases, the mandibles twitch open and their tips
# feel, the head tilts, the fore claws flex in turn, the wing cases tick up once.
IDLE_POSES = [
    _p(drop=0.006, k=0.99, abdomen=(-2, 0, 0), curl=3),
    _p(k=1.0, mand=3, head=(1, 0, 0), claw_l=(3, 0)),
    _p(drop=-0.006, k=1.012, mand=8, curl=-4, elytra=3, abdomen=(3, 0, 0), head=(2, 0, 2), claw_l=(6, 2)),
    _p(drop=-0.004, k=1.008, mand=5, curl=2, elytra=3, abdomen=(4, 0, 0), head=(2, 0, 2), claw_r=(4, 0)),
    _p(k=1.0, mand=-2, curl=6, abdomen=(1, 0, 0), head=(0, 0, -1), claw_r=(6, -2)),
    _p(drop=0.004, k=0.994, abdomen=(-1, 0, 0), curl=4),
]

# --- IDLE_SENSE: 8 poses (1.4 s, one shot). It scents: the front rears a little, the head swings left and
# right, the mandibles open and their tips feel the air, the fore claws lift.
IDLE_SENSE_POSES = [
    _p(drop=0.008, head=(3, 0, 0), mand=2),
    _p(drop=0.012, thorax=(4, 0, 0), head=(7, 0, 8), mand=10, curl=-8, claws=(10, 3), abdomen=(-2, 0, 0)),
    _p(drop=0.012, thorax=(5, 0, 3), head=(8, 0, 14), mand=6, curl=10, claws=(14, 4), abdomen=(-3, 0, -3)),
    _p(drop=0.012, thorax=(5, 0, 0), head=(9, 0, 2), mand=12, curl=-6, claws=(18, 6), abdomen=(-3, 0, 0), elytra=2),
    _p(drop=0.012, thorax=(5, 0, -3), head=(8, 0, -12), mand=8, curl=8, claws=(14, 4), abdomen=(-3, 0, 3)),
    _p(drop=0.012, thorax=(4, 0, -3), head=(7, 0, -14), mand=12, curl=-8, claw_l=(8, 0), claw_r=(18, -4),
       abdomen=(-2, 0, 3)),
    _p(drop=0.008, thorax=(2, 0, 0), head=(3, 0, -4), mand=4, curl=3, claws=(5, 0)),
    _p(drop=0.003, mand=1),
]

# --- IDLE_GROOM: 8 poses x 200 ms = 1.6 s (one shot). It cleans its fore claws: leans in, draws the left
# claw through the mandibles (two nibbles), then the right one, settles.
IDLE_GROOM_POSES = [
    _p(drop=0.01, lean=4, head=(-6, 0, 4), mand=6),
    _p(drop=0.014, lean=5, head=(-8, 0, 8), mand=14, curl=-6, claw_l=(35, -18)),
    _p(drop=0.014, lean=5, head=(-9, 0, 9), mand=2, curl=12, claw_l=(40, -22), abdomen=(2, 0, 0)),
    _p(drop=0.014, lean=5, head=(-8, 0, 6), mand=12, curl=-4, claw_l=(30, -20)),
    _p(drop=0.014, lean=5, head=(-8, 0, -8), mand=14, curl=-6, claw_l=(8, 0), claw_r=(35, 18)),
    _p(drop=0.014, lean=5, head=(-9, 0, -9), mand=2, curl=12, claw_r=(40, 22), abdomen=(2, 0, 0)),
    _p(drop=0.012, lean=4, head=(-7, 0, -5), mand=10, curl=-3, claw_r=(28, 16)),
    _p(drop=0.004, lean=1, head=(-2, 0, 0), mand=3, claw_r=(6, 0)),
]

# --- IDLE_VENT: 7 poses (1.1 s, one shot). It airs its wing cases: they open, flutter twice (the glow
# breathes with it in the game) and close; the abdomen lifts under them.
IDLE_VENT_POSES = [
    _p(drop=0.01, k=0.99, abdomen=(-2, 0, 0)),
    _p(drop=0.002, k=1.015, elytra=18, abdomen=(4, 0, 0), mand=4),
    _p(k=1.02, elytra=28, elytra_roll=14, abdomen=(7, 0, 0), mand=6),
    _p(k=1.02, elytra=21, elytra_roll=5, abdomen=(5, 0, 0), mand=6),
    _p(k=1.02, elytra=28, elytra_roll=14, abdomen=(7, 0, 0), mand=6),
    _p(drop=0.002, k=1.01, elytra=11, abdomen=(3, 0, 0), mand=3),
    _p(drop=0.006, k=0.992, abdomen=(-1, 0, 0)),
]

# --- IDLE_FIDGET: 6 poses x 100 ms (one shot). It shifts on the spot: lifts and sets down its feet two at a
# time (each on its own spot, nothing slides), wiggles the shell and settles.
FIDGET_LIFT = 0.04


def _fidget(lifted: tuple, **pose) -> dict:
    """A pose with the named feet lifted on the spot, their foot segments hanging."""
    out = _p(feet={limb: (0.0, FIDGET_LIFT) for limb in lifted}, **pose)
    for limb in lifted:
        out[poses.FOOT_BONES[LIMBS.index(limb)]] = {"rot": (poses.FOOT_TRAIL, 0, 0)}
    return out


IDLE_FIDGET_POSES = [
    _fidget(("FL", "MR"), drop=0.004, thorax=(0, 0, -3), head=(0, 0, 2), mand=3),
    _fidget(("HL", "FR"), drop=0.002, thorax=(0, 0, 3), abdomen=(0, 0, 4), head=(0, 0, -2), curl=5),
    _fidget(("ML", "HR"), drop=0.004, thorax=(0, 0, -2), abdomen=(0, 0, -4), mand=4),
    _fidget(("FL",), drop=0.002, abdomen=(2, 0, 3), claw_r=(8, 0), curl=4),
    _p(drop=0.012, k=0.985, abdomen=(-2, 0, 0), mand=2),
    _p(drop=0.004, k=0.996),
]

# --- SCRATCH: 6 poses (0.8 s). Leans in and rakes the ash with the front legs, left then right.
SCRATCH_POSES = [
    _p(drop=0.02, lean=6, head=(-6, 0, 0)),
    _p(drop=0.03, lean=9, head=(-9, 0, 0), feet={"FL": (0.07, 0.04)}),
    _p(drop=0.03, lean=9, head=(-9, 0, 4), feet={"FL": (-0.05, 0.0)}),
    _p(drop=0.03, lean=9, head=(-9, 0, -4), feet={"FR": (0.07, 0.04)}),
    _p(drop=0.03, lean=9, head=(-9, 0, -4), feet={"FR": (-0.05, 0.0)}),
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
    _p(drop=0.035, lean=-7, thorax=(6, 0, 0), mand=24, mand_lift=10, claws=(30, 8), feet={"HL": (-0.02, 0.0), "HR": (-0.02, 0.0)}),
    _p(drop=0.0, lean=14, thorax=(-6, 0, 0), head=(-6, 0, 0), mand=16, claws=(10, 4),
       feet={"FL": (0.06, 0.03), "FR": (0.06, 0.03)}),
    _p(drop=0.01, lean=16, thorax=(-8, 0, 0), head=(-10, 0, 0), mand=-12, mand_lift=-8, claws=(-25, -6),
       feet={"FL": (0.08, 0.0), "FR": (0.08, 0.0)}),
    _p(drop=0.012, lean=12, thorax=(-6, 0, 0), head=(-8, 0, 0), mand=-10, claws=(-20, -4),
       feet={"FL": (0.08, 0.0), "FR": (0.08, 0.0)}),
    _p(drop=0.005, lean=2, mand=4, feet={"FL": (0.03, 0.02), "FR": (0.03, 0.02)}),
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
    _p(drop=0.07, lean=4, roll=12, mand=4, elytra=16, feet={"FL": (0.0, 0.04), "ML": (0.0, 0.04)}),
    _p(drop=0.1, lean=6, roll=14, mand=2, elytra=12, feet={limb: (0.0, 0.06) for limb in LIMBS}),
    _p(drop=0.12, lean=6, roll=18, mand=-2, elytra=8, feet={limb: (0.0, 0.1) for limb in LIMBS}),
    _p(drop=0.13, lean=5, roll=20, mand=-4, elytra=6, feet={limb: (0.0, 0.12) for limb in LIMBS}),
    _p(drop=0.13, lean=5, roll=20, mand=-4, elytra=6, feet={limb: (0.01, 0.13) for limb in LIMBS}),
    _p(drop=0.135, lean=5, roll=20, mand=-5, elytra=5, feet={limb: (0.01, 0.13) for limb in LIMBS}),
]

_CLIPS = {"IDLE": IDLE_POSES, "IDLE_SENSE": IDLE_SENSE_POSES, "IDLE_GROOM": IDLE_GROOM_POSES,
          "IDLE_VENT": IDLE_VENT_POSES, "IDLE_FIDGET": IDLE_FIDGET_POSES, "SCRATCH": SCRATCH_POSES,
          "HISS": HISS_POSES, "GLUTSPORN": GLUTSPORN_POSES, "MAGMA_SPIT": MAGMA_SPIT_POSES, "HURT": HURT_POSES,
          "DEATH": DEATH_POSES}
# timeline frames between two keys (default creature_gait.KEY_GAP)
KEY_STEP = {"IDLE": 4, "IDLE_SENSE": 4, "IDLE_GROOM": 4, "IDLE_VENT": 4, "SCRATCH": 4, "HISS": 4, "MAGMA_SPIT": 4,
            "DEATH": 4}
ANIMS = poses.CHAR["animations"]


def action_keys() -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}: the keyed clips and the planned locomotion (gaits.py)."""
    keys = {f"{gaits.PREFIX}_{name}": ca.keyed(clip, KEY_STEP.get(name, gaits.KEY_GAP)) for name, clip in _CLIPS.items()}
    keys[f"{gaits.PREFIX}_RIG_STRESS"] = ca.keyed(STRESS_POSES)
    for name, clip in gaits.CLIPS.items():
        if len(ANIMS.get(name, {}).get("frame_durations_ms", [])) != clip.poses:
            raise ValueError(f"{name}: character.json is stale, run tools/blender_pixel/gait_specs.py glutkaefer")
        keys[ANIMS[name]["action"]] = ca.keyed([{**gaits.pose_at(name, t), "_fixed": True} for t in clip.starts()])
    return keys


def planned_frames() -> dict[str, list[int]]:
    """Action name -> key frames of the planned clips (the legs' reach is checked on them after the build)."""
    return {ANIMS[name]["action"]: ANIMS[name]["sample_frames"] for name, clip in gaits.CLIPS.items() if clip.motion}


def travel(anim: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right], so the planted
    feet stay where they stand (creature_motion.py -> library.json travel_m)."""
    return gaits.travel(anim)


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, action_keys(), style)
