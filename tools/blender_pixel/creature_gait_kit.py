"""The planned clips of a many-legged mob, from its gaits as data (pure Python).

A creature's gaits.py describes each gait (its pace, its footfalls, how the body rides it) and hands them to
a `Kit`; the kit plans every clip the gait walker plays (creature_gait.py: planted feet by construction) and
searches the lengths the legs can follow (creature_reach.Legs):

- per gait its loop, a start out of the stance, a stop after either exit strike and curves of an octant to
  either side on either strike (the shortest curve the legs can follow, of those the one that slows least),
- a change clip for every pair of a calm and a hurried gait,
- the turns on the spot in steps: calm (`turn_left` / `turn_right`) and quick (`turn_fast_left` /
  `turn_fast_right`), sampled in the middle of their beats,
- `stance`, the rest pose,

and from them the character.json specs, the runtime gait table, the checks and each clip's rig pose with the
reach fitted. A creature may add clips of its own (`Kit.add`), e.g. a stop with a blow laid over it.

Limbs strike in two alternating groups (`strikes`: 0.0 or 0.5 per limb); a gait may be left on either
group's strike (the exits "l" and "r"). First used by the cave creatures (Erzknacker, Hohlspinne,
2026-10-09); the older figures keep the same search inside their own gaits.py.
"""
from __future__ import annotations

import math
from dataclasses import dataclass
from typing import Callable, Protocol

import creature_gait as cg
from creature_reach import Legs

BEAT, KEY_GAP, JOIN_EPS = cg.BEAT, cg.KEY_GAP, cg.JOIN_EPS
EXITS = (("l", 0.0), ("r", 0.5))           # the cycle phases a gait may be left on (a stop, a curve, a change)
BEND_EPS = 1e-6                            # degrees: float noise of a girdle's turn read back from two poses
TURN_DEG = 45.0                            # one octant


class Gait(Protocol):
    """What the kit reads of a creature's gait."""
    speed_mps: float                 # game metres per second
    starts: tuple[float, ...]        # start lengths tried in this order (s)
    brake: float                     # s the stop brakes
    hurried: bool                    # the gait of a creature in a hurry: out of the stance it turns in quick steps
    bob: float                       # m the body may come down for its feet before a girdle gives

    def pattern(self) -> cg.Pattern: ...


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
    body: tuple = ()               # a rig pose per key pose that replaces the gait's ride (a blow over a stop)
    events: dict | None = None     # character.json game events of the clip

    def starts(self) -> list[float]:
        return [BEAT * i + self.offset for i in range(self.poses)]


@dataclass(frozen=True)
class Limits:
    """How far a planned pose may bend the figure for its feet, and the lengths the searches try."""
    max_drop: float                  # m the body may come down for its feet
    bob: float                       # ... before a girdle turns toward its planted feet (outside a gait)
    max_bend: int                    # deg a girdle may turn for it, beside the gait's own sway
    curve_bend: int                  # ... in a curve, if a longer or slower one can do with it
    gentle_drop: float               # ... the drop a gait change or a gentle curve is looked for with first
    stop_search_cycles: float = 3.0  # a stop is looked for up to this many cycles after the brake
    curve_cycles: tuple[float, ...] = (1.5, 2.0, 2.5, 3.0, 3.5, 4.0)    # a curve takes the first that fits
    curve_slow: tuple[float, ...] = (1.0, 0.85, 0.7, 0.55, 0.4)         # ... and the pace dips to the first share
    change_seconds: tuple[float, ...] = (0.4, 0.6, 0.2, 0.8)           # a gait change takes the first that joins
    curve_settle: float = 0.5        # cycles before a curve's end by which its turn is complete (creature_gait.curve)


@dataclass(frozen=True)
class Turns:
    """The turns on the spot: `groups` are the limbs that step together, in the order of a turn to the left."""
    groups: tuple[tuple[int, ...], ...]
    lift: float
    seconds: float = 0.4             # calm: `rounds` small steps per group
    rounds: int = 2
    fast_seconds: float = 0.2        # in a fight: one quick step per group


def count(seconds: float) -> int:
    return int(round(seconds / BEAT))


def _rot(pose: dict, bone: str) -> tuple:
    return pose.get(bone, {}).get("rot", (0.0, 0.0, 0.0))


class Kit:
    """One creature's planned clips. `ride(gait, phase)`: the rig pose of the body riding a gait (feet on the
    stance); `stance()`: the rest pose; `lead_turn(pose, side, share)`: lays a turn's lead over a pose in
    place (side +1 = left, share 0..1..0 through the turn)."""

    def __init__(self, legs: Legs, gaits: dict[str, Gait], strikes: tuple[float, ...], limits: Limits,
                 turns: Turns, ride: Callable[[Gait, float], dict], stance: Callable[[], dict],
                 lead_turn: Callable[[dict, float, float], None], prefix: str, group_note: str) -> None:
        self.legs, self.gaits, self.strikes, self.limits, self.turns = legs, gaits, strikes, limits, turns
        self.ride, self.stance, self.lead_turn = ride, stance, lead_turn
        self.prefix, self.group_note = prefix, group_note
        self.rest = legs.foot_rest
        self.names = legs.names
        # the gait changes that get their own clip: every calm gait <-> every hurried one
        self.changes = tuple((a, b) for a in gaits for b in gaits if gaits[a].hurried != gaits[b].hurried)
        self.clips: dict[str, Clip] = {}

    # ---------------------------------------------------------------- the searches
    def _joins(self, motion: cg.Motion, loop: cg.Motion, at: float = 0.0) -> bool:
        return cg.gap(motion.end_feet(), loop.feet(at)) <= JOIN_EPS

    def _start(self, name: str, gait: Gait, loop: cg.Motion) -> cg.Motion:
        """Out of the stance into the gait. A foot that keeps standing through the whole start has to be
        where the loop's first pose has it, so the body covers exactly that way meanwhile; the feet that step
        are set down where the loop has them (join). The first start length that meets the loop is taken."""
        pattern = gait.pattern()
        for seconds in gait.starts:
            free = cg.start(self.rest, pattern, seconds, join=True)
            samples = [BEAT * i for i in range(count(seconds) + 1)]
            standing = [k for k in range(len(self.rest)) if all(free.feet(t)[k].planted for t in samples)]
            ways = {round(-loop.feet(0.0)[k].forward, 6) for k in standing}
            if len(ways) > 1:
                continue
            try:
                motion = cg.start(self.rest, pattern, seconds, ways.pop(), join=True) if ways else free
            except ValueError:
                continue
            clip = Clip(motion, count(seconds), False, name)
            if (self._joins(motion, loop) and cg.slide(motion, samples[:-1]) <= JOIN_EPS
                    and not self.reach_faults(f"{name}_start", clip)):
                return motion
        raise ValueError(f"{name}_start: none of the start lengths {gait.starts} meets the loop")

    def stop(self, gait: Gait, strike: float, seconds: float) -> cg.Motion:
        pattern = gait.pattern()
        return cg.stop(self.rest, pattern, strike, gait.brake, seconds, pattern.reach())

    def stop_seconds(self, name: str, gait_name: str, strike: float) -> float:
        """The shortest stop on the beat that leaves the loop without a slide, keeps every foot in reach and
        after which every foot stands at rest."""
        gait, loop = self.gaits[gait_name], self.clips[gait_name].motion
        period = gait.pattern().period
        seconds = gait.brake
        while seconds <= gait.brake + self.limits.stop_search_cycles * period:
            motion = self.stop(gait, strike, seconds)
            end = motion.end_feet()
            clip = Clip(motion, count(seconds), False, gait_name, strike=strike)
            if (all(f.planted and math.hypot(f.right, f.forward) < JOIN_EPS for f in end)
                    and cg.gap(loop.feet(strike * period), motion.feet(0.0)) <= JOIN_EPS
                    and cg.slide(motion, [BEAT * i for i in range(count(seconds))]) <= JOIN_EPS
                    and not self.reach_faults(name, clip)):
                return seconds
            seconds = round(seconds + BEAT, 3)
        raise ValueError(f"{name}: no stop found after the strike at {strike}")

    def _curve(self, name: str, gait_name: str, strike: float, angle: float) -> tuple[cg.Motion, float]:
        """An octant's curve after the strike at `strike` and how many cycles it lasts. A leg's root may sweep
        more than the leg reaches, so the curve is spread over several cycles and the pace dips while the body
        turns: the shortest curve the legs can follow is taken, of those the one that slows least, a gentle
        drop of the body before a deep one."""
        limits = self.limits
        pattern = self.gaits[gait_name].pattern()
        for limit, bend in ((limits.gentle_drop, limits.curve_bend), (limits.max_drop, limits.curve_bend),
                            (limits.max_drop, limits.max_bend)):
            for cycles in limits.curve_cycles:
                for slow in limits.curve_slow:
                    motion = cg.curve(self.rest, pattern, strike, angle, cycles, slow, limits.curve_settle)
                    clip = Clip(motion, count(motion.duration), False, gait_name, strike=strike)
                    if not self.reach_faults(name, clip, limit, bend):
                        return motion, cycles
        raise ValueError(f"{name}: no curve of {limits.curve_cycles} cycles keeps the feet in reach")

    def _change(self, a: str, b: str, strike: float) -> tuple[cg.Motion, int]:
        """From gait a into gait b after a's strike at `strike`, and the loop pose of b it leads into. The
        cycle clock may run on by any whole number of b's poses during the change: the run nearest to both
        gaits' own rates is taken that joins both loops without a slide and keeps every foot in reach."""
        limits = self.limits
        before, after = self.gaits[a].pattern(), self.gaits[b].pattern()
        poses = count(after.period)
        phase0 = cg.same_strike(before, after, strike)
        for limit in (limits.gentle_drop, limits.max_drop):      # the gentle changes first
            for seconds in limits.change_seconds:
                natural = seconds * (1.0 / before.period + 1.0 / after.period) / 2.0
                starts = [BEAT * i for i in range(count(seconds))]
                runs = sorted((k / poses for k in range(1, 2 * poses + 1)), key=lambda c: abs(c - natural))
                for cycles in runs:
                    pose = int(round((phase0 + cycles) * poses)) % poses
                    try:
                        motion = cg.change(self.rest, before, after, strike, seconds, cycles, join=True)
                    except ValueError:
                        continue
                    clip = Clip(motion, len(starts), False, a, b, strike, (b, pose))
                    if (cg.slide(motion, starts) <= JOIN_EPS
                            and cg.gap(self.clips[a].motion.feet(strike * before.period), motion.feet(0.0)) <= JOIN_EPS
                            and self._joins(motion, self.clips[b].motion, pose * BEAT)
                            and not self.reach_faults(f"{a}_to_{b}", clip, limit)):
                        return motion, pose
        raise ValueError(f"{a}_to_{b}: no change of {limits.change_seconds} s after the strike at {strike} "
                         "joins both loops")

    # ---------------------------------------------------------------- the clip table
    def add(self, name: str, clip: Clip) -> None:
        self.clips[name] = clip

    def build(self) -> dict[str, Clip]:
        """Plans the standard clips (see the module's list) into `clips`."""
        clips = self.clips
        clips["stance"] = Clip(None, 1, True, why="the rest pose every clip starts from and ends in")
        for name, gait in self.gaits.items():
            pattern = gait.pattern()
            poses = count(pattern.period)
            clips[name] = Clip(cg.loop(self.rest, pattern), poses, True, name,
                               why=f"{poses} poses at the world's 100 ms beat: {gait.speed_mps} m/s in the game, "
                                   f"{self.group_note}")
            start = self._start(name, gait, clips[name].motion)
            clips[f"{name}_start"] = Clip(start, count(start.duration), False, name, enters=(name, 0),
                                          why="out of the stance: the body gathers speed, the first feet step "
                                              "out and the clip ends on the loop's first pose")
            for side, strike in EXITS:
                seconds = self.stop_seconds(f"{name}_stop_{side}", name, strike)
                clips[f"{name}_stop_{side}"] = Clip(self.stop(gait, strike, seconds), count(seconds), False, name,
                                                    strike=strike,
                                                    why="out of the gait after this strike: the body brakes, "
                                                        "every foot not at rest takes a last step into the stance")
                for turn, angle in (("left", TURN_DEG), ("right", -TURN_DEG)):
                    motion, cycles = self._curve(f"{name}_{turn}_{side}", name, strike, angle)
                    leads = count(((strike + cycles) % 1.0) * pattern.period)
                    clips[f"{name}_{turn}_{side}"] = Clip(motion, count(motion.duration), False, name, strike=strike,
                                                          enters=(name, leads),
                                                          why=f"{cycles} cycles that turn an octant: the body "
                                                              "turns a little over the feet that stand, each "
                                                              "foot turns only in the air")
        for a, b in self.changes:
            for side, strike in EXITS:
                motion, pose = self._change(a, b, strike)
                clips[f"{a}_to_{b}_{side}"] = Clip(motion, count(motion.duration), False, a, b, strike, (b, pose),
                                                   why="the pace and the body's motion change; every foot that "
                                                       "lands is set down where the new gait has it")
        turns = self.turns
        for turn, angle, order in (("left", TURN_DEG, turns.groups), ("right", -TURN_DEG, turns.groups[::-1])):
            clips[f"turn_{turn}"] = Clip(cg.step_turn(self.rest, angle, turns.seconds, turns.lift, order, turns.rounds),
                                         count(turns.seconds), False, offset=BEAT / 2.0,
                                         why=f"an octant on the spot: each group of feet steps round "
                                             f"{turns.rounds} times, one in the air in every pose (taken mid-beat)")
            clips[f"turn_fast_{turn}"] = Clip(cg.step_turn(self.rest, angle, turns.fast_seconds, turns.lift, order),
                                              count(turns.fast_seconds), False, offset=BEAT / 2.0,
                                              why="an octant on the spot in a fight: each group of feet steps "
                                                  "round once (taken mid-beat)")
        return clips

    # ---------------------------------------------------------------- poses
    def body(self, clip: Clip, t: float) -> tuple[dict, list, float, float]:
        """A planned clip at `t` seconds: the body's pose before the reach is fitted, the feet, the yaw and
        the drop its gait allows before a girdle gives."""
        motion = clip.motion
        phase = motion.phase(t)
        stance = self.stance()
        pose = self.ride(self.gaits[clip.gait], phase) if clip.gait else stance
        if clip.into:
            pose = cg.blend(pose, self.ride(self.gaits[clip.into], phase), motion.mix(t))
        if clip.gait:
            pose = cg.blend(pose, stance, motion.stand(t))
        if clip.body:
            pose = dict(clip.body[min(count(t - clip.offset), len(clip.body) - 1)])
        if motion.turn:
            # the head leads the turn while it lasts, the rear swings out of it
            self.lead_turn(pose, math.copysign(1.0, motion.turn), math.sin(math.pi * min(t / motion.duration, 1.0)))
        bob = self.gaits[clip.gait].bob if clip.gait else self.limits.bob
        if clip.into:
            bob = max(bob, self.gaits[clip.into].bob)
        return pose, motion.feet(t), motion.body(t)[2], bob

    def pose_at(self, name: str, t: float) -> dict:
        """The whole rig's pose of a clip at `t` seconds."""
        if name == "stance":
            return self.stance()
        pose, feet, yaw, bob = self.body(self.clips[name], t)
        pose, feet, drop = self.legs.fit(pose, feet, yaw, bob, self.limits.max_bend)
        cog = pose["COG"]
        pose["COG"] = {**cog, "loc": (0.0, -(drop if drop is not None else self.limits.max_drop), cog["loc"][2])}
        pose = self.legs.turned(pose, yaw)     # a body that turns does not roll: turned() keeps the lean only
        pose.update(self.legs.planned_feet(feet))
        return pose

    def travel(self, name: str) -> list[list[float]]:
        """Master metres the body moves from each key pose to the next, [forward, to its right]."""
        clip = self.clips[name]
        if clip.motion is None:
            return [[0.0, 0.0] for _ in range(clip.poses)]
        return [[round(f, 5), round(r, 5)] for f, r in clip.motion.travel(clip.starts())]

    # ---------------------------------------------------------------- specs and the gait table
    def semantics(self, clip: Clip) -> list[str]:
        """What each key pose shows: the feet that strike on it or the feet that stand."""
        names, seen = [], {}
        on_strike = clip.gait and clip.motion.stand(0.0) < 1.0     # a loop, a stop, a curve, a change
        for t in clip.starts():
            now = clip.motion.feet(t)
            if t > 0.0:
                before = clip.motion.feet(t - cg.DT)
                struck = [self.names[k] for k, f in enumerate(now) if f.planted and not before[k].planted]
            else:
                struck = [self.names[k] for k, s in enumerate(self.strikes)
                          if on_strike and abs(s - clip.strike) < cg.PHASE_EPS]
            standing = [self.names[k] for k, f in enumerate(now) if f.planted]
            # limbs joined by "-": two limb names in a row must not spell a token of the naming audit (tools/check.py)
            label = ("strike_" + "-".join(struck) if struck else
                     "stand_" + "-".join(standing) if standing else "flight")
            seen[label] = seen.get(label, 0) + 1
            names.append(label if seen[label] == 1 else f"{label}.{seen[label]}")
        return names

    def specs(self) -> dict:
        """character.json "animations" entries of the locomotion clips."""
        out = {}
        for name, clip in self.clips.items():
            poses = clip.poses
            spec = {"action": f"{self.prefix}_{name.upper()}", "frame_start": 1, "frame_end": KEY_GAP * poses,
                    "sample_frames": [1 + KEY_GAP * i for i in range(poses)], "fps": round(1.0 / BEAT),
                    "loop": clip.loop, "frame_durations_ms": [int(BEAT * 1000)] * poses,
                    "frame_semantics": self.semantics(clip) if clip.motion else ["stance"],
                    "frame_count_rationale": clip.why,
                    "game": {"height_px": [0] * poses, "movement_weights": [0] * poses}}
            if clip.motion:
                spec["travel"] = True
            if clip.events:
                spec["game"]["events"] = clip.events
            out[name] = spec
        return out

    def runtime(self) -> dict:
        """The gait table the game walks by (library.json runtime): per gait its pace, loop, start and, per
        loop pose it may be left on, the clips that may follow; where each clip leads and how it turns."""
        gaits, enters, turns = {}, {}, {}
        for name, gait in self.gaits.items():
            pattern = gait.pattern()
            exits = {}
            for side, strike in EXITS:
                exits[str(count(strike * pattern.period))] = {
                    "stop": f"{name}_stop_{side}", "left": f"{name}_left_{side}", "right": f"{name}_right_{side}",
                    "to": {b: f"{a}_to_{b}_{side}" for a, b in self.changes if a == name}}
            gaits[name] = {"speed_mps": gait.speed_mps, "loop": name, "start": f"{name}_start", "exits": exits,
                           "hop_turn": gait.hurried}
        for name, clip in self.clips.items():
            if clip.enters:
                enters[name] = list(clip.enters)
            if clip.motion and clip.motion.turn:
                turns[name] = -1 if clip.motion.turn > 0 else 1      # OctantFacing.DIRECTIONS runs clockwise
        return {"gaits": gaits, "enters": enters, "turns": turns,
                "stand_turns": {"left": "turn_left", "right": "turn_right", "fast_left": "turn_fast_left",
                                "fast_right": "turn_fast_right"}}

    # ---------------------------------------------------------------- checks
    def reach_faults(self, name: str, clip: Clip, limit: float | None = None, bend: float | None = None) -> list[str]:
        """A clip's key poses in which a foot is out of a leg's reach, the body is pulled down beyond `limit`
        or a girdle turns more than `bend` degrees toward its feet. The fit itself never turns a girdle further
        than the limits' max_bend (what that leaves pulls the body down, which `limit` catches): the last check
        only bites for a tighter `bend`, as the curve search asks for."""
        limit = self.limits.max_drop if limit is None else limit
        bend = self.limits.max_bend if bend is None else bend
        faults = []
        for i, t in enumerate(clip.starts()):
            pose, feet, yaw, bob = self.body(clip, t)
            fitted, _, need = self.legs.fit(pose, feet, yaw, bob, self.limits.max_bend)
            gave = max(abs(_rot(fitted, girdle)[2] - _rot(pose, girdle)[2]) for girdle in self.legs.girdles)
            if need is None:
                faults.append(f"{name} pose {i}: a foot is out of reach")
            elif need > limit:
                faults.append(f"{name} pose {i}: the body comes down {need * 1000:.0f} mm for its feet")
            elif gave > bend + BEND_EPS:
                faults.append(f"{name} pose {i}: a girdle turns {gave:.0f} degrees toward its feet")
        return faults

    def check(self) -> list[str]:
        """Every clip's planted feet: no slide inside a clip, none where two clips meet or a loop closes, every
        one-shot that ends in the stance ends on the rest spots; and every leg reaches its foot."""
        return cg.clip_faults(self.clips, lambda gait: gait) + [
            fault for name, clip in self.clips.items() if clip.motion for fault in self.reach_faults(name, clip)]

    def report(self, game_per_master: float) -> str:
        """A table of the clips (poses, travel in game metres, the body's drop and the girdles' give per pose)
        and the check's verdict."""
        lines = []
        for name, clip in self.clips.items():
            way = self.travel(name)
            total = [round(sum(t[0] for t in way) * game_per_master, 3), round(sum(t[1] for t in way) * game_per_master, 3)]
            fitted = ([self.legs.fit(*self.body(clip, t), self.limits.max_bend) for t in clip.starts()]
                      if clip.motion else [])
            drops = [round((f[2] or 0.0) * 1000) for f in fitted]
            bends = [tuple(round(_rot(f[0], girdle)[2]) for girdle in self.legs.girdles) for f in fitted]
            lines.append(f"{name:22s} {clip.poses} poses  travel {total} game m  drop mm {drops}  girdles deg {bends}  "
                         f"{' '.join(self.semantics(clip)) if clip.motion else ''}")
        lines.append("\n".join(self.check()) or "all clips: planted feet stay put, every leg reaches its foot")
        return "\n".join(lines)
