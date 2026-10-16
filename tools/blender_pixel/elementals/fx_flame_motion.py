"""The flame elemental's effects: names, sizes and how each clip moves them (pure Python).

Everything in source metres in the direction root's space (x = the figure's left, -y = its facing, z =
up), like the poses; `clips.clip` turns it into the master's metres and `fx_flame.py` builds the objects.
Everything is fire: flares (bursts of flame), embers, and where a fist meets the ground a scorch mark
of glowing cracks. It has no ring of light (user 2026-10-10: the ring the earth elemental and Gaiathyr
roar is theirs).

Effects that are the game's own actors and have clips without the figure: `splinter` (the fireball of
the shared ranged attack), `ember` (a marked spot, the ember that falls on it and its burst), `puddle`
and `puddle_end` (the slag puddle an ember leaves), `ground_fire` and `ground_fire_end` (a stretch of
the burning trail its whirl draws).
"""
from __future__ import annotations

import math

import clip_motion as cm
from elementals import clips_fight as cf, clips_flame as cl
from elementals import poses as ps

GROUND = 0.015                              # effects lying on the ground sit this high above it


def _numbered(prefix: str, count: int) -> list[str]:
    return [f"{prefix}_{i + 1}" for i in range(count)]


EMBERS = _numbered("Ember", 10)             # sparks; the first EMBERS_LARGE are the big ones
EMBERS_LARGE, EMBER_SIZE = 4, (0.05, 0.032)
FLARES = _numbered("Flare", 8)              # bursts of flame
FLARE_RADIUS = 0.17
SCORCHES = _numbered("Scorch", 2)           # glowing cracks where a fist meets the ground
SCORCH_RADIUS = 0.42
BALL, BALL_RADIUS = "Fireball", 0.11
DROP, DROP_RADIUS = "Drop", 0.15            # the ember that falls on a marked spot
MARK, MARK_RADIUS = "Mark", 0.9             # the marked spot: the puddle's reach
PUDDLE, PUDDLE_RADIUS = "Puddle", 0.9
TRAILS = _numbered("Trail", 2)              # a stretch of burning ground, in two shapes that take turns
TRAIL_LENGTH, TRAIL_HEIGHT = 1.0, 0.55

SLAM_AT = (0.0, cf.FISTS_LAND[1], GROUND)
SLAM_REACH = {1: 1.5, 2: 1.9}               # how far the slam's fire runs out (m), by phase
FIST_HIT_AT = 0.1                           # when the free fist meets the ground
SPLINTER_CLIP, SPLINTER_HEIGHT = 0.4, 0.9
# The falling ember: the mark shows, the ember comes down from EMBER_FROM over EMBER_FALL seconds and
# bursts on EMBER_POSE.
EMBER_CLIP, EMBER_POSE, EMBER_FALL, EMBER_FROM = 1.3, 8, 0.3, 2.6
PUDDLE_CLIP, PUDDLE_END, TRAIL_CLIP, TRAIL_END = 0.6, 0.6, 0.4, 0.5
TRAIL_FLICKER = (1.0, 0.82, 1.1, 0.9)       # the trail's height, pose by pose


def _mark(name: str, t: float, t0: float, life: float, at: tuple = (0.0, 0.0, GROUND), size: float = 1.0) -> dict:
    """A scorch mark from t0 for `life` seconds: it jumps open a little too wide, stands, and closes
    over the last fifth."""
    u = (t - t0) / life
    if u < 0.0 or u > 1.0:
        return {}
    return cm.shown(name, size * (1.12 if t - t0 < 0.05 else 1.0) * min(1.0, (1.0 - u) * 5.0 + 0.2), loc=at)


def _blaze(t: float, t0: float, at: tuple, reach: float, names: list[str] = FLARES) -> dict:
    """Fire bursting out round `at` from t0: a ring of flares that runs `reach` metres out."""
    return cm.puffs(names, t, t0, at, reach * 0.35, 0.5, rise=0.25, drift=reach * 0.65)


def slam(t: float, phase: int) -> dict:
    t0 = cf.SLAM_POSE * ps.BEAT_MS / 1000.0
    return {**_mark(SCORCHES[0], t, t0, 0.8, SLAM_AT, 1.25 if phase == 2 else 1.0), **_blaze(t, t0, SLAM_AT, SLAM_REACH[phase]),
            **cm.burst(EMBERS[:8], t, t0, (0.0, SLAM_AT[1], 0.05), 1.5, 2.6, 0.7)}


def rush(t: float, phase: int) -> dict:
    """The loop: flames roll away behind the whirl's foot and sparks skip after it."""
    out = {}
    for i, name in enumerate(FLARES[:4]):
        u = (t / cf.RUSH + i / 4.0) % 1.0
        out.update(cm.shown(name, (0.5 + 0.7 * u) * min(1.0, (1.0 - u) / 0.3),
                            loc=(0.2 if i % 2 else -0.2, 0.3 + 1.0 * u, 0.1 + 0.25 * u), rot=(0.0, 0.0, 57.0 * i)))
    for i, name in enumerate(EMBERS[4:8]):
        u = (t / cf.RUSH + i / 4.0 + 0.13) % 1.0
        out[name] = {"loc": ((0.3 + 0.2 * u) * (1.0 if i % 2 else -1.0), 0.25 + 0.9 * u, 0.04 + 1.1 * u * (1.0 - u)),
                     "rot": (300.0 * u, 80.0 * i, 40.0 * i)}
    return out


def rush_start(t: float, phase: int) -> dict:
    return cm.puffs(FLARES[:5], t, 0.2, (0.0, 0.1, GROUND), 0.3, 0.3, size=0.8)


def rush_stop(t: float, phase: int) -> dict:
    return {**cm.puffs(FLARES[:5], t, 0.1, (0.0, -0.35, GROUND), 0.3, 0.5, size=0.9),
            **cm.burst(EMBERS[4:8], t, 0.1, (0.0, -0.3, 0.05), 1.2, 1.6, 0.5, spread=120.0)}


def assemble(t: float, phase: int) -> dict:
    return {**cm.puffs(FLARES[:6], t, 0.1, (0.0, 0.0, GROUND), 0.45, 0.8, rise=0.5, size=0.9),
            **cm.burst(EMBERS[:6], t, 0.3, (0.0, 0.0, 0.1), 0.8, 2.8, 0.8)}


def fall_apart(t: float, phase: int) -> dict:
    return cm.puffs(FLARES[:6], t, 0.9, (0.0, 0.0, GROUND), 0.5, 0.6, size=0.8)


def death(t: float, phase: int) -> dict:
    return {**_blaze(t, 0.1, (0.0, 0.0, 0.8), 1.4), **cm.burst(EMBERS, t, 0.1, (0.0, 0.0, 0.9), 1.8, 1.6, 0.8),
            **cm.puffs(FLARES[:5], t, 1.0, (0.0, 0.0, GROUND), 0.6, 0.6, size=0.7)}


def phase_change(t: float, phase: int) -> dict:
    return {**_blaze(t, 0.7, (0.0, 0.0, 0.3), 1.8), **cm.burst(EMBERS, t, 0.7, (0.0, 0.0, 0.3), 1.4, 3.0, 0.8)}


def fist_hit(t: float, phase: int) -> dict:
    """Under the free fist as it strikes: the ground cracks, glows and stays so while the fist sticks."""
    return {**_mark(SCORCHES[1], t, FIST_HIT_AT, 5.0, size=0.8), **cm.burst(EMBERS[4:9], t, FIST_HIT_AT, (0.0, 0.0, 0.05), 1.0, 1.9, 0.25),
            **cm.puffs(FLARES[:4], t, FIST_HIT_AT, (0.0, 0.0, GROUND), 0.2, 0.3, size=0.7)}


def fist_pull(t: float, phase: int) -> dict:
    """The cracks close as the fist works itself loose; a few sparks jump with it."""
    return {**_mark(SCORCHES[1], t, -1.0, 1.0 + cf.FIST_PULL, size=0.8), **cm.burst(EMBERS[4:8], t, 0.2, (0.0, 0.0, 0.05), 0.8, 1.6, 0.1)}


def ember_rain(t: float, phase: int) -> dict:
    """The body's part of the ember rain: as it flings its hands up, embers shoot out of its whirl
    high into the air (the game lets them come down on the marked spots)."""
    t0 = cl.FLING_POSE * ps.BEAT_MS / 1000.0
    return {**cm.burst(EMBERS, t, t0, (0.0, -0.1, 0.9), 0.9, 6.0, 0.4), **cm.puffs(FLARES[:5], t, t0, (0.0, 0.0, 0.5), 0.35, 0.5, rise=0.7, size=0.8)}


def trail_body(t: float, phase: int) -> dict:
    """Its circling: fire spills off the whirl's foot behind it."""
    return rush(t, phase)


def splinter(t: float, phase: int) -> dict:
    """A fireball in flight, head first, its tail turning about its way."""
    pose = round(t * 1000.0 / ps.BEAT_MS)
    return {BALL: {"loc": (0.0, 0.0, SPLINTER_HEIGHT), "rot": (0.0, 90.0 * pose, 0.0), "scale": (1.0, 1.0 + 0.12 * (pose % 2), 1.0)}}


def ember(t: float, phase: int) -> dict:
    """A marked spot, the ember that falls on it and its burst: the mark jumps open and pulses, the
    ember comes down in the last poses before EMBER_POSE and bursts into flames and sparks."""
    t0 = EMBER_POSE * ps.BEAT_MS / 1000.0
    out = {}
    if t < t0 - 1e-9:
        pose = round(t * 1000.0 / ps.BEAT_MS)
        out.update(cm.shown(MARK, (0.55, 0.9, 1.04)[min(pose, 2)] * (1.0 if pose < 3 else 1.0 - 0.05 * (pose % 2)), loc=(0.0, 0.0, GROUND)))
        fall = 1.0 - (t0 - t) / EMBER_FALL
        if fall >= 0.0:
            out[DROP] = {"loc": (0.0, 0.0, EMBER_FROM * (1.0 - fall) + DROP_RADIUS), "rot": (90.0, 0.0, 0.0)}
    out.update(_blaze(t, t0, (0.0, 0.0, GROUND), MARK_RADIUS, FLARES[:6]))
    out.update(cm.burst(EMBERS[:8], t, t0, (0.0, 0.0, 0.05), 1.3, 2.4, 0.5))
    return out


def puddle(t: float, phase: int) -> dict:
    """The slag puddle while it burns: it swells and sinks a little and spits a spark now and then."""
    pose = round(t * 1000.0 / ps.BEAT_MS)
    return {**cm.shown(PUDDLE, (1.0, 1.03, 1.0, 0.97, 1.0, 1.02)[pose % 6], loc=(0.0, 0.0, GROUND)),
            **cm.burst(EMBERS[:2], t, 0.1, (0.2, 0.1, 0.05), 0.4, 1.6, 0.35, spread=200.0)}


def puddle_end(t: float, phase: int) -> dict:
    """The puddle cools and shrinks away."""
    left = 1.0 - t / PUDDLE_END
    return cm.shown(PUDDLE, max(left, 0.0) ** 0.6, loc=(0.0, 0.0, GROUND)) if left > 0.0 else {}


def _trail(pose: int, tall: float) -> dict:
    name = TRAILS[pose % len(TRAILS)]
    return {name: {"loc": (0.0, 0.0, GROUND), "scale": (1.0, 1.0, tall)}}


def trail(t: float, phase: int) -> dict:
    """A stretch of the burning trail: its two shapes take turns and its flames jump."""
    pose = round(t * 1000.0 / ps.BEAT_MS)
    return _trail(pose, TRAIL_FLICKER[pose % len(TRAIL_FLICKER)])


def trail_end(t: float, phase: int) -> dict:
    """The trail burns down."""
    pose = round(t * 1000.0 / ps.BEAT_MS)
    left = 1.0 - t / TRAIL_END
    return _trail(pose, max(left, 0.0)) if left > 0.0 else {}


nothing = ps.nothing

# clip -> (motion of (seconds, phase), the objects it may show, it reaches below the ground)
FX = {
    "slam": (slam, [SCORCHES[0], *FLARES, *EMBERS[:8]], False),
    "rush_start": (rush_start, FLARES[:5], False),
    "rush": (rush, [*FLARES[:4], *EMBERS[4:8]], False),
    "rush_stop": (rush_stop, [*FLARES[:5], *EMBERS[4:8]], False),
    "assemble": (assemble, [*FLARES[:6], *EMBERS[:6]], False),
    "fall_apart": (fall_apart, FLARES[:6], False),
    "death": (death, [*FLARES, *EMBERS], False),
    "phase_change": (phase_change, [*FLARES, *EMBERS], False),
    "fist_hit": (fist_hit, [SCORCHES[1], *EMBERS[4:9], *FLARES[:4]], False),
    "fist_pull": (fist_pull, [SCORCHES[1], *EMBERS[4:8]], False),
    "ember_rain": (ember_rain, [*EMBERS, *FLARES[:5]], False),
    "trail_start": (rush_start, FLARES[:5], False),
    "trail": (trail_body, [*FLARES[:4], *EMBERS[4:8]], False),
    "trail_stop": (rush_stop, [*FLARES[:5], *EMBERS[4:8]], False),
    "splinter": (splinter, [BALL], False),
    "ember": (ember, [MARK, DROP, *FLARES[:6], *EMBERS[:8]], False),
    "puddle": (puddle, [PUDDLE, *EMBERS[:2]], False),
    "puddle_end": (puddle_end, [PUDDLE], False),
    "ground_fire": (trail, TRAILS, False),
    "ground_fire_end": (trail_end, TRAILS, False),
}
# The effects that are actors of their own: clip -> (seconds, note, extras)
ALONE = {
    "splinter": (SPLINTER_CLIP, "A fireball in flight (the game's projectile of the shared ranged attack)", {"loop": True}),
    "ember": (EMBER_CLIP, "Ember rain: a marked spot, the ember that falls on it and its burst (the game sets them round the player and leaves a puddle on the burst)",
              {"phases": {"mark": [0, EMBER_POSE - 1], "burst": [EMBER_POSE, EMBER_POSE], "fade": [EMBER_POSE + 1, 12]}}),
    "puddle": (PUDDLE_CLIP, "The slag puddle an ember leaves, while it burns", {"loop": True}),
    "puddle_end": (PUDDLE_END, "The slag puddle cools and shrinks away", {}),
    "ground_fire": (TRAIL_CLIP, "A stretch of the burning trail its whirl draws (the game lays them along its way)", {"loop": True}),
    "ground_fire_end": (TRAIL_END, "A stretch of the burning trail burns down", {}),
}
