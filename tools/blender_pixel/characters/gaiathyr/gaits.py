"""Gaiathyr locomotion as functions of time (pure Python; locomotion quality rule, user 2026-10-01/02).

He walks on fists and feet. Every clip in which he moves is a planned motion (creature_gait.py) of four
limbs: a planted fist or foot keeps its spot on the ground while the body moves on, so nothing slides or turns
on the ground. Each gait has its loop, a start out of the stance and a stop after the left and after the right
foot's strike (the charge: after the fists' and after the feet's); on the spot he turns in steps of 45
degrees, the limbs in diagonal pairs. Sampled at the world's 100 ms beat (character.json frame_durations_ms,
written from here by tools/blender_pixel/gait_specs.py together with the authored clips of timeline.py).

User decisions 2026-10-02: four-beat footfall for the slow stride, the walk and the march (left foot, left
fist, right foot, right fist: three limbs always stand), the charge is a gallop (both fists, then both feet);
paces 0.45, 0.9, 1.8 and 4.2 m/s; cycles of 4.0, 3.2, 2.0 and 1.0 s.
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
import clips as authored  # noqa: E402
import creature_gait as cg  # noqa: E402
import fx_layout as fxl  # noqa: E402
import poses  # noqa: E402
import timeline  # noqa: E402
from clip_motion import burst, fx_pose, merge  # noqa: E402

CHAR = poses.CHAR
_PROFILE = json.loads((TOOLS / "profiles" / f"{CHAR['profile']}.json").read_text())
GAME_PER_MASTER = cg.game_per_master(CHAR, _PROFILE)
BEAT = cg.BEAT
REST = poses.LIMB_REST                       # fist L, fist R, foot L, foot R (poses.LIMBS)
LIMB_NAMES = ("fist_L", "fist_R", "foot_L", "foot_R")
FIST_L, FIST_R, FOOT_L, FOOT_R = range(4)    # a limb's place in REST, LIMB_NAMES and a gait's strikes
# cycle phase of each limb's strike, in the limbs' order
FOUR_BEAT = (0.25, 0.75, 0.0, 0.5)           # in time: left foot, left fist, right foot, right fist
GALLOP = (0.0, 0.1, 0.5, 0.6)                # both fists, then both feet (the right a little after the left)
STOPS = (("l", 0.0), ("r", 0.5))             # a stop begins on the left or right foot's strike (gallop: fists, feet)
STOP_CYCLES = 0.75                           # the cycle clock of a four-beat stop: the three other limbs step to rest
HEAD_LAG = 0.04                              # cycles the head bobs behind the body
WEIGHT_LAG = 0.125                           # cycles after a limb's strike that the weight starts to move onto it
REACH_LEAD = 0.05                            # cycles before a fist's strike that its shoulder is furthest forward
TURN_DEG = 45.0                              # one octant
TURN_SECONDS = 0.8                           # per octant: two steps of a diagonal pair
TURN_LIFT = 0.1
TURN_LEAN = 3.0                              # deg the body dips into a turn
TURN_HEAD = 12.0                             # deg the head leads a turn
TURN_DIP = 0.03                              # m the body sinks while it steps round
KICK = dict(lift=1.9, spread=50, heading=180)   # ground the charging fists kick up: thrown back and up
KICK_BACK = 0.5                              # m/s it flies back over the ground (it also falls behind the running body)
KICK_UP = 0.05                               # where it leaves the ground (m)
KICK_LIFE = 0.5                              # s
KICK_DEBRIS = fxl.DEBRIS_NAMES[4:8]          # two small chunks per fist


@dataclass(frozen=True)
class Gait:
    """One gait: its pace and footfalls and how the body rides it (master m, degrees)."""
    key: str                  # the game's name of the gait (runtime gaits)
    clip: str                 # its loop clip
    speed_mps: float          # game metres per second
    period: float             # seconds per cycle
    stance: float             # share of the cycle a limb stands
    lift: float               # swing height
    strikes: tuple[float, ...]
    start: float              # seconds of the start clip
    stop: float               # seconds of the stop clips
    brake: float              # seconds the body brakes in a stop
    crouch: float             # the body carried this much lower than the stance
    dip: float                # extra drop at each strike
    sway: float               # the body shifts over the limbs that stand
    hip_turn: float
    hip_roll: float
    chest_turn: float
    chest_roll: float
    lean: float               # forward bend of the spine
    lean_dip: float           # more of it as a fist strikes
    head: float               # head bob
    shrug: float              # the shoulder of a fist that bears weight rises
    reach: float              # the shoulder of a reaching arm comes forward
    toes: tuple[float, float] = (-10.0, 8.0)   # a swinging limb tips down as it lifts, up as it reaches
    bound: float = 0.0        # a gallop: the body rocks this much between the fists' and the feet's strike
    hop: float = 0.0          # and rises this much while no limb stands
    brake_over_foot: bool = True   # the stop ends over the foot that struck (False: it runs out over more steps)

    def pattern(self) -> cg.Pattern:
        return cg.Pattern(self.period, self.speed_mps / GAME_PER_MASTER, self.stance, self.lift, self.strikes)

    def gallops(self) -> bool:
        """The fists strike together, then the feet: the body rocks and hops (and kicks up ground)."""
        return self.strikes == GALLOP


GAITS = {gait.key: gait for gait in (
    # a deliberate stride for quiet scenes: every limb set down on its own, the body barely leaning
    Gait("slow", "walk_slow", 0.45, 4.0, 0.8, 0.1, FOUR_BEAT, start=2.4, stop=2.4, brake=2.4, crouch=0.05,
         dip=0.02, sway=0.09, hip_turn=4.0, hip_roll=2.5, chest_turn=5.0, chest_roll=3.0, lean=2.0, lean_dip=1.5,
         head=2.0, shrug=4.0, reach=5.0),
    # the heavy walk: four separate impacts per cycle, the trunk swinging over the limbs that stand
    Gait("walk", "walk_heavy", 0.9, 3.2, 0.75, 0.14, FOUR_BEAT, start=1.8, stop=1.8, brake=1.8, crouch=0.09,
         dip=0.035, sway=0.08, hip_turn=6.0, hip_roll=3.0, chest_turn=7.0, chest_roll=3.5, lean=4.0, lean_dip=2.5,
         head=3.0, shrug=5.0, reach=8.0),
    # a brisk march: long driving strides, the body leaning into them
    Gait("march", "march", 1.8, 2.0, 0.6, 0.2, FOUR_BEAT, start=1.0, stop=1.2, brake=1.2, crouch=0.11,
         dip=0.05, sway=0.06, hip_turn=8.0, hip_roll=4.0, chest_turn=9.0, chest_roll=4.0, lean=8.0, lean_dip=3.5,
         head=4.0, shrug=6.0, reach=11.0, toes=(-14.0, 10.0)),
    # the charge: a gallop, the fists crash down together, the hind legs spring after them
    Gait("charge", "charge", 4.2, 1.0, 0.35, 0.3, GALLOP, start=0.8, stop=1.2, brake=0.8, crouch=0.1,
         dip=0.07, sway=0.0, hip_turn=0.0, hip_roll=0.0, chest_turn=0.0, chest_roll=0.0, lean=6.0, lean_dip=0.0,
         head=5.0, shrug=7.0, reach=10.0, toes=(-18.0, 14.0), bound=9.0, hop=0.12, brake_over_foot=False),
)}
DEFAULT_GAIT = "walk"
# the quarter and eighth turns on the spot: name -> (degrees to the left, pairs of limbs in stepping order)
TURNS = {"turn_left_45": (TURN_DEG, 1, ((0, 3), (1, 2))), "turn_right_45": (-TURN_DEG, 1, ((1, 2), (0, 3))),
         "turn_left_90": (2 * TURN_DEG, 2, ((0, 3), (1, 2))), "turn_right_90": (-2 * TURN_DEG, 2, ((1, 2), (0, 3)))}


@dataclass(frozen=True)
class Clip:
    motion: cg.Motion
    poses: int
    loop: bool
    gait: str = ""                 # the gait whose body motion the clip shows
    strike: float = 0.0            # the cycle phase the clip starts on
    enters: tuple | None = None    # (loop clip, loop pose) the clip leads into
    travel: bool = False           # the game moves the body by the clip's travel
    why: str = ""

    def starts(self) -> list[float]:
        return [BEAT * i for i in range(self.poses)]


def _count(seconds: float) -> int:
    return int(round(seconds / BEAT))


def _start(gait: Gait, loop: cg.Motion) -> cg.Motion:
    """Out of the stance into the gait. A limb that keeps standing through the whole start has to be where
    the loop's first pose has it, so the body covers exactly that way meanwhile; the limbs that step are set
    down where the loop has them (join)."""
    pattern = gait.pattern()
    free = cg.start(REST, pattern, gait.start, join=True)
    samples = [BEAT * i for i in range(_count(gait.start) + 1)]
    standing = [k for k in range(len(REST)) if all(free.feet(t)[k].planted for t in samples)]
    ways = {round(-loop.feet(0.0)[k].forward, 6) for k in standing}
    if len(ways) > 1:
        raise ValueError(f"{gait.clip}_start: {len(standing)} limbs stand through it at different places in the loop; "
                         "pick another start length")
    return cg.start(REST, pattern, gait.start, ways.pop(), join=True) if ways else free


def _clips() -> dict[str, Clip]:
    clips = {}
    for gait in GAITS.values():
        pattern = gait.pattern()
        name, count = gait.clip, _count(gait.period)
        pace = f"{gait.speed_mps} m/s, {round(gait.speed_mps * gait.period, 2)} m per cycle"
        clips[name] = Clip(cg.loop(REST, pattern), count, True, gait.key, travel=True,
                           why=f"{count} poses at the world's 100 ms beat: {pace}; in place, the game moves the "
                               "body by the travel of the planted limbs")
        clips[f"{name}_start"] = Clip(_start(gait, clips[name].motion), _count(gait.start), False, gait.key,
                                      enters=(name, 0), travel=True,
                                      why="out of the stance: the body gathers speed, the first limbs step out and "
                                          "the clip ends on the loop's first pose")
        for side, strike in STOPS:
            over = pattern.reach() if gait.brake_over_foot else None
            cycles = STOP_CYCLES if gait.brake_over_foot else None
            clips[f"{name}_stop_{side}"] = Clip(cg.stop(REST, pattern, strike, gait.brake, gait.stop, over, cycles),
                                                _count(gait.stop), False, gait.key, strike=strike, travel=True,
                                                why="out of the gait after this strike: the body brakes, every "
                                                    "limb not at rest takes a last step into the stance")
    for name, (angle, rounds, order) in TURNS.items():
        seconds = TURN_SECONDS * rounds
        clips[name] = Clip(cg.step_turn(REST, angle, seconds, TURN_LIFT, order, rounds), _count(seconds), False,
                           why=f"{abs(angle):.0f} degrees on the spot in steps of 45: a fist and the opposite foot "
                               "step round together, then the other pair; a limb only turns in the air")
    return clips


CLIPS = _clips()


def _walk_body(g: Gait, p: float) -> dict:
    """The body riding a four-beat gait at cycle phase p: the four strikes a quarter cycle apart, the left
    and the right limb of a pair half a cycle."""
    turn = 2.0 * math.pi
    foot_l, fist_l, fist_r = g.strikes[FOOT_L], g.strikes[FIST_L], g.strikes[FIST_R]
    foot = math.cos(turn * (p - foot_l))                    # +1 as the left foot strikes, -1 as the right
    fist = math.cos(turn * (p - fist_l))                    # +1 as the left fist strikes
    hind = math.sin(turn * (p - foot_l - WEIGHT_LAG))       # +1: the weight on the left foot (the right one swings)
    fore = math.sin(turn * (p - fist_l - WEIGHT_LAG))       # +1: the weight on the left fist
    strike = 0.5 + 0.5 * math.cos(4.0 * turn * (p - foot_l))   # 1 at each of the four strikes
    fist_strike = 0.5 + 0.5 * math.cos(2.0 * turn * (p - fist_l))
    return merge(
        poses.body(rise=-g.crouch - g.dip * strike, sway=g.sway * 0.5 * (hind + fore),
                   pelvis=(0, -g.hip_turn * foot, -g.hip_roll * hind),
                   spine=(g.lean + g.lean_dip * fist_strike, g.hip_turn * foot - g.chest_turn * fist,
                          g.hip_roll * hind - g.chest_roll * fore),
                   head=(-0.5 * g.lean + g.head * math.cos(4.0 * turn * (p - foot_l - HEAD_LAG)),
                         0.6 * g.chest_turn * fist, 0)),
        poses.shoulders(shrug_l=g.shrug * max(0.0, fore), shrug_r=g.shrug * max(0.0, -fore),
                        fwd_l=g.reach * max(0.0, math.cos(turn * (p - fist_l + REACH_LEAD))),
                        fwd_r=g.reach * max(0.0, math.cos(turn * (p - fist_r + REACH_LEAD)))))


def _gallop_body(g: Gait, p: float) -> dict:
    """The body riding the gallop at cycle phase p: the fists strike, half a cycle later the feet."""
    turn = 2.0 * math.pi
    q = p - g.strikes[FIST_L]
    rock = math.cos(turn * q)                       # +1 as the fists strike, -1 as the feet
    strike = 0.5 + 0.5 * math.cos(2.0 * turn * q)
    air = 0.5 - 0.5 * math.cos(2.0 * turn * (q - g.stance / 2.0))   # 1 between the fists' and the feet's stance
    return merge(
        poses.body(rise=-g.crouch - g.dip * strike + g.hop * air, pelvis=(g.lean + g.bound * rock, 0, 0),
                   spine=(0.5 * g.bound * rock, 0, 0),
                   head=(-g.lean - 0.8 * g.bound * rock + g.head * math.cos(turn * (p - HEAD_LAG)), 0, 0),
                   jaw=4.0 * strike),
        poses.shoulders(shrug=g.shrug * max(0.0, rock), fwd=g.reach * max(0.0, -rock)))


def body_pose(gait: Gait, phase: float) -> dict:
    return _gallop_body(gait, phase) if gait.gallops() else _walk_body(gait, phase)


def _kicks_ground(clip: Clip) -> bool:
    """The gallop's loop shows the ground its fists kick up (in the game the starts and stops raise their dust
    through the footfalls)."""
    return bool(clip.gait) and clip.loop and GAITS[clip.gait].gallops()


def _kicks(gait: Gait, phase: float) -> dict:
    """Ground kicked up behind each fist of the charge as it strikes."""
    out = {}
    pattern = gait.pattern()
    for k, names in ((FIST_L, KICK_DEBRIS[:2]), (FIST_R, KICK_DEBRIS[2:])):
        since = ((phase - gait.strikes[k]) % 1.0) * gait.period
        spot = (-REST[k][0], -REST[k][1] - pattern.reach(), KICK_UP)   # where the fist struck (x, y, z)
        out.update(burst(names, since, 0.0, spot, speed=pattern.speed + KICK_BACK, life=KICK_LIFE, **KICK))
    return out


def pose_at(name: str, t: float) -> dict:
    """The whole rig's pose of a planned clip at `t` seconds (with the charge's kicked-up ground)."""
    clip = CLIPS[name]
    motion = clip.motion
    stance = poses.stance()
    if clip.gait:
        gait = GAITS[clip.gait]
        pose = cg.blend(body_pose(gait, motion.phase(t)), stance, motion.stand(t))
        toes = gait.toes
    else:  # a turn on the spot: the body dips and leans into it, the head leads
        share = math.sin(math.pi * min(t / motion.duration, 1.0))
        side = math.copysign(1.0, motion.turn)
        pose = merge(poses.body(rise=-TURN_DIP * share, spine=(2.0 * share, 0, -TURN_LEAN * side * share),
                                head=(0, TURN_HEAD * side * share, 0)), poses.shoulders())
        toes = GAITS[DEFAULT_GAIT].toes
    pose = poses.turned(pose, motion.body(t)[2])
    pose.update(poses.planned_limbs(motion.feet(t), toes))
    if _kicks_ground(clip):
        pose = merge(pose, fx_pose(**_kicks(GAITS[clip.gait], motion.phase(t))))
    return pose


def travel(name: str) -> list[float]:
    """Master metres the body moves forward from each key pose to the next (his gaits run straight)."""
    clip = CLIPS[name]
    return [round(forward, 5) for forward, _ in clip.motion.travel(clip.starts())]


def _semantics(clip: Clip) -> list[str]:
    """What each key pose shows: the limbs that strike on it, else the poses since the last strike."""
    names, last, since = [], "start" if clip.gait else "turn", 0
    for t in clip.starts():
        now = clip.motion.feet(t)
        if t > 0.0:
            before = clip.motion.feet(t - cg.DT)
            struck = [LIMB_NAMES[k] for k, f in enumerate(now) if f.planted and not before[k].planted]
        else:  # a loop or a stop begins on a strike; a start and a turn begin in the stance
            on = clip.gait and clip.motion.stand(0.0) < 1.0
            struck = [LIMB_NAMES[k] for k, s in enumerate(GAITS[clip.gait].strikes) if s == clip.strike] if on else []
        if struck:
            last, since = "strike_" + "_".join(struck), 0
        names.append(last if since == 0 else f"{last}.{since}")
        since += 1
    return names


def specs() -> dict:
    """character.json "animations" entries of every clip authored as a function of time: the planned
    locomotion here and the authored clips of timeline.py."""
    out = {name: spec for name, spec in timeline.specs().items() if name in authored.CLIPS}
    for name, clip in CLIPS.items():
        spec = timeline.spec_entry(name, clip.poses, clip.loop, _semantics(clip), clip.why)
        if clip.travel:
            spec["travel"] = True
        if _kicks_ground(clip):
            spec["fx"] = KICK_DEBRIS
            spec["fx_ground"] = True
        out[name] = spec
    return out


def runtime() -> dict:
    """The gait table of the game's Ancient actor (library.json runtime): per gait its loop, its start and the
    stops after either strike; the turn clips with their octants (OctantFacing.DIRECTIONS runs clockwise)."""
    gaits = {g.key: {"loop": g.clip, "start": f"{g.clip}_start", "stops": [f"{g.clip}_stop_{s}" for s, _ in STOPS],
                     "speed_mps": g.speed_mps} for g in GAITS.values()}
    turns = {name: round(-angle / TURN_DEG) for name, (angle, _, _) in TURNS.items()}
    return {"gaits": gaits, "default_gait": DEFAULT_GAIT, "turns": turns, "rest_clip": "stance",
            "idle_clip": "idle_ambient",
            "gaits_note": "a gait: its loop, the start out of the rest clip and the stops (each begins on the loop "
                          "pose of the same frame semantic, a strike: _l after the left foot's, _r after the right "
                          "foot's; the charge: after the fists' and after the feet's)"}


def check() -> list[str]:
    """Every planned clip's limbs: no slide inside a clip, none where two clips meet or a loop closes, and
    every one-shot that ends in the stance ends on the rest spots. Returns the faults."""
    faults = [f"{name}: timeline.py has the clip, no clip module moves it"
              for name in timeline.CLIPS if name not in authored.CLIPS]
    faults += [f"{name}: a clip module moves it, timeline.py does not have it"
               for name in authored.CLIPS if name not in timeline.CLIPS]
    return faults + cg.clip_faults(CLIPS, lambda gait: GAITS[gait].clip)


if __name__ == "__main__":
    for clip_name, clip_ in CLIPS.items():
        total = round(sum(travel(clip_name)) * GAME_PER_MASTER, 3)
        print(f"{clip_name:20s} {clip_.poses:3d} poses  travel {total:6.3f} game m  {' '.join(_semantics(clip_))}")
    print("\n".join(check()) or "all clips: planted limbs stay put")
