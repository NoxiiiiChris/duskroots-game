"""Glutkaefer locomotion as functions of time (pure Python; locomotion quality rule, user 2026-10-01/02).

Every clip in which the beetle moves is a planned motion of its six feet (creature_gait.py): a planted foot
keeps its spot on the ground while the body moves on, so nothing slides or turns on the ground. It walks in
alternating tripods (front and hind foot of one side with the middle foot of the other). Each gait has its
loop, a start out of the stance, a stop after either tripod's strike and curves to either side; on the spot
the beetle turns in steps, calm in two small steps per tripod and, in a fight, in one quick step per tripod.
Sampled at the world's 100 ms beat (character.json frame_durations_ms, written from here by
tools/blender_pixel/gait_specs.py).

User decisions 2026-10-06/08: the patrol stays 0.3 m/s and the chase 0.43 m/s; the walk has 6 poses (picked
over 8) and the chase its own hurried gait, a scuttle of 4 poses (picked over 6; all four were built for
the review); walk <-> scuttle get their change clips; in a fight it turns in quick steps instead of a hop;
every clip stands on the natural stance (poses.py).

The legs are short (0.29 to 0.31 m): the body comes down until every leg reaches its foot and thorax and
body give a little toward their planted feet (gaits._fit, poses.limb_needs), which is the gaits' bob;
check() refuses a pose in which a foot is out of reach. A turn of an octant sweeps a leg's root about 0.37 m,
far more than a leg reaches: the curves are spread over several cycles and the turns on the spot are sampled
in the middle of their beats, where each tripod stands near the middle of its reach.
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
REST = poses.FOOT_REST                     # the feet's stance spots (poses.LIMBS order)
FL, FR, ML, MR, HL, HR = range(6)
LIMB_NAMES = poses.LIMBS
TRIPODS = ((FL, MR, HL), (FR, ML, HR))
TRIPOD = (0.0, 0.5, 0.5, 0.0, 0.0, 0.5)    # each foot's strike in the cycle: the tripods alternate
EXITS = (("l", 0.0), ("r", 0.5))           # the cycle phases a gait may be left on (a stop, a curve, a change)
TURN_DEG = 45.0                            # one octant
TURN_SECONDS = 0.4                         # calm: two small steps per tripod
TURN_ROUNDS = 2
FAST_TURN_SECONDS = 0.2                    # in a fight: one quick step per tripod
TURN_LIFT = 0.035
TURN_HEAD = 9.0                            # deg the head leads a turn or a curve
TURN_ABDOMEN = 6.0                         # deg the abdomen swings out of it
STOP_SEARCH_CYCLES = 2.0                   # a stop is looked for up to this many cycles after the brake
CURVE_CYCLES = (1.5, 2.0, 2.5, 3.0, 3.5, 4.0)      # a curve takes the first of these lengths its legs can follow
CURVE_SLOW = (1.0, 0.85, 0.7, 0.55, 0.4)   # ... and the pace dips to the first of these shares that fits
CHANGE_SECONDS = (0.4, 0.6, 0.2, 0.8)      # a gait change takes the first of these lengths that joins both loops
MAX_DROP = 0.08                            # m below the rig's rest height the body may come down for its feet
BOB = poses.STANCE_DROP + 0.015            # ... before thorax or body turn toward their planted feet
MAX_BEND = 14                              # deg they may turn for it, beside the gait's own sway
CURVE_BEND = 5                             # ... in a curve, if a longer or slower one can do with it
CHANGE_DROP = poses.STANCE_DROP + 0.03     # ... in a gait change, if a clock run can do with it
ABDOMEN_LAG = 0.2                          # cycles the abdomen swings after the shell
HEAD_COUNTER = 0.8                         # the head turns back this share of the thorax's sway (the eyes stay ahead)
TWO_PI = 2.0 * math.pi


@dataclass(frozen=True)
class Gait:
    """One gait: its pace and footfalls (master m) and how the body rides it (degrees, m)."""
    speed_mps: float                 # game metres per second
    period: float                    # seconds per cycle
    lift: float                      # swing height
    starts: tuple[float, ...]        # start lengths tried in this order (s)
    brake: float = 0.2               # s the stop brakes
    hurried: bool = False            # the gait of a beetle in a hurry: out of the stance it turns in quick steps
    crouch: float = 0.0              # the body carried this much lower than the stance
    rise: float = 0.0                # the body rises this much between two strikes
    lean: float = 0.0                # forward lean
    sway: float = 0.0                # thorax and body turn with the tripod that stands
    wag: float = 0.0                 # the abdomen swings after them
    pump: float = 0.0                # the abdomen dips with each strike
    chatter: float = 0.0             # the mandibles open between two strikes
    curl: float = 0.0                # the mandible tips curl in on each strike
    paddle: float = 0.0              # the fore claws swing in turn with the tripods
    rattle: float = 0.0              # the wing cases lift between two strikes
    bob: float = BOB                 # m the body may come down for its feet before thorax or body give

    def pattern(self) -> cg.Pattern:
        return cg.Pattern(self.period, self.speed_mps / GAME_PER_MASTER, 0.5, self.lift, TRIPOD)


GAITS = {
    # the patrol's walk, calm: the shell sways a little over each tripod, the mandibles idle
    "walk": Gait(0.3, 0.6, lift=0.05, starts=(0.3, 0.6), brake=0.3, rise=0.004, sway=2.5, wag=3.0, pump=1.5,
                 chatter=3.0, curl=4.0, paddle=5.0),
    # the chase's scuttle: low and leaning in, the mandibles chatter, the wing cases rattle
    "scuttle": Gait(0.43, 0.4, lift=0.045, starts=(0.2, 0.4), hurried=True, crouch=0.01, rise=0.006, lean=3.0,
                    sway=2.0, wag=4.0, pump=2.5, chatter=8.0, curl=8.0, paddle=9.0, rattle=4.0),
}
# the gait changes that get their own clip: walk <-> scuttle
CHANGES = tuple((a, b) for a in GAITS for b in GAITS if GAITS[a].hurried != GAITS[b].hurried)


@dataclass(frozen=True)
class Clip:
    motion: cg.Motion | None       # None: the stance (a keyed pose, no travel)
    poses: int
    loop: bool
    gait: str = ""                 # the gait whose body motion the clip shows
    into: str = ""                 # a gait change: the gait it ends in
    strike: float = 0.0            # the cycle phase the clip starts on
    enters: tuple | None = None    # (gait, loop pose) the clip leads into
    offset: float = 0.0            # s into each beat its pose is taken (a turn on the spot: mid-beat)
    why: str = ""

    def starts(self) -> list[float]:
        return [BEAT * i + self.offset for i in range(self.poses)]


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
        clip = Clip(motion, _count(seconds), False, name)
        if (_joins(motion, loop) and cg.slide(motion, samples[:-1]) <= JOIN_EPS
                and not _reach_faults(f"{name}_start", clip)):
            return motion
    raise ValueError(f"{name}_start: none of the start lengths {gait.starts} meets the loop")


def _stop(gait: Gait, strike: float, seconds: float) -> cg.Motion:
    pattern = gait.pattern()
    return cg.stop(REST, pattern, strike, gait.brake, seconds, pattern.reach())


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


def _curve(name: str, gait: Gait, strike: float, angle: float) -> tuple[cg.Motion, float]:
    """An octant's curve after the strike at `strike` and how many cycles it lasts. A leg's root sweeps far
    more than the leg reaches, so the curve is spread over several cycles and the pace dips while the body
    turns: the shortest curve the legs can follow is taken, of those the one that slows least, a gentle
    drop of the body before a deep one."""
    pattern = gait.pattern()
    gait_name = name.split("_")[0]
    for limit, bend in ((CHANGE_DROP, CURVE_BEND), (MAX_DROP, CURVE_BEND), (MAX_DROP, MAX_BEND)):
        for cycles in CURVE_CYCLES:
            for slow in CURVE_SLOW:
                motion = cg.curve(REST, pattern, strike, angle, cycles, slow)
                clip = Clip(motion, _count(motion.duration), False, gait_name, strike=strike)
                if not _reach_faults(name, clip, limit, bend):
                    return motion, cycles
    raise ValueError(f"{name}: no curve of {CURVE_CYCLES} cycles keeps the feet in reach")


def _change(a: str, b: str, strike: float, clips: dict[str, Clip]) -> tuple[cg.Motion, int]:
    """From gait a into gait b after a's strike at `strike`, and the loop pose of b it leads into. The cycle
    clock may run on by any whole number of b's poses during the change: the run nearest to both gaits' own
    rates is taken that joins both loops without a slide and keeps every foot in reach."""
    before, after = GAITS[a].pattern(), GAITS[b].pattern()
    count = _count(after.period)
    phase0 = cg.same_strike(before, after, strike)
    for limit in (CHANGE_DROP, MAX_DROP):      # the gentle changes first
        for seconds in CHANGE_SECONDS:
            natural = seconds * (1.0 / before.period + 1.0 / after.period) / 2.0
            starts = [BEAT * i for i in range(_count(seconds))]
            runs = sorted((k / count for k in range(1, 2 * count + 1)), key=lambda c: abs(c - natural))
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
    raise ValueError(f"{a}_to_{b}: no change of {CHANGE_SECONDS} s after the strike at {strike} joins both loops")


def _clips() -> dict[str, Clip]:
    clips = {"stance": Clip(None, 1, True, why="the rest pose every clip starts from and ends in")}
    for name, gait in GAITS.items():
        pattern = gait.pattern()
        count = _count(pattern.period)
        clips[name] = Clip(cg.loop(REST, pattern), count, True, name,
                           why=f"{count} poses at the world's 100 ms beat: {gait.speed_mps} m/s in the game, "
                               "the tripods alternate")
        start = _start(name, gait, clips[name].motion)
        clips[f"{name}_start"] = Clip(start, _count(start.duration), False, name, enters=(name, 0),
                                      why="out of the stance: the body gathers speed, the first tripod steps "
                                          "out and the clip ends on the loop's first pose")
        for side, strike in EXITS:
            seconds = _stop_seconds(f"{name}_stop_{side}", gait, strike, clips[name].motion)
            clips[f"{name}_stop_{side}"] = Clip(_stop(gait, strike, seconds), _count(seconds), False, name,
                                                strike=strike,
                                                why="out of the gait after this strike: the body brakes, every "
                                                    "foot not at rest takes a last step into the stance")
            for turn, angle in (("left", TURN_DEG), ("right", -TURN_DEG)):
                motion, cycles = _curve(f"{name}_{turn}_{side}", gait, strike, angle)
                leads = _count(((strike + cycles) % 1.0) * pattern.period)
                clips[f"{name}_{turn}_{side}"] = Clip(motion, _count(motion.duration), False, name, strike=strike,
                                                      enters=(name, leads),
                                                      why=f"{cycles} cycles that turn an octant: the body turns "
                                                          "a little over each tripod that stands, each foot "
                                                          "turns only in the air")
    for a, b in CHANGES:
        for side, strike in EXITS:
            motion, pose = _change(a, b, strike, clips)
            clips[f"{a}_to_{b}_{side}"] = Clip(motion, _count(motion.duration), False, a, b, strike, (b, pose),
                                               why="the pace and the body's motion change; every foot that "
                                                   "lands is set down where the new gait has it")
    for turn, angle, order in (("left", TURN_DEG, TRIPODS), ("right", -TURN_DEG, TRIPODS[::-1])):
        clips[f"turn_{turn}"] = Clip(cg.step_turn(REST, angle, TURN_SECONDS, TURN_LIFT, order, TURN_ROUNDS),
                                     _count(TURN_SECONDS), False, offset=BEAT / 2.0,
                                     why="an octant on the spot: each tripod steps round twice, one in the air "
                                         "in every pose (taken mid-beat)")
        clips[f"turn_fast_{turn}"] = Clip(cg.step_turn(REST, angle, FAST_TURN_SECONDS, TURN_LIFT, order),
                                          _count(FAST_TURN_SECONDS), False, offset=BEAT / 2.0,
                                          why="an octant on the spot in a fight: each tripod steps round once "
                                              "(taken mid-beat)")
    return clips


def _ride(g: Gait, p: float) -> dict:
    """The body riding a gait at cycle phase p (poses.p keywords)."""
    q = p - TRIPOD[FL]
    lead = math.cos(TWO_PI * q)                   # +1 as the left tripod (front left, middle right, hind left) strikes
    air = 0.5 - 0.5 * math.cos(2.0 * TWO_PI * q)  # 1 midway between two strikes
    late = math.cos(TWO_PI * (q - ABDOMEN_LAG))           # the abdomen follows the shell a little later
    # front and hind foot of a tripod stand on one side: the shell turns toward the other side over them
    # (the side's shoulder and hip go ahead with their feet) and the head turns back to keep the eyes ahead
    return dict(drop=g.crouch - g.rise * air, lean=g.lean, thorax=(0.0, 0.0, -g.sway * lead),
                body=(0.0, 0.0, -g.sway * lead), head=(0.0, 0.0, HEAD_COUNTER * g.sway * lead),
                abdomen=(-g.pump * (1.0 - air), 0.0, g.wag * late), mand=g.chatter * air, curl=g.curl * (1.0 - air),
                claw_l=(g.paddle * lead, 0.0), claw_r=(-g.paddle * lead, 0.0), elytra=g.rattle * air)


def body_pose(gait: Gait, phase: float) -> dict:
    """The rig's pose of the body riding a gait at cycle phase `phase` (the feet on the stance)."""
    return poses.p(**_ride(gait, phase))


def _rot(pose: dict, bone: str) -> tuple:
    return pose.get(bone, {}).get("rot", (0.0, 0.0, 0.0))


def _fit(pose: dict, feet: list, yaw: float, bob: float = BOB) -> tuple[dict, list, float | None]:
    """A planned pose fitted to the legs' reach: the pose with thorax and body turned as far as their planted
    feet need it (a shoulder or a hip stays over the foot that stands), the feet with the ones in the air
    carried along, and how far below the rig's rest height the body has to be for its planted feet (None: a
    planted foot is out of reach)."""
    pose = dict(pose)
    lean = _rot(pose, "COG")[0]
    designed = -pose["COG"]["loc"][1]
    budget = max(bob, designed)
    for girdle in poses.GIRDLES:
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
    thorax, body = _rot(pose, "THORAX"), _rot(pose, "BODY")
    needs = poses.limb_needs(feet, lean, thorax, body, yaw)
    planted = [needs[k] for k, foot in enumerate(feet) if foot.planted]
    if any(need is None for need in planted):
        return pose, feet, None
    drop = max([designed] + planted)
    return pose, poses.carried(feet, drop, lean, thorax, body, yaw), drop


def _body(clip: Clip, t: float) -> tuple[dict, list, float, float]:
    """A planned clip at `t` seconds: the body's pose before the reach is fitted, the feet, the yaw and the
    drop its gait allows before thorax or body give."""
    motion = clip.motion
    phase = motion.phase(t)
    stance = poses.p()
    pose = body_pose(GAITS[clip.gait], phase) if clip.gait else stance
    if clip.into:
        pose = cg.blend(pose, body_pose(GAITS[clip.into], phase), motion.mix(t))
    if clip.gait:
        pose = cg.blend(pose, stance, motion.stand(t))
    if motion.turn:
        # the head leads the turn while it lasts, the abdomen swings out of it
        share = math.sin(math.pi * min(t / motion.duration, 1.0))
        side = math.copysign(1.0, motion.turn)
        head, abdomen = _rot(pose, "HEAD"), _rot(pose, "ABDOMEN")
        pose["HEAD"] = {"rot": (head[0], head[1], head[2] + TURN_HEAD * side * share)}
        pose["ABDOMEN"] = {"rot": (abdomen[0], abdomen[1], abdomen[2] + TURN_ABDOMEN * side * share)}
    return pose, motion.feet(t), motion.body(t)[2], GAITS[clip.gait].bob if clip.gait else BOB


def pose_at(name: str, t: float) -> dict:
    """The whole rig's pose of a clip at `t` seconds."""
    if name == "stance":
        return poses.p()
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
    """What each key pose shows: the feet that strike on it or the feet that stand."""
    names, seen = [], {}
    on_strike = clip.gait and clip.motion.stand(0.0) < 1.0     # a loop, a stop, a curve, a change
    for t in clip.starts():
        now = clip.motion.feet(t)
        if t > 0.0:
            before = clip.motion.feet(t - cg.DT)
            struck = [LIMB_NAMES[k] for k, f in enumerate(now) if f.planted and not before[k].planted]
        else:
            struck = [LIMB_NAMES[k] for k, s in enumerate(TRIPOD) if on_strike and abs(s - clip.strike) < cg.PHASE_EPS]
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
                "frame_semantics": _semantics(clip) if clip.motion else ["stance"],
                "frame_count_rationale": clip.why,
                "game": {"height_px": [0] * count, "movement_weights": [0] * count}}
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
                       "hop_turn": gait.hurried}
    for name, clip in CLIPS.items():
        if clip.enters:
            enters[name] = list(clip.enters)
        if clip.motion and clip.motion.turn:
            turns[name] = -1 if clip.motion.turn > 0 else 1      # OctantFacing.DIRECTIONS runs clockwise
    return {"gaits": gaits, "enters": enters, "turns": turns,
            "stand_turns": {"left": "turn_left", "right": "turn_right", "fast_left": "turn_fast_left",
                            "fast_right": "turn_fast_right"}}


def _reach_faults(name: str, clip: Clip, limit: float = MAX_DROP, bend: float = MAX_BEND) -> list[str]:
    """A clip's key poses in which a foot is out of a leg's reach, the body is pulled down beyond `limit` or
    thorax or body turn more than `bend` degrees toward their feet."""
    faults = []
    for i, t in enumerate(clip.starts()):
        pose, feet, yaw, bob = _body(clip, t)
        fitted, _, need = _fit(pose, feet, yaw, bob)
        gave = max(abs(_rot(fitted, girdle)[2] - _rot(pose, girdle)[2]) for girdle in poses.GIRDLES)
        if need is None:
            faults.append(f"{name} pose {i}: a foot is out of reach")
        elif need > limit:
            faults.append(f"{name} pose {i}: the body comes down {need * 1000:.0f} mm for its feet")
        elif gave > bend:
            faults.append(f"{name} pose {i}: thorax or body turn {gave:.0f} degrees toward their feet")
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
        fitted = [_fit(*_body(clip_, t)) for t in clip_.starts()] if clip_.motion else []
        drops = [round((f[2] or 0.0) * 1000) for f in fitted]
        bends = [(round(_rot(f[0], "THORAX")[2]), round(_rot(f[0], "BODY")[2])) for f in fitted]
        print(f"{clip_name:24s} {clip_.poses} poses  travel {total} game m  drop mm {drops}  thorax/body deg {bends}  "
              f"{' '.join(_semantics(clip_)) if clip_.motion else ''}")
    print("\n".join(check()) or "all clips: planted feet stay put, every leg reaches its foot")
