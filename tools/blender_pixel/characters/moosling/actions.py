"""Moosling Blender Actions (one action per animation, rendered for all 8 directions).

Key poses live here and in gaits.py (the planned locomotion and the hop turn); export sampling (sample_frames, fps, loop, durations) lives in
character.json "animations". Binding style (user 2026-09-25/26): every exported frame
is its own key pose, keys are CONSTANT (stepped) and at least 2 timeline frames
apart at 24 fps; durations on the 10 fps grid. Exaggeration of the keyed clips comes from the
per-animation "pose_style" (body, squash, stride), applied by creature_actions.stylize.

Idle, tame and curious are keyed pose by pose (below). Every clip in which the Moosling moves (the gaits
with their starts, stops, changes and curves, the turns on the spot) is planned in gaits.py as a function of
time and sampled at the 100 ms beat (locomotion quality rule, user 2026-10-01/02); those poses are keyed as
they are (no pose_style: the body's travel is measured on them).
Pose parts and bone axes: poses.py.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

# its own helpers, loaded fresh from this folder (another character's poses may be cached in a live session)
poses, gaits = ca.local_modules(HERE, ["poses", "gaits"])
_p, _squash = poses.p, poses.squash
ANIMS = json.loads((HERE / "character.json").read_text())["animations"]


# --- RIG STRESS (rig gate only, never exported to the game)
STRESS_POSES = [
    {},                                                                                   # rest
    {"COG": {"scale": _squash(0.80)}},                                                    # squash
    {"COG": {"scale": _squash(1.08)}},                                                    # stretch (antler headroom)
    {"HEAD": {"rot": (14, 0, 18)}},                                                       # head tilt + nod
    {"ANTLER.L": {"rot": (0, 0, 25)}, "ANTLER.R": {"rot": (0, 0, -25)}},                  # antler shake
    {"COG": {"loc": (0, -0.05, 0)}, "BODY": {"rot": (16, 0, 0)}, "HEAD": {"rot": (12, 0, 0)}},  # crouch/lean
    {"IK_FOOT.L": {"loc": (0, 0.03, 0.08)}, "BODY": {"rot": (0, 0, -8)}},                 # one leg lift
    {"MOSS.L": {"rot": (0, 0, 22)}, "MOSS.R": {"rot": (0, 0, -22)}, "MOSS.B": {"rot": (-22, 0, 0)}},  # moss swing
    {"COG": {"loc": (0, 0.04, 0), "scale": _squash(1.06)},
     "IK_FOOT.L": {"loc": (0, 0, 0.04)}, "IK_FOOT.R": {"loc": (0, 0, 0.04)}},             # airborne, feet tucked
]


# --- IDLE (user 2026-09-26): 6 held poses x 300 ms = 1.8 s; breathing (COG squash about the
# ground, the head nods after) and the moss skirt swinging out/in one pose behind the breath.
# Moss "out" = L +, R - (rot Z), back moss - (rot X); breathing in pulls the moss in.
IDLE_POSES = [
    _p(0.975, head=(1.5, 0, 0), moss=0, moss_b=0),        # settle (exhaled)
    _p(0.99, head=(1.0, 0, 0), moss=0, moss_b=0),         # rise
    _p(1.01, head=(0, 0, 0), moss=-2, moss_b=2),          # rise, moss starts in
    _p(1.025, head=(-1.0, 0, 0), moss=-4, moss_b=4),      # full breath
    _p(1.01, head=(-0.5, 0, 0), moss=-2, moss_b=2),       # fall, moss follows
    _p(0.99, head=(1.0, 0, 0), moss=2, moss_b=-2),        # settle, moss swings out past rest
]
IDLE_KEY_STEP = 3     # timeline frames between two idle keys (character.json sample_frames)


# --- TAME (user 2026-09-26): Freudensprung, one-shot, 7 poses ~1.0 s, in place; the game lifts
# the sprite (character.json game.height_px). Crouch, takeoff, rise (feet tucked, moss lags
# down), apex (moss floats out), landing squash, antler wiggle, settle.
_TUCK = poses.TUCK
TAME_POSES = [
    _p(0.93, head=(2, 0, 0), moss=2, moss_b=-2, drop=0.025),                       # crouch
    _p(1.06, head=(-4, 0, 0), moss=-4, moss_b=4, feet={"L": (0, 0.01), "R": (0, 0.01)}),  # takeoff
    _p(1.04, head=(-6, 0, 0), moss=-6, moss_b=6, feet=_TUCK),                      # rise
    _p(1.0, head=(-8, 0, 0), moss=6, moss_b=-6, feet=_TUCK, antler=-6),           # apex, joy
    _p(0.92, head=(2, 0, 0), moss=8, moss_b=-8, drop=0.02),                        # landing squash
    _p(1.02, head=(0, 0, 10), moss=-3, moss_b=3, antler=8),                        # antler wiggle
    _p(0.99, head=(0, 0, -5), moss=2, moss_b=-2, antler=-3),                       # settle
]


# --- CURIOUS (user 2026-09-26): head-tilt loop, 8 poses x 200 ms = 1.6 s: look, tilt one way,
# hold, back, tilt the other way, hold, lean in and sniff twice. Moss follows the tilt lightly.
CURIOUS_POSES = [
    _p(1.0),                                                        # look
    _p(1.0, head=(2, 0, 12), moss=-2),                              # tilt
    _p(1.01, head=(4, 0, 15), moss=-3, antler=2),                   # hold
    _p(1.0, head=(0, 0, 2), moss=0),                                # back
    _p(1.0, head=(2, 0, -12), moss=2),                              # tilt other way
    _p(1.01, head=(4, 0, -15), moss=3, antler=2),                   # hold
    _p(0.99, head_loc=(0, -0.005, 0.03), moss_b=3),                 # lean in, sniff
    _p(1.0, head_loc=(0, 0.0, 0.02), moss_b=2),                     # sniff
]


def action_keys() -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}: the keyed clips and the planned locomotion (gaits.py)."""
    keys = {"MOOSLING_RIG_STRESS": ca.keyed(STRESS_POSES), "MOOSLING_IDLE": ca.keyed(IDLE_POSES, IDLE_KEY_STEP),
            "MOOSLING_TAME": ca.keyed(TAME_POSES), "MOOSLING_CURIOUS": ca.keyed(CURIOUS_POSES)}
    for name, clip in gaits.CLIPS.items():
        if len(ANIMS.get(name, {}).get("frame_durations_ms", [])) != clip.poses:
            raise ValueError(f"{name}: character.json is stale, run tools/blender_pixel/gait_specs.py moosling")
        keys[ANIMS[name]["action"]] = ca.keyed([{**gaits.pose_at(name, t), "_fixed": True} for t in clip.starts()])
    return keys


def travel(anim: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right], so the planted
    foot stays where it stands (creature_motion.py -> library.json travel_m)."""
    return gaits.travel(anim)


def build_all(rig, style: dict | None = None) -> list[str]:
    """style overrides every keyed animation (comparison variants); otherwise each animation
    uses its own character.json "pose_style" (absent = neutral)."""
    return ca.build_all(rig, HERE, action_keys(), style)
