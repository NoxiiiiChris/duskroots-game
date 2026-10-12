"""The Slime's locomotion: hops written as functions of the hop's phase (locomotion rework, user 2026-10-09).

The Slime has no feet, so nothing is planned by the step planner (creature_gait.py); the locomotion
quality rule reads for it as the user decided (2026-10-09):

- **the way lies in the air alone**: on the ground the base stands (crouch, takeoff stretch, landing
  squash, recover, rest make no way at all), and the body steps on with each pose of the flight;
- two gaits at the world's 100 ms beat: `hop` (calm: 8 poses with a rest between two hops, 0.76 m in
  0.8 s) and `bound` (the chase: a chain of 6 poses, the landing's squash is the next hop's crouch,
  0.76 m in 0.6 s), each with a start, a stop, curves to both sides and a change into the other;
- the facing changes at a takeoff alone, an octant per hop (the curve clips: the body twists over the
  standing base, the base follows in the air); on the spot it turns with a small hop per octant
  (`turn_left`, `turn_right`) and in a fight with one high hop to its foe (`turn_hop`);
- the lunge (`attack` and its two looks `attack_low`, `attack_high`) keeps its length, timing and events;
  its way lies in its flight poses as well;
- the height of a hop is the game's (`height_px` per pose, stepped with the pose).

Every clip is a list of key poses with the game metres the body moves when each pose ends ([forward, to
its right]). check() proves the rule: no way out of a pose that stands on the ground or into one, clips
that meet on the same ground pose, paces that match the table.

    python3 tools/blender_pixel/characters/slime/gaits.py      # the clips, their ways and the check
    python3 tools/blender_pixel/gait_specs.py slime            # writes them into character.json
"""
from __future__ import annotations

import json
import math
import sys
from dataclasses import dataclass, field
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
for _path in (str(TOOLS), str(HERE)):
    if _path not in sys.path:
        sys.path.insert(0, _path)
import creature_gait as cg  # noqa: E402
import poses  # noqa: E402
from poses import p  # noqa: E402

PREFIX = "SLIME"
BEAT = cg.BEAT
KEY_GAP = 3                   # timeline frames between two key poses (the Slime's actions since v3)
CHAR = json.loads((HERE / "character.json").read_text())
PROFILE = json.loads((TOOLS / "profiles" / f"{CHAR['profile']}.json").read_text())
GAME_PER_MASTER = cg.game_per_master(CHAR, PROFILE)

HOP_M = 0.76                  # a hop's way (game m, the normal size class; user 2026-10-09: today's stays)
HOP_RISE_PX = 11              # a hop's apex above the ground (texels; today's)
LUNGE_M = 1.52                # the lunge's way (user 2026-10-09: length and timing stay)
TURN_DEG = 45.0               # an octant
TURN_RISE_PX = 4              # the small hop of a calm turn on the spot
HOP_TURN_POSE = 2             # turn_hop: the pose the game turns the facing on (its apex)
EPS = 1e-6


@dataclass(frozen=True)
class Gait:
    speed_mps: float
    hop_turn: bool            # setting out in it, a wide turn on the spot is the high hop
    why: str


@dataclass
class Clip:
    poses: list[dict]
    lift_px: list[int]                          # the hop's height per pose (game, stepped)
    way: list[tuple[float, float]]              # game m the body moves when each pose ends [forward, right]
    labels: list[str]
    why: str
    loop: bool = False
    gait: str = ""
    enters: tuple | None = None                 # (gait, loop pose) the clip leads on to; None: the rest
    turn: int = 0                               # octants the facing turns where the clip ends (+ clockwise)
    events: dict = field(default_factory=dict)
    style: dict | None = None
    style_level: str = "neutral"

    @property
    def count(self) -> int:
        return len(self.poses)


GAITS = {
    "hop": Gait(HOP_M / 0.8, False, "calm hop, 8 poses with a rest between two hops"),
    "bound": Gait(HOP_M / 0.6, True, "the chase: a chain of hops, 6 poses"),
}


# ------------------------------------------------------------------ the hop as a function of its phase
def _air(a: float, yaw: float = 0.0, twist: float = 0.0, stretch: float = 0.22) -> dict:
    """The blob in the air, a 0..1 through the flight: stretched and leaning into the rise, round at the
    apex, drawn out again as it falls; the tip swings after the body."""
    a = min(max(a, 0.0), 1.0)
    if a < 0.5:
        k = 1.0 + stretch * (1.0 - cg.smooth(a / 0.5))
        lean = 6.0 * (1.0 - a / 0.5)
    else:
        k = 1.0 + 0.10 * cg.smooth((a - 0.5) / 0.5)
        lean = -3.0 * cg.smooth((a - 0.5) / 0.5)
    return p(k, lean=lean, top=0.5 * lean, cap=-9.0 * math.cos(math.pi * a), yaw=yaw, twist=twist)


def _rise(a: float, apex: int = HOP_RISE_PX) -> int:
    """The height of a flight at `a` (texels): a throw."""
    return round(apex * 4.0 * a * (1.0 - a))


def _crouch(twist: float = 0.0) -> dict:
    return p(0.78, lean=-4.0, spread=0.010, foot=0.008, twist=twist, cap=4.0)


def _takeoff(twist: float = 0.0, k: float = 1.22, lean: float = 8.0) -> dict:
    """The stretch that throws it: the body reaches up and ahead over the base, which still stands."""
    return p(k, lean=lean, top=0.5 * lean, front=0.006, twist=twist, cap=-8.0)


def _land(yaw: float = 0.0, k: float = 0.75) -> dict:
    return p(k, spread=0.014, front=0.008, foot=0.012, yaw=yaw, cap=7.0, cap_k=0.92)


def _recover(yaw: float = 0.0) -> dict:
    return p(1.06, yaw=yaw, cap=-5.0, top_k=1.03)


def _rest(yaw: float = 0.0) -> dict:
    return p(0.97, yaw=yaw)


def _touch(yaw: float = 0.0) -> dict:
    """The chain's landing before its squash: the base meets the ground, the body still tall above it."""
    return p(1.12, lean=-2.0, yaw=yaw, cap=-6.0)


def _squashed(yaw: float = 0.0, twist: float = 0.0) -> dict:
    """The chain's squash: the landing and the next hop's crouch in one."""
    return p(0.70, lean=2.0, spread=0.016, front=0.010, foot=0.014, yaw=yaw, twist=twist, cap=8.0, cap_k=0.9)


def _flight(count: int, octants: int = 0, stretch: float = 0.22) -> tuple[list[dict], list[int]]:
    """The `count` flight poses between a takeoff and a landing, and their heights. A curve (`octants`,
    + clockwise) carries the base round in the air: half way on the first pose, all the way from the apex."""
    yaw_end = -TURN_DEG * octants          # the rig's yaw is counter-clockwise seen from above
    out, lifts = [], []
    for i in range(count):
        a = (i + 1) / (count + 1)
        turned = cg.smooth(a / 0.5)
        out.append(_air(a, yaw=yaw_end * turned, twist=0.35 * yaw_end * (1.0 - turned), stretch=stretch))
        lifts.append(_rise(a))
    return out, lifts


def _ways(count: int, moves: list[int], length: float, octants: int = 0) -> list[tuple[float, float]]:
    """A clip's ways: `length` game m shared by the poses in `moves` (the body moves when they end), along
    the facing or, in a curve, along the facing it turns to."""
    angle = math.radians(TURN_DEG * octants)
    step = length / len(moves)
    return [(step * math.cos(angle), step * math.sin(angle)) if i in moves else (0.0, 0.0) for i in range(count)]


def _hop(octants: int = 0) -> Clip:
    """The calm hop: crouch, takeoff, three poses of flight, landing, recover, rest."""
    yaw = -TURN_DEG * octants
    air, lifts = _flight(3, octants)
    twist = 0.45 * yaw
    return Clip([_crouch(0.5 * twist), _takeoff(twist), *air, _land(yaw), _recover(yaw), _rest(yaw)],
                [0, 0, *lifts, 0, 0, 0], _ways(8, [1, 2, 3, 4], HOP_M, octants),
                ["crouch", "takeoff", "rise", "apex", "fall", "land", "recover", "rest"],
                "one hop in 8 poses (today's count): the base stands through crouch, takeoff, landing, "
                "recover and rest, the way lies in the four steps of the flight (19 cm each)")


def _bound(octants: int = 0) -> Clip:
    """The chain's hop: the squash that lands and crouches, takeoff, three poses of flight, the touch."""
    yaw = -TURN_DEG * octants
    air, lifts = _flight(3, octants, stretch=0.26)
    twist = 0.45 * yaw
    return Clip([_squashed(twist=0.5 * twist), _takeoff(twist, k=1.28, lean=10.0), *air, _touch(yaw)],
                [0, 0, *lifts, 0], _ways(6, [1, 2, 3, 4], HOP_M, octants),
                ["squash", "takeoff", "rise", "apex", "fall", "touch"],
                "a chain hop in 6 poses: the landing's squash is the next crouch, so no pose rests; the way "
                "lies in the four steps of the flight (19 cm each)")


def _still(pose_list: list[dict], labels: list[str], why: str, lifts: list[int] | None = None, **more) -> Clip:
    return Clip(pose_list, lifts or [0] * len(pose_list), [(0.0, 0.0)] * len(pose_list), labels, why, **more)


def _lunge(source: list[dict], lifts: list[int], why: str) -> Clip:
    """A lunge: the keyed poses with the way in its flight (it leaves the ground with pose 3's end and
    lands with pose 7's)."""
    return Clip(source, lifts, _ways(len(source), [3, 4, 5, 6, 7], LUNGE_M),
                ["notice", "wind_back", "crouch", "coiled", "takeoff", "flight", "strike", "impact", "land",
                 "recoil", "settle"], why,
                events={"anticipation": 0, "takeoff": 400, "active_start": 600, "impact": 700, "active_end": 800,
                        "recovery_end": 1100},
                style={"body": 1.3, "squash": 1.3}, style_level="deutlich (user 2026-09-25)")


def _clips() -> dict[str, Clip]:
    clips: dict[str, Clip] = {}
    # --- the calm hop
    clips["hop"] = _hop()
    clips["hop"].loop, clips["hop"].gait = True, "hop"
    clips["hop_start"] = _still([p(1.05, top_k=1.03, cap=-4.0)], ["gather"],
                                "out of the rest it gathers itself up for one pose before the first crouch",
                                gait="hop", enters=("hop", 0))
    clips["hop_stop"] = _still([p(0.95, spread=0.006)], ["settle"],
                               "after a hop's rest it sinks into its stance for one pose", gait="hop")
    for side, octants in (("left", -1), ("right", 1)):
        clip = _hop(octants)
        clip.gait, clip.enters, clip.turn = "hop", ("hop", 0), octants
        clip.why = ("a hop that turns an octant: the body twists over the standing base in the crouch and the "
                    "takeoff, the base follows in the air, it lands facing the new way")
        clips[f"hop_{side}"] = clip
    # --- the chain
    clips["bound"] = _bound()
    clips["bound"].loop, clips["bound"].gait = True, "bound"
    clips["bound_start"] = _still([p(1.07, top_k=1.04, cap=-5.0), _squashed()], ["gather", "squash"],
                                  "out of the rest: gather, then the deep squash the chain starts from",
                                  gait="bound", enters=("bound", 1))
    clips["bound_stop"] = _still([_squashed(), _recover(), _rest()], ["squash", "recover", "settle"],
                                 "the last landing is not thrown on: squash, swing up, settle", gait="bound")
    for side, octants in (("left", -1), ("right", 1)):
        clip = _bound(octants)
        clip.gait, clip.enters, clip.turn = "bound", ("bound", 0), octants
        clip.why = "a chain hop that turns an octant, the base carried round in the air"
        clips[f"bound_{side}"] = clip
    # --- the changes (one landing each)
    clips["hop_to_bound"] = _still([_squashed()], ["squash"],
                                   "instead of the calm crouch it drops into the chain's deep squash",
                                   gait="hop", enters=("bound", 1))
    clips["bound_to_hop"] = _still([_squashed(), _recover()], ["squash", "recover"],
                                   "the chain's landing swings up and comes to the calm hop's rest",
                                   gait="bound", enters=("hop", 7))
    # --- turns on the spot
    for side, octants in (("left", -1), ("right", 1)):
        yaw = -TURN_DEG * octants
        clips[f"turn_{side}"] = _still(
            [p(0.82, spread=0.008, foot=0.006, twist=0.4 * yaw), p(1.12, yaw=0.5 * yaw, twist=0.2 * yaw, cap=-6.0),
             p(0.82, spread=0.012, foot=0.010, yaw=yaw, cap=5.0)],
            ["crouch", "hop", "land"], "a small hop round an octant: the base turns in the air alone",
            lifts=[0, TURN_RISE_PX, 0], turn=octants)
    clips["turn_hop"] = _still(
        [p(0.72, lean=-4.0, spread=0.012, foot=0.010), p(1.26, cap=-9.0), p(1.04, cap=4.0),
         p(0.74, spread=0.014, foot=0.012, cap=7.0, cap_k=0.92)],
        ["crouch", "rise", "apex", "land"],
        "in a fight one high hop turns it to its foe however far: the game turns the facing on the apex",
        lifts=[0, 9, 13, 0])
    # --- the lunge and its two looks (same length, timing and events)
    clips["attack"] = _lunge(poses.ATTACK_POSES, [0, 0, 0, 0, 6, 16, 22, 12, 0, 0, 0],
                             "User 2026-09-25: leap strike in 11 poses, 1100 ms; user 2026-10-09: length and "
                             "timing stay, the way lies in the flight (30 cm with each of its five steps)")
    clips["attack_low"] = _lunge(poses.ATTACK_LOW_POSES, [0, 0, 0, 0, 3, 7, 9, 5, 0, 0, 0],
                                 "a look of the lunge (user 2026-10-09): a flat thrust, drawn out long")
    clips["attack_high"] = _lunge(poses.ATTACK_HIGH_POSES, [0, 0, 0, 0, 10, 24, 30, 16, 0, 0, 0],
                                  "a look of the lunge (user 2026-10-09): a high arc that comes down flat")
    return clips


def pose_list(name: str) -> list[dict]:
    """A clip's key poses (new dicts: a pose is never shared between two clips)."""
    return [json.loads(json.dumps(pose)) for pose in CLIPS[name].poses]


def travel(name: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next, [forward, to its right]."""
    return [[round(f / GAME_PER_MASTER, 5), round(r / GAME_PER_MASTER, 5)] for f, r in CLIPS[name].way]


def specs() -> dict:
    """character.json "animations" entries of every clip in which the Slime moves or turns."""
    out = {}
    for name, clip in CLIPS.items():
        count = clip.count
        game = {"height_px": list(clip.lift_px), "movement_weights": [0] * count}
        if clip.events:
            game["events"] = dict(clip.events)
        spec = {"action": f"{PREFIX}_{name.upper()}", "frame_start": 1, "frame_end": KEY_GAP * count,
                "sample_frames": [1 + KEY_GAP * i for i in range(count)], "fps": round(1.0 / BEAT), "loop": clip.loop,
                "frame_durations_ms": [int(BEAT * 1000)] * count, "frame_semantics": list(clip.labels),
                "frame_count_rationale": clip.why, "travel": True, "game": game,
                "pose_style_level": clip.style_level}
        if clip.style:
            spec["pose_style"] = dict(clip.style)
        out[name] = spec
    return out


def runtime() -> dict:
    """The gait table the game hops by (library.json runtime, read by GaitWalker): per gait its pace, loop
    and start and, on the pose a hop begins with, the clips that may follow; where each clip leads and how
    it turns."""
    other = {"hop": "bound", "bound": "hop"}
    gaits = {name: {"speed_mps": round(gait.speed_mps, 4), "loop": name, "start": f"{name}_start",
                    "exits": {"0": {"stop": f"{name}_stop", "left": f"{name}_left", "right": f"{name}_right",
                                    "to": {other[name]: f"{name}_to_{other[name]}"}}},
                    "hop_turn": gait.hop_turn}
             for name, gait in GAITS.items()}
    enters = {name: list(clip.enters) for name, clip in CLIPS.items() if clip.enters}
    turns = {name: clip.turn for name, clip in CLIPS.items() if clip.turn}
    return {"gaits": gaits, "enters": enters, "turns": turns, "rest_clip": "idle",
            "stand_turns": {"left": "turn_left", "right": "turn_right", "hop": "turn_hop", "hop_pose": HOP_TURN_POSE}}


def _ground(pose: dict) -> tuple:
    """What stands on the ground in a pose: the whole blob's yaw (the base's facing)."""
    return tuple(round(v, 3) for v in pose.get("COG", {}).get("rot", (0.0, 0.0, 0.0)))


def check() -> list[str]:
    """The rule for a body without feet. Returns the faults:
    - a way out of a pose that stands on the ground into another that stands (the base would slide);
    - a base that turns between two poses on the ground;
    - a clip that ends in the air, or a loop / an entered pose that does not stand where the clip left it;
    - a gait whose loop does not make its pace; a curve that does not make the hop's way;
    - a lift without a way or a pose count off the beat."""
    faults = []
    for name, clip in CLIPS.items():
        n = clip.count
        if not (len(clip.lift_px) == len(clip.way) == len(clip.labels) == n):
            faults.append(f"{name}: poses, lifts, ways and labels differ in count")
            continue
        last = n - 1
        for i in range(n):
            nxt = i + 1 if i < last else (0 if clip.loop else None)
            moved = math.hypot(*clip.way[i]) > EPS
            if nxt is None:
                if moved:
                    faults.append(f"{name} pose {i}: a way out of the clip's last pose")
                continue
            both_stand = clip.lift_px[i] == 0 and clip.lift_px[nxt] == 0
            if moved and both_stand:
                faults.append(f"{name} pose {i}->{nxt}: the base slides {math.hypot(*clip.way[i]):.3f} m on the ground")
            if both_stand and _ground(clip.poses[i]) != _ground(clip.poses[nxt]):
                faults.append(f"{name} pose {i}->{nxt}: the base turns on the ground")
            if not moved and clip.lift_px[i] > 0 and clip.lift_px[nxt] > 0 and name.startswith(("hop", "bound", "attack")):
                faults.append(f"{name} pose {i}->{nxt}: it hangs in the air without a way")
        if clip.lift_px[0] != 0 or clip.lift_px[last] != 0:
            faults.append(f"{name}: begins or ends in the air")
        end_yaw = _ground(clip.poses[last])[1]
        if abs(end_yaw - (-TURN_DEG * clip.turn)) > 1e-3 and name != "turn_hop":
            faults.append(f"{name}: ends turned {end_yaw} deg, its facing turns {clip.turn} octants")
        if _ground(clip.poses[0]) != (0.0, 0.0, 0.0):
            faults.append(f"{name}: begins turned")
    for name, gait in GAITS.items():
        loop = CLIPS[name]
        made = sum(f for f, _ in loop.way)
        pace = made / (loop.count * BEAT)
        if abs(pace - gait.speed_mps) > 1e-6:
            faults.append(f"{name}: the loop makes {pace:.3f} m/s, the table says {gait.speed_mps:.3f}")
        for side in ("left", "right"):
            curve = CLIPS[f"{name}_{side}"]
            if abs(math.hypot(sum(f for f, _ in curve.way), sum(r for _, r in curve.way)) - made) > 1e-6:
                faults.append(f"{name}_{side}: its way differs from the hop's")
    table = runtime()
    for name, (gait, index) in table["enters"].items():
        if CLIPS[gait].lift_px[index] != 0:
            faults.append(f"{name}: enters {gait} pose {index} in the air")
    for name, entry in table["gaits"].items():
        used = [entry["start"], *[c for ex in entry["exits"].values() for c in (ex["stop"], ex["left"], ex["right"],
                                                                               *ex["to"].values())]]
        faults += [f"{name}: the table names the unknown clip {c}" for c in used if c not in CLIPS]
    return faults


CLIPS = _clips()


if __name__ == "__main__":
    for clip_name, clip_ in CLIPS.items():
        made_ = [round(sum(w[0] for w in clip_.way), 3), round(sum(w[1] for w in clip_.way), 3)]
        print(f"{clip_name:14s} {clip_.count:2d} poses  way {made_} game m  lift {clip_.lift_px}  {' '.join(clip_.labels)}")
    for gait_name, gait_ in GAITS.items():
        print(f"{gait_name}: {gait_.speed_mps:.3f} m/s")
    print("\n".join(check()) or "all clips: the base stands on the ground, the way lies in the air")
