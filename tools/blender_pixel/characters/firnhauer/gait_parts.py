"""The Firnhauer's and its calf's gait parts (pure Python; locomotion quality rule, user 2026-10-01/02): the
footfalls, a gait as data, how the body rides it, how a turn is led, and the planner that hands them to
creature_gait_kit.Kit. characters/firnhauer/gaits.py plans the adult with them, characters/firnhauer_calf/
gaits.py the calf (its own paces and turns, the adult's ride at CALF_SCALE).

Every gait is a lateral-sequence four-beat like an elephant's (left hind, left fore, right hind, right fore, a
quarter cycle apart), so every foot strikes exactly on a pose when a cycle's poses divide by four; no gait has
a phase in which all four feet are off the ground. Duty factors (the share of a cycle a foot stands) follow
measured elephants, which keep a foot down longer than a horse at every speed.

Pose style (user 2026-10-26, pose-style test sheet): deutlich for both, STYLE is the pose parts' amplitude
(poses.Body.amp) the gaits are planned at.
"""
from __future__ import annotations

import dataclasses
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

FL, FR, HL, HR = range(4)                    # rig_setup.plan limbs order
STRIKES = (0.25, 0.75, 0.0, 0.5)             # lateral sequence: left hind, left fore, right hind, right fore
DIAGONALS = ((FL, HR), (FR, HL))             # the pairs that step together in a turn on the spot (left first)
TWO_PI = 2.0 * math.pi
ROLL_PEAK = 0.475         # cycle phase at which both left feet stand longest: the body banks over them
NOD_LAG = 0.05            # cycles after a fore foot's strike that the head is lowest
TRUNK_LAG = 0.2           # cycles the trunk swings after the shoulders
TAIL_LAG = 0.3            # cycles the tail swings after the hips
TAIL_WAVE_LAG = 0.15      # ... and its wave runs this much later again
TURN_HEAD, TURN_NECK = 10.0, 5.0             # deg head and neck lead a turn or a curve
TURN_TRUNK = 12.0         # deg the trunk swings into it
TURN_TAIL = 10.0          # deg the tail swings out of it
EXTRA_DROP = 0.03         # adult master m (2 cm) the body may come down for its feet below the deepest gait's
                          # own carriage (the charge's crouch and dip, scaled by the pose-style level)
GENTLE_DROP = 0.05        # ... the drop a gait change or a curve is looked for with first
BOB = 0.02                # ... the body comes down for its feet before a girdle gives (outside a gait)
TURN_LIFT = 0.2           # adult master m a foot lifts stepping round on the spot
TURN_SECONDS = 1.6        # the adult's octant calm: each diagonal pair steps twice, 4 poses a step
TURN_FAST_SECONDS = 0.6   # ... in a fight: each pair steps once, 3 poses a step
CHANGE_SECONDS = (0.8, 1.2, 1.6, 2.0, 0.6, 2.4, 2.8)   # a gait change takes the first length that joins both loops
FOOT_PLANTED_M = 0.001    # game m: a foot this close to the ground stands (runtime.foot_planted_m); the lowest
                          # planned swing pose holds a foot 1.8 mm up (adult walk_to_charge), the calf's 2.7 mm
STYLE = 1.3               # the gaits' pose-style level (poses.Body.amp): deutlich (user 2026-10-26, pose-style sheet)
CURVE_SETTLE = 0.75       # cycles before a curve's end its turn is complete: the slow gait's feet stand 0.75 of a
                          # cycle, and a foot set down while the body still turns would stand off the loop


@dataclass(frozen=True)
class Gait:
    """One gait: its pace and footfalls and how the body rides it (adult master m, degrees; `scale` turns
    the adult's distances into the rig's, `per_master` is game m per master m)."""
    speed_mps: float                 # game metres per second
    period: float                    # seconds per cycle
    stance: float                    # duty factor: share of the cycle a foot stands
    lift: float                      # swing height
    starts: tuple[float, ...]        # start lengths tried in this order (s)
    brake: float = 1.0               # s the stop brakes: longer than a foot stands (stance x period), so every
                                     # foot planted at the exit strike lifts once more before the body halts
    hurried: bool = False            # the gait of a mammoth in a hurry: out of it, it turns in quick steps
    crouch: float = 0.0              # the body carried this much lower than the stance
    rise: float = 0.0                # ... and coming down this much more between two vaults (twice a cycle)
    lean: float = 0.0                # forward lean
    roll: float = 0.0                # the body banks over the side whose two feet stand
    sway: float = 0.0                # the withers turn with it
    head: float = 0.0                # head carriage (+ up)
    nod: float = 0.0                 # the head dips after each fore foot's strike
    trunk_curl: float = 0.0          # the trunk carried curled forward and up
    trunk_bounce: float = 0.0        # ... swinging up after each fore foot's strike
    trunk_swing: float = 0.0         # the trunk swings from side to side once a cycle
    scoop: float = 0.0               # the scoop folded up (+) or opened down (-)
    ears: tuple = (0.0, 0.0)         # (laid back, spread)
    ear_flap: float = 0.0            # the ears flap out and in once a cycle
    tail: tuple = (0.0, 0.0)         # (lifted back, swing)
    tail_wave: float = 0.0
    scale: float = 1.0
    per_master: float = 1.0
    amp: float = 1.0                 # the pose-style level the ride is drawn at (poses.Body.amp)
    extra_bob: float = 0.02          # adult m the body may come down for its feet before a girdle gives

    def pattern(self) -> cg.Pattern:
        return cg.Pattern(self.period, self.speed_mps / self.per_master, self.stance, self.lift * self.scale,
                          STRIKES)

    @property
    def bob(self) -> float:
        """Below the rig's rest height (the kit's measure): the stance, the gait's crouch and dip, then this."""
        return (poses.STANCE_DROP + (self.crouch + self.rise) * self.amp + self.extra_bob) * self.scale


def adult_gaits(per_master: float, scale: float = 1.0) -> dict[str, Gait]:
    common = dict(scale=scale, per_master=per_master)
    return {
        # the grazing stroll: head and trunk low, the scoop open, the trunk sweeps the snow from side to side
        "slow": Gait(0.4, 2.8, 0.75, 0.15, starts=(2.1, 2.8, 1.4, 3.5), brake=2.2, crouch=0.03, rise=0.015,
                     lean=3.0, roll=1.0, sway=1.0, head=-8.0, nod=1.0, trunk_curl=4.0, trunk_bounce=1.0,
                     trunk_swing=12.0, scoop=-25.0, ears=(0.0, 4.0), ear_flap=3.0, tail=(2.0, 6.0), tail_wave=4.0,
                     **common),
        # the walk: an easy roll, the trunk swinging like a pendulum, the ears flapping now and then
        "walk": Gait(0.8, 2.0, 0.7, 0.2, starts=(1.5, 2.0, 1.0, 2.5), brake=1.5, rise=0.025, roll=1.5, sway=1.5,
                     nod=2.0, trunk_curl=4.0, trunk_bounce=3.0, trunk_swing=7.0, ears=(0.0, 6.0), ear_flap=4.0,
                     tail=(4.0, 10.0), tail_wave=6.0, **common),
        # the amble: quicker and lower, the trunk carried higher, the ears half laid back
        "amble": Gait(1.6, 1.2, 0.55, 0.26, starts=(1.2, 0.9, 1.5, 0.6), brake=0.8, crouch=0.03, rise=0.035,
                      lean=2.0, roll=2.0, sway=2.0, head=-2.0, nod=3.0, trunk_curl=10.0, trunk_bounce=5.0,
                      trunk_swing=6.0, ears=(10.0, 4.0), ear_flap=6.0, tail=(12.0, 10.0), tail_wave=8.0, **common),
        # the charge: low, the head down behind the tusks, the trunk curled up out of the way, the ears laid
        # back, the tail up
        "charge": Gait(3.0, 0.8, 0.4, 0.3, starts=(1.2, 0.8, 1.6, 0.6), brake=0.8, hurried=True, crouch=0.12,
                       rise=0.05, lean=5.0, roll=2.5, sway=2.0, head=-10.0, nod=4.0, trunk_curl=14.0,
                       trunk_bounce=6.0, trunk_swing=4.0, scoop=10.0, ears=(30.0, -6.0), ear_flap=3.0,
                       tail=(30.0, 6.0), tail_wave=6.0, extra_bob=0.04, **common),
    }


def ride(body: poses.Body, g: Gait, p: float) -> dict:
    """The rig's pose of the body riding a gait at cycle phase p (0 = the left hind foot's strike; the feet
    on the stance)."""
    bank = math.cos(TWO_PI * (p - ROLL_PEAK))                       # +1 while both left feet stand
    vault = 0.5 - 0.5 * math.cos(2.0 * TWO_PI * (p - STRIKES[FL] - g.stance / 2.0))   # 0 high over a fore foot
    nod = 0.5 + 0.5 * math.cos(2.0 * TWO_PI * (p - STRIKES[FL] - NOD_LAG))            # 1 just after its strike
    swing = math.sin(TWO_PI * (p - TRUNK_LAG))
    tail = math.sin(TWO_PI * (p - TAIL_LAG))
    return body.p(drop=g.crouch + g.rise * vault, lean=g.lean, roll=-g.roll * bank,
                  withers=(0.0, 0.0, g.sway * bank), head=(g.head - g.nod * nod, 0.0, 0.0),
                  trunk=(g.trunk_curl + g.trunk_bounce * (1.0 - nod), g.trunk_swing * swing), scoop=g.scoop,
                  ears=(g.ears[0], g.ears[1] + g.ear_flap * math.sin(TWO_PI * p)),
                  tail=(g.tail[0], g.tail[1] * tail), tail_wave=g.tail_wave * math.sin(TWO_PI * (p - TAIL_LAG - TAIL_WAVE_LAG)))


def _turned_rot(pose: dict, bone: str, add_z: float) -> None:
    was = pose.get(bone, {})
    rot = was.get("rot", (0.0, 0.0, 0.0))
    pose[bone] = {**was, "rot": (rot[0], rot[1], rot[2] + add_z)}


def lead_turn(body: poses.Body, pose: dict, side: float, share: float) -> None:
    """Head, neck and trunk lead a turn while it lasts, the tail swings out of it (side +1 = left)."""
    k = side * share * body.amp
    _turned_rot(pose, "HEAD", TURN_HEAD * k)
    _turned_rot(pose, "NECK", TURN_NECK * k)
    for bone, curl in zip(poses.TRUNK, poses.TRUNK_CURL_SHARE):
        _turned_rot(pose, bone, TURN_TRUNK * curl * k)
    for bone, share_ in zip(poses.TAIL, poses.TAIL_SHARE):
        _turned_rot(pose, bone, -TURN_TAIL * share_ * k)


def planner(body: poses.Body, gaits: dict[str, Gait], prefix: str, turn_seconds: float = TURN_SECONDS,
            turn_fast_seconds: float = TURN_FAST_SECONDS) -> kit.Kit:
    """The planned clips of one rig: the kit's standard set, gait changes between every pair of gaits; the
    turns on the spot last `turn_seconds` calm, `turn_fast_seconds` in a fight."""
    s = body.scale
    gaits = {name: dataclasses.replace(g, amp=body.amp) for name, g in gaits.items()}
    carriage = max(g.crouch + g.rise for g in gaits.values()) * body.amp
    limits = kit.Limits(max_drop=(poses.STANCE_DROP + carriage + EXTRA_DROP) * s, bob=(poses.STANCE_DROP + BOB) * s,
                        max_bend=10, curve_bend=5, gentle_drop=(poses.STANCE_DROP + GENTLE_DROP) * s,
                        change_seconds=CHANGE_SECONDS, curve_settle=CURVE_SETTLE)
    turns = kit.Turns(groups=DIAGONALS, lift=TURN_LIFT * s, seconds=turn_seconds, rounds=2,
                      fast_seconds=turn_fast_seconds)
    plan = kit.Kit(body.legs, gaits, STRIKES, limits, turns, lambda g, p: ride(body, g, p), body.p,
                   lambda pose, side, share: lead_turn(body, pose, side, share), prefix,
                   "lateral-sequence four-beat: left hind, left fore, right hind, right fore")
    # user 2026-10-25: a change clip of its own for every pair of gaits, both ways (the kit's default only
    # joins calm and hurried gaits)
    plan.changes = tuple((a, b) for a in gaits for b in gaits if a != b)
    plan.build()
    return plan
