"""Firnhauer calf locomotion as functions of time (pure Python; locomotion quality rule, user 2026-10-01/02).

The calf walks by the adult's gait parts (characters/firnhauer/gait_parts.py: lateral-sequence four-beats,
the body's ride, the turn's lead, the planner on creature_gait_kit.Kit) on its own rig, the adult's distances
scaled by CALF_SCALE, at the herd's paces with quicker steps and without a charge (it hides under its
mother). Every planted foot keeps its spot on the ground; the clips are sampled at the world's 100 ms beat
(character.json frame_durations_ms, written by tools/blender_pixel/gait_specs.py).

User decisions: herd paces 0.4 / 0.8 / 1.6 m/s with shorter cycles, no charge, all gait pairs get change
clips, 45 degree steps plus quick turns, no hop (2026-10-25); slow 12 poses (1.2 s), walk 8 (0.8 s), amble 8
(0.8 s) with each foot standing 0.4 of the cycle so every strike falls on a pose, turns 0.8 s calm and 0.4 s
quick (2026-10-26). Measured on the rig v2 plan (Legs.limb_needs): slow and walk keep every foot in reach
on the stance, the amble's farthest pose brings the body 1 cm lower.
"""
from __future__ import annotations

import dataclasses
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
ADULT = HERE.parent / "firnhauer"
for _path in (str(TOOLS), str(ADULT)):
    if _path not in sys.path:
        sys.path.insert(0, _path)
import creature_gait as cg  # noqa: E402
import creature_gait_kit as kit  # noqa: E402
import gait_parts as parts  # noqa: E402
import poses  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())
PREFIX = CHAR["prefix"]
BEAT, KEY_GAP = cg.BEAT, cg.KEY_GAP
STYLE = parts.STYLE
CALF_SCALE = 0.42         # the calf's distances against the adult's: 1.1 m against 2.6 m at the shoulder
TURN_SECONDS = 0.8        # an octant calm: each diagonal pair steps twice, 2 poses a step
TURN_FAST_SECONDS = 0.4   # in a hurry: each pair steps once, 2 poses a step
# per gait: (period s, duty factor, brake s, start lengths tried s); the brake outlasts a foot's stance
CALF_TIMING = {
    "slow": (1.2, 0.75, 1.0, (0.9, 1.2, 0.6, 1.5)),
    "walk": (0.8, 0.7, 0.7, (0.6, 0.8, 0.4, 1.0)),
    "amble": (0.8, 0.4, 0.5, (0.6, 0.8, 0.4, 1.0)),
}

_PROFILE = json.loads((TOOLS / "profiles" / f"{CHAR['profile']}.json").read_text())
GAME_PER_MASTER = cg.game_per_master(CHAR, _PROFILE)


def calf_gaits() -> dict[str, parts.Gait]:
    """The adult's gaits (the body's ride, the swing height) at the calf's cycles and scale; no charge."""
    adult = parts.adult_gaits(GAME_PER_MASTER, CALF_SCALE)
    return {name: dataclasses.replace(adult[name], period=period, stance=duty, brake=brake, starts=starts)
            for name, (period, duty, brake, starts) in CALF_TIMING.items()}


GAITS = calf_gaits()


def kit_for(amp: float = STYLE) -> kit.Kit:
    """The calf's planned clips at a pose-style level (amp: poses.Body)."""
    return parts.planner(poses.Body(CHAR, CALF_SCALE, amp), GAITS, PREFIX, TURN_SECONDS, TURN_FAST_SECONDS)


KIT = kit_for()
CLIPS = KIT.clips
pose_at, travel, specs, check = KIT.pose_at, KIT.travel, KIT.specs, KIT.check


def runtime() -> dict:
    """The gait table the game walks by (creature_gait_kit.Kit.runtime) and when a foot counts as standing."""
    return {**KIT.runtime(), "foot_planted_m": parts.FOOT_PLANTED_M}


if __name__ == "__main__":
    print(KIT.report(GAME_PER_MASTER))
