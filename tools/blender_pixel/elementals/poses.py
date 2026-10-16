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

The clips themselves (which motion, how long, in which phase) are listed in `clips.py`; this module
holds what they share: the pose tools, the whirl, the hover and the heap.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

from elementals import layout

TOOLS = Path(__file__).resolve().parents[1]
BEAT_MS = 100
HIDDEN = 0.001              # the scale of a part that is not there yet (never exactly 0)
GONE = 6.0                  # how far below the ground a part that is out of the picture waits (m)

# --- whirl: each tier's turn per SPIN_LOOP in sectors (from the foot up: the foot spins fastest), so
# the spin shows the same picture after SPIN_LOOP; in that time each tier's axis circles the middle once.
# A tier turns less than half a sector per pose, or the stepped spin reads backward: BUSY is the
# fastest table (five sectors in twelve poses).
SPIN_LOOP = 1.2
CALM, BUSY = (4, 4, 3, 3, 2), (5, 5, 4, 4, 3)
MOST_PER_POSE = 0.45                # sectors a tier may turn per 100 ms pose
# --- hover: the bob (m), the torso's sway (degrees), how far the stones drift apart and close again,
# the hands' bob and turn, the fingers' curl, the chips' bob.
IDLE_LOOP = 1.2
BOB, SWAY, BREATH = 0.022, 2.0, 0.022
HAND_BOB, HAND_DRIFT, HAND_TURN, FINGER_CURL, CHIP_BOB = 0.035, 0.014, 5.0, 8.0, 0.026
HEAD_NOD, CHIP_TURN = 2.5, 20.0     # degrees
STONE_TILT = 2.2                    # a stone rocks this far (degrees) as it drifts
# How far behind the body's bob each part follows, as a phase (radians): the torso's sway, the stones'
# drift (and how much later the higher ones go), the head, a hand (the left one HAND_SPLIT later, the
# right one earlier; its drift, turn and fingers later still), the chips (each CHIP_LAG after the last).
SWAY_LAG, BREATH_LAG, BREATH_RISE, HEAD_LAG = 0.8, 1.4, 2.0, 1.2
HAND_LAG, HAND_SPLIT, DRIFT_LAG, TURN_LAG, CURL_LAG = 1.7, 0.5, 0.6, 0.4, 0.9
CHIP_LAG, CHIP_TURN_LAG = 0.9, 0.7
# --- phase two (below half health it rears up): the body's lift (m) and lean back (degrees), how much
# farther apart its stones float (m), the hands' place (out, up; m) and their spread claws (degrees),
# the whirl's width and height, and how much stronger everything bobs.
P2_LIFT, P2_REAR, P2_SPREAD = 0.03, -6.0, 0.022
P2_HAND, P2_CLAW, P2_HAND_TURN = (0.08, 0.1), -22.0, 14.0
P2_WIDE, P2_TALL, P2_BOB = 1.3, 1.06, 1.3
P2_CHIPS = 1.2                      # its chips float this much farther from the axis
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
OVERSHOOT = 1.7             # a part runs past its place and comes back (ease-out-back)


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


def add(pose: dict, other: dict, share: float = 1.0) -> dict:
    """Adds `share` of another pose's moves and turns to `pose` (scales are left alone)."""
    for bone, ch in other.items():
        put(pose, bone, loc=tuple(v * share for v in ch.get("loc", (0.0, 0.0, 0.0))),
            rot=tuple(v * share for v in ch.get("rot", (0.0, 0.0, 0.0))))
    return pose


def mirrored(pose: dict) -> dict:
    """The pose with left and right swapped (a move's x and a turn's y and z change sign)."""
    out = {}
    for bone, ch in pose.items():
        other = bone[:-2] + (".R" if bone.endswith(".L") else ".L") if bone[-2:] in (".L", ".R") else bone
        new = dict(ch)
        if "loc" in ch:
            new["loc"] = (-ch["loc"][0], ch["loc"][1], ch["loc"][2])
        if "rot" in ch:
            new["rot"] = (ch["rot"][0], -ch["rot"][1], -ch["rot"][2])
        out[other] = new
    return out


EASES = {
    "lin": lambda u: u,
    "smooth": smooth,
    "in": lambda u: u * u,
    "out": lambda u: 1.0 - (1.0 - u) ** 3,
    "back": out_back,
    "snap": lambda u: 1.0 if u >= 1.0 else 0.0,
}


def track(t: float, keys: list[tuple]) -> float | tuple:
    """A value keyed over time: keys are (time, value, ease into it), values numbers or tuples. Before
    the first key and after the last the value holds."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (t0, v0, *_), (t1, v1, *ease) in zip(keys, keys[1:]):
        if t <= t1:
            u = EASES[ease[0] if ease else "smooth"](ramp(t, t0, t1))
            if isinstance(v0, tuple):
                return tuple(a + (b - a) * u for a, b in zip(v0, v1))
            return v0 + (v1 - v0) * u
    return keys[-1][1]


def away(name: str) -> tuple[float, float, float]:
    """The unit way from the torso's pivot out to a stone."""
    reach = [a - b for a, b in zip(layout.PARTS[name][0], layout.PARTS["body"][0])]
    length = math.sqrt(sum(v * v for v in reach)) or 1.0
    return tuple(v / length for v in reach)


def spread(pose: dict, metres: float) -> None:
    """Every stone of the torso this far out from its pivot (negative: pulled tight)."""
    for name in stones():
        part(pose, name, loc=tuple(v * metres for v in away(name)))


def cog(pose: dict) -> tuple[float, float, float]:
    """The centre of gravity's move in the model's axes (x, back, up)."""
    x, up, forward = pose.get("COG", {}).get("loc", (0.0, 0.0, 0.0))
    return (x, -forward, up)


def hand(pose: dict, side: str, to: tuple = (0.0, 0.0, 0.0), rot: tuple = (0.0, 0.0, 0.0), curl: float = 0.0,
         thumb: float | None = None) -> None:
    """Moves a hand from where it floats: `to` (out from the body, forward, up) and `rot` are written
    for the left hand and mirrored for the right one; `curl` bends its claws (positive: clenched under
    the palm, negative: spread)."""
    sign = 1.0 if side == ".L" else -1.0
    part(pose, "hand" + side, loc=(sign * to[0], -to[1], to[2]), rot=(rot[0], sign * rot[1], sign * rot[2]))
    for finger in layout.FINGERS:
        part(pose, finger + side, rot=(-((curl if thumb is None else thumb) if finger == "thumb" else curl), 0.0, 0.0))


def gone(pose: dict, *bones: str) -> None:
    """Takes rig bones out of the picture: folded to nothing and far below the frame."""
    for bone in bones:
        pose[bone] = {"loc": (0.0, 0.0, -GONE), "scale": (HIDDEN,) * 3}


def nothing(t: float, phase: int = 1) -> dict:
    """No figure: the pose of a clip that shows an effect alone."""
    pose: dict = {}
    gone(pose, "BODY", "WHIRL", "HAND.L", "HAND.R", *(f"CHIP_{index + 1}" for index in range(len(layout.CHIPS))))
    return pose


def hand_spot(pose: dict, side: str) -> tuple[float, float, float]:
    """Where a hand's palm is in `pose`: (x, back, up) in source metres from the ground under the figure."""
    loc = pose.get(layout.rig_name("hand" + side), {}).get("loc", (0.0, 0.0, 0.0))
    return tuple(a + b + c for a, b, c in zip(layout.rest("hand" + side), loc, cog(pose)))


def hand_to(pose: dict, side: str, spot: tuple) -> None:
    """Moves a hand so its palm is at `spot` ((x, back, up) from the ground under the figure), whatever
    the body does: for a fist that meets the ground."""
    now = hand_spot(pose, side)
    part(pose, "hand" + side, loc=tuple(a - b for a, b in zip(spot, now)))


# ---------------------------------------------------------------- whirl and hover
def whirl(pose: dict, t: float, length: float = SPIN_LOOP, table: tuple = CALM, grow: float = 1.0,
          wide: float = 1.0, tall: float = 1.0, lean: tuple = (0.0, 0.0), trail: float = 0.0) -> None:
    """The whirl at `t` of a clip `length` seconds long: every tier turned and its axis on its circle
    round the middle. Over the clip every tier turns a whole number of sectors (near `table`'s pace) and
    the axes circle a whole number of times, so the clip ends on the picture the next one starts with.
    `grow` scales the funnel from the ground (0 = folded), `wide` and `tall` stretch it, `lean`
    (x, forward) bends its top, `trail` leaves its foot this far behind the body (m)."""
    loops = length / SPIN_LOOP
    share = t / length if length > 0.0 else 0.0
    circle = math.tau * max(round(loops), 1 if loops > 0.4 else 0) * share
    top = layout.WHIRL_TIERS[-1]
    poses_in_clip = max(length * 1000.0 / BEAT_MS, 1.0)
    for index, (turns, (x, y), low) in enumerate(zip(table, layout.WHIRL_SWAY, layout.WHIRL_TIERS)):
        sectors = min(round(turns * loops), math.floor(MOST_PER_POSE * poses_in_clip))
        dx = x * math.cos(circle) - y * math.sin(circle) - x + lean[0] * low / top
        dy = x * math.sin(circle) + y * math.cos(circle) - y - lean[1] * low / top + trail * (1.0 - low / top)
        put(pose, f"WHIRL_{index + 1}", loc=(dx, 0.0, -dy), rot=(0.0, 360.0 / layout.FOLD * sectors * share, 0.0))
    grow = max(grow, HIDDEN)
    put(pose, "WHIRL", scale=(grow * wide, grow * wide, grow * tall))


def beat(t: float, length: float) -> float:
    """The hover's phase (radians) at `t` of a clip `length` seconds long: a whole number of bobs per
    clip, so every clip starts and ends on the hover's first pose."""
    if length <= 0.0:
        return 0.0
    return math.tau * round(length / IDLE_LOOP) * t / length


def drift(w: float, phase: int = 1, hands: float = 1.0, chips: float = 1.0) -> dict:
    """The hover at phase angle `w`, without the whirl: the body bobs, the torso sways, every stone
    drifts out and rocks a little on its own, the hands and chips bob after it. In phase two the figure
    is reared up, its stones float farther apart and its claws are spread. `hands` and `chips` scale
    their share (a clip that leads a hand itself takes it out)."""
    pose: dict = {}
    rear = phase == 2
    strong = P2_BOB if rear else 1.0
    put(pose, "COG", loc=(0.0, BOB * strong * math.sin(w) + (P2_LIFT if rear else 0.0), 0.0))
    put(pose, "BODY", rot=(SWAY * strong * math.sin(w - SWAY_LAG) + (P2_REAR if rear else 0.0), 0.0, 0.0))
    for index, name in enumerate(stones()):
        height = layout.PARTS[name][0][2]
        swell = BREATH * strong * (0.5 + 0.5 * math.sin(w - BREATH_LAG - BREATH_RISE * height)) + (P2_SPREAD if rear else 0.0)
        rock = STONE_TILT * strong * math.sin(w - 0.9 * index)
        part(pose, name, loc=tuple(v * swell for v in away(name)), rot=(rock, 0.0, rock * (0.6 if index % 2 else -0.6)))
    part(pose, "head", rot=(HEAD_NOD * math.sin(w - HEAD_LAG), 0.0, 0.0))
    for side, sign in ((".L", 1.0), (".R", -1.0)):
        lag = HAND_LAG + HAND_SPLIT * sign
        out, up = (P2_HAND if rear else (0.0, 0.0))
        hand(pose, side,
             to=(hands * (out + HAND_DRIFT * math.sin(w - lag - DRIFT_LAG)), 0.0, hands * (up + HAND_BOB * strong * math.sin(w - lag))),
             rot=(0.0, 0.0, hands * (HAND_TURN * math.sin(w - lag - TURN_LAG) + (P2_HAND_TURN if rear else 0.0))),
             curl=hands * (FINGER_CURL * math.sin(w - lag - CURL_LAG) + (P2_CLAW if rear else 0.0)))
    for index, (x, y, _, _) in enumerate(layout.CHIPS):
        wider = (P2_CHIPS - 1.0) if rear else 0.0
        part(pose, f"chip_{index + 1}", loc=(chips * x * wider, chips * y * wider, chips * CHIP_BOB * strong * math.sin(w - CHIP_LAG * index)),
             rot=(0.0, 0.0, chips * CHIP_TURN * math.sin(w - CHIP_TURN_LAG * index)))
    return pose


def funnel(phase: int) -> dict:
    """The whirl's table, width and height in a phase."""
    return {"table": BUSY, "wide": P2_WIDE, "tall": P2_TALL} if phase == 2 else {"table": CALM}


def idle_at(t: float, phase: int = 1) -> dict:
    """Hovering in place, the whirl turning one loop."""
    pose = drift(beat(t, IDLE_LOOP), phase)
    whirl(pose, t, IDLE_LOOP, **funnel(phase))
    return pose


# ---------------------------------------------------------------- the heap
def lying(name: str, wide: float = 1.0) -> tuple[tuple, tuple]:
    """A part's move and turn from its place in the figure to its place in the heap (`wide` scatters it)."""
    x, y, z, turn = RUBBLE[name]
    return tuple(a - b for a, b in zip((x * wide, y * wide, z), layout.rest(name))), turn


def buried(name: str) -> tuple:
    """A hidden part's move from its place in the figure down into the heap."""
    return tuple(a - b for a, b in zip(HEAP, layout.rest(name)))


def rubble(wide: float = 1.0) -> dict:
    """The figure as a heap of rubble on the ground, its whirl folded away."""
    pose: dict = {}
    for name in RUBBLE:
        loc, turn = lying(name, wide)
        part(pose, name, loc=loc, rot=turn)
    part(pose, "inner", loc=buried("inner"), scale=(HIDDEN,) * 3)
    put(pose, "WHIRL", scale=(HIDDEN,) * 3)
    return pose
