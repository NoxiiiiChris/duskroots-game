"""The flame elemental's own motion (pure Python): its fire flickers in every clip, and its two attacks
(user 2026-10-09): ember rain and fire trail. Concept stage: the attacks follow the model gate."""
from __future__ import annotations

import math

from elementals import layout
from elementals import poses as ps

# The flicker: every flame of the body stretches, thins and leans a little, new with every 100 ms pose
# (fire has no loop of its own). A clip's first pose is the calm figure, so every clip hands over cleanly.
FLICKER_STRETCH, FLICKER_THIN, FLICKER_LEAN = 0.16, 0.06, 6.0     # share of its height, of its width, degrees
FLICKER_PARTS = [*ps.stones(), "head", "growth.L", "growth.R", "growth_back", "hand.L", "hand.R"]
STEADY = ("hand.L", "hand.R")       # these keep their bearing (a clip aims them)


def _chance(part: int, pose: int, axis: int) -> float:
    """A steady pseudo-random value in -1..1 for a part, a pose and an axis."""
    value = math.sin(part * 12.9898 + pose * 78.233 + axis * 37.719) * 43758.5453
    return 2.0 * (value - math.floor(value)) - 1.0


def alive(pose: dict, index: int) -> dict:
    """The pose with its fire flickering as on a clip's pose `index` (0: calm)."""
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


CLIPS: dict = {}
