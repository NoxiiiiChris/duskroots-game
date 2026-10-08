"""Eisschnepfe locomotion on the ground as functions of time (pure Python; locomotion quality rule, user
2026-10-01/02).

The bird hops on both feet. Every clip in which it moves on the ground is a planned motion of its two feet
(creature_gait.py): they strike together, stand for a quarter or a fifth of the cycle while the body passes over them
(a landing crouch, then the push) and fly the rest, so nothing slides or turns on the ground. A hop has its
loop, a start out of the stance, a stop after its strike and curves to either side; on the spot the bird
turns with a small hop of an octant, and when it is startled with one hop in whose air the game turns it as
far as it has to. Sampled at the world's 100 ms beat (character.json frame_durations_ms, written from here
by tools/blender_pixel/gait_specs.py).

User decisions 2026-10-08: the hop stays 0.8 m/s; two hops are built for the review, a sparrow hop of 4 poses
(0.32 m) and a long hop of 6 poses (0.48 m), the user picks one; turns on the spot are hops (picked over
single steps); every clip stands on stance B (poses.py); an individual's pace follows its size.

The legs are short (0.28 and 0.29 m): the body comes down until both legs reach their feet (gaits._fit,
poses.limb_needs), which is the landing crouch; check() refuses a pose in which a foot is out of reach. The
flight clips (flap, glide, hover, ...) carry no foot on the ground and are keyed in actions.py.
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
LIMB_NAMES = poses.LIMBS
BOTH = (0.0, 0.0)                          # each foot's strike in the cycle: together
EXIT = 0.0                                 # the cycle phase a hop may be left on (a stop, a curve): its strike
TURN_DEG = 45.0                            # one octant
TURN_SECONDS = 0.3                         # a small hop round an octant
TURN_LIFT = 0.07
TURN_RISE = 0.05                           # m the body rises in it
HOP_TURN_SECONDS = 0.4                     # startled: one hop, the game turns the facing in its air
HOP_TURN_POSE = 2                          # ... from this pose on
HOP_TURN_LIFT = 0.13
HOP_TURN_RISE = 0.11
STOP_SEARCH_CYCLES = 2.0                   # a stop is looked for up to this many cycles after the brake
MAX_DROP = 0.11                            # m below the rig's rest height the body may come down for its feet
AIR_TUCK = 0.6                             # share of the body's rise the feet are drawn up beyond it
HEAD_LEVEL = 0.7                           # the head pitches back this share of the body's lean (the eyes stay level)

# wings through a hop (poses.wing keywords): on the ground, flicked down in the push, open in the air, braking
_W_GROUND = poses.HALF
_W_PUSH = dict(upper=(-56, 34), fore=(-12, 34), hand=(-8, 20), fan=2, lift=8, end=6)
_W_AIR = dict(upper=(-36, 32), arm=(4, 0), fore=(-6, 34), hand=(-2, 20), fan=6, lift=-5, end=-5)
_W_BRAKE = dict(upper=(-40, 28), arm=(4, -2), fore=(-4, 30), hand=(0, 18), fan=10, lift=4, end=5)


@dataclass(frozen=True)
class Gait:
    """One hop: its pace and footfalls (master m) and how the body rides it (degrees, m)."""
    speed_mps: float                 # game metres per second
    period: float                    # seconds per hop
    lift: float                      # the feet's height at the top of the hop
    rise: float                      # the body's
    crouch: float                    # the body comes down this much as it lands
    lean: float                      # forward lean in the push
    flare: float                     # the body pitches up before it lands
    starts: tuple[float, ...]        # start lengths tried in this order (s)
    stance: float = 0.25             # share of the cycle the feet stand
    brake: float = 0.1               # s the stop brakes

    def pattern(self) -> cg.Pattern:
        return cg.Pattern(self.period, self.speed_mps / GAME_PER_MASTER, self.stance, self.lift, BOTH)


GAITS = {
    # the sparrow hop: quick and flat, land, push, two poses in the air
    "hop4": Gait(0.8, 0.4, lift=0.13, rise=0.09, crouch=0.045, lean=7.0, flare=5.0, starts=(0.2, 0.3)),
    # the long hop: land, push, four poses in the air, the wings open wider
    "hop6": Gait(0.8, 0.6, lift=0.24, rise=0.18, crouch=0.06, lean=10.0, flare=8.0, starts=(0.3, 0.4, 0.2),
                 stance=0.2),
}


@dataclass(frozen=True)
class Clip:
    motion: cg.Motion | None       # None: the stance (a keyed pose, no travel)
    poses: int
    loop: bool
    gait: str = ""                 # the hop whose body motion the clip shows
    strike: float = 0.0            # the cycle phase the clip starts on
    enters: tuple | None = None    # (gait, loop pose) the clip leads into
    rise: float = 0.0              # a turn on the spot: the body rises this much in its hop
    why: str = ""

    def starts(self) -> list[float]:
        return [BEAT * i for i in range(self.poses)]


def _count(seconds: float) -> int:
    return int(round(seconds / BEAT))


def _joins(motion: cg.Motion, loop: cg.Motion, at: float = 0.0) -> bool:
    return cg.gap(motion.end_feet(), loop.feet(at)) <= JOIN_EPS


def _start(name: str, gait: Gait, loop: cg.Motion) -> cg.Motion:
    """Out of the stance into the hop: the first start length whose feet land where the loop has them."""
    pattern = gait.pattern()
    for seconds in gait.starts:
        motion = cg.start(REST, pattern, seconds, join=True)
        samples = [BEAT * i for i in range(_count(seconds))]
        clip = Clip(motion, len(samples), False, name)
        if _joins(motion, loop) and cg.slide(motion, samples) <= JOIN_EPS and not _reach_faults(f"{name}_start", clip):
            return motion
    raise ValueError(f"{name}_start: none of the start lengths {gait.starts} meets the loop")


def _stop(gait: Gait, seconds: float) -> cg.Motion:
    pattern = gait.pattern()
    return cg.stop(REST, pattern, EXIT, gait.brake, seconds, pattern.reach())


def _stop_seconds(name: str, gait: Gait, loop: cg.Motion) -> float:
    """The shortest stop on the beat that leaves the loop without a slide and after which both feet stand at
    rest: the body passes over the feet it landed on and stays there."""
    seconds = gait.brake + BEAT
    while seconds <= gait.brake + STOP_SEARCH_CYCLES * gait.period:
        motion = _stop(gait, seconds)
        end = motion.end_feet()
        if (all(f.planted and math.hypot(f.right, f.forward) < JOIN_EPS for f in end)
                and cg.gap(loop.feet(EXIT), motion.feet(0.0)) <= JOIN_EPS
                and cg.slide(motion, [BEAT * i for i in range(_count(seconds))]) <= JOIN_EPS):
            return seconds
        seconds = round(seconds + BEAT, 3)
    raise ValueError(f"{name}: no stop found after the strike")


def _curve(gait: Gait, angle: float) -> cg.Motion:
    """One hop that turns an octant: the body and its way turn only while the feet are in the air."""
    pattern = gait.pattern()
    return cg.curve(REST, pattern, EXIT, angle, hold=gait.stance * pattern.period)


def _clips() -> dict[str, Clip]:
    clips = {"stance": Clip(None, 1, True, why="the rest pose every ground clip starts from and ends in")}
    for name, gait in GAITS.items():
        pattern = gait.pattern()
        count = _count(pattern.period)
        clips[name] = Clip(cg.loop(REST, pattern), count, True, name,
                           why=f"{count} poses at the world's 100 ms beat: {gait.speed_mps} m/s in the game, "
                               f"{round(gait.speed_mps * gait.period, 2)} m a hop; both feet land, stand through "
                               "the push and fly")
        start = _start(name, gait, clips[name].motion)
        clips[f"{name}_start"] = Clip(start, _count(start.duration), False, name, enters=(name, 0),
                                      why="out of the stance: the first hop, shorter, lands on the loop's "
                                          "first pose")
        seconds = _stop_seconds(f"{name}_stop", gait, clips[name].motion)
        clips[f"{name}_stop"] = Clip(_stop(gait, seconds), _count(seconds), False, name,
                                     why="out of the hop after its landing: the body passes over the feet it "
                                         "landed on and settles into the stance")
        for turn, angle in (("left", TURN_DEG), ("right", -TURN_DEG)):
            motion = _curve(gait, angle)
            clips[f"{name}_{turn}"] = Clip(motion, _count(motion.duration), False, name, enters=(name, 0),
                                           why="one hop that turns an octant: the body and the feet turn only "
                                               "in the air and land along the new way")
    for turn, angle in (("left", TURN_DEG), ("right", -TURN_DEG)):
        clips[f"turn_{turn}"] = Clip(cg.step_turn(REST, angle, TURN_SECONDS, TURN_LIFT, ((0, 1),)),
                                     _count(TURN_SECONDS), False, rise=TURN_RISE,
                                     why="an octant on the spot: a small hop, the body and the feet turn in "
                                         "the air")
    clips["turn_hop"] = Clip(cg.step_turn(REST, 0.0, HOP_TURN_SECONDS, HOP_TURN_LIFT, ((0, 1),)),
                             _count(HOP_TURN_SECONDS), False, rise=HOP_TURN_RISE,
                             why="startled: one hop on the spot, the game turns the facing while the feet are "
                                 "in the air")
    return clips


def _mixed(a: dict, b: dict, w: float) -> dict:
    """Two wing shapes (poses.wing keywords) mixed, w 0..1 toward b."""
    out = {}
    for key in set(a) | set(b):
        zero = 0.0 if key in ("fan", "lift", "end") else (0.0, 0.0)
        va, vb = a.get(key, zero), b.get(key, zero)
        out[key] = (va + (vb - va) * w if isinstance(zero, float) else
                    tuple(x + (y - x) * w for x, y in zip(va, vb)))
    return out


def _ride(g: Gait, p: float) -> dict:
    """The body riding a hop at cycle phase p (poses.p keywords): on the ground it comes down as it lands and
    leans into the push with a flick of the wings; in the air it rises, the wings open, and it pitches up to
    brake before it lands."""
    p %= 1.0
    if p < g.stance:
        s = p / g.stance
        drop = g.crouch * (1.0 - 0.6 * s)
        lean, flare = g.lean * s, g.flare * (1.0 - s)
        wings = _mixed(_W_BRAKE, _W_PUSH, cg.smooth(s))
        tail_low, tail = 4.0 * (1.0 - s), (6.0 * (1.0 - s), 0.0)
    else:
        a = (p - g.stance) / (1.0 - g.stance)
        drop = -g.rise * math.sin(math.pi * a) + g.crouch * 0.4 * (1.0 - a) + g.crouch * cg.smooth((a - 0.7) / 0.3)
        lean, flare = g.lean * (1.0 - cg.smooth(a / 0.5)), g.flare * cg.smooth((a - 0.5) / 0.5)
        wings = (_mixed(_W_PUSH, _W_AIR, cg.smooth(a / 0.4)) if a < 0.6 else
                 _mixed(_W_AIR, _W_BRAKE, cg.smooth((a - 0.6) / 0.4)))
        tail_low, tail = 14.0 * math.sin(math.pi * a), (-5.0 * math.sin(math.pi * a), 0.0)
    # the flare pitches the body about its hips (BODY), so the legs' roots stay over the feet they land on
    pitch = lean - flare
    return dict(drop=drop, lean=lean, body=(flare, 0.0, 0.0), head=(HEAD_LEVEL * pitch, 0.0, 0.0),
                neck=(0.3 * pitch, 0.0, 0.0), wings=wings, tail_low=tail_low, tail=tail)


def body_pose(gait: Gait, phase: float) -> dict:
    """The rig's pose of the body riding a hop at cycle phase `phase` (the feet on the stance)."""
    return poses.p(**_ride(gait, phase))


def _spot_hop(rise: float, u: float) -> dict:
    """The body in a hop on the spot, u 0..1 through it: a crouch, up with a flick of the wings, down."""
    air = math.sin(math.pi * u)
    wings = _mixed(_W_GROUND, _W_PUSH, 1.0) if u < 0.34 else _mixed(_W_AIR, _W_BRAKE, cg.smooth((u - 0.34) / 0.66))
    if u <= 0.0:
        return poses.p(drop=0.035, lean=5.0, head=(3.5, 0.0, 0.0), wings=_mixed(poses.FOLDED, _W_GROUND, 0.5))
    return poses.p(drop=-rise * air, lean=-3.0 * air, wings=wings, tail_low=12.0 * air)


def _stance() -> dict:
    """The rest pose: perched, the wings folded down."""
    return poses.p(wings=poses.FOLDED)


def _rot(pose: dict, bone: str) -> tuple:
    return pose.get(bone, {}).get("rot", (0.0, 0.0, 0.0))


def _fit(pose: dict, feet: list, yaw: float) -> tuple[dict, list, float | None]:
    """A planned pose fitted to the legs' reach: the feet with the ones in the air drawn up under the body, and
    how far below the rig's rest height the body has to be for its planted feet (None: a planted foot is out
    of reach)."""
    lean = _rot(pose, "COG")[0]
    body = _rot(pose, "BODY")
    designed = -pose["COG"]["loc"][1]
    needs = poses.limb_needs(feet, lean, body, yaw)
    planted = [needs[k] for k, foot in enumerate(feet) if foot.planted]
    if any(need is None for need in planted):
        return pose, feet, None
    drop = max([designed] + planted)
    return pose, poses.carried(feet, drop, lean, body, yaw), drop


def _body(clip: Clip, t: float) -> tuple[dict, list, float]:
    """A planned clip at `t` seconds: the body's pose before the reach is fitted, the feet and the yaw."""
    motion = clip.motion
    if clip.rise:
        pose = _spot_hop(clip.rise, t / motion.duration)
    else:
        pose = cg.blend(body_pose(GAITS[clip.gait], motion.phase(t)), _stance(), motion.stand(t))
    return pose, motion.feet(t), motion.body(t)[2]


def pose_at(name: str, t: float) -> dict:
    """The whole rig's pose of a clip at `t` seconds."""
    if name == "stance":
        return _stance()
    clip = CLIPS[name]
    pose, feet, drop = _fit(*_body(clip, t))
    yaw = clip.motion.body(t)[2]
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
    on_strike = clip.gait and clip.motion.stand(0.0) < 1.0     # a loop, a stop, a curve
    for t in clip.starts():
        now = clip.motion.feet(t)
        if t > 0.0:
            before = clip.motion.feet(t - cg.DT)
            struck = [LIMB_NAMES[k] for k, f in enumerate(now) if f.planted and not before[k].planted]
        else:
            struck = list(LIMB_NAMES) if on_strike else []
        standing = [LIMB_NAMES[k] for k, f in enumerate(now) if f.planted]
        # limbs joined by "-": two limb names in a row must not spell a token of the naming audit (tools/check.py)
        label = ("strike_" + "-".join(struck) if struck else
                 "stand_" + "-".join(standing) if standing else "flight")
        seen[label] = seen.get(label, 0) + 1
        names.append(label if seen[label] == 1 else f"{label}.{seen[label]}")
    return names


def specs() -> dict:
    """character.json "animations" entries of the ground locomotion clips."""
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
    """The gait table the game hops by (library.json runtime): per hop its pace, loop, start and, on its
    strike, the clips that may follow; where each clip leads and how it turns."""
    gaits, enters, turns = {}, {}, {}
    for name, gait in GAITS.items():
        gaits[name] = {"speed_mps": gait.speed_mps, "loop": name, "start": f"{name}_start",
                       "exits": {"0": {"stop": f"{name}_stop", "left": f"{name}_left", "right": f"{name}_right",
                                       "to": {}}},
                       "hop_turn": False}
    for name, clip in CLIPS.items():
        if clip.enters:
            enters[name] = list(clip.enters)
        if clip.motion and clip.motion.turn:
            turns[name] = -1 if clip.motion.turn > 0 else 1      # OctantFacing.DIRECTIONS runs clockwise
    return {"gaits": gaits, "enters": enters, "turns": turns,
            "stand_turns": {"left": "turn_left", "right": "turn_right", "hop": "turn_hop", "hop_pose": HOP_TURN_POSE}}


def _reach_faults(name: str, clip: Clip) -> list[str]:
    """A clip's key poses in which a planted foot is out of a leg's reach or the body is pulled down beyond
    MAX_DROP."""
    faults = []
    for i, t in enumerate(clip.starts()):
        _, _, need = _fit(*_body(clip, t))
        if need is None:
            faults.append(f"{name} pose {i}: a foot is out of reach")
        elif need > MAX_DROP:
            faults.append(f"{name} pose {i}: the body comes down {need * 1000:.0f} mm for its feet")
    return faults


def check() -> list[str]:
    """Every clip's planted feet: no slide inside a clip, none where two clips meet or a loop closes, every
    one-shot that ends in the stance ends on the rest spots; and both legs reach their feet. Returns the faults."""
    return cg.clip_faults(CLIPS, lambda gait: gait) + [fault for name, clip in CLIPS.items() if clip.motion
                                                       for fault in _reach_faults(name, clip)]


CLIPS = _clips()


if __name__ == "__main__":
    for clip_name, clip_ in CLIPS.items():
        total = [round(sum(t[0] for t in travel(clip_name)) * GAME_PER_MASTER, 3),
                 round(sum(t[1] for t in travel(clip_name)) * GAME_PER_MASTER, 3)]
        fitted = [_fit(*_body(clip_, t)) for t in clip_.starts()] if clip_.motion else []
        drops = [round((f[2] or 0.0) * 1000) for f in fitted]
        print(f"{clip_name:14s} {clip_.poses} poses  travel {total} game m  drop mm {drops}  "
              f"{' '.join(_semantics(clip_)) if clip_.motion else ''}")
    print("\n".join(check()) or "all clips: planted feet stay put, both legs reach their feet")
