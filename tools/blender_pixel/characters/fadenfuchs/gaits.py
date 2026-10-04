"""Fadenfuchs locomotion as functions of time (pure Python; locomotion quality rule, user 2026-10-01/02).

Every clip in which the fox moves is a planned motion of its four paws (creature_gait.py): a planted paw keeps
its spot on the ground while the body moves on, so nothing slides or turns on the ground. Each gait has its
loop, a start out of the stance, a stop after either of its two exit strikes, curves to either side and
changes into its neighbour gaits; on the spot the fox turns in steps (diagonal pairs) or with a hop. Sampled
at the world's 100 ms beat (character.json frame_durations_ms, written from here by
tools/blender_pixel/gait_specs.py).

User decisions 2026-10-04: walk 0.3 m/s (a four-beat walk: hind left, front left, hind right, front right),
trot 1.0 m/s (diagonal pairs), gallop 2.6 m/s (the flight: hind paws, then front paws); the walk with 8 and
with 6 poses and the gallop with 6 and with 4 poses are built side by side until the user has picked (WALK6,
FLEE4: the losers and this note go then); calm it turns in steps, in a hurry with the hop.

The front legs stand almost stretched at rest, so a paw ahead or behind pulls the body down: the body comes
down until every leg reaches its paw (poses.body_drop), which is the gaits' bob; check() refuses a pose in
which a paw is out of reach.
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
_PROFILE = json.loads((TOOLS / "profiles" / f"{CHAR['profile']}.json").read_text())
GAME_PER_MASTER = cg.game_per_master(CHAR, _PROFILE)
BEAT, KEY_GAP, JOIN_EPS = cg.BEAT, cg.KEY_GAP, cg.JOIN_EPS
REST = poses.PAW_REST                      # hind left, front left, hind right, front right (poses.LIMBS)
HL, FL, HR, FR = range(4)
LIMB_NAMES = poses.LIMBS
EXITS = (("l", 0.0), ("r", 0.5))           # the cycle phases a gait may be left on (a stop, a curve, a change)
TURN_DEG = 45.0                            # one octant
TURN_SECONDS = 0.4                         # per octant: the two diagonal pairs step round one after the other
TURN_LIFT = 0.04
TURN_PAIRS = ((HL, FR), (FL, HR))
TURN_HEAD = 12.0                           # deg the head leads a turn or a curve
TURN_TAIL = 8.0                            # deg per bone the tail swings out of a turn
STOP_SEARCH_CYCLES = 2.0                   # a stop is looked for up to this many cycles after the brake
MAX_DROP = 0.075                           # m the body may come down for its paws (below: the pose is refused)
CHANGE_DROP = 0.035                        # ... in a gait change, if a clock run can do with it
TWO_PI = 2.0 * math.pi


@dataclass(frozen=True)
class Gait:
    """One gait: its pace and footfalls (master m) and how the body rides it (degrees, m)."""
    speed_mps: float                 # game metres per second
    period: float                    # seconds per cycle
    strikes: tuple[float, ...]       # cycle phase of each paw's strike (HL, FL, HR, FR)
    ride: str                        # how the body rides it: "walk", "trot" or "gallop"
    lift: float                      # swing height
    reach: float | None = None       # a paw strikes this far ahead of its rest spot (None: by `stance`)
    stance: float = 0.5              # share of the cycle a paw stands (when reach is None)
    starts: tuple[float, ...] = (0.4,)   # start lengths tried in this order (s)
    brake: float = 0.2               # s the stop brakes
    brake_travel: bool = True        # the stop ends over the paws that struck (False: it runs out over more steps)
    stop_cycles: float | None = None  # the cycle clock of a stop (None: the gait's own rate)
    hop_turn: bool = False           # in a hurry: out of the stance it turns two octants or more with the hop
    crouch: float = 0.0              # the body carried this much lower
    hop: float = 0.0                 # the body rises this much in a flight
    lean: float = 0.0                # forward lean
    flex: float = 0.0                # the back arches and stretches (gallop), the shoulders and hips swing (walk)
    head: float = 0.0                # head carried lower (deg)
    nod: float = 0.0                 # head nod
    ears: float = 0.0                # ears laid back (deg, negative)
    tail_side: float = 0.0           # tail wave to the sides (deg per bone)
    tail_pitch: float = 0.0          # tail wave up and down
    tail_back: float = 0.0           # tail laid back

    def pattern(self) -> cg.Pattern:
        speed = self.speed_mps / GAME_PER_MASTER
        stance = self.stance if self.reach is None else 2.0 * self.reach / (speed * self.period)
        return cg.Pattern(self.period, speed, stance, self.lift, self.strikes)


FOUR_BEAT = (0.0, 0.25, 0.5, 0.75)         # hind left, front left, hind right, front right
FOUR_BEAT_6 = (0.0, 2 / 6, 0.5, 5 / 6)     # on the six poses: a front paw two poses after its hind paw
DIAGONAL = (0.0, 0.5, 0.5, 0.0)            # hind left with front right, then the other pair
GALLOP_6 = (0.0, 0.5, 1 / 6, 4 / 6)        # hind left, hind right, flight, front left, front right, flight
BOUND_4 = (0.0, 0.5, 0.0, 0.5)             # both hind paws, flight, both front paws, flight
_WALK = dict(ride="walk", lift=0.04, flex=4.0, nod=2.0, tail_side=10.0, tail_pitch=3.0)
_FLEE = dict(ride="gallop", lift=0.09, reach=0.165, crouch=0.045, hop=0.04, lean=5.0, flex=14.0, head=5.0, ears=-26.0,
             tail_pitch=8.0, tail_back=30.0, brake=0.4, brake_travel=False, hop_turn=True, starts=(0.2,))
GAITS = {
    # the quiet walk of a wandering fox: three or two paws on the ground, the tail swaying behind
    "walk": Gait(0.3, 0.8, FOUR_BEAT, stance=0.5, starts=(0.4,), brake=0.4, stop_cycles=0.75, **_WALK),
    # a light trot for longer ways: diagonal pairs with a short flight between them
    "trot": Gait(1.0, 0.4, DIAGONAL, ride="trot", lift=0.05, reach=0.1, crouch=0.005, hop=0.015, lean=2.0, flex=2.0,
                 nod=1.5, ears=-8.0, tail_side=8.0, tail_pitch=5.0, tail_back=12.0, starts=(0.2,)),
    # the flight from a hectic player: a gallop, the back arching and stretching, ears flat, the tail streaming
    "flee": Gait(2.6, 0.6, GALLOP_6, **_FLEE),
}
# built beside them until the user has picked the poses per cycle (see the module's note)
VARIANTS = {"walk6": Gait(0.3, 0.6, FOUR_BEAT_6, stance=0.5, starts=(0.3,), brake=0.3, stop_cycles=5 / 6, **_WALK),
            "flee4": Gait(2.6, 0.4, BOUND_4, **_FLEE)}
ALL_GAITS = {**GAITS, **VARIANTS}
# the gait changes that get their own clip (the others go through a stop and a start) and how long each lasts
CHANGES = {("walk", "trot"): 0.2, ("trot", "walk"): 0.4, ("trot", "flee"): 0.2, ("flee", "trot"): 0.2,
           ("walk", "flee"): 0.2, ("flee", "walk"): 0.4}
# turn_hop: a hop on the spot, keyed pose by pose; the game turns the facing while the paws are in the air
# (from the first "air" pose on) and lifts the sprite
HOP_POSES = [
    poses.p(0.95, drop=0.045, head=(-3, 0, 0), ears=(-12, -12), tail=(-5,)),               # crouch
    poses.p(1.05, spine=5, head=(4, 0, 0), ears=(-8, -8), tail=(-8, -4), tail_side=6, paws=poses.TUCK),   # up
    poses.p(1.0, ears=(4, 4), tail=(-4, 4), tail_side=-8, paws=poses.TUCK),                # round
    poses.p(0.94, drop=0.04, head=(-4, 0, 0), ears=(-10, -10), tail=(4,), tail_side=-4),   # landing squash
]
HOP_HEIGHT_PX = [0, 6, 6, 0]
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
    """Out of the stance into the gait. A paw that keeps standing through the whole start has to be where
    the loop's first pose has it, so the body covers exactly that way meanwhile; the paws that step are set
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
    """The shortest stop on the beat that leaves the loop without a slide and after which every paw stands
    at rest."""
    seconds = gait.brake
    while seconds <= gait.brake + STOP_SEARCH_CYCLES * gait.period:
        motion = _stop(gait, strike, seconds)
        end = motion.end_feet()
        if (all(f.planted and math.hypot(f.right, f.forward) < JOIN_EPS for f in end)
                and cg.gap(loop.feet(strike * gait.period), motion.feet(0.0)) <= JOIN_EPS):
            return seconds
        seconds = round(seconds + BEAT, 3)
    raise ValueError(f"{name}: no stop found after the strike at {strike}")


def _change(a: str, b: str, strike: float, seconds: float, clips: dict[str, Clip]) -> tuple[cg.Motion, int]:
    """From gait a into gait b after a's strike at `strike`, and the loop pose of b it leads into. Two gaits
    of four paws rarely share a footfall, so the cycle clock may run on by any whole number of b's poses
    during the change: the run nearest to both gaits' own rates is taken that joins both loops without a
    slide and keeps every paw in reach."""
    before, after = ALL_GAITS[a].pattern(), ALL_GAITS[b].pattern()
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
    for name, gait in ALL_GAITS.items():
        pattern = gait.pattern()
        count = _count(pattern.period)
        clips[name] = Clip(cg.loop(REST, pattern), count, True, name,
                           why=f"{count} poses at the world's 100 ms beat: {gait.speed_mps} m/s in the game")
        start = _start(name, gait, clips[name].motion)
        clips[f"{name}_start"] = Clip(start, _count(start.duration), False, name, enters=(name, 0),
                                      why="out of the stance: the body gathers speed, the first paws step out "
                                          "and the clip ends on the loop's first pose")
        for side, strike in EXITS:
            seconds = _stop_seconds(f"{name}_stop_{side}", gait, strike, clips[name].motion)
            clips[f"{name}_stop_{side}"] = Clip(_stop(gait, strike, seconds), _count(seconds), False, name,
                                                strike=strike,
                                                why="out of the gait after this strike: the body brakes, every "
                                                    "paw not at rest takes a last step into the stance")
            for turn, angle in (("left", TURN_DEG), ("right", -TURN_DEG)):
                clips[f"{name}_{turn}_{side}"] = Clip(cg.curve(REST, pattern, strike, angle), count, False, name,
                                                      strike=strike, enters=(name, _count(strike * pattern.period)),
                                                      why="one cycle that turns an octant: the body turns over "
                                                          "the paws that stand, each paw turns only in the air")
    for (a, b), seconds in CHANGES.items():
        for side, strike in EXITS:
            motion, pose = _change(a, b, strike, seconds, clips)
            clips[f"{a}_to_{b}_{side}"] = Clip(motion, _count(seconds), False, a, b, strike, (b, pose),
                                               why="the pace, the footfall and the body's motion change; every "
                                                   "paw that lands is set down where the new gait has it")
    for turn, angle, order in (("left", TURN_DEG, TURN_PAIRS), ("right", -TURN_DEG, TURN_PAIRS[::-1])):
        clips[f"turn_{turn}"] = Clip(cg.step_turn(REST, angle, TURN_SECONDS, TURN_LIFT, order), _count(TURN_SECONDS),
                                     False, why="an octant on the spot in two steps: a hind paw and the opposite "
                                                "front paw step round together, then the other pair")
    clips["turn_hop"] = Clip(None, len(HOP_POSES), False,
                             why="a hop on the spot: the game turns the facing while the paws are in the air")
    return clips


def _ride(g: Gait, p: float) -> dict:
    """The body riding a gait at cycle phase p: its designed drop and the bends of back, head, ears and tail."""
    hind, fore = g.strikes[HL], g.strikes[FL]
    if g.ride == "gallop":
        # the hind paws strike, the body stretches into the long flight, the front paws strike, it gathers
        mid_hind = (g.strikes[HL] + ((g.strikes[HR] - g.strikes[HL]) % 1.0) / 2.0) % 1.0
        mid_fore = (g.strikes[FL] + ((g.strikes[FR] - g.strikes[FL]) % 1.0) / 2.0) % 1.0
        long_flight = (mid_hind + ((mid_fore - mid_hind) % 1.0) * 0.7) % 1.0
        stretch = math.cos(TWO_PI * (p - long_flight))                # +1 stretched, -1 gathered
        air = 0.5 + 0.5 * math.cos(2.0 * TWO_PI * (p - long_flight))  # 1 in either flight
        return dict(drop=g.crouch - g.hop * air, lean=g.lean, spine=(0.6 * g.flex * stretch, 0.0),
                    hips=(-0.5 * g.flex * stretch, 0.0), head=(-g.head - 0.4 * g.flex * stretch, 0.0, 0.0),
                    ears=g.ears - 4.0 * air,
                    tail=poses.tail_wave(p - long_flight, pitch=g.tail_pitch, back=g.tail_back - 4.0 * stretch,
                                         pitch_cycles=1.0, lag=0.7))
    swing_h = math.cos(TWO_PI * (p - hind))       # +1 as the left hind paw strikes: the left hip leads
    swing_f = math.cos(TWO_PI * (p - fore))
    step = math.cos(2.0 * TWO_PI * (p - hind))    # +1 at either hind paw's strike
    air = 0.5 - 0.5 * step
    return dict(drop=g.crouch - g.hop * air, lean=g.lean, spine=(0.0, g.flex * swing_f), hips=(0.0, -g.flex * swing_h),
                head=(-g.head + g.nod * math.cos(2.0 * TWO_PI * (p - fore) - 0.6), -0.6 * g.flex * swing_f, 0.0),
                ears=g.ears,
                tail=poses.tail_wave(p - hind, side=g.tail_side, pitch=g.tail_pitch, back=g.tail_back))


def body_pose(gait: Gait, phase: float) -> dict:
    """The rig's pose of the body (without the paws) riding a gait at cycle phase `phase`."""
    r = _ride(gait, phase)
    pose = {"COG": {"scale": (1.0, 1.0, 1.0), "loc": (0.0, -r["drop"], 0.0), "rot": (r["lean"], 0.0, 0.0)},
            "SPINE": {"rot": (r["spine"][0], 0.0, r["spine"][1])}, "HIPS": {"rot": (r["hips"][0], 0.0, r["hips"][1])},
            "HEAD": {"rot": r["head"]}, "EAR.L": {"rot": (r["ears"], 0.0, 0.0)}, "EAR.R": {"rot": (r["ears"], 0.0, 0.0)}}
    pose.update(r["tail"])
    return pose


def _rot(pose: dict, bone: str) -> tuple:
    return pose.get(bone, {}).get("rot", (0.0, 0.0, 0.0))


def _reach_drop(pose: dict, feet: list, yaw: float) -> float | None:
    """The drop the body needs in this pose so every leg reaches its paw (None: out of reach)."""
    return poses.body_drop(feet, _rot(pose, "COG")[0], _rot(pose, "SPINE")[0], _rot(pose, "HIPS")[0], yaw)


def _body(clip: Clip, t: float) -> tuple[dict, list, float]:
    """A planned clip at `t` seconds: the body's pose before the reach is fitted, the paws and the yaw."""
    motion = clip.motion
    phase = motion.phase(t)
    stance = poses.p()
    pose = body_pose(ALL_GAITS[clip.gait], phase) if clip.gait else stance
    if clip.into:
        pose = cg.blend(pose, body_pose(ALL_GAITS[clip.into], phase), motion.mix(t))
    if clip.gait:
        pose = cg.blend(pose, stance, motion.stand(t))
    if motion.turn:
        # the head leads the turn while it lasts, the tail swings out of it
        share = math.sin(math.pi * min(t / motion.duration, 1.0))
        side = math.copysign(1.0, motion.turn)
        head = _rot(pose, "HEAD")
        pose["HEAD"] = {"rot": (head[0], head[1], head[2] + TURN_HEAD * side * share)}
        swing = poses.tail_wave(0.25, side=TURN_TAIL * side * share, cycles=0.0, lag=-0.4)
        for bone, ch in swing.items():
            was = _rot(pose, bone)
            pose[bone] = {"rot": (was[0], was[1], was[2] + ch["rot"][2])}
    return pose, motion.feet(t), motion.body(t)[2]


def pose_at(name: str, t: float) -> dict:
    """The whole rig's pose of a clip at `t` seconds."""
    if name == "stance":
        return poses.p()
    if name == "turn_hop":
        return dict(HOP_POSES[min(_count(t), len(HOP_POSES) - 1)])
    pose, feet, yaw = _body(CLIPS[name], t)
    cog = pose["COG"]
    need = _reach_drop(pose, feet, yaw)
    drop = max(-cog["loc"][1], need if need is not None else MAX_DROP)
    pose["COG"] = {**cog, "loc": (0.0, -drop, 0.0)}
    pose = poses.turned(pose, yaw)
    pose.update(poses.planned_paws(feet))
    return pose


def travel(name: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right]."""
    clip = CLIPS[name]
    if clip.motion is None:
        return [[0.0, 0.0]] * clip.poses
    return [[round(f, 5), round(r, 5)] for f, r in clip.motion.travel(clip.starts())]


def _semantics(clip: Clip) -> list[str]:
    """What each key pose shows: the paws that strike on it, the paws that stand, or the flight."""
    names, seen = [], {}
    on_strike = clip.gait and clip.motion.stand(0.0) < 1.0     # a loop, a stop, a curve, a change
    for t in clip.starts():
        now = clip.motion.feet(t)
        if t > 0.0:
            before = clip.motion.feet(t - cg.DT)
            struck = [LIMB_NAMES[k] for k, f in enumerate(now) if f.planted and not before[k].planted]
        else:
            strikes = ALL_GAITS[clip.gait].strikes if on_strike else ()
            struck = [LIMB_NAMES[k] for k, s in enumerate(strikes) if abs(s - clip.strike) < cg.PHASE_EPS]
        standing = [LIMB_NAMES[k] for k, f in enumerate(now) if f.planted]
        label = ("strike_" + "_".join(struck) if struck else
                 "stand_" + "_".join(standing) if standing else "flight")
        seen[label] = seen.get(label, 0) + 1
        names.append(label if seen[label] == 1 else f"{label}.{seen[label]}")
    return names


def specs() -> dict:
    """character.json "animations" entries of the locomotion clips."""
    out = {}
    for name, clip in CLIPS.items():
        count = clip.poses
        spec = {"action": f"FADENFUCHS_{name.upper()}", "frame_start": 1, "frame_end": KEY_GAP * count,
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
    for name, gait in ALL_GAITS.items():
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
    """A clip's key poses in which a paw is out of a leg's reach or the body is pulled down beyond `limit`."""
    faults = []
    for i, t in enumerate(clip.starts()):
        need = _reach_drop(*_body(clip, t))
        if need is None or need > limit:
            faults.append(f"{name} pose {i}: a paw is out of reach" if need is None else
                          f"{name} pose {i}: the body comes down {need * 1000:.0f} mm for its paws")
    return faults


def check() -> list[str]:
    """Every clip's planted paws: no slide inside a clip, none where two clips meet or a loop closes, every
    one-shot that ends in the stance ends on the rest spots; and every leg reaches its paw. Returns the faults."""
    return cg.clip_faults(CLIPS, lambda gait: gait) + [fault for name, clip in CLIPS.items() if clip.motion
                                                       for fault in _reach_faults(name, clip)]


CLIPS = _clips()


if __name__ == "__main__":
    for clip_name, clip_ in CLIPS.items():
        total = [round(sum(t[0] for t in travel(clip_name)) * GAME_PER_MASTER, 3),
                 round(sum(t[1] for t in travel(clip_name)) * GAME_PER_MASTER, 3)]
        drops = ([round(-pose_at(clip_name, t)["COG"]["loc"][1] * 1000) for t in clip_.starts()] if clip_.motion else [])
        print(f"{clip_name:20s} {clip_.poses} poses  travel {total} game m  drop mm {drops}  "
              f"{' '.join(_semantics(clip_)) if clip_.motion else ''}")
    print("\n".join(check()) or "all clips: planted paws stay put, every leg reaches its paw")
