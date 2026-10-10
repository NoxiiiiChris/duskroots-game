"""The elementals' locomotion clips (pure Python): it glides evenly, its poses change at the 100 ms
beat and the whirl leans into the way; start and stop clips, turns in 45 degree steps (user 2026-10-09,
the reading of the locomotion rule for a floating body). The body's way is the game's: every clip
plays in place.
"""
from __future__ import annotations

import math

from elementals import layout
from elementals import poses as ps

# --- glide: the torso leans into the way, hands, tail and chips trail, the whirl's foot lags behind.
GLIDE = 1.2
LEAN, LEAN_FORWARD, HEAD_UP = 10.0, 0.05, -6.0        # degrees, metres, degrees
HANDS_TRAIL, HANDS_SINK, HANDS_TILT = 0.14, 0.05, 18.0
TAIL_TRAIL, CHIP_TRAIL, FOOT_TRAIL = (0.035, 0.075), 0.07, 0.13
P2_GLIDE = 1.35                     # in phase two it leans this much harder into the way
# How far into the glide's lean each pose of a start and of a stop is (below 0: leaning back).
GLIDE_START, GLIDE_STOP = 0.4, 0.5
START_KEYS = [(0.0, -0.4), (0.1, 0.5, "lin"), (0.2, 1.25, "lin"), (0.3, 1.06, "lin"), (GLIDE_START, 1.0, "lin")]
STOP_KEYS = [(0.0, 0.55), (0.1, -0.5, "lin"), (0.2, -0.3, "lin"), (0.3, 0.12, "lin"), (0.4, -0.04, "lin"), (GLIDE_STOP, 0.0, "lin")]
# --- turn on the spot by 45 degrees: the torso leads, the head looks ahead of it, hands and chips
# swing after it round the axis.
TURN = 0.3
TURN_STEP = 45.0
TORSO_KEYS = [(0.0, 13.0), (0.1, 29.0, "lin"), (0.2, 41.0, "lin"), (TURN, TURN_STEP, "lin")]
HANDS_KEYS = [(0.0, 5.0), (0.1, 18.0, "lin"), (0.2, 35.0, "lin"), (TURN, TURN_STEP, "lin")]
CHIPS_KEYS = [(0.0, 2.0), (0.1, 12.0, "lin"), (0.2, 28.0, "lin"), (TURN, TURN_STEP, "lin")]
HEAD_LEADS = [(0.0, 10.0), (0.1, 8.0, "lin"), (0.2, 3.0, "lin"), (TURN, 0.0, "lin")]


def lean(pose: dict, share: float, phase: int = 1) -> float:
    """Leans the figure into its way (`share` 1 = the glide's lean, below 0 = braking); returns how
    far the whirl's foot trails."""
    k = share * (P2_GLIDE if phase == 2 else 1.0)
    ps.put(pose, "COG", loc=(0.0, 0.0, LEAN_FORWARD * k))
    ps.put(pose, "BODY", rot=(LEAN * k, 0.0, 0.0))
    ps.part(pose, "head", rot=(HEAD_UP * k, 0.0, 0.0))
    for side in (".L", ".R"):
        ps.hand(pose, side, to=(0.0, -HANDS_TRAIL * k, -HANDS_SINK * abs(k)), rot=(HANDS_TILT * k, 0.0, 0.0))
    for name, trail in zip(("tail_1", "tail_2"), TAIL_TRAIL):
        ps.part(pose, name, loc=(0.0, trail * k, 0.0), rot=(-8.0 * k, 0.0, 0.0))
    for index in range(len(layout.CHIPS)):
        ps.part(pose, f"chip_{index + 1}", loc=(0.0, CHIP_TRAIL * k * (1.0 + 0.3 * (index % 3)), 0.0))
    return FOOT_TRAIL * k


def glide_at(t: float, phase: int = 1) -> dict:
    pose = ps.drift(ps.beat(t, GLIDE), phase)
    ps.whirl(pose, t, GLIDE, trail=lean(pose, 1.0, phase), **ps.funnel(phase))
    return pose


def glide_start_at(t: float, phase: int = 1) -> dict:
    """It leans back for a beat, surges into the lean and settles in it."""
    pose = ps.drift(0.0, phase)
    ps.whirl(pose, t, GLIDE_START, trail=lean(pose, ps.track(t, START_KEYS), phase), **ps.funnel(phase))
    return pose


def glide_stop_at(t: float, phase: int = 1) -> dict:
    """It rears back against its way, the whirl's foot swings through under it, and it settles."""
    pose = ps.drift(0.0, phase)
    ps.whirl(pose, t, GLIDE_STOP, trail=lean(pose, ps.track(t, STOP_KEYS), phase), **ps.funnel(phase))
    return pose


def _swing(pose: dict, name: str, degrees: float) -> None:
    """Carries a free part round the figure's axis and turns it along."""
    x, y, _ = layout.rest(name)
    angle = math.radians(degrees)
    ps.part(pose, name, loc=(x * math.cos(angle) - y * math.sin(angle) - x, x * math.sin(angle) + y * math.cos(angle) - y, 0.0),
            rot=(0.0, 0.0, degrees))


def turn_at(t: float, phase: int = 1, way: float = 1.0) -> dict:
    """A turn on the spot by 45 degrees (`way` 1 = to its left, counter-clockwise from above); the
    next clip shows the new facing."""
    pose = ps.drift(0.0, phase)
    ps.put(pose, "BODY", rot=(0.0, 0.0, way * ps.track(t, TORSO_KEYS)))
    ps.part(pose, "head", rot=(0.0, 0.0, way * ps.track(t, HEAD_LEADS)))
    for side in (".L", ".R"):
        _swing(pose, "hand" + side, way * ps.track(t, HANDS_KEYS))
    for index in range(len(layout.CHIPS)):
        _swing(pose, f"chip_{index + 1}", way * ps.track(t, CHIPS_KEYS))
    ps.whirl(pose, t, TURN, **ps.funnel(phase))
    return pose


def turn_left_at(t: float, phase: int = 1) -> dict:
    return turn_at(t, phase, 1.0)


def turn_right_at(t: float, phase: int = 1) -> dict:
    return turn_at(t, phase, -1.0)
