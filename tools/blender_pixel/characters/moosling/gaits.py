"""Moosling locomotion as functions of time (pure Python; locomotion quality rule, user 2026-10-01/02).

Every clip in which the Moosling moves is a planned motion (creature_gait.py): the feet stand on fixed spots
while the body moves on, so no foot slides or turns on the ground. Each gait has its loop, a start out of the
stance, a stop after either foot's strike, changes into the neighbouring gaits and curves to either side; on
the spot it turns in steps or with a hop. Sampled at the world's 100 ms beat (character.json
frame_durations_ms, written from here by tools/blender_pixel/gait_specs.py).

User decisions 2026-10-02: the speeds of the game stay (waddle 0.58, trot 1.1, flee 1.65, sprint 4.4 m/s),
four gaits; the waddle has 6 poses per cycle (picked over a 4-pose variant in the review); on the spot it
turns in steps when it is calm and with the hop when it is in a hurry (Gait.hop_turn).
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
BEAT = 0.1                 # s per key pose (the world's beat)
REST = poses.FOOT_REST     # the feet's rest spots (left, right)
STRIKES = (0.0, 0.5)       # cycle phase of the left and the right foot's strike
FOOT_NAMES = ("l", "r")
MOSS_LAG = 0.125           # cycles the moss skirt swings behind the body's roll
TURN_DEG = 45.0            # one octant
TURN_SECONDS = 0.4
TURN_LIFT = 0.04
CURVE_HEAD = 10.0          # deg the head looks into a curve or a turn
JOIN_EPS = 1e-3            # a planted foot may differ this much where two clips meet (m master: 0.08 px)
KEY_GAP = 2                # timeline frames between two key poses (creature_actions.keyed)
STOP_SEARCH_CYCLES = 2.0   # a stop is looked for up to this many cycles after the brake


@dataclass(frozen=True)
class Gait:
    """One gait: its pace and footfalls (master m) and how the body rides it (degrees, shares, m)."""
    speed_mps: float           # game metres per second
    period: float              # seconds per cycle (two steps)
    reach: float | None        # a foot strikes this far ahead of its rest spot; None: it stands half the cycle
    lift: float                # swing height
    roll: float                # the body rolls over the standing foot
    roll_lead: float = 0.0     # cycles the roll runs ahead (0: widest at mid-stance, 0.25: at the strike)
    bob: float = 0.0           # squash at a strike, stretch between two
    hop: float = 0.0           # the body rises this much between two strikes
    drop: float = 0.0          # crouch
    lean: float = 0.0          # forward lean of the body
    head: float = 0.0          # head tucked forward
    moss_swing: float = 1.2    # sideways moss swing per degree of roll
    moss_back: float = 0.0     # the moss skirt blown back (negative = back)
    moss_flutter: float = 0.0  # ... and further back between two strikes
    antler: float = 0.0        # antler tips inward
    brake: float = 0.2         # s the stop brakes
    brake_travel: bool = True  # the stop ends over the foot that struck (False: it runs out over more steps)
    hop_turn: bool = False     # in a hurry: out of the stance it turns two octants or more with the hop

    def pattern(self) -> cg.Pattern:
        speed = self.speed_mps / GAME_PER_MASTER
        stance = 0.5 if self.reach is None else 2.0 * self.reach / (speed * self.period)
        return cg.Pattern(self.period, speed, stance, self.lift, STRIKES)


GAITS = {
    # the waddle: the body rolls from foot to foot, the moss skirt swings behind
    "walk": Gait(0.58, 0.6, None, 0.05, roll=7.5, bob=0.025),
    # a bouncy trot (following the player): short flights from foot to foot
    "trot": Gait(1.1, 0.4, 0.08, 0.06, roll=5.0, roll_lead=0.25, bob=0.04, hop=0.03, lean=3.0, head=1.0,
                 moss_swing=1.0, moss_back=-5.0, moss_flutter=3.0, hop_turn=True),
    # the crouched hasty run away from a hectic player: low, leaning, the moss blown back
    "flee": Gait(1.65, 0.4, 0.08, 0.05, roll=4.0, roll_lead=0.25, bob=0.03, hop=0.015, drop=0.026, lean=6.5,
                 head=4.0, moss_swing=1.0, moss_back=-13.0, moss_flutter=4.0, hop_turn=True),
    # catching up with a running player: long flat leaps
    "sprint": Gait(4.4, 0.4, 0.09, 0.09, roll=3.0, roll_lead=0.25, bob=0.06, hop=0.05, drop=0.01, lean=7.0,
                   head=1.0, moss_swing=0.8, moss_back=-22.0, moss_flutter=6.0, antler=-5.0, brake=0.4,
                   brake_travel=False, hop_turn=True),
}
# the gait changes that get their own clip (the others go through a stop and a start)
CHANGES = (("walk", "trot"), ("trot", "walk"), ("walk", "flee"), ("flee", "walk"), ("trot", "sprint"),
           ("sprint", "trot"))
STANCE = poses.p()
# turn_hop: a hop on the spot, keyed pose by pose; the game turns the facing while the feet are in the air
# (from the first "air" pose on) and lifts the sprite
HOP_POSES = [
    poses.p(0.92, head=(2, 0, 0), moss=2, moss_b=-2, drop=0.025),                  # crouch
    poses.p(1.05, head=(-4, 0, 0), moss=-5, moss_b=5, feet=poses.TUCK),            # up, the facing turns
    poses.p(1.0, head=(-2, 0, 0), moss=5, moss_b=-5, feet=poses.TUCK),             # round
    poses.p(0.93, head=(2, 0, 0), moss=6, moss_b=-6, drop=0.02),                   # landing squash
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


def _stop_seconds(gait: Gait, strike: float) -> float:
    """The shortest stop on the beat after which every foot stands at rest."""
    pattern = gait.pattern()
    seconds = gait.brake
    while seconds <= gait.brake + STOP_SEARCH_CYCLES * gait.period:
        end = _stop(gait, strike, seconds).end_feet()
        if all(f.planted and math.hypot(f.right, f.forward) < JOIN_EPS for f in end):
            return seconds
        seconds = round(seconds + BEAT, 3)
    raise ValueError(f"no stop found for a gait of period {pattern.period}")


def _stop(gait: Gait, strike: float, seconds: float) -> cg.Motion:
    pattern = gait.pattern()
    return cg.stop(REST, pattern, strike, gait.brake, seconds, pattern.reach() if gait.brake_travel else None)


def _clips() -> dict[str, Clip]:
    clips = {"stance": Clip(None, 1, True, why="the rest pose every clip starts from and ends in")}
    for name, gait in GAITS.items():
        pattern = gait.pattern()
        count = _count(pattern.period)
        clips[name] = Clip(cg.loop(REST, pattern), count, True, name,
                           why=f"{count} poses at the world's 100 ms beat: {gait.speed_mps} m/s in the game")
        walks = pattern.stance >= 0.5
        seconds = pattern.period / 2.0 if walks else 2 * BEAT
        clips[f"{name}_start"] = Clip(cg.start(REST, pattern, seconds, pattern.reach() if walks else None),
                                      _count(seconds), False, name, enters=(name, 0),
                                      why="out of the stance: the body gathers speed, the left foot steps out "
                                          "and strikes on the loop's first pose")
        for foot, strike in zip(FOOT_NAMES, STRIKES):
            seconds = _stop_seconds(gait, strike)
            clips[f"{name}_stop_{foot}"] = Clip(_stop(gait, strike, seconds), _count(seconds), False, name,
                                                strike=strike,
                                                why="out of the gait after this foot's strike: the body brakes "
                                                    "over it, the other foot sets down beside it")
            for side, angle in (("left", TURN_DEG), ("right", -TURN_DEG)):
                clips[f"{name}_{side}_{foot}"] = Clip(cg.curve(REST, pattern, strike, angle), count, False, name,
                                                      strike=strike, enters=(name, _count(strike * pattern.period)),
                                                      why="one cycle that turns an octant: the body turns over "
                                                          "the standing foot, each foot turns only in the air")
    for a, b in CHANGES:
        before, after = GAITS[a].pattern(), GAITS[b].pattern()
        seconds = after.period / 2.0
        # into a walk the foot that struck stands through the change: the body covers both reaches, in less
        # time than half a cycle where the walk's own pace would carry it too far
        travel = before.reach() + after.reach() if after.stance >= 0.5 else None
        while travel is not None and seconds > BEAT and not cg.change_fits(before, after, seconds, travel):
            seconds = round(seconds - BEAT, 3)
        for foot, strike in zip(FOOT_NAMES, STRIKES):
            pose = _count(((strike + 0.5) % 1.0) * after.period)
            clips[f"{a}_to_{b}_{foot}"] = Clip(cg.change(REST, before, after, strike, seconds, 0.5, travel),
                                               _count(seconds), False, a, b, strike, (b, pose),
                                               why="one step in which the pace and the body's motion change")
    for side, angle, order in (("left", TURN_DEG, (0, 1)), ("right", -TURN_DEG, (1, 0))):
        clips[f"turn_{side}"] = Clip(cg.step_turn(REST, angle, TURN_SECONDS, TURN_LIFT, order), _count(TURN_SECONDS),
                                     False, why="an octant on the spot in two steps, the inner foot first")
    clips["turn_hop"] = Clip(None, len(HOP_POSES), False,
                             why="a hop on the spot: the game turns the facing while the feet are in the air")
    return clips


CLIPS = _clips()


def body_pose(gait: Gait, phase: float) -> dict:
    """The body riding a gait at cycle phase `phase` (0 = the left foot strikes)."""
    roll = -gait.roll * math.sin(2.0 * math.pi * (phase + gait.roll_lead))       # - = over the left foot
    lagged = -gait.roll * math.sin(2.0 * math.pi * (phase + gait.roll_lead - MOSS_LAG))
    strike = math.cos(4.0 * math.pi * phase)                                     # 1 at each strike
    air = 0.5 - 0.5 * strike
    return poses.p(1.0 - gait.bob * strike, head=(gait.head, 0, -0.5 * roll), moss=-gait.moss_swing * lagged,
                   roll=roll, drop=gait.drop - gait.hop * air, lean=gait.lean,
                   moss_back=gait.moss_back - gait.moss_flutter * air, antler=gait.antler)


def pose_at(name: str, t: float) -> dict:
    """The whole rig's pose of a clip at `t` seconds."""
    clip = CLIPS[name]
    if name == "stance":
        return dict(STANCE)
    if name == "turn_hop":
        return HOP_POSES[min(_count(t), len(HOP_POSES) - 1)]
    motion = clip.motion
    phase = motion.phase(t)
    pose = body_pose(GAITS[clip.gait], phase) if clip.gait else dict(STANCE)
    if clip.into:
        pose = cg.blend(pose, body_pose(GAITS[clip.into], phase), motion.mix(t))
    pose = cg.blend(pose, STANCE, motion.stand(t)) if clip.gait else pose
    if motion.turn:
        # the head looks into the turn while it lasts, the body dips as it steps round
        share = math.sin(math.pi * min(t / motion.duration, 1.0))
        head = pose.get("HEAD", {})
        rot = head.get("rot", (0, 0, 0))
        pose["HEAD"] = {**head, "rot": (rot[0], rot[1] + math.copysign(CURVE_HEAD, motion.turn) * share, rot[2])}
    pose = poses.turned(pose, motion.body(t)[2])
    pose.update(poses.planned_feet(motion.feet(t)))
    return pose


def travel(name: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right]."""
    clip = CLIPS[name]
    if clip.motion is None:
        return [[0.0, 0.0]] * clip.poses
    return [[round(f, 5), round(r, 5)] for f, r in clip.motion.travel(clip.starts())]


def _semantics(clip: Clip) -> list[str]:
    """What each key pose shows: a foot's strike, the feet that stand, or the flight."""
    names, seen = [], {}
    for i, t in enumerate(clip.starts()):
        now = clip.motion.feet(t)
        struck = [FOOT_NAMES[k].upper() for k, f in enumerate(now)
                  if f.planted and (not clip.motion.feet(t - cg.DT)[k].planted if t > 0.0 else
                                    clip.gait and STRIKES[k] == clip.strike and clip.motion.stand(0.0) < 1.0)]
        standing = [FOOT_NAMES[k].upper() for k, f in enumerate(now) if f.planted]
        label = "strike_" + "".join(struck) if struck else ("stand_" + "".join(standing) if standing else "flight")
        seen[label] = seen.get(label, 0) + 1
        names.append(label if seen[label] == 1 else f"{label}.{seen[label]}")
    return names


def specs() -> dict:
    """character.json "animations" entries of the locomotion clips."""
    out = {}
    for name, clip in CLIPS.items():
        count = clip.poses
        spec = {"action": f"MOOSLING_{name.upper()}", "frame_start": 1, "frame_end": KEY_GAP * count,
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
    pose on which a foot strikes, the clips that may follow; where each clip leads and how it turns."""
    gaits, enters, turns = {}, {}, {}
    for name, gait in GAITS.items():
        pattern = gait.pattern()
        exits = {}
        for foot, strike in zip(FOOT_NAMES, STRIKES):
            exits[str(_count(strike * pattern.period))] = {
                "stop": f"{name}_stop_{foot}", "left": f"{name}_left_{foot}", "right": f"{name}_right_{foot}",
                "to": {b: f"{a}_to_{b}_{foot}" for a, b in CHANGES if a == name}}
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


def check() -> list[str]:
    """Every clip's planted feet: no slide inside a clip, none where two clips meet or a loop closes, and
    every one-shot that ends in the stance ends on the rest spots. Returns the faults."""
    faults = []
    for name, clip in CLIPS.items():
        if clip.motion is None:
            continue
        slid = cg.slide(clip.motion, clip.starts())
        if slid > JOIN_EPS:
            faults.append(f"{name}: a planted foot slides {slid * 1000:.1f} mm")
        if clip.loop:
            gap = cg.gap(clip.motion.feet(0.0), clip.motion.end_feet())
            if gap > JOIN_EPS:
                faults.append(f"{name}: {gap * 1000:.1f} mm off where the loop closes")
        if clip.gait and not clip.loop and clip.motion.stand(0.0) < 1.0:
            before = CLIPS[clip.gait].motion
            gap = cg.gap(before.feet(clip.strike * before.duration), clip.motion.feet(0.0))
            if gap > JOIN_EPS:
                faults.append(f"{name}: {gap * 1000:.1f} mm off the {clip.gait} loop at its start")
        if clip.enters:
            gait, pose = clip.enters
            gap = cg.gap(clip.motion.end_feet(), CLIPS[gait].motion.feet(pose * BEAT))
            if gap > JOIN_EPS:
                faults.append(f"{name}: {gap * 1000:.1f} mm off the {gait} loop at its end")
        elif not clip.loop:
            off = max(math.hypot(f.right, f.forward) for f in clip.motion.end_feet())
            if off > JOIN_EPS:
                faults.append(f"{name}: a foot ends {off * 1000:.1f} mm off its rest spot")
    return faults


if __name__ == "__main__":
    for clip_name, clip_ in CLIPS.items():
        total = [round(sum(t[0] for t in travel(clip_name)) * GAME_PER_MASTER, 3),
                 round(sum(t[1] for t in travel(clip_name)) * GAME_PER_MASTER, 3)]
        print(f"{clip_name:22s} {clip_.poses} poses  travel {total} game m  "
              f"{' '.join(_semantics(clip_)) if clip_.motion else ''}")
    print("\n".join(check()) or "all clips: planted feet stay put")
