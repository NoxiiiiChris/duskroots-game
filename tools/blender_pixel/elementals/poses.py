"""The elementals' poses and motions (pure Python; keyed by a figure's actions.py).

Every element's figure moves on the rig of `layout.py`, so these motions are written once. A motion
is a function of time (seconds) that returns a pose; the clips sample it at the world's 100 ms beat
(`creature_actions.sampled`), so every exported frame is a key pose of its own.

A pose is {rig bone: {"loc", "rot", "scale"}} in source metres and degrees; `scaled` turns it into the
master's metres. Bone axes (creature_rig.roll_bone on the layout's guide bones):
- a part's bone has the model's axes: loc (x = the figure's left, y = back, z = up), rot x pitches
  it (positive: its front down), rot y rolls it, rot z turns it (positive: counter-clockwise from above);
- COG stands upright: loc (x, up, forward);
- a finger's bone runs down its claw: rot x curls it (positive: forward);
- WHIRL_1-5 stand on the whirl's axis: rot y spins a tier (positive: counter-clockwise from above),
  loc (x, -, forward) moves its axis; WHIRL has the model's axes (its scale grows and folds the funnel).

The clips here are the rig gate's previews (character.json "game": false): they show that the whirl
turns and that every part moves on its own. The clip list and its values are the user's to decide.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

from elementals import layout

TOOLS = Path(__file__).resolve().parents[1]
BEAT_MS = 100
HIDDEN = 0.001              # the scale of a part that is not there yet (never exactly 0)

# --- whirl: each tier's turn per SPIN_LOOP in sectors (from the foot up: the foot spins fastest), so
# the spin shows the same picture after SPIN_LOOP; in that time each tier's axis circles the middle once.
SPIN_LOOP = 1.2
TIER_TURNS = (4, 4, 3, 3, 2)
# --- idle: the hover's bob (m), the torso's sway (degrees), how far the stones drift apart and close
# again, the hands' bob and turn, the fingers' curl, the chips' bob.
IDLE_LOOP = 1.2
BOB, SWAY, BREATH = 0.018, 1.6, 0.012
HAND_BOB, HAND_DRIFT, HAND_TURN, FINGER_CURL, CHIP_BOB = 0.03, 0.012, 4.0, 7.0, 0.022
HEAD_NOD, CHIP_TURN = 2.0, 20.0     # degrees
# How far behind the body's bob each part follows, as a phase (radians): the torso's sway, the stones'
# drift (and how much later the higher ones go), the head, a hand (the left one HAND_SPLIT later, the
# right one earlier; its drift, turn and fingers later still), the chips (each CHIP_LAG after the last).
SWAY_LAG, BREATH_LAG, BREATH_RISE, HEAD_LAG = 0.8, 1.4, 2.0, 1.2
HAND_LAG, HAND_SPLIT, DRIFT_LAG, TURN_LAG, CURL_LAG = 1.7, 0.5, 0.6, 0.4, 0.9
CHIP_LAG, CHIP_TURN_LAG = 0.9, 0.7
# --- rubble: where each part lies while the figure is a heap on the ground: part -> (x, y, z, turn).
# The big stones lie in a ring, the smaller ones on top; the head lies face down, so its eyes show only
# when it rises; what is set on a part (growths, jaw, brows, fingers) lies with it.
RUBBLE = {
    "belly": (0.0, 0.0, 0.13, (0, 8, 15)),
    "back": (0.05, 0.27, 0.13, (78, 0, 20)),
    "chest.L": (0.27, -0.12, 0.15, (10, 25, -30)),
    "chest.R": (-0.25, -0.16, 0.15, (-8, -20, 40)),
    "shoulder.L": (0.52, 0.14, 0.17, (15, -35, 20)),
    "shoulder.R": (-0.50, 0.08, 0.17, (-10, 40, -25)),
    "flank.L": (0.36, 0.38, 0.11, (60, 0, 50)),
    "flank.R": (-0.34, 0.40, 0.11, (70, 10, -40)),
    "loin.L": (0.20, 0.55, 0.09, (30, 0, 70)),
    "loin.R": (-0.12, 0.58, 0.09, (-20, 15, -30)),
    "tail_1": (-0.10, -0.40, 0.12, (20, 0, 70)),
    "tail_2": (0.20, -0.44, 0.10, (0, 30, 10)),
    "hump": (0.02, 0.10, 0.36, (0, 12, 30)),
    "collar.L": (0.22, 0.04, 0.33, (20, -30, 40)),
    "collar.R": (-0.20, 0.0, 0.31, (-15, 25, -50)),
    "head": (0.0, -0.10, 0.40, (105, 0, 15)),
    "core": (0.03, -0.06, 0.2, (40, 0, 30)),
    "hand.L": (0.76, -0.24, 0.10, (-82, 0, 30)),
    "hand.R": (-0.74, -0.12, 0.10, (-86, 0, -40)),
    "chip_1": (0.62, 0.52, 0.06, (0, 0, 0)), "chip_2": (0.88, 0.16, 0.05, (0, 0, 0)),
    "chip_3": (0.36, 0.74, 0.04, (0, 0, 0)), "chip_4": (0.94, -0.36, 0.04, (0, 0, 0)),
    "chip_5": (0.50, -0.56, 0.04, (0, 0, 0)), "chip_6": (-0.64, 0.50, 0.05, (0, 0, 0)),
    "chip_7": (-0.92, 0.10, 0.04, (0, 0, 0)), "chip_8": (-0.52, -0.52, 0.04, (0, 0, 0)),
}
HEAP = (0.0, 0.0, 0.1)      # the heap's middle: what is not there yet waits here
# --- assemble: the heap trembles, the whirl grows out of the ground, then part after part lifts off,
# is carried round the axis and sets itself in its place (from the tail up, head and hands last).
ASSEMBLE = 2.0
TREMBLE, TREMBLE_END = 0.012, 0.3
WHIRL_GROWS = (0.1, 0.7)            # when the funnel starts and stops growing (s)
LIFT_FROM, LIFT_GAP, FLIGHT = 0.3, 0.04, 0.6        # the first lift-off, the gap to the next, a part's flight (s)
SWING = 0.14                        # how far a part swings out on its way (m)
OVERSHOOT = 1.7                     # a part runs past its place and comes back (ease-out-back)
ORDER = ("tail_2", "tail_1", "belly", "loin.L", "loin.R", "back", "flank.R", "flank.L", "chest.L", "chest.R", "core",
         "hump", "collar.L", "collar.R", "shoulder.R", "shoulder.L", "head", "hand.L", "hand.R",
         "chip_6", "chip_1", "chip_7", "chip_2", "chip_8", "chip_3", "chip_5", "chip_4")
INNER_GROWS = (0.8, 1.4)
SETTLE_DIP, SETTLE_LEAD = 0.05, 0.2 # the figure dips this far (m) as the head sets, from this long before (s)
BUSY_PACE = 1.5                     # the whirl's pace while the figure puts itself together or strikes
# --- strike: the left hand is drawn back, shoots forward and holds; the torso winds up and lunges.
STRIKE = 1.1
STRIKE_KEYS = (0.0, 0.3, 0.4, 0.5, 0.7, 1.1)    # rest, wound up, hit, pushed through, held, rest again
JOLT = 0.035                         # how far the stones jump apart on the hit (m)
WHIRL_FOLLOWS = 0.6                  # the whirl's top leans this share of the body's lunge


# ---------------------------------------------------------------- pose tools
def put(pose: dict, bone: str, loc=(0.0, 0.0, 0.0), rot=(0.0, 0.0, 0.0), scale=None) -> None:
    """Adds a move and a turn to a rig bone's channels (and sets its scale)."""
    ch = pose.setdefault(bone, {"loc": (0.0, 0.0, 0.0), "rot": (0.0, 0.0, 0.0)})
    ch["loc"] = tuple(a + b for a, b in zip(ch["loc"], loc))
    ch["rot"] = tuple(a + b for a, b in zip(ch["rot"], rot))
    if scale is not None:
        ch["scale"] = tuple(scale)


def part(pose: dict, name: str, **channels) -> None:
    put(pose, layout.rig_name(name), **channels)


def blend(a: dict, b: dict, share: float) -> dict:
    """The pose `share` of the way from `a` to `b`."""
    out = {}
    for bone in {*a, *b}:
        ca, cb = a.get(bone, {}), b.get(bone, {})
        out[bone] = {key: tuple(x + (y - x) * share for x, y in zip(ca.get(key, rest), cb.get(key, rest)))
                     for key, rest in (("loc", (0.0, 0.0, 0.0)), ("rot", (0.0, 0.0, 0.0)), ("scale", (1.0, 1.0, 1.0)))
                     if key in ca or key in cb}
    return out


def scaled(pose: dict, metres: float) -> dict:
    """The pose in the master's metres (`metres` master metres per source metre)."""
    return {bone: {**ch, "loc": tuple(v * metres for v in ch.get("loc", (0.0, 0.0, 0.0)))} for bone, ch in pose.items()}


def master_scale(char_dir: Path) -> float:
    """Master metres per source metre of the figure in `char_dir` (as creature_master.master_scale)."""
    char = json.loads((char_dir / "character.json").read_text())
    profile = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    return char["source_model"]["real_scale"] * profile["ortho_scale"] / profile["logical_width"] / char["source_model"]["game_pixel_size"]


def smooth(u: float) -> float:
    u = min(max(u, 0.0), 1.0)
    return u * u * (3.0 - 2.0 * u)


def ramp(t: float, start: float, end: float) -> float:
    return min(max((t - start) / (end - start), 0.0), 1.0)


def out_back(u: float, over: float = OVERSHOOT) -> float:
    """Ease out past the goal and back onto it."""
    u = min(max(u, 0.0), 1.0) - 1.0
    return 1.0 + (over + 1.0) * u ** 3 + over * u ** 2


def wobble(seed: int, t: float) -> tuple[float, float, float]:
    """A small steady shake, its own for every seed."""
    return tuple(math.sin(t * (31.0 + 7.0 * axis) + seed * (1.7 + axis)) for axis in range(3))


def stones() -> list[str]:
    """The parts that hang on the torso as stones of their own (they drift, jolt and fly alone)."""
    return [name for name, (_, _, parent) in layout.PARTS.items() if parent == "body" and name not in ("inner", "core")]


# ---------------------------------------------------------------- motions
def whirl(pose: dict, t: float, pace: float = 1.0, grow: float = 1.0, lean: tuple = (0.0, 0.0)) -> None:
    """The whirl at `t`: every tier turned and its axis on its circle round the middle. `pace` speeds
    the spin, `grow` scales the funnel from the ground (0 = folded), `lean` (x, forward) bends its top."""
    circle = math.tau * t / SPIN_LOOP
    top = layout.WHIRL_TIERS[-1]
    for index, (turns, (x, y), low) in enumerate(zip(TIER_TURNS, layout.WHIRL_SWAY, layout.WHIRL_TIERS)):
        dx = x * math.cos(circle) - y * math.sin(circle) - x + lean[0] * low / top
        dy = x * math.sin(circle) + y * math.cos(circle) - y - lean[1] * low / top
        put(pose, f"WHIRL_{index + 1}", loc=(dx, 0.0, -dy), rot=(0.0, 360.0 / layout.FOLD * turns * pace * t / SPIN_LOOP, 0.0))
    put(pose, "WHIRL", scale=(max(grow, HIDDEN),) * 3)


def idle_at(t: float) -> dict:
    """Hovering in place: the body bobs, the stones drift a little apart and close again, the hands
    and chips bob after it, the whirl turns."""
    pose: dict = {}
    w = math.tau * t / IDLE_LOOP
    put(pose, "COG", loc=(0.0, BOB * math.sin(w), 0.0))
    put(pose, "BODY", rot=(SWAY * math.sin(w - SWAY_LAG), 0.0, 0.0))
    pivot = layout.PARTS["body"][0]
    for name in stones():
        spot = layout.PARTS[name][0]
        away = [a - b for a, b in zip(spot, pivot)]
        reach = math.sqrt(sum(v * v for v in away)) or 1.0
        swell = BREATH * (0.5 + 0.5 * math.sin(w - BREATH_LAG - BREATH_RISE * spot[2]))
        part(pose, name, loc=tuple(v / reach * swell for v in away))
    part(pose, "head", rot=(HEAD_NOD * math.sin(w - HEAD_LAG), 0.0, 0.0))
    for side, sign in ((".L", 1.0), (".R", -1.0)):
        lag = HAND_LAG + HAND_SPLIT * sign
        part(pose, "hand" + side, loc=(sign * HAND_DRIFT * math.sin(w - lag - DRIFT_LAG), 0.0, HAND_BOB * math.sin(w - lag)),
             rot=(0.0, 0.0, sign * HAND_TURN * math.sin(w - lag - TURN_LAG)))
        for finger in layout.FINGERS:
            part(pose, finger + side, rot=(FINGER_CURL * math.sin(w - lag - CURL_LAG), 0.0, 0.0))
    for index in range(len(layout.CHIPS)):
        part(pose, f"chip_{index + 1}", loc=(0.0, 0.0, CHIP_BOB * math.sin(w - CHIP_LAG * index)),
             rot=(0.0, 0.0, CHIP_TURN * math.sin(w - CHIP_TURN_LAG * index)))
    whirl(pose, t)
    return pose


def _lying(name: str) -> tuple[tuple, tuple]:
    """A part's move and turn from its place in the figure to its place in the heap."""
    x, y, z, turn = RUBBLE[name]
    return tuple(a - b for a, b in zip((x, y, z), layout.rest(name))), turn


def _buried(name: str) -> tuple:
    """A hidden part's move from its place in the figure down into the heap."""
    return tuple(a - b for a, b in zip(HEAP, layout.rest(name)))


def rubble() -> dict:
    """The figure as a heap of rubble on the ground, its whirl folded away."""
    pose: dict = {}
    for name in RUBBLE:
        loc, turn = _lying(name)
        part(pose, name, loc=loc, rot=turn)
    part(pose, "inner", loc=_buried("inner"), scale=(HIDDEN,) * 3)
    put(pose, "WHIRL", scale=(HIDDEN,) * 3)
    return pose


def _flight(name: str, share: float) -> tuple[tuple, tuple]:
    """A part on its way from the heap to its place (`share` 0 to 1): carried round the axis
    counter-clockwise, swung out, lifted early; it turns upright as it goes."""
    gx, gy, gz, turn = RUBBLE[name]
    rx, ry, rz = layout.rest(name)
    from_angle, to_angle = math.atan2(gy, gx), math.atan2(ry, rx)
    sweep = (to_angle - from_angle) % math.tau
    angle = from_angle + sweep * share
    reach = math.hypot(gx, gy) + (math.hypot(rx, ry) - math.hypot(gx, gy)) * share + SWING * math.sin(math.pi * min(max(share, 0.0), 1.0))
    height = gz + (rz - gz) * (1.0 - (1.0 - share) ** 2)
    left = 1.0 - share
    spin = math.degrees(sweep) * left
    return ((reach * math.cos(angle) - rx, reach * math.sin(angle) - ry, height - rz),
            (turn[0] * left, turn[1] * left, turn[2] * left - spin))


def assemble_at(t: float) -> dict:
    """The heap puts itself together: it trembles, the whirl grows out of the ground and carries the
    parts up one after another, each sets itself in its place, the figure settles into its hover."""
    pose: dict = {}
    shake = TREMBLE * (1.0 - ramp(t, 0.0, TREMBLE_END) * 0.5)
    for index, name in enumerate(ORDER):
        start = LIFT_FROM + LIFT_GAP * index
        if t <= start:
            loc, turn = _lying(name)
            jitter = wobble(index, t) if t > 0.0 else (0.0, 0.0, 0.0)
            part(pose, name, loc=(loc[0] + jitter[0] * shake, loc[1] + jitter[1] * shake, loc[2]), rot=turn)
        else:
            loc, turn = _flight(name, out_back(ramp(t, start, start + FLIGHT)))
            part(pose, name, loc=loc, rot=turn)
    grown = smooth(ramp(t, *INNER_GROWS))
    part(pose, "inner", loc=tuple(v * (1.0 - grown) for v in _buried("inner")), scale=(max(grown, HIDDEN),) * 3)
    done = LIFT_FROM + LIFT_GAP * ORDER.index("head") + FLIGHT
    put(pose, "COG", loc=(0.0, -SETTLE_DIP * math.sin(math.pi * ramp(t, done - SETTLE_LEAD, ASSEMBLE)), 0.0))
    whirl(pose, t, pace=BUSY_PACE, grow=smooth(ramp(t, *WHIRL_GROWS)))
    return pose


def _strike_keys() -> list[dict]:
    """The strike's poses: wound up, hit, pushed through, held (the rest pose stands before and after)."""
    def hand(pose: dict, side: str, spot: tuple, turn: tuple, curl: float) -> None:
        part(pose, "hand" + side, loc=tuple(a - b for a, b in zip(spot, layout.rest("hand" + side))), rot=turn)
        for finger in layout.FINGERS:
            part(pose, finger + side, rot=(curl, 0.0, 0.0))
    wound, hit = {}, {}
    put(wound, "COG", loc=(0.0, 0.03, -0.06))
    put(wound, "BODY", rot=(-7.0, 0.0, 16.0))
    hand(wound, ".L", (0.62, 0.34, 1.16), (55.0, 0.0, 20.0), -12.0)
    hand(wound, ".R", (-0.50, -0.30, 0.95), (-20.0, 0.0, -12.0), 10.0)
    part(wound, "head", rot=(-6.0, 0.0, -8.0))
    put(hit, "COG", loc=(0.0, -0.04, 0.17))
    put(hit, "BODY", rot=(14.0, 0.0, -24.0))
    hand(hit, ".L", (0.16, -0.72, 0.64), (-78.0, 0.0, -10.0), -18.0)
    hand(hit, ".R", (-0.74, 0.26, 0.92), (22.0, 0.0, -22.0), 14.0)
    part(hit, "head", rot=(8.0, 0.0, 10.0))
    part(hit, "jaw", loc=(0.0, 0.0, -0.03), rot=(10.0, 0.0, 0.0))
    for side, sign in ((".L", 1.0), (".R", -1.0)):
        part(hit, "brow" + side, rot=(0.0, sign * 10.0, 0.0))
    through = blend({}, hit, 1.0)
    part(through, "hand.L", loc=(0.0, -0.05, -0.04))
    pivot = layout.PARTS["body"][0]
    for name in stones():
        away = [a - b for a, b in zip(layout.PARTS[name][0], pivot)]
        reach = math.sqrt(sum(v * v for v in away)) or 1.0
        part(through, name, loc=tuple(v / reach * JOLT for v in away))
    return [{}, wound, hit, through, hit, {}]


def strike_at(t: float) -> dict:
    """A blow with the left hand: drawn back with the torso wound up, then thrown forward in one
    beat, pushed through (the stones jolt apart) and held before it all floats back."""
    keys = _strike_keys()
    index = max(i for i, start in enumerate(STRIKE_KEYS) if t >= start - 1e-9)
    if index >= len(keys) - 1:
        pose = {}
    else:
        share = ramp(t, STRIKE_KEYS[index], STRIKE_KEYS[index + 1])
        pose = blend(keys[index], keys[index + 1], smooth(share))
    forward = pose.get("COG", {}).get("loc", (0.0, 0.0, 0.0))[2]
    whirl(pose, t, pace=BUSY_PACE, lean=(0.0, forward * WHIRL_FOLLOWS))
    return pose


# ---------------------------------------------------------------- clips
MOTIONS = {"idle": (idle_at, IDLE_LOOP, True), "assemble": (assemble_at, ASSEMBLE, False), "strike": (strike_at, STRIKE, False)}
NOTES = {
    "idle": "Rig gate preview (never exported to the game): hovering in place, the whirl turns one loop",
    "assemble": "Rig gate preview (never exported to the game): a heap of rubble puts itself together",
    "strike": "Rig gate preview (never exported to the game): a blow with the left hand",
}


def specs(prefix: str) -> dict:
    """The preview clips as character.json "animations": one key pose per 100 ms."""
    out = {}
    for name, (_, length, loop) in MOTIONS.items():
        count = round(length * 1000 / BEAT_MS) + (0 if loop else 1)
        out[name] = {
            "action": f"{prefix}_{name.upper()}", "game": False, "frame_start": 1, "frame_end": 2 * count,
            "sample_frames": [1 + 2 * i for i in range(count)], "fps": 10, "loop": loop,
            "frame_durations_ms": [BEAT_MS] * count, "note": NOTES[name],
        }
    return out


def clip(name: str, durations_ms: list[int], metres: float) -> list[dict]:
    """A clip's key poses in the master's metres."""
    motion = MOTIONS[name][0]
    starts = [sum(durations_ms[:i]) / 1000.0 for i in range(len(durations_ms))]
    return [scaled(motion(start), metres) for start in starts]
