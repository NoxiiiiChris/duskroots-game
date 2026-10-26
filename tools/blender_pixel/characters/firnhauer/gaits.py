"""Firnhauer locomotion as functions of time (pure Python; locomotion quality rule, user 2026-10-01/02).

Every clip in which the mammoth moves is a planned motion of its four feet (creature_gait.py): a planted foot
keeps its spot on the ground while the body moves on, so nothing slides or turns on the ground. All four
gaits are lateral-sequence four-beats like an elephant's (left hind, left fore, right hind, right fore, a
quarter cycle apart), so every foot strikes exactly on a pose in each of them; no gait has a phase in which
all four feet are off the ground. The clips are planned and searched by creature_gait_kit.Kit from the gaits
below and sampled at the world's 100 ms beat (character.json frame_durations_ms, written by
tools/blender_pixel/gait_specs.py).

User decisions 2026-10-25 (rig gate's questions, character.json decisions.gaits): slow 0.4 m/s with 28 poses
(the grazing stroll, trunk low with the scoop open), walk 0.8 m/s with 20, amble 1.6 m/s with 12 (a fast walk
without a flight phase), charge 3.0 m/s with 8; change clips for all six gait pairs both ways; standing turns
in 45 degree steps plus turn_fast_left/right, no hop; one pivot.

Duty factors (the share of a cycle a foot stands) follow measured elephants, which keep a foot down longer
than a horse at every speed: 0.75 slow, 0.7 walk, 0.55 amble, 0.4 charge. Measured on the rig v2 plan
(2026-10-26, Legs.limb_needs): every loop keeps all four feet in reach without bringing the body below the
stance.

The gait parts (footfalls, Gait, the ride, the turn's lead, the planner) are shared with the calf:
gait_parts.py.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
for _path in (str(TOOLS), str(HERE)):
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

_PROFILE = json.loads((TOOLS / "profiles" / f"{CHAR['profile']}.json").read_text())
GAME_PER_MASTER = cg.game_per_master(CHAR, _PROFILE)
GAITS = parts.adult_gaits(GAME_PER_MASTER)


def kit_for(amp: float = STYLE) -> kit.Kit:
    """The adult's planned clips at a pose-style level (amp: poses.Body)."""
    return parts.planner(poses.Body(CHAR, amp=amp), GAITS, PREFIX)


KIT = kit_for()
CLIPS = KIT.clips
pose_at, travel, specs, check = KIT.pose_at, KIT.travel, KIT.specs, KIT.check


def runtime() -> dict:
    """The gait table the game walks by (creature_gait_kit.Kit.runtime) and when a foot counts as standing."""
    return {**KIT.runtime(), "foot_planted_m": parts.FOOT_PLANTED_M}


if __name__ == "__main__":
    print(KIT.report(GAME_PER_MASTER))
