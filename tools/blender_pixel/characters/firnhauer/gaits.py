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

The charge's hits (charge_hit_l/r, user decision: a tusk thrust as the charge's planned stop, no foot
slides): each is the charge's stop after that strike with combat.CHARGE_HIT laid over the body, an exit "hit"
beside "stop" in the gait table (the Erzknacker's ram is the pattern).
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
import combat  # noqa: E402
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
HIT_GAIT = "charge"


def _with_hits(plan: kit.Kit, body: poses.Body) -> kit.Kit:
    """The charge's hits: the stop after each strike, its feet running out unchanged, with the tusk thrust laid
    over the body pose by pose; the blow lands on combat.CHARGE_HIT_IMPACT_POSE."""
    gait = plan.gaits[HIT_GAIT]
    beat_ms = int(round(BEAT * 1000))
    for side, strike in kit.EXITS:
        stop = plan.clips[f"{HIT_GAIT}_stop_{side}"]
        if stop.poses != len(combat.CHARGE_HIT):
            raise ValueError(f"{HIT_GAIT}_hit_{side}: the stop has {stop.poses} poses, CHARGE_HIT "
                             f"{len(combat.CHARGE_HIT)}")
        plan.add(f"{HIT_GAIT}_hit_{side}",
                 kit.Clip(plan.stop(gait, strike, stop.motion.duration), stop.poses, False, HIT_GAIT,
                          strike=strike, body=tuple(body.p(**pose) for pose in combat.CHARGE_HIT),
                          events={"impact_ms": beat_ms * combat.CHARGE_HIT_IMPACT_POSE,
                                  "recovery_ms": beat_ms * stop.poses},
                          why="the charge's hit: the feet run out as in the stop after this strike while the head "
                              "goes in low with the tusks forward, drives in, tosses up and the body comes to rest"))
    return plan


def kit_for(amp: float = STYLE) -> kit.Kit:
    """The adult's planned clips at a pose-style level (amp: poses.Body), with the charge's hits."""
    body = poses.Body(CHAR, amp=amp)
    return _with_hits(parts.planner(body, GAITS, PREFIX), body)


KIT = kit_for()
CLIPS = KIT.clips
pose_at, travel, specs, check = KIT.pose_at, KIT.travel, KIT.specs, KIT.check


def runtime() -> dict:
    """The gait table the game walks by (creature_gait_kit.Kit.runtime) with the charge's exit "hit" beside
    its "stop", and when a foot counts as standing."""
    table = KIT.runtime()
    for side, _strike in kit.EXITS:
        exits = [e for e in table["gaits"][HIT_GAIT]["exits"].values() if e["stop"] == f"{HIT_GAIT}_stop_{side}"]
        if len(exits) != 1:
            raise ValueError(f"{HIT_GAIT}: {len(exits)} exits stop with {HIT_GAIT}_stop_{side}")
        exits[0]["hit"] = f"{HIT_GAIT}_hit_{side}"
    return {**table, "foot_planted_m": parts.FOOT_PLANTED_M}


if __name__ == "__main__":
    print(KIT.report(GAME_PER_MASTER))
