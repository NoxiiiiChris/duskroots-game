"""Kiesel-Molch locomotion as functions of time (pure Python; locomotion quality rule, user 2026-10-01/02).

Every clip in which the newt moves is a planned motion of its four feet (creature_gait.py): a planted foot
keeps its spot on the ground while the body moves on, so nothing slides or turns on the ground. Each gait has
its loop, a start out of the stance, a stop after either of its two exit strikes and curves to either side; on
the spot the newt turns in steps (diagonal pairs) or, in a fight, with a heavy hop. Sampled at the world's
100 ms beat (character.json frame_durations_ms, written from here by tools/blender_pixel/gait_specs.py).

User decisions 2026-10-06: the walk stays 0.5 m/s, built with 6 and with 8 poses for the user's pick (a creep
in diagonal pairs: the spine snakes, shoulders and hips swing with their legs); the ram sprint of 2.0 m/s
becomes a planned gait, built as a bound (the front pair, a flight, the hind pair, a flight) and as a running
trot (diagonal pairs with a flight between them) for the user's pick; calm it turns in steps, in a fight with
the hop.

The legs are short (0.37 and 0.40 m) and the hind legs stand at 92 % of their length at rest: the girdles
swing with the legs (the ride's sway and swing) and the body comes down until every leg reaches its foot
(poses.body_drop), which is the gaits' bob; check() refuses a pose in which a foot is out of reach.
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
import poses  # noqa: E402

CHAR = poses.CHAR
PREFIX = CHAR["prefix"]
_PROFILE = json.loads((TOOLS / "profiles" / f"{CHAR['profile']}.json").read_text())
GAME_PER_MASTER = cg.game_per_master(CHAR, _PROFILE)
BEAT, KEY_GAP, JOIN_EPS = cg.BEAT, cg.KEY_GAP, cg.JOIN_EPS
REST = poses.FOOT_REST                     # front left, front right, hind left, hind right (poses.LIMBS)
FL, FR, HL, HR = range(4)
LIMB_NAMES = poses.LIMBS
EXITS = (("l", 0.0), ("r", 0.5))           # the cycle phases a gait may be left on (a stop, a curve, a change)
TURN_DEG = 45.0                            # one octant
TURN_SECONDS = 0.4                         # per octant: the two diagonal pairs step round one after the other
TURN_LIFT = 0.04
TURN_PAIRS = ((FL, HR), (FR, HL))
TURN_NECK = 10.0                           # deg the neck leads a turn or a curve
TURN_TAIL = 8.0                            # deg per bone the tail swings out of a turn
STOP_SEARCH_CYCLES = 2.0                   # a stop is looked for up to this many cycles after the brake
MAX_DROP = 0.09                            # m the body may come down for its feet (below: the pose is refused)
BOB = 0.04                                 # m of it a turn on the spot may use before a girdle turns toward its foot
MAX_BEND = 30                              # deg a girdle may turn for it, beside the gait's own sway and swing
CHANGE_DROP = 0.05                         # ... in a gait change, if a clock run can do with it
NECK_COUNTER = 0.7                         # the neck turns back this share of the chest's sway (the eyes stay ahead)
TWO_PI = 2.0 * math.pi


@dataclass(frozen=True)
class Gait:
    """One gait: its pace and footfalls (master m) and how the body rides it (degrees, m)."""
    speed_mps: float                 # game metres per second
    period: float                    # seconds per cycle
    strikes: tuple[float, ...]       # cycle phase of each foot's strike (FL, FR, HL, HR)
    ride: str                        # how the body rides it: "creep" (the spine snakes) or "bound" (it arches)
    lift: float                      # swing height
    reach: float | None = None       # a foot strikes this far ahead of its rest spot (None: by `stance`)
    stance: float = 0.5              # share of the cycle a foot stands (when reach is None)
    starts: tuple[float, ...] = (0.4,)   # start lengths tried in this order (s)
    brake: float = 0.2               # s the stop brakes
    brake_travel: bool = True        # the stop ends over the feet that struck (False: it runs out over more steps)
    stop_cycles: float | None = None  # the cycle clock of a stop (None: the gait's own rate)
    curve_cycles: float = 1.5        # a curve lasts this many cycles: an octant in steps the short legs can follow
    bob: float = 0.04                # m the body may come down for its feet before a girdle turns toward its foot
    hop_turn: bool = False           # in a hurry: out of the stance it turns two octants or more with the hop
    crouch: float = 0.0              # the body carried this much lower
    hop: float = 0.0                 # the body rises this much in a flight
    lean: float = 0.0                # forward lean
    sway: float = 0.0                # the chest turns with the front feet (creep)
    swing: float = 0.0               # the hips turn with the hind feet (creep)
    flex: float = 0.0                # the back arches and stretches (bound)
    neck: float = 0.0                # the skull carried lower (deg)
    tail_side: float = 0.0           # tail wave to the sides (deg per bone)
    tail_pitch: float = 0.0          # tail wave up and down

    def pattern(self) -> cg.Pattern:
        speed = self.speed_mps / GAME_PER_MASTER
        stance = self.stance if self.reach is None else 2.0 * self.reach / (speed * self.period)
        return cg.Pattern(self.period, speed, stance, self.lift, self.strikes)


DIAGONAL = (0.0, 0.5, 0.5, 0.0)            # front left with hind right, then the other pair
BOUND = (0.0, 0.0, 0.5, 0.5)               # the front pair, a flight, the hind pair, a flight
GAITS = {
    # the creep of a grazing newt, review variant with 6 poses: short quick steps, two feet always down
    "walk6": Gait(0.5, 0.6, DIAGONAL, ride="creep", lift=0.045, starts=(0.3, 0.6, 0.2, 0.4), brake=0.3,
                  sway=5.0, swing=12.0, tail_side=9.0),
    # ... with 8 poses: longer steps, the body snakes and dips more
    "walk8": Gait(0.5, 0.8, DIAGONAL, ride="creep", lift=0.05, starts=(0.4, 0.8, 0.2, 0.6), brake=0.4,
                  sway=6.0, swing=14.0, tail_side=11.0, bob=0.06),
    # the ram sprint, review variant "bound": both front feet, a flight, both hind feet, a flight; the back
    # arches and stretches, the stone skull low
    "ram_bound": Gait(2.0, 0.4, BOUND, ride="bound", lift=0.08, reach=0.13, crouch=0.03, hop=0.035, lean=7.0,
                      flex=9.0, neck=12.0, tail_pitch=7.0, brake=0.4, brake_travel=False, hop_turn=True,
                      starts=(0.2, 0.4)),
    # ... "trot": diagonal pairs with a flight between them, flat over the ground, the spine snaking hard
    "ram_trot": Gait(2.0, 0.4, DIAGONAL, ride="creep", lift=0.07, reach=0.13, crouch=0.035, hop=0.02, lean=7.0,
                     sway=7.0, swing=14.0, neck=12.0, tail_side=13.0, tail_pitch=3.0, brake=0.4,
                     brake_travel=False, hop_turn=True, starts=(0.2, 0.4)),
}
# the gait changes that get their own clip (the others go through a stop and a start) and how long each lasts;
# filled once the user has picked the walk and the ram (user 2026-10-06: walk <-> ram get their clips)
CHANGES: dict[tuple[str, str], float] = {}
# turn_hop: a heavy hop on the spot, keyed pose by pose; the game turns the facing while the feet are in the
# air (from the first "air" pose on) and lifts the sprite
HOP_POSES = [
    poses.p(drop=0.045, k=0.95, neck=(-6, 0, 0), tail_lift=(-4, -4, 0)),                    # crouch
    poses.p(k=1.04, chest=(5, 0, 0), neck=(4, 0, 0), tail_lift=(5, 5, 0), feet=poses.TUCK),  # up
    poses.p(tail=(-8, -10, -6), tail_lift=(3, 3, 0), feet=poses.TUCK),                       # round
    poses.p(drop=0.055, k=0.93, neck=(-8, 0, 0), head=(-4, 0, 0), tail_lift=(-5, -6, 0)),   # landing squash
]
HOP_HEIGHT_PX = [0, 5, 5, 0]
HOP_SEMANTICS = ["crouch", "air", "air.2", "landing"]


@dataclass(frozen=True)
class Clip:
    motion: cg.Motion | None       # None: the stance and the hop (keyed poses, no travel)
    poses: int
    loop: bool
    gait: str = ""                 # the gait whose body motion the clip shows
    into: str = ""                 # a gait change: the gait it ends in
    strike: float = 0.0            # the cycle phase the clip starts on
    enters: tuple | None = None    # (gait, loop pose) the clip leads into
    why: str = ""

    def starts(self) -> list[float]:
        return [BEAT * i for i in range(self.poses)]


def _count(seconds: float) -> int:
    return int(round(seconds / BEAT))


def _joins(motion: cg.Motion, loop: cg.Motion, at: float = 0.0) -> bool:
    return cg.gap(motion.end_feet(), loop.feet(at)) <= JOIN_EPS


def _start(name: str, gait: Gait, loop: cg.Motion) -> cg.Motion:
    """Out of the stance into the gait. A foot that keeps standing through the whole start has to be where
    the loop's first pose has it, so the body covers exactly that way meanwhile; the feet that step are set
    down where the loop has them (join). The first start length that meets the loop is taken."""
    pattern = gait.pattern()
    for seconds in gait.starts:
        free = cg.start(REST, pattern, seconds, join=True)
        samples = [BEAT * i for i in range(_count(seconds) + 1)]
        standing = [k for k in range(len(REST)) if all(free.feet(t)[k].planted for t in samples)]
        ways = {round(-loop.feet(0.0)[k].forward, 6) for k in standing}
        if len(ways) > 1:
            continue
        try:
            motion = cg.start(REST, pattern, seconds, ways.pop(), join=True) if ways else free
        except ValueError:
            continue
        if _joins(motion, loop) and cg.slide(motion, samples[:-1]) <= JOIN_EPS:
            return motion
    raise ValueError(f"{name}_start: none of the start lengths {gait.starts} meets the loop")


def _stop(gait: Gait, strike: float, seconds: float) -> cg.Motion:
    pattern = gait.pattern()
    return cg.stop(REST, pattern, strike, gait.brake, seconds, pattern.reach() if gait.brake_travel else None,
                   gait.stop_cycles)


def _stop_seconds(name: str, gait: Gait, strike: float, loop: cg.Motion) -> float:
    """The shortest stop on the beat that leaves the loop without a slide and after which every foot stands
    at rest."""
    seconds = gait.brake
    while seconds <= gait.brake + STOP_SEARCH_CYCLES * gait.period:
        motion = _stop(gait, strike, seconds)
        end = motion.end_feet()
        if (all(f.planted and math.hypot(f.right, f.forward) < JOIN_EPS for f in end)
                and cg.gap(loop.feet(strike * gait.period), motion.feet(0.0)) <= JOIN_EPS
                and cg.slide(motion, [BEAT * i for i in range(_count(seconds))]) <= JOIN_EPS):
            return seconds
        seconds = round(seconds + BEAT, 3)
    raise ValueError(f"{name}: no stop found after the strike at {strike}")


def _change(a: str, b: str, strike: float, seconds: float, clips: dict[str, Clip]) -> tuple[cg.Motion, int]:
    """From gait a into gait b after a's strike at `strike`, and the loop pose of b it leads into. Two gaits
    of four feet rarely share a footfall, so the cycle clock may run on by any whole number of b's poses
    during the change: the run nearest to both gaits' own rates is taken that joins both loops without a
    slide and keeps every foot in reach."""
    before, after = GAITS[a].pattern(), GAITS[b].pattern()
    count = _count(after.period)
    phase0 = cg.same_strike(before, after, strike)
    natural = seconds * (1.0 / before.period + 1.0 / after.period) / 2.0
    starts = [BEAT * i for i in range(_count(seconds))]
    runs = sorted((k / count for k in range(1, 2 * count + 1)), key=lambda c: abs(c - natural))
    for limit in (CHANGE_DROP, MAX_DROP):      # the gentle changes first
        for cycles in runs:
            pose = int(round((phase0 + cycles) * count)) % count
            try:
                motion = cg.change(REST, before, after, strike, seconds, cycles, join=True)
            except ValueError:
                continue
            clip = Clip(motion, len(starts), False, a, b, strike, (b, pose))
            if (cg.slide(motion, starts) <= JOIN_EPS
                    and cg.gap(clips[a].motion.feet(strike * before.period), motion.feet(0.0)) <= JOIN_EPS
                    and _joins(motion, clips[b].motion, pose * BEAT)
                    and not _reach_faults(f"{a}_to_{b}", clip, limit)):
                return motion, pose
    raise ValueError(f"{a}_to_{b}: no change of {seconds} s after the strike at {strike} joins both loops")


def _clips() -> dict[str, Clip]:
    clips = {"stance": Clip(None, 1, True, why="the rest pose every clip starts from and ends in")}
    for name, gait in GAITS.items():
        pattern = gait.pattern()
        count = _count(pattern.period)
        clips[name] = Clip(cg.loop(REST, pattern), count, True, name,
                           why=f"{count} poses at the world's 100 ms beat: {gait.speed_mps} m/s in the game")
        start = _start(name, gait, clips[name].motion)
        clips[f"{name}_start"] = Clip(start, _count(start.duration), False, name, enters=(name, 0),
                                      why="out of the stance: the body gathers speed, the first feet step out "
                                          "and the clip ends on the loop's first pose")
        for side, strike in EXITS:
            seconds = _stop_seconds(f"{name}_stop_{side}", gait, strike, clips[name].motion)
            clips[f"{name}_stop_{side}"] = Clip(_stop(gait, strike, seconds), _count(seconds), False, name,
                                                strike=strike,
                                                why="out of the gait after this strike: the body brakes, every "
                                                    "foot not at rest takes a last step into the stance")
            for turn, angle in (("left", TURN_DEG), ("right", -TURN_DEG)):
                motion = cg.curve(REST, pattern, strike, angle, gait.curve_cycles)
                leads = _count(((strike + gait.curve_cycles) % 1.0) * pattern.period)
                clips[f"{name}_{turn}_{side}"] = Clip(motion, _count(motion.duration), False, name, strike=strike,
                                                      enters=(name, leads),
                                                      why=f"{gait.curve_cycles} cycles that turn an octant: the "
                                                          "body turns a little over each pair of feet that "
                                                          "stands, each foot turns only in the air")
    for (a, b), seconds in CHANGES.items():
        for side, strike in EXITS:
            motion, pose = _change(a, b, strike, seconds, clips)
            clips[f"{a}_to_{b}_{side}"] = Clip(motion, _count(seconds), False, a, b, strike, (b, pose),
                                               why="the pace, the footfall and the body's motion change; every "
                                                   "foot that lands is set down where the new gait has it")
    for turn, angle, order in (("left", TURN_DEG, TURN_PAIRS), ("right", -TURN_DEG, TURN_PAIRS[::-1])):
        clips[f"turn_{turn}"] = Clip(cg.step_turn(REST, angle, TURN_SECONDS, TURN_LIFT, order), _count(TURN_SECONDS),
                                     False, why="an octant on the spot in two steps: a front foot and the opposite "
                                                "hind foot step round together, then the other pair")
    clips["turn_hop"] = Clip(None, len(HOP_POSES), False,
                             why="a heavy hop on the spot: the game turns the facing while the feet are in the air")
    return clips


def _ride(g: Gait, p: float) -> dict:
    """The body riding a gait at cycle phase p: its designed drop and the bends of chest, hips, neck and tail."""
    if g.ride == "bound":
        # the front feet strike and the body gathers, the hind feet strike and it stretches into the long flight
        flight = (g.strikes[HL] + ((g.strikes[FL] - g.strikes[HL]) % 1.0) / 2.0) % 1.0
        stretch = math.cos(TWO_PI * (p - flight))                # +1 stretched, -1 gathered
        air = 0.5 + 0.5 * math.cos(2.0 * TWO_PI * (p - flight))  # 1 in either flight
        return dict(drop=g.crouch - g.hop * air, lean=g.lean, chest=(0.6 * g.flex * stretch, 0.0),
                    hips=(-0.5 * g.flex * stretch, 0.0), neck=(-g.neck - 0.4 * g.flex * stretch, 0.0),
                    tail=poses.tail_wave(p - flight, pitch=g.tail_pitch, pitch_cycles=1.0, lag=0.6))
    q = p - g.strikes[FL]
    lead = math.cos(TWO_PI * q)                   # +1 as the left front foot (and the right hind foot) strikes
    air = 0.5 - 0.5 * math.cos(2.0 * TWO_PI * q)  # 1 midway between two strikes (a flight in the running trot)
    # the left shoulder goes ahead with its foot (the chest turns right), the right hip with its own (the hips
    # turn left): the trunk bends into a C from one side to the other, and the tail carries the wave on
    return dict(drop=g.crouch - g.hop * air, lean=g.lean, chest=(0.0, -g.sway * lead), hips=(0.0, g.swing * lead),
                neck=(-g.neck, NECK_COUNTER * g.sway * lead),
                tail=poses.tail_wave(q - 0.25, side=g.tail_side, pitch=g.tail_pitch))


def body_pose(gait: Gait, phase: float) -> dict:
    """The rig's pose of the body (without the feet) riding a gait at cycle phase `phase`."""
    r = _ride(gait, phase)
    pose = {"COG": {"scale": (1.0, 1.0, 1.0), "loc": (0.0, -r["drop"], 0.0), "rot": (r["lean"], 0.0, 0.0)},
            "CHEST": {"rot": (r["chest"][0], 0.0, r["chest"][1])}, "HIPS": {"rot": (r["hips"][0], 0.0, r["hips"][1])},
            "NECK": {"rot": (r["neck"][0], 0.0, r["neck"][1])}}
    pose.update(r["tail"])
    return pose


def _rot(pose: dict, bone: str) -> tuple:
    return pose.get(bone, {}).get("rot", (0.0, 0.0, 0.0))


def _fit(pose: dict, feet: list, yaw: float, bob: float = BOB) -> tuple[dict, list, float | None]:
    """A planned pose fitted to the legs' reach: the pose with each girdle turned as far as its planted feet
    need it (the spine gives: a shoulder or a hip stays over the foot that stands, so a long body turns later
    than its way does), the feet with the ones in the air carried along, and the drop the body needs for its
    planted feet (None: a planted foot is out of reach)."""
    pose = dict(pose)
    lean = _rot(pose, "COG")[0]
    designed = -pose["COG"]["loc"][1]
    budget = max(bob, designed)
    for girdle in ("CHEST", "HIPS"):
        standing = [k for k, limb in enumerate(poses.PLAN["limbs"]) if limb["girdle"] == girdle and feet[k].planted]
        if not standing:
            continue
        was = _rot(pose, girdle)
        best, best_need = was, math.inf
        for bend in sorted(range(-MAX_BEND, MAX_BEND + 1), key=abs):
            rot = (was[0], was[1], was[2] + bend)
            needs = poses.limb_needs(feet, lean, **{girdle.lower(): rot}, yaw=yaw)
            if any(needs[k] is None for k in standing):
                continue
            need = max(needs[k] for k in standing)
            if need < best_need:
                best, best_need = rot, need
            if need <= budget:
                break
        pose[girdle] = {**pose.get(girdle, {}), "rot": best}
    chest, hips = _rot(pose, "CHEST"), _rot(pose, "HIPS")
    needs = poses.limb_needs(feet, lean, chest, hips, yaw)
    planted = [needs[k] for k, foot in enumerate(feet) if foot.planted]
    if any(need is None for need in planted):
        return pose, feet, None
    drop = max([designed] + planted)
    return pose, poses.carried(feet, drop, lean, chest, hips, yaw), drop


def _body(clip: Clip, t: float) -> tuple[dict, list, float, float]:
    """A planned clip at `t` seconds: the body's pose before the reach is fitted, the feet, the yaw and the
    drop its gait allows before a girdle gives."""
    motion = clip.motion
    phase = motion.phase(t)
    stance = poses.p()
    pose = body_pose(GAITS[clip.gait], phase) if clip.gait else stance
    if clip.into:
        pose = cg.blend(pose, body_pose(GAITS[clip.into], phase), motion.mix(t))
    if clip.gait:
        pose = cg.blend(pose, stance, motion.stand(t))
    if motion.turn:
        # the neck leads the turn while it lasts, the tail swings out of it
        share = math.sin(math.pi * min(t / motion.duration, 1.0))
        side = math.copysign(1.0, motion.turn)
        neck = _rot(pose, "NECK")
        pose["NECK"] = {"rot": (neck[0], neck[1], neck[2] + TURN_NECK * side * share)}
        pose = poses.waved(pose, poses.tail_wave(0.25, side=TURN_TAIL * side * share, cycles=0.0, lag=-0.4))
    return pose, motion.feet(t), motion.body(t)[2], GAITS[clip.gait].bob if clip.gait else BOB


def pose_at(name: str, t: float) -> dict:
    """The whole rig's pose of a clip at `t` seconds."""
    if name == "stance":
        return poses.p()
    if name == "turn_hop":
        return dict(HOP_POSES[min(_count(t), len(HOP_POSES) - 1)])
    pose, feet, drop = _fit(*_body(CLIPS[name], t))
    yaw = CLIPS[name].motion.body(t)[2]
    pose["COG"] = {**pose["COG"], "loc": (0.0, -(drop if drop is not None else MAX_DROP), 0.0)}
    pose = poses.turned(pose, yaw)
    pose.update(poses.planned_feet(feet))
    return pose


def travel(name: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right]."""
    clip = CLIPS[name]
    if clip.motion is None:
        return [[0.0, 0.0]] * clip.poses
    return [[round(f, 5), round(r, 5)] for f, r in clip.motion.travel(clip.starts())]


def _semantics(clip: Clip) -> list[str]:
    """What each key pose shows: the feet that strike on it, the feet that stand, or the flight."""
    names, seen = [], {}
    on_strike = clip.gait and clip.motion.stand(0.0) < 1.0     # a loop, a stop, a curve, a change
    for t in clip.starts():
        now = clip.motion.feet(t)
        if t > 0.0:
            before = clip.motion.feet(t - cg.DT)
            struck = [LIMB_NAMES[k] for k, f in enumerate(now) if f.planted and not before[k].planted]
        else:
            strikes = GAITS[clip.gait].strikes if on_strike else ()
            struck = [LIMB_NAMES[k] for k, s in enumerate(strikes) if abs(s - clip.strike) < cg.PHASE_EPS]
        standing = [LIMB_NAMES[k] for k, f in enumerate(now) if f.planted]
        # limbs joined by "-": two limb names in a row must not spell a token of the naming audit (tools/check.py)
        label = ("strike_" + "-".join(struck) if struck else
                 "stand_" + "-".join(standing) if standing else "flight")
        seen[label] = seen.get(label, 0) + 1
        names.append(label if seen[label] == 1 else f"{label}.{seen[label]}")
    return names


def specs() -> dict:
    """character.json "animations" entries of the locomotion clips."""
    out = {}
    for name, clip in CLIPS.items():
        count = clip.poses
        spec = {"action": f"{PREFIX}_{name.upper()}", "frame_start": 1, "frame_end": KEY_GAP * count,
                "sample_frames": [1 + KEY_GAP * i for i in range(count)], "fps": round(1.0 / BEAT), "loop": clip.loop,
                "frame_durations_ms": [int(BEAT * 1000)] * count,
                "frame_semantics": (_semantics(clip) if clip.motion else
                                    HOP_SEMANTICS if name == "turn_hop" else ["stance"]),
                "frame_count_rationale": clip.why,
                "game": {"height_px": HOP_HEIGHT_PX if name == "turn_hop" else [0] * count,
                         "movement_weights": [0] * count}}
        if clip.motion:
            spec["travel"] = True
        out[name] = spec
    return out


def runtime() -> dict:
    """The gait table the game walks by (library.json runtime): per gait its pace, loop, start and, per loop
    pose it may be left on, the clips that may follow; where each clip leads and how it turns."""
    gaits, enters, turns = {}, {}, {}
    for name, gait in GAITS.items():
        pattern = gait.pattern()
        exits = {}
        for side, strike in EXITS:
            exits[str(_count(strike * pattern.period))] = {
                "stop": f"{name}_stop_{side}", "left": f"{name}_left_{side}", "right": f"{name}_right_{side}",
                "to": {b: f"{a}_to_{b}_{side}" for a, b in CHANGES if a == name}}
        gaits[name] = {"speed_mps": gait.speed_mps, "loop": name, "start": f"{name}_start", "exits": exits,
                       "hop_turn": gait.hop_turn}
    for name, clip in CLIPS.items():
        if clip.enters:
            enters[name] = list(clip.enters)
        if clip.motion and clip.motion.turn:
            turns[name] = -1 if clip.motion.turn > 0 else 1      # OctantFacing.DIRECTIONS runs clockwise
    return {"gaits": gaits, "enters": enters, "turns": turns,
            "stand_turns": {"left": "turn_left", "right": "turn_right", "hop": "turn_hop",
                            "hop_pose": HOP_SEMANTICS.index("air")}}


def _reach_faults(name: str, clip: Clip, limit: float = MAX_DROP) -> list[str]:
    """A clip's key poses in which a foot is out of a leg's reach or the body is pulled down beyond `limit`."""
    faults = []
    for i, t in enumerate(clip.starts()):
        need = _fit(*_body(clip, t))[2]
        if need is None or need > limit:
            faults.append(f"{name} pose {i}: a foot is out of reach" if need is None else
                          f"{name} pose {i}: the body comes down {need * 1000:.0f} mm for its feet")
    return faults


def check() -> list[str]:
    """Every clip's planted feet: no slide inside a clip, none where two clips meet or a loop closes, every
    one-shot that ends in the stance ends on the rest spots; and every leg reaches its foot. Returns the faults."""
    return cg.clip_faults(CLIPS, lambda gait: gait) + [fault for name, clip in CLIPS.items() if clip.motion
                                                       for fault in _reach_faults(name, clip)]


CLIPS = _clips()


if __name__ == "__main__":
    for clip_name, clip_ in CLIPS.items():
        total = [round(sum(t[0] for t in travel(clip_name)) * GAME_PER_MASTER, 3),
                 round(sum(t[1] for t in travel(clip_name)) * GAME_PER_MASTER, 3)]
        drops = ([round(-pose_at(clip_name, t)["COG"]["loc"][1] * 1000) for t in clip_.starts()] if clip_.motion else [])
        bends = ([(round(_rot(pose_at(clip_name, t), 'CHEST')[2]), round(_rot(pose_at(clip_name, t), 'HIPS')[2])) for t in clip_.starts()] if clip_.motion else [])
        print(f"{clip_name:20s} {clip_.poses} poses  travel {total} game m  drop mm {drops}  chest/hips deg {bends}  "
              f"{' '.join(_semantics(clip_)) if clip_.motion else ''}")
    print("\n".join(check()) or "all clips: planted feet stay put, every leg reaches its foot")
