"""Planted feet by construction: gaits as functions of time for everything that walks (locomotion quality rule,
user 2026-10-01/02). Pure Python, no Blender.

A clip is a Motion: the body's way over the ground (travel and yaw as functions of time) and, per foot, the
steps it takes. A foot that stands keeps its spot on the ground while the body moves on; a foot in the air
swings from where it lifted to where it lands. Sampled at the clip's key-pose times this gives the foot
controls in the rig's space (the spot minus the body's travel) and the travel the game moves the body by at
each pose change, so a planted foot never slides and never turns on the ground.

Ground plane coordinates: (right, forward) in master metres, angles in degrees counter-clockwise seen from
above (a turn to the left). A clip's frame is where the body stands and faces at its first pose.

    pattern = Pattern(period=0.4, speed=0.74, stance=0.5, lift=0.05, strikes=(0.0, 0.5))
    walk = loop(REST, pattern)                    # the gait's cycle (phase 0 = the first foot strikes)
    start(REST, pattern, seconds=0.2)             # out of the stance, ends on the loop's first pose
    stop(REST, pattern, strike=0.5, brake=0.2, seconds=0.2)   # after that strike, ends in the stance
    change(REST, walk_pattern, run_pattern, strike=0.0, seconds=0.2, cycles=0.5)
    curve(REST, pattern, strike=0.0, angle=45.0)  # one cycle that ends facing `angle` further left (cycles=, slow=)
    veer(REST, pattern, phase=0.0, angle=45.0, seconds=0.2)   # the way turns at once, the body follows
    step_turn(REST, angle=45.0, seconds=0.4, lift=0.04, order=(0, 1))   # ((0, 3), (1, 2)): in pairs

What is guaranteed where two clips meet: every foot planted in both stands on the same spot (gap()). A foot
in the air at a join may be aimed at another landing than the clip before had it (a curve, a stop, a gait
change); no key pose shows that moment, and the next one has it on its new way.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field
from typing import Callable, Mapping, Protocol

Vec = tuple[float, float]

BEAT = 0.1                # s per key pose: the world's beat every planned and authored clip is sampled at
KEY_GAP = 2               # timeline frames between two key poses (keys are CONSTANT, never neighbours)
JOIN_EPS = 1e-3           # a planted foot may differ this much where two clips meet (m master)
DT = 0.002                # simulation step (s); key poses sit on multiples of it
PHASE_EPS = 1e-6          # a strike exactly on a sample counts as down
REST_EPS = 5e-4           # a foot this close to its rest spot stands at rest (m; above the path's rounding)
STILL_EPS = 1e-9          # a body slower than this has stopped (m/s)
PRE_ROLL_CYCLES = 2       # a steady gait is simulated this long before a clip that starts in it
POST_ROLL_CYCLES = 2      # and this long after a clip's end (where the feet striking in it will lift)


def game_per_master(char: dict, profile: dict) -> float:
    """Game metres per master metre: the game shows a render pixel at source_model.game_pixel_size. Gaits are
    planned in master metres, their paces are the game's."""
    return char["source_model"]["game_pixel_size"] / (profile["ortho_scale"] / profile["output_width"])


def rot(v: Vec, deg: float) -> Vec:
    a = math.radians(deg)
    return (v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a))


def smooth(u: float) -> float:
    u = min(max(u, 0.0), 1.0)
    return u * u * (3.0 - 2.0 * u)


@dataclass(frozen=True)
class Pattern:
    """A gait's footfall pattern."""
    period: float                 # seconds per cycle
    speed: float                  # body speed (m/s)
    stance: float                 # share of the cycle a foot stands (below 0.5: a flight phase on two legs)
    lift: float                   # swing height (m)
    strikes: tuple[float, ...]    # per foot: the cycle phase at which it strikes

    def reach(self) -> float:
        """How far ahead of its rest spot a foot strikes: half of what the body travels while it stands."""
        return self.speed * self.stance * self.period / 2.0


@dataclass(frozen=True)
class Foot:
    """One foot at one moment, in the clip's frame minus the body's travel (the rig's space)."""
    right: float      # offset from its rest spot (m)
    forward: float
    up: float
    yaw: float        # degrees
    planted: bool
    swing: float      # 0..1 through its swing, 0 while it stands


@dataclass
class _Step:
    lift_i: int
    land_i: int
    from_spot: Vec
    from_yaw: float
    to_spot: Vec
    to_yaw: float
    lift: float


@dataclass
class Motion:
    """A planned clip: sample body(), feet(), phase() and the pose weights at the key-pose times."""
    duration: float
    rest: tuple[Vec, ...]
    turn: float                               # degrees the clip's end faces further left than its start
    _t0: float
    _path: list[Vec]
    _yaw: list[float]
    _phase: list[float]
    _stand: Callable[[float], float]
    _mix: Callable[[float], float]
    _spots: list[list[tuple[Vec, float]]] = field(default_factory=list)   # per foot per sample: spot, yaw
    _up: list[list[float]] = field(default_factory=list)
    _swing: list[list[float]] = field(default_factory=list)

    def _index(self, t: float) -> int:
        return min(max(int(round((t - self._t0) / DT)), 0), len(self._path) - 1)

    def body(self, t: float) -> tuple[float, float, float]:
        """(right, forward, yaw): the body's travel since the clip's start and its yaw."""
        i = self._index(t)
        return (*self._path[i], self._yaw[i])

    def phase(self, t: float) -> float:
        """The gait's cycle phase (not wrapped)."""
        return self._phase[self._index(t)]

    def stand(self, t: float) -> float:
        """Share of the standing pose in the body's pose (1 = the stance)."""
        return self._stand(min(max(t, 0.0), self.duration))

    def mix(self, t: float) -> float:
        """Share of the second gait in a gait change (0 = the first)."""
        return self._mix(min(max(t, 0.0), self.duration))

    def feet(self, t: float) -> list[Foot]:
        i = self._index(t)
        out = []
        for k, rest in enumerate(self.rest):
            spot, yaw = self._spots[k][i]
            out.append(Foot(spot[0] - self._path[i][0] - rest[0], spot[1] - self._path[i][1] - rest[1],
                            self._up[k][i], yaw, self._swing[k][i] <= 0.0, self._swing[k][i]))
        return out

    def travel(self, starts: list[float]) -> list[tuple[float, float]]:
        """(forward, right) the body moves from each key pose to the next (the last: to the clip's end)."""
        marks = [self.body(t) for t in [*starts, self.duration]]
        return [(b[1] - a[1], b[0] - a[0]) for a, b in zip(marks, marks[1:])]

    def end_feet(self) -> list[Foot]:
        """The feet at the clip's end in the frame the clip ends in (turned by `turn`, at the body)."""
        end = self.body(self.duration)
        out = []
        for foot, rest in zip(self.feet(self.duration), self.rest):
            at = rot((foot.right + rest[0], foot.forward + rest[1]), -self.turn)
            out.append(Foot(at[0] - rest[0], at[1] - rest[1], foot.up, foot.yaw - end[2], foot.planted, foot.swing))
        return out


@dataclass(frozen=True)
class _Pace:
    """The body's speed through a clip and the way it has covered since the clip's start (exact, m); both hold
    before the clip (its first speed) and after it (its last)."""
    speed: Callable[[float], float]
    way: Callable[[float], float]


def _ramped(v0: float, v1: float, seconds: float, travel: float | None = None) -> _Pace:
    """The speed goes from v0 to v1 over `seconds`, shaped so the body covers `travel` meanwhile (None: an
    even ramp)."""
    if travel is None or v0 == v1:
        power = 1.0
    else:
        power = (v1 - v0) * seconds / (travel - v0 * seconds) - 1.0 if travel != v0 * seconds else -1.0
    if power < 0.0:
        raise ValueError(f"no ramp from {v0} to {v1} m/s over {seconds} s covers {travel} m")

    def speed(t: float) -> float:
        u = min(max(t / seconds, 0.0), 1.0)
        return v0 + (v1 - v0) * u ** power

    def way(t: float) -> float:
        if t <= 0.0:
            return v0 * t
        u = min(t / seconds, 1.0)
        return v0 * u * seconds + (v1 - v0) * seconds * u ** (power + 1.0) / (power + 1.0) + v1 * max(t - seconds, 0.0)

    return _Pace(speed, way)


def _dipped(v: float, seconds: float, slow: float) -> _Pace:
    """The speed dips from v to slow * v in the middle of `seconds` and is back at v from their end on."""
    depth = v * (1.0 - slow)

    def speed(t: float) -> float:
        u = min(max(t / seconds, 0.0), 1.0)
        return v - depth * math.sin(math.pi * u) ** 2

    def way(t: float) -> float:
        u = min(max(t / seconds, 0.0), 1.0)
        return v * t - depth * seconds * (u / 2.0 - math.sin(2.0 * math.pi * u) / (4.0 * math.pi))

    return _Pace(speed, way)


def _plan(rest: tuple[Vec, ...], before: Pattern | None, after: Pattern | None, duration: float, phase0: float,
          pace: _Pace, heading: Callable[[float], float], stand: Callable[[float], float],
          mix: Callable[[float], float], cycles: float | None = None, join: bool = False,
          course: Callable[[float], float] | None = None, lead_phase: float | None = None) -> Motion:
    """Simulates the feet. `before` is the gait the clip starts in (None: out of the stance), `after` the gait
    it ends in (None: into the stance); phase0 is the cycle phase at t = 0 in the gait that schedules the
    clip's steps (`after`, or `before` for a stop). pace and heading (degrees the body and its way have
    turned to the left) are functions of the clip's time; `course` (None: the heading) turns the body's way
    on its own, the heading then only turns the body (a foot lands along the way, under the turned body);
    `cycles` is how far the cycle clock runs during the clip (None: at the scheduling gait's own rate);
    `join`: a foot that lands in the clip and stands through its end is set down where the gait after the
    clip has it then (it will lift that gait's reach behind its rest spot), not centred on its own stance;
    `lead_phase`: the cycle phase at t = 0 in the gait the clip starts in, where the scheduling gait's phase
    does not name it (two limbs strike together in one gait and apart in the other)."""
    gait = after or before
    lead = before or after
    pre = PRE_ROLL_CYCLES * before.period if before else 0.0
    post = POST_ROLL_CYCLES * gait.period + (0.0 if after else duration)
    count_before = int(round(pre / DT))
    count = count_before + int(round((duration + post) / DT)) + 1
    end_i = count_before + int(round(duration / DT))
    t0 = -count_before * DT
    clamp = lambda t: min(max(t, 0.0), duration)
    times = [t0 + i * DT for i in range(count)]
    psi = [heading(clamp(t)) for t in times]
    along = psi if course is None else [course(clamp(t)) for t in times]
    way = [pace.way(t) for t in times]
    # the cycle clock: the lead gait's before the clip, the scheduling gait's from its start
    in_clip = DT / gait.period if cycles is None else cycles / (end_i - count_before)
    phase = [0.0] * count
    phase[count_before] = phase0
    for i in range(count_before + 1, count):
        phase[i] = phase[i - 1] + (in_clip if i <= end_i else DT / gait.period)
    back = lead_phase if lead_phase is not None else phase0 if lead is gait else same_strike(gait, lead, phase0)
    for i in range(count_before - 1, -1, -1):
        phase[i] = back - (count_before - i) * DT / lead.period
    path: list[Vec] = [(0.0, 0.0)] * count
    for i in range(count_before + 1, count):
        ahead = rot((0.0, way[i] - way[i - 1]), (along[i - 1] + along[i]) / 2.0)
        path[i] = (path[i - 1][0] + ahead[0], path[i - 1][1] + ahead[1])
    for i in range(count_before - 1, -1, -1):
        ahead = rot((0.0, way[i + 1] - way[i]), (along[i] + along[i + 1]) / 2.0)
        path[i] = (path[i + 1][0] - ahead[0], path[i + 1][1] - ahead[1])
    stopped_i = (next((i for i in range(count_before, count) if pace.speed(times[i]) <= STILL_EPS), count)
                 if after is None else count)
    final = [(path[end_i][0] + rot(r, psi[end_i])[0], path[end_i][1] + rot(r, psi[end_i])[1]) for r in rest]

    def stance_at(i: int) -> float:
        if i < count_before:
            return before.stance
        return _stance(before, after, mix(clamp(times[i])))

    def clock(k: int, i: int) -> float:
        """Cycles since foot k's strike phase at sample i, in the gait that schedules that sample."""
        if i < count_before:
            return phase[i] - before.strikes[k]
        return phase[i] - gait.strikes[k]

    def down(k: int, i: int) -> bool:
        return (clock(k, i) + PHASE_EPS) % 1.0 < stance_at(i)

    def stance_way(k: int, land_i: int, lift_i: int) -> float:
        """The way the body covers while foot k stands after its strike at sample land_i (the exact strike
        and lift times, between the samples)."""
        if lift_i >= count - 1:
            return way[lift_i] - way[land_i]
        struck = math.floor(clock(k, land_i) + PHASE_EPS)              # whole cycles at the strike
        rate = clock(k, land_i) - clock(k, land_i - 1)
        t_land = times[land_i] - (clock(k, land_i) - struck) / rate * DT if rate > 0.0 else times[land_i]
        rate = clock(k, lift_i) - clock(k, lift_i - 1)
        over = clock(k, lift_i) - struck - stance_at(lift_i)
        t_lift = times[lift_i] - over / rate * DT if rate > 0.0 else times[lift_i]
        return pace.way(t_lift) - pace.way(t_land)

    motion = Motion(duration, rest, heading(duration), t0, path, psi, phase, stand, mix)
    for k, r in enumerate(rest):
        spots: list[tuple[Vec, float]] = [((0.0, 0.0), 0.0)] * count
        ups = [0.0] * count
        swings = [0.0] * count
        spot, spot_yaw = (path[0][0] + r[0], path[0][1] + r[1]), 0.0
        step: _Step | None = None
        for i in range(count):
            if step is None:
                at_rest = after is None and i >= count_before and math.dist(spot, final[k]) < REST_EPS
                if not down(k, i) and not at_rest and i < count - 1:
                    land_i = next((j for j in range(i + 1, count) if down(k, j)), count - 1)
                    lift_again = next((j for j in range(land_i + 1, count) if not down(k, j)), count - 1)
                    if after is None and lift_again >= stopped_i:
                        to_spot, to_yaw = final[k], psi[end_i]
                    else:
                        # a foot that lands before the clip lands as the loop it comes from has it
                        reach = before.reach() if land_i <= count_before else stance_way(k, land_i, lift_again) / 2.0
                        if join and count_before <= land_i <= end_i < lift_again:
                            reach = stance_way(k, land_i, lift_again) - after.reach()
                        if along is psi:
                            ahead = rot((r[0], r[1] + reach), psi[land_i])
                        else:
                            under, onward = rot(r, psi[land_i]), rot((0.0, reach), along[land_i])
                            ahead = (under[0] + onward[0], under[1] + onward[1])
                        to_spot, to_yaw = (path[land_i][0] + ahead[0], path[land_i][1] + ahead[1]), psi[land_i]
                    height = (before.lift + (after.lift - before.lift) * mix(clamp(times[i]))
                              if before and after else gait.lift)
                    step = _Step(i, land_i, spot, spot_yaw, to_spot, to_yaw, height)
            if step is not None and i >= step.land_i:
                spot, spot_yaw, step = step.to_spot, step.to_yaw, None
            if step is None:
                spots[i] = (spot, spot_yaw)
                continue
            u = (i - step.lift_i) / (step.land_i - step.lift_i)
            w = smooth(u)
            # the swing joins where it lifted and where it lands as the rig sees them (the body moves on under it)
            a = (step.from_spot[0] - path[step.lift_i][0], step.from_spot[1] - path[step.lift_i][1])
            b = (step.to_spot[0] - path[step.land_i][0], step.to_spot[1] - path[step.land_i][1])
            spots[i] = ((path[i][0] + a[0] + (b[0] - a[0]) * w, path[i][1] + a[1] + (b[1] - a[1]) * w),
                        step.from_yaw + (step.to_yaw - step.from_yaw) * w)
            ups[i] = step.lift * math.sin(math.pi * u)
            swings[i] = u
        motion._spots.append(spots)
        motion._up.append(ups)
        motion._swing.append(swings)
    return motion


def _stance(before: Pattern | None, after: Pattern | None, mix: float) -> float:
    if before and after:
        return before.stance + (after.stance - before.stance) * mix
    return (after or before).stance


def same_strike(gait: Pattern, other: Pattern, phase: float) -> float:
    """The phase in `other` at which the foot strikes that strikes at `phase` in `gait`."""
    foot = min(range(len(gait.strikes)), key=lambda k: abs((gait.strikes[k] - phase + 0.5) % 1.0 - 0.5))
    return other.strikes[foot]


def loop(rest: tuple[Vec, ...], gait: Pattern) -> Motion:
    """The gait's cycle from the first foot's strike."""
    return _plan(rest, gait, gait, gait.period, 0.0, _ramped(gait.speed, gait.speed, gait.period),
                 lambda t: 0.0, lambda t: 0.0, lambda t: 0.0)


def start(rest: tuple[Vec, ...], gait: Pattern, seconds: float, travel: float | None = None,
          join: bool = False) -> Motion:
    """Out of the stance into the gait: the body gathers speed over `seconds` (covering `travel`) and the
    clip ends on the loop's first pose. `join` (a many-legged gait, in which several limbs step during the
    start): every limb that lands in the clip is set down where the loop has it at the clip's end."""
    return _plan(rest, None, gait, seconds, 1.0 - seconds / gait.period, _ramped(0.0, gait.speed, seconds, travel),
                 lambda t: 0.0, lambda t: 1.0 - smooth(t / seconds), lambda t: 0.0, join=join)


def stop(rest: tuple[Vec, ...], gait: Pattern, strike: float, brake: float, seconds: float,
         travel: float | None = None, cycles: float | None = None) -> Motion:
    """Out of the gait after the strike at phase `strike`: the body brakes over `brake` s (covering
    `travel`), every foot not at rest takes a last step to it; the clip lasts `seconds` and ends in the
    stance. `cycles`: how far the cycle clock runs meanwhile (None: at the gait's own rate), for a slow
    many-legged gait whose last steps would otherwise take most of a cycle."""
    return _plan(rest, gait, None, seconds, strike, _ramped(gait.speed, 0.0, brake, travel), lambda t: 0.0,
                 lambda t: smooth(t / seconds), lambda t: 0.0, cycles=cycles)


def change(rest: tuple[Vec, ...], a: Pattern, b: Pattern, strike: float, seconds: float, cycles: float,
           travel: float | None = None, join: bool = False) -> Motion:
    """From gait a into gait b after a's strike at phase `strike`: within `seconds` the cycle runs on by
    `cycles` (to a strike of b's loop) while the speed changes (the body covering `travel`). `join` (a
    many-legged change): every limb that lands in the clip is set down where b's loop has it at the clip's
    end."""
    return _plan(rest, a, b, seconds, same_strike(a, b, strike), _ramped(a.speed, b.speed, seconds, travel),
                 lambda t: 0.0, lambda t: 0.0, lambda t: smooth(t / seconds), cycles=cycles, join=join,
                 lead_phase=strike)


def change_fits(a: Pattern, b: Pattern, seconds: float, travel: float) -> bool:
    """Whether the body can cover `travel` in a change of `seconds` (between the slower and the faster pace)."""
    return min(a.speed, b.speed) * seconds <= travel <= max(a.speed, b.speed) * seconds


def curve(rest: tuple[Vec, ...], gait: Pattern, strike: float, angle: float, cycles: float = 1.0,
          slow: float = 1.0, settle: float = 0.5) -> Motion:
    """One cycle of the gait that ends facing `angle` further left: the body and its way turn over the foot
    that stands in the first half, the foot in the air lands along the new way, then the other follows; a
    foot only turns in the air. `cycles` (a whole number of half cycles above one): the turn is spread over
    that many cycles, each foot landing along the way as it is then, and is complete `settle` cycles (half a
    cycle) before the end (a long body whose legs cannot follow an octant within one stance; a gait whose
    feet stand longer than half a cycle needs a settle of at least its stance, or a foot set down while the
    body still turns stands off the loop at the end). `slow` (below 1): the pace dips to that share while the
    body turns and is back when the turn is complete, so the steps shorten meanwhile (a wide body on short
    legs: the outer legs' roots sweep further than they reach at the full pace)."""
    seconds = cycles * gait.period
    turned = ((lambda t: angle * smooth(2.0 * t / gait.period)) if cycles == 1.0 else
              (lambda t: angle * smooth(t / (seconds - settle * gait.period))))
    turning = gait.period / 2.0 if cycles == 1.0 else seconds - settle * gait.period
    pace = _ramped(gait.speed, gait.speed, seconds) if slow == 1.0 else _dipped(gait.speed, turning, slow)
    return _plan(rest, gait, gait, seconds, strike, pace, turned, lambda t: 0.0, lambda t: 0.0)


def settle(rest: tuple[Vec, ...], gait: Pattern, phase: float, travel: float, brake: float, land: float,
           close: float) -> Motion:
    """Out of the gait at any moment of its cycle, for a body that stops when it is told to and not on a
    strike (the player: its physics brakes it). The body comes to rest over `brake` s, covering `travel`;
    within `land` s every foot in the air sets down on the rest spot it will have when the body has come
    to rest, then each foot that stands off its rest spot steps to it, `close` s each, the one that has
    stood longest first. Ends in the stance."""
    cycle = loop(rest, gait)
    now = cycle.feet((phase % 1.0) * gait.period)
    final = [(r[0], r[1] + travel) for r in rest]
    spots0 = [(r[0] + f.right, r[1] + f.forward) for r, f in zip(rest, now)]
    age = lambda k: (phase - gait.strikes[k]) % 1.0
    standing = sorted((k for k, f in enumerate(now) if f.planted and math.dist(spots0[k], final[k]) >= REST_EPS),
                      key=age, reverse=True)
    seconds = max(land + close * len(standing), brake)     # no foot may be left to step: the body still brakes
    count_end = int(round(seconds / DT))
    count = count_end + 1
    way = [travel * (1.0 - (1.0 - min(i * DT / brake, 1.0)) ** 2) for i in range(count)]   # an even braking
    path: list[Vec] = [(0.0, w) for w in way]
    motion = Motion(seconds, rest, 0.0, 0.0, path, [0.0] * count, [phase] * count,
                    lambda t: smooth(t / seconds), lambda t: 0.0)
    for k, foot in enumerate(now):
        if foot.planted and k not in standing:          # at rest already
            lift_i = land_i = count
        elif foot.planted:
            lift_i = int(round((land + close * standing.index(k)) / DT))
            land_i = lift_i + int(round(close / DT))
        else:
            lift_i, land_i = 0, int(round(land / DT))
        spots, ups, swings = [], [], []
        for i in range(count):
            if i < lift_i:
                spots.append((spots0[k], foot.yaw))
                ups.append(0.0)
                swings.append(0.0)
                continue
            if i >= land_i:                             # set down on its rest spot, where the body comes to rest
                spots.append((final[k], 0.0))
                ups.append(0.0)
                swings.append(0.0)
                continue
            u = (i - lift_i) / (land_i - lift_i)
            w = smooth(u)
            # as the rig sees it: from where it was at its lift to its rest spot under the body at its landing
            a = (spots0[k][0] - path[lift_i][0], spots0[k][1] - path[lift_i][1])
            b = (final[k][0] - path[land_i][0], final[k][1] - path[land_i][1])
            spots.append(((path[i][0] + a[0] + (b[0] - a[0]) * w, path[i][1] + a[1] + (b[1] - a[1]) * w),
                          foot.yaw * (1.0 - w)))
            # a foot caught in the air comes down from its height, one that steps now rises first
            ups.append(max(foot.up * (1.0 - u), gait.lift * math.sin(math.pi * u)))
            swings.append(max(u, PHASE_EPS))
        motion._spots.append(spots)
        motion._up.append(ups)
        motion._swing.append(swings)
    return motion


def veer(rest: tuple[Vec, ...], gait: Pattern, phase: float, angle: float, seconds: float) -> Motion:
    """The gait from cycle phase `phase` on, with its way turned `angle` further left at once (a body steered
    by its physics: the player) while the body turns after it over `seconds` (eased): a foot that stands keeps
    its spot, a foot in the air lands along the new way under the turning body. Ends facing the new way."""
    turned = lambda t: angle * smooth(t / seconds)
    return _plan(rest, gait, gait, seconds, phase, _ramped(gait.speed, gait.speed, seconds), turned,
                 lambda t: 0.0, lambda t: 0.0, course=lambda t: angle if t > 0.0 else 0.0)


def step_turn(rest: tuple[Vec, ...], angle: float, seconds: float, lift: float,
              order: tuple[int | tuple[int, ...], ...], rounds: int = 1) -> Motion:
    """A turn on the spot by `angle` (left is positive): the feet step round one after the other in `order`
    (an entry may name several feet that step together), each step in its own share of `seconds`; with
    `rounds` every foot steps that many times, an equal share of the angle each. The body turns with them."""
    count_end = int(round(seconds / DT))
    count = count_end + 1
    path: list[Vec] = [(0.0, 0.0)] * count
    theta = [angle * smooth(i / count_end) for i in range(count)]
    motion = Motion(seconds, rest, angle, 0.0, path, theta, [0.0] * count, lambda t: 1.0, lambda t: 0.0)
    groups = [(entry,) if isinstance(entry, int) else tuple(entry) for entry in order]
    share = count_end // (len(groups) * rounds)
    if share < 1:
        raise ValueError(f"step_turn: {seconds} s leave no time for {len(groups) * rounds} steps")
    for k, r in enumerate(rest):
        slot = next(i for i, group in enumerate(groups) if k in group)
        spots, ups, swings = [], [], []
        for i in range(count):
            # the step this sample belongs to: the foot's last one that has begun
            done = min(max((i // share - slot) // len(groups), 0), rounds - 1)
            lift_i = (done * len(groups) + slot) * share
            u = min(max((i - lift_i) / share, 0.0), 1.0)
            w = smooth(u)
            a0, a1 = angle * done / rounds, angle * (done + 1) / rounds
            at, to = (r if done == 0 else rot(r, a0)), rot(r, a1)
            spots.append(((at[0] + (to[0] - at[0]) * w, at[1] + (to[1] - at[1]) * w), a0 + (a1 - a0) * w))
            ups.append(lift * math.sin(math.pi * u) if 0.0 < u < 1.0 else 0.0)
            swings.append(u if 0.0 < u < 1.0 else 0.0)
        motion._spots.append(spots)
        motion._up.append(ups)
        motion._swing.append(swings)
    return motion


def blend(a: dict, b: dict, w: float) -> dict:
    """Pose a toward pose b (w 0..1), channel by channel ({bone: {"loc", "rot", "scale"}}; a missing channel
    is the rest value)."""
    out = {}
    for bone in {**a, **b}:
        from_, to = a.get(bone, {}), b.get(bone, {})
        out[bone] = {}
        for ch in {**from_, **to}:
            rest_value = (1.0, 1.0, 1.0) if ch == "scale" else (0.0, 0.0, 0.0)
            out[bone][ch] = tuple(x + (y - x) * w for x, y in zip(from_.get(ch, rest_value), to.get(ch, rest_value)))
    return out


def gap(a: list[Foot], b: list[Foot]) -> float:
    """How far the feet planted in both `a` and `b` are apart (m): the slide a planted foot would show where
    two clips meet (e.g. gap(start.end_feet(), loop.feet(0.0))). Feet in the air are not compared (see the
    module's note on joins)."""
    return max((math.hypot(x.right - y.right, x.forward - y.forward) for x, y in zip(a, b)
                if x.planted and y.planted), default=0.0)


def slide(motion: Motion, starts: list[float]) -> float:
    """The largest slide of a foot planted in two key poses in a row (m): 0 for a planned clip."""
    worst = 0.0
    marks = [*starts, motion.duration]
    for a, b in zip(marks, marks[1:]):
        body_a, body_b = motion.body(a), motion.body(b)
        for k, (fa, fb) in enumerate(zip(motion.feet(a), motion.feet(b))):
            if fa.planted and fb.planted:
                worst = max(worst, math.hypot(fa.right + body_a[0] - fb.right - body_b[0],
                                              fa.forward + body_a[1] - fb.forward - body_b[1]))
    return worst


class PlannedClip(Protocol):
    """What clip_faults() reads of a character's planned clip."""
    motion: Motion | None          # None: a clip that is not planned (keyed poses, no travel)
    loop: bool
    gait: str                      # the gait whose loop the clip leaves ("" = none)
    strike: float                  # the cycle phase the clip starts on
    enters: tuple | None           # (loop clip, loop pose) the clip leads into

    def starts(self) -> list[float]: ...


def clip_faults(clips: Mapping[str, PlannedClip], loop_of: Callable[[str], str], beat: float = BEAT) -> list[str]:
    """The planted feet of a figure's planned clips: no slide inside a clip, none where two clips meet or a
    loop closes, and every one-shot that ends in the stance ends standing on the rest spots. `loop_of` names
    the loop clip of a clip's gait. Returns the faults."""
    faults = []
    for name, clip in clips.items():
        motion = clip.motion
        if motion is None:
            continue
        slid = slide(motion, clip.starts())
        if slid > JOIN_EPS:
            faults.append(f"{name}: a planted foot slides {slid * 1000:.1f} mm")
        if clip.loop:
            off = gap(motion.feet(0.0), motion.end_feet())
            if off > JOIN_EPS:
                faults.append(f"{name}: {off * 1000:.1f} mm off where the loop closes")
        if clip.gait and not clip.loop and motion.stand(0.0) < 1.0:
            before = clips[loop_of(clip.gait)].motion
            off = gap(before.feet(clip.strike * before.duration), motion.feet(0.0))
            if off > JOIN_EPS:
                faults.append(f"{name}: {off * 1000:.1f} mm off the {clip.gait} loop at its start")
        if clip.enters:
            loop_clip, pose = clip.enters
            off = gap(motion.end_feet(), clips[loop_clip].motion.feet(pose * beat))
            if off > JOIN_EPS:
                faults.append(f"{name}: {off * 1000:.1f} mm off the {loop_clip} loop at its end")
        elif not clip.loop:
            end = motion.end_feet()
            off = max(math.hypot(f.right, f.forward) for f in end)
            if off > JOIN_EPS or not all(f.planted for f in end):
                faults.append(f"{name}: a foot ends {off * 1000:.1f} mm off its rest spot or in the air")
    return faults
