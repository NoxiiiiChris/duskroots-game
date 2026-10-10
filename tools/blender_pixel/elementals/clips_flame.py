"""The flame elemental's own motion (pure Python): its fire flickers in every clip, it rests as an ember
bed, and its two attacks (user 2026-10-09): ember rain and fire trail."""
from __future__ import annotations

import math

from elementals import clips_fight as cf, layout
from elementals import poses as ps
from elementals.clips_life import JOLT

# The flicker: every flame of the body stretches, thins and leans a little, new with every 100 ms pose
# (fire has no loop of its own). A clip's first pose is the calm figure, so every clip hands over cleanly.
FLICKER_STRETCH, FLICKER_THIN, FLICKER_LEAN = 0.16, 0.06, 6.0     # share of its height, of its width, degrees
FLICKER_PARTS = [*ps.stones(), "head", "growth.L", "growth.R", "growth_back", "hand.L", "hand.R"]
STEADY = ("hand.L", "hand.R")       # these keep their bearing (a clip aims them)
# The ember bed (user 2026-10-10: it rests as a bed of low flames round its core): a part's size where it
# lies in the heap (x, y, z shares), and the slain one's, whose fire is nearly out.
BED_LOW, DEAD_LOW = (0.7, 0.7, 0.34), (0.5, 0.5, 0.16)
EYES, EYES_SHUT = ("brow.L", "brow.R"), 0.5    # the eyes' bones; they are shut by this share of the head's way into the bed
BED_FROM = 0.2                      # a part nearer its place in the figure than this share of the way is no bed flame yet


# --- ember rain: five poses of gathering, the fling in one, held, let go.
EMBER_RAIN = 1.4
FLING_POSE = 5              # the pose the embers leave its hands on
SCOOP_KEYS = [(0.0, 0.3), (0.1, 0.65, "lin"), (0.2, 0.9, "lin"), (0.3, 1.0, "lin"), (0.4, 1.08, "lin"), (0.5, 0.0, "snap")]
FLING_KEYS = [(0.4, 0.0), (0.5, 1.0, "snap"), (0.6, 1.1, "lin"), (0.9, 0.95, "lin"), (1.0, 0.6, "lin"), (1.1, 0.3, "lin"),
              (1.2, 0.12, "lin"), (EMBER_RAIN, 0.0, "lin")]
SCOOP_HAND = ((-0.3, 0.3, -0.34), (20.0, 0.0, -30.0), 30.0)
FLING_HAND = ((0.1, 0.12, 0.34), (-40.0, 0.0, 24.0), -36.0)
EMBER_JUMP = {1: 0.1, 2: -0.08}     # how far its embers jump with the fling (m): reared up they float under the frame's top already
# --- fire trail: the rush's poses, banked into the circle (degrees) with its head turned to the player.
TRAIL_BANK, TRAIL_LOOK = -14.0, 24.0


def _chance(part: int, pose: int, axis: int) -> float:
    """A steady pseudo-random value in -1..1 for a part, a pose and an axis."""
    value = math.sin(part * 12.9898 + pose * 78.233 + axis * 37.719) * 43758.5453
    return 2.0 * (value - math.floor(value)) - 1.0


def _bedded(pose: dict, low: tuple) -> None:
    """Where a part lies in the heap it is a low flame of the ember bed instead of a fallen stone: by
    the share of its way to its spot there it stands upright again and sinks to `low` of its size."""
    for name in ps.RUBBLE:
        ch = pose.get(layout.rig_name(name))
        if not ch or name == "core":
            continue
        goal, turn = ps.lying(name)
        share = sum(a * b for a, b in zip(ch.get("loc", (0.0, 0.0, 0.0)), goal)) / sum(v * v for v in goal)
        share = min(max((share - BED_FROM) / (1.0 - BED_FROM), 0.0), 1.0)
        if share > 0.0:
            ch["rot"] = tuple(r - t * share for r, t in zip(ch.get("rot", (0.0, 0.0, 0.0)), turn))
            ch["scale"] = tuple(s * (1.0 + (l - 1.0) * share) for s, l in zip(ch.get("scale", (1.0, 1.0, 1.0)), low))
            if name == "head":      # its eyes are shut while it lies in the bed (user 2026-10-10)
                for eye in EYES:
                    ps.part(pose, eye, scale=(max(1.0 - share / EYES_SHUT, ps.HIDDEN),) * 3)


def alive(pose: dict, index: int, clip: str) -> dict:
    """The pose of `clip` as fire: what lies in the heap is its ember bed (the slain one's nearly
    out), and its flames flicker as on the clip's pose `index` (0: calm)."""
    _bedded(pose, DEAD_LOW if clip.endswith("death") else BED_LOW)
    if index == 0:
        return pose
    for number, name in enumerate(FLICKER_PARTS):
        ch = pose.setdefault(layout.rig_name(name), {"loc": (0.0, 0.0, 0.0), "rot": (0.0, 0.0, 0.0)})
        stretch = _chance(number, index, 0)
        wide = 1.0 - FLICKER_THIN * stretch
        grow = (wide, wide, 1.0 + FLICKER_STRETCH * stretch)
        ch["scale"] = tuple(a * b for a, b in zip(ch.get("scale", (1.0, 1.0, 1.0)), grow))
        if name not in STEADY:
            lean = (FLICKER_LEAN * _chance(number, index, 1), FLICKER_LEAN * _chance(number, index, 2), 0.0)
            ch["rot"] = tuple(a + b for a, b in zip(ch.get("rot", (0.0, 0.0, 0.0)), lean))
    return pose


def _weigh(hand: tuple, share: float) -> tuple:
    return tuple(tuple(v * share for v in value) if isinstance(value, tuple) else value * share for value in hand)


def _sum(*hands: tuple) -> tuple:
    return tuple(tuple(sum(vs) for vs in zip(*values)) if isinstance(values[0], tuple) else sum(values) for values in zip(*hands))


def ember_rain_at(t: float, phase: int = 1) -> dict:
    """Ember rain: it sinks and gathers fire in both hands low before its whirl, then rears up and
    flings it high into the air."""
    scoop, fling = ps.track(t, SCOOP_KEYS), ps.track(t, FLING_KEYS)
    pose = ps.drift(0.0, phase, hands=1.0 - max(min(scoop * 2.0, 1.0), fling))
    ps.put(pose, "COG", loc=(0.0, -0.1 * scoop + 0.05 * fling, 0.04 * scoop - 0.04 * fling))
    ps.put(pose, "BODY", rot=(12.0 * scoop - 12.0 * fling, 0.0, 0.0))
    ps.part(pose, "head", rot=(8.0 * scoop - 16.0 * fling, 0.0, 0.0))
    ps.spread(pose, JOLT * (-0.4 * scoop + 0.8 * fling))
    to, rot, curl = _sum(_weigh(SCOOP_HAND, scoop), _weigh(FLING_HAND, fling))
    for side in (".L", ".R"):
        ps.hand(pose, side, to=to, rot=rot, curl=curl)
    for index in range(len(layout.CHIPS)):
        ps.part(pose, f"chip_{index + 1}", loc=(0.0, 0.0, -0.1 * scoop + EMBER_JUMP[phase] * fling))
    look = ps.funnel(phase)
    ps.whirl(pose, t, EMBER_RAIN, look["table"], wide=look.get("wide", 1.0) * (1.0 + 0.12 * scoop - 0.08 * fling),
             tall=look.get("tall", 1.0) * (1.0 - 0.1 * scoop + 0.14 * fling))
    return pose


def _banked(pose: dict, share: float) -> dict:
    """The pose banked into its circle (it circles with the player on its left)."""
    ps.put(pose, "BODY", rot=(0.0, TRAIL_BANK * share, 0.0))
    ps.part(pose, "head", rot=(0.0, 0.0, TRAIL_LOOK * share))
    return pose


def trail_start_at(t: float, phase: int = 1) -> dict:
    return _banked(cf.rush_start_at(t, phase), ps.smooth(ps.ramp(t, 0.1, cf.RUSH_START)))


def trail_at(t: float, phase: int = 1) -> dict:
    """Fire trail, the loop: bent low it circles the player inside its widened whirl, banked inward."""
    return _banked(cf.rush_at(t, phase), 1.0)


def trail_stop_at(t: float, phase: int = 1) -> dict:
    return _banked(cf.rush_stop_at(t, phase), 1.0 - ps.smooth(ps.ramp(t, 0.0, 0.3)))


def rest_at(t: float, phase: int = 1) -> dict:
    return ps.rubble()


# Flame's own clips; `rest` replaces the shared one-pose heap: its ember bed flickers.
REST = 0.6
CLIPS: dict = {
    "rest": (rest_at, REST, "It rests as a bed of low flames and embers round its core until the player enters its chamber",
             {"once": True, "loop": True}),
    "ember_rain": (ember_rain_at, EMBER_RAIN, "Flame's far attack: it gathers fire in both hands and flings it up; embers rain on marked spots and leave slag puddles",
                   {"phases": {"scoop": [0, FLING_POSE - 1], "fling": [FLING_POSE, FLING_POSE], "hold": [FLING_POSE + 1, 9], "release": [10, 13]}}),
    "trail_start": (trail_start_at, cf.RUSH_START, "Flame's near attack, the fire trail: it gathers itself and bends low", {}),
    "trail": (trail_at, cf.RUSH, "Fire trail: it circles the player, banked inward, and its whirl draws a burning trail", {"loop": True}),
    "trail_stop": (trail_stop_at, cf.RUSH_STOP, "Fire trail: the ring is closed, it rears back and settles", {}),
}
