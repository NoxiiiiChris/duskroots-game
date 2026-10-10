"""Erzknacker locomotion as functions of time (pure Python; locomotion quality rule, user 2026-10-01/02).

Every clip in which the beetle moves is a planned motion of its six feet (creature_gait.py): a planted foot
keeps its spot on the ground while the body moves on, so nothing slides or turns on the ground. It walks in
alternating tripods (front and hind foot of one side with the middle foot of the other). Each gait has its
loop, a start out of the stance, a stop after either tripod's strike and curves to either side; on the spot
the beetle turns in steps, calm in two small steps per tripod and, in a fight, in one quick step per tripod
(no hop). The clips are planned and searched by creature_gait_kit.Kit from the gaits below and sampled at the
world's 100 ms beat (character.json frame_durations_ms, written by tools/blender_pixel/gait_specs.py).

User decisions 2026-10-09 (Documentation/domains/entities/cave-creatures-brief.md): the walk is 0.4 m/s with
6 poses, the charge run of the ram 2.0 m/s with 4 poses; walk <-> charge get their change clips; one pivot.

The charge covers 0.8 m a cycle, more than a leg reaches with a tripod standing half of it (a front foot
reaches about 0.13 m ahead of its rest spot, a hind foot as far behind): each tripod stands 0.3 of the
cycle (two poses show it down), the body is carried on between two tripods. The body comes down until every
leg reaches its foot and thorax and body give a little toward their planted feet (creature_reach.Legs.fit);
check() refuses a pose in which a foot is out of reach.

The ram's blow is the charge's stop with the blow laid over it (`charge_hit_l` / `_r`, the gait table's exit
"hit"): the feet run out exactly as in a stop that hit nothing.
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
BEAT, KEY_GAP = cg.BEAT, cg.KEY_GAP
FL, FR, ML, MR, HL, HR = range(6)
TRIPODS = ((FL, MR, HL), (FR, ML, HR))
TRIPOD = (0.0, 0.5, 0.5, 0.0, 0.0, 0.5)    # each foot's strike in the cycle: the tripods alternate
BOB = 0.02                                 # m the body may come down for its feet before thorax or body give
BELLY_CLEAR = 0.01                         # m the belly stays off the ground in every planned pose
LIMITS = kit.Limits(max_drop=poses.BELLY_DROP - BELLY_CLEAR,
                    bob=BOB, max_bend=14, curve_bend=5, gentle_drop=0.035)
TURNS = kit.Turns(groups=TRIPODS, lift=0.07)
TURN_HEAD = 8.0                            # deg the head leads a turn or a curve
TURN_ABDOMEN = 5.0                         # deg the abdomen swings out of it
ABDOMEN_LAG = 0.2                          # cycles the abdomen swings after the shell
HEAD_COUNTER = 0.8                         # the head turns back this share of the thorax's sway (the eyes stay ahead)
FEELER_LAG = 0.15                          # cycles the antennae swing after the head
SWEEP_DROP, SWEEP_OUT = 0.3, 0.6           # antennae laid back: this share of the sweep down and outward
TWO_PI = 2.0 * math.pi


@dataclass(frozen=True)
class Gait:
    """One gait: its pace and footfalls (master m) and how the body rides it (degrees, m)."""
    speed_mps: float                 # game metres per second
    period: float                    # seconds per cycle
    lift: float                      # swing height
    starts: tuple[float, ...]        # start lengths tried in this order (s)
    stance: float = 0.5              # share of the cycle a tripod stands
    brake: float = 0.2               # s the stop brakes
    hurried: bool = False            # the gait of a beetle in a hurry: out of the stance it turns in quick steps
    crouch: float = 0.0              # the body carried this much lower than the stance
    rise: float = 0.0                # the body rises this much between two strikes
    lean: float = 0.0                # forward lean
    sway: float = 0.0                # thorax and body turn with the tripod that stands
    wag: float = 0.0                 # the abdomen swings after them
    pump: float = 0.0                # the abdomen dips with each strike
    nod: float = 0.0                 # the head dips with each strike
    low: float = 0.0                 # the head carried this much lower (the ram)
    chatter: float = 0.0             # the mandibles open between two strikes
    gape: float = 0.0                # ... and are held this far open throughout
    curl: float = 0.0                # the mandible tips curl in on each strike
    feel: float = 0.0                # the antennae swing in turn with the tripods
    sweep: float = 0.0               # ... and are laid back this far
    rattle: float = 0.0              # the wing cases lift between two strikes
    roll: float = 0.0                # the body rolls onto the side of the tripod that stands
    bob: float = BOB                 # m the body may come down for its feet before thorax or body give

    def pattern(self) -> cg.Pattern:
        return cg.Pattern(self.period, self.speed_mps / GAME_PER_MASTER, self.stance, self.lift, TRIPOD)


GAITS = {
    # the walk of a heavy grazer: the shell sways and rolls a little over each tripod, the feelers feel
    "walk": Gait(0.4, 0.6, lift=0.08, starts=(0.3, 0.6, 0.9), brake=0.3, rise=0.006, sway=3.0, wag=3.0, pump=1.5,
                 nod=2.0, chatter=2.0, curl=3.0, feel=9.0, roll=1.5),
    # the charge of the ram: low, the head down behind the mandibles, the feelers laid back, the wing cases
    # rattle; each tripod stands 0.3 of the cycle
    "charge": Gait(2.0, 0.4, lift=0.12, starts=(0.4, 0.6, 0.8, 0.2), stance=0.3, brake=0.4, hurried=True, crouch=0.02,
                   rise=0.022, lean=5.0, sway=4.0, wag=5.0, pump=3.0, nod=3.0, low=9.0, chatter=5.0, gape=10.0,
                   curl=5.0, feel=5.0, sweep=26.0, rattle=5.0, roll=2.5, bob=0.035),
}
# The ram's blow (poses.p keywords per key pose): the charge's stop with the blow laid over it. The head goes
# in low behind the mandibles, tosses up what it hit, and the beetle comes to rest. No squash here: a scaled
# COG takes every IK leg off its planted foot.
RAM_GAIT = "charge"
RAM_HIT = (
    dict(drop=0.03, lean=6, head=(-8, 0, 0), pull=-0.06, mand=16, curl=-6, feelers=(-30, 26), elytra=8),
    dict(drop=-0.01, lean=-6, thorax=(9, 0, 0), head=(14, 0, 0), pull=-0.03, mand=24, mand_lift=8, feelers=(8, 22),
         elytra=14),
    dict(drop=-0.015, lean=-8, thorax=(10, 0, 0), head=(12, 0, 0), mand=18, mand_lift=5, feelers=(18, 16), elytra=8),
    dict(lean=-3, thorax=(5, 0, 0), head=(5, 0, 0), mand=10, feelers=(12, 10), elytra=3),
    dict(drop=0.015, lean=1, head=(-2, 0, 0), mand=4, feelers=(4, 6)),
    dict(),
)


def _ride(g: Gait, p: float) -> dict:
    """The rig's pose of the body riding a gait at cycle phase p (the feet on the stance)."""
    q = p - TRIPOD[FL]
    lead = math.cos(TWO_PI * q)                   # +1 as the left tripod (front left, middle right, hind left) strikes
    air = 0.5 - 0.5 * math.cos(2.0 * TWO_PI * q)  # 1 midway between two strikes
    late = math.cos(TWO_PI * (q - ABDOMEN_LAG))           # the abdomen follows the shell a little later
    feel = math.cos(TWO_PI * (q - FEELER_LAG))
    # front and hind foot of a tripod stand on one side: the shell turns toward the other side over them
    # (the side's shoulder and hip go ahead with their feet) and the head turns back to keep the eyes ahead
    return poses.p(drop=g.crouch - g.rise * air, lean=g.lean, roll=-g.roll * lead, thorax=(0.0, 0.0, -g.sway * lead),
                   body=(0.0, 0.0, -g.sway * lead),
                   head=(-g.low - g.nod * (1.0 - air), 0.0, HEAD_COUNTER * g.sway * lead),
                   abdomen=(-g.pump * (1.0 - air), 0.0, g.wag * late), mand=g.gape + g.chatter * air,
                   curl=g.curl * (1.0 - air), feeler_l=(g.feel * feel - g.sweep * SWEEP_DROP, g.sweep * SWEEP_OUT),
                   feeler_r=(-g.feel * feel - g.sweep * SWEEP_DROP, -g.sweep * SWEEP_OUT), elytra=g.rattle * air)


def _lead_turn(pose: dict, side: float, share: float) -> None:
    """The head leads a turn while it lasts, the abdomen swings out of it."""
    head = pose.get("HEAD", {})
    was = head.get("rot", (0.0, 0.0, 0.0))
    pose["HEAD"] = {**head, "rot": (was[0], was[1], was[2] + TURN_HEAD * side * share)}
    rear = pose.get("ABDOMEN", {}).get("rot", (0.0, 0.0, 0.0))
    pose["ABDOMEN"] = {"rot": (rear[0], rear[1], rear[2] + TURN_ABDOMEN * side * share)}


def _clips() -> kit.Kit:
    planner = kit.Kit(LEGS, GAITS, TRIPOD, LIMITS, TURNS, _ride, poses.p, _lead_turn, PREFIX, "the tripods alternate")
    planner.build()
    gait = GAITS[RAM_GAIT]
    for side, strike in kit.EXITS:
        stop = planner.clips[f"{RAM_GAIT}_stop_{side}"]
        if stop.poses != len(RAM_HIT):
            raise ValueError(f"{RAM_GAIT}_hit_{side}: the stop has {stop.poses} poses, RAM_HIT {len(RAM_HIT)}")
        planner.add(f"{RAM_GAIT}_hit_{side}",
                    kit.Clip(planner.stop(gait, strike, stop.motion.duration), stop.poses, False, RAM_GAIT,
                             strike=strike, body=tuple(poses.p(**pose) for pose in RAM_HIT),
                             events={"impact_ms": 0, "recovery_ms": int(BEAT * 1000) * stop.poses},
                             why="the ram's blow: the feet run out as in the stop after this strike while the "
                                 "head goes in low, tosses up and the beetle comes to rest; the blow lands on "
                                 "the first pose"))
    return planner


KIT = _clips()
CLIPS = KIT.clips
pose_at, travel, specs, check = KIT.pose_at, KIT.travel, KIT.specs, KIT.check


def runtime() -> dict:
    """The gait table the game walks by (creature_gait_kit.Kit.runtime) with the ram's blow: the charge's
    exit "hit" beside its "stop"."""
    table = KIT.runtime()
    for side, strike in kit.EXITS:
        pose = str(kit.count(strike * GAITS[RAM_GAIT].period))
        table["gaits"][RAM_GAIT]["exits"][pose]["hit"] = f"{RAM_GAIT}_hit_{side}"
    return table


if __name__ == "__main__":
    print(KIT.report(GAME_PER_MASTER))
