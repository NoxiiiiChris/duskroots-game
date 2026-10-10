"""Hohlspinne locomotion as functions of time (pure Python; locomotion quality rule, user 2026-10-01/02).

Every clip in which the spider moves is a planned motion of its eight feet (creature_gait.py): a planted
foot keeps its spot on the ground while the body moves on, so nothing slides or turns on the ground. It
walks in alternating fours (the first and third leg of one side with the second and fourth of the other).
Each gait has its loop, a start out of the stance, a stop after either four's strike and curves to either
side; on the spot the spider turns in steps, calm in two small steps per four and, in a fight, in one quick
step per four (no hop). The clips are planned and searched by creature_gait_kit.Kit from the gaits below and
sampled at the world's 100 ms beat (character.json frame_durations_ms, written by
tools/blender_pixel/gait_specs.py).

User decisions 2026-10-09 (Documentation/domains/entities/cave-creatures-brief.md): the creep is 0.6 m/s
with 8 poses, the scuttle 2.6 m/s with 4 poses; creep <-> scuttle get their change clips; one pivot; no step
sound of its own.

The scuttle covers 1.04 m a cycle, more than a leg reaches with a four standing half of it (a front foot
reaches about 0.22 m ahead of its rest spot): each four stands 0.35 of the cycle (two poses show it down),
the body is carried on between two fours. The body comes down until every leg reaches its foot and the fore
body gives a little toward its planted feet (creature_reach.Legs.fit); check() refuses a pose in which a
foot is out of reach.
"""
from __future__ import annotations

import json
import math
import sys
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
for _path in (str(TOOLS), str(HERE)):
    if _path not in sys.path:
        sys.path.insert(0, _path)
import creature_gait as cg  # noqa: E402
import creature_gait_kit as kit  # noqa: E402
import poses  # noqa: E402

CHAR = poses.CHAR
LEGS = poses.LEGS
PREFIX = CHAR["prefix"]
_PROFILE = json.loads((TOOLS / "profiles" / f"{CHAR['profile']}.json").read_text())
GAME_PER_MASTER = cg.game_per_master(CHAR, _PROFILE)
KEY_GAP = cg.KEY_GAP
L1, R1, L2, R2, L3, R3, L4, R4 = range(8)
FOURS = ((L1, R2, L3, R4), (R1, L2, R3, L4))
STRIKES = (0.0, 0.5, 0.5, 0.0, 0.0, 0.5, 0.5, 0.0)     # each foot's strike in the cycle: the fours alternate
BOB = 0.03                                 # m the body may come down for its feet before the fore body gives
BELLY_CLEAR = 0.05                         # m the belly stays off the ground in every planned pose
LIMITS = kit.Limits(max_drop=poses.BELLY_DROP - BELLY_CLEAR,
                    bob=BOB, max_bend=12, curve_bend=5, gentle_drop=0.05)
TURNS = kit.Turns(groups=FOURS, lift=0.12)
TURN_LEAD = 5.0                            # deg the fore body leads a turn or a curve
TURN_ABDOMEN = 7.0                         # deg the abdomen swings out of it
ABDOMEN_LAG = 0.18                         # cycles the abdomen swings after the fore body
TWO_PI = 2.0 * math.pi


@dataclass(frozen=True)
class Gait:
    """One gait: its pace and footfalls (master m) and how the body rides it (degrees, m)."""
    speed_mps: float                 # game metres per second
    period: float                    # seconds per cycle
    lift: float                      # swing height
    starts: tuple[float, ...]        # start lengths tried in this order (s)
    stance: float = 0.5              # share of the cycle a four stands
    brake: float = 0.2               # s the stop brakes
    hurried: bool = False            # the gait of a spider in a hurry: out of the stance it turns in quick steps
    crouch: float = 0.0              # the body carried this much lower than the stance
    rise: float = 0.0                # the body rises this much between two strikes
    lean: float = 0.0                # forward lean
    sway: float = 0.0                # the fore body turns with the four that stands
    wag: float = 0.0                 # the abdomen swings after it
    bounce: float = 0.0              # the abdomen dips with each strike
    carry: float = 0.0               # ... and is carried this much higher
    feel: float = 0.0                # the feelers reach out in turn with the fours
    tuck: float = 0.0                # ... and are drawn in this far
    bare: float = 0.0                # the jaws are pushed forward this far
    bob: float = BOB                 # m the body may come down for its feet before the fore body gives

    def pattern(self) -> cg.Pattern:
        return cg.Pattern(self.period, self.speed_mps / GAME_PER_MASTER, self.stance, self.lift, STRIKES)


GAITS = {
    # the creep of a lurking hunter: slow and even, the feelers feel ahead in turn, the abdomen sways behind
    "creep": Gait(0.6, 0.8, lift=0.12, starts=(0.4, 0.8, 0.6, 1.2), brake=0.3, rise=0.014, sway=2.0, wag=3.5,
                  bounce=2.5, feel=14.0),
    # the scuttle of the attack: low and leaning in, the abdomen carried high, the feelers tucked, the jaws
    # bared; each four stands 0.35 of the cycle
    "scuttle": Gait(2.6, 0.4, lift=0.17, starts=(0.2, 0.4, 0.6, 0.8), stance=0.35, brake=0.4, hurried=True,
                    crouch=0.05, rise=0.025, lean=4.0, sway=3.0, wag=5.0, bounce=4.0, carry=9.0, tuck=16.0,
                    bare=14.0, bob=0.07),
}


def _ride(g: Gait, p: float) -> dict:
    """The rig's pose of the body riding a gait at cycle phase p (the feet on the stance)."""
    q = p - STRIKES[L1]
    lead = math.cos(TWO_PI * q)                   # +1 as the four of the left front foot strikes
    air = 0.5 - 0.5 * math.cos(2.0 * TWO_PI * q)  # 1 midway between two strikes
    late = math.cos(TWO_PI * (q - ABDOMEN_LAG))   # the abdomen follows the fore body a little later
    # the front foot that has just struck draws its side of the fore body ahead; the feeler of that side
    # reaches out with it
    return poses.p(drop=g.crouch - g.rise * air, lean=g.lean, prosoma=(0.0, 0.0, -g.sway * lead),
                   abdomen=(g.carry - g.bounce * (1.0 - air), 0.0, g.wag * late), jaws=g.bare,
                   palp_l=(g.feel * max(lead, 0.0) - g.tuck, 0.0), palp_r=(g.feel * max(-lead, 0.0) - g.tuck, 0.0),
                   palp_tips=g.tuck)


def _lead_turn(pose: dict, side: float, share: float) -> None:
    """The fore body leads a turn while it lasts, the abdomen swings out of it."""
    for bone, lead in (("PROSOMA", TURN_LEAD), ("ABDOMEN", TURN_ABDOMEN)):
        was = pose.get(bone, {}).get("rot", (0.0, 0.0, 0.0))
        pose[bone] = {**pose.get(bone, {}), "rot": (was[0], was[1], was[2] + lead * side * share)}


def _clips() -> kit.Kit:
    planner = kit.Kit(LEGS, GAITS, STRIKES, LIMITS, TURNS, _ride, poses.p, _lead_turn, PREFIX, "the fours alternate")
    planner.build()
    return planner


KIT = _clips()
CLIPS = KIT.clips
pose_at, travel, specs, runtime, check = KIT.pose_at, KIT.travel, KIT.specs, KIT.runtime, KIT.check


if __name__ == "__main__":
    print(KIT.report(GAME_PER_MASTER))
