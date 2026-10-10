"""The earth elemental's effects: names, sizes and how each clip moves them (pure Python).

Everything in source metres in the direction root's space (x = the figure's left, -y = its facing, z =
up), like the poses; `clips.clip` turns it into the master's metres and `fx_earth.py` builds the objects.
What is torn out of the ground wears the ground (debris, the shock ring, crack stars, the shell's slabs,
the rubble at a column's foot); dust clouds take the ground's dust tone in the post; its own matter is
the rock of the columns and the amber of splinters, seams and the pulse.

Two effects are the game's own actors and have clips without the figure: `column` (a rock column breaks
out, stands and crumbles; the game sets a row of them toward the player, wherever that is) and
`splinter` (a thrown amber splinter in flight).
"""
from __future__ import annotations

import math

import clip_motion as cm
from elementals import clips_earth as ce, clips_fight as cf, clips_life as cl
from elementals import poses as ps

GROUND = 0.015                              # effects lying on the ground sit this high above it


def _numbered(prefix: str, count: int) -> list[str]:
    return [f"{prefix}_{i + 1}" for i in range(count)]


DEBRIS = _numbered("Debris", 10)            # ground chunks; the first DEBRIS_LARGE are the big ones
DEBRIS_LARGE, DEBRIS_SIZE = 4, (0.1, 0.06)
DUST = _numbered("Dust", 8)
DUST_RADIUS = 0.24
SHOCK, RING_BONE, SHOCK_RADIUS, SHOCK_SLABS = "Shockwave", "Ring", 0.6, 9
SLAB_BONES = _numbered("Slab", SHOCK_SLABS)
CRACKS = _numbered("Crack", 2)
CRACK_RADIUS = 0.42
PLATES = _numbered("Plate", 8)              # slabs of ground the shell pulls up round it
PLATE_SIZE = (0.2, 0.09, 0.66)              # half width, thickness, height
PULSE, PULSE_RADIUS = "Pulse", 0.5          # an amber ring of light
COLUMN, COLUMN_HEIGHT, COLUMN_RADIUS = "Column", 1.3, 0.3
SHARD, SHARD_LENGTH, SHARD_RADIUS = "Shard", 0.36, 0.055

SLAM_AT = (0.0, cf.FISTS_LAND[1], GROUND)
SLAM_REACH = {1: 1.5, 2: 1.9}               # how far the shock ring runs out (m), by phase
PLATE_RING = 0.64                           # the shell's slabs stand this far from the axis
PLATE_LEAN = 14.0                           # and lean this far in against the body (degrees)
PLATE_RISE = [(0.0, 0.15), (0.1, 0.5, "lin"), (0.2, 0.85, "lin"), (0.3, 1.06, "lin"), (0.4, 1.0, "lin")]
PLATE_FLY, PLATE_LIFT, PLATE_LIFE = 3.0, 1.5, 0.6
COLUMN_CLIP, SPLINTER_CLIP = 1.2, 0.2
COLUMN_RISE = [(0.0, 0.0), (0.1, 0.5, "snap"), (0.2, 1.08, "snap"), (0.3, 1.0, "snap"), (0.8, 1.0), (0.9, 0.8, "snap"),
               (1.0, 0.45, "snap"), (1.1, 0.14, "snap"), (COLUMN_CLIP, 0.0, "snap")]
COLUMN_SHAKE = 0.012
SPLINTER_HEIGHT = 0.9
FIST_HIT_AT = 0.1                           # when the free fist meets the ground


def _mark(name: str, t: float, t0: float, life: float, at: tuple = (0.0, 0.0, GROUND), size: float = 1.0, turn: float = 0.0) -> dict:
    """A crack star from t0 for `life` seconds: it jumps open a little too wide, stands, and closes over
    the last fifth."""
    u = (t - t0) / life
    if u < 0.0 or u > 1.0:
        return {}
    scale = size * (1.12 if t - t0 < 0.05 else 1.0) * min(1.0, (1.0 - u) * 5.0 + 0.2)
    return cm.shown(name, scale, loc=at, rot=(0.0, 0.0, turn))


def _pulse(t: float, t0: float, life: float, reach: tuple, height: float) -> dict:
    """The amber ring of light running out from t0: `reach` = its radius at the start and the end (m)."""
    u = (t - t0) / life
    if u < 0.0 or u > 1.0:
        return {}
    radius = reach[0] + (reach[1] - reach[0]) * (1.0 - (1.0 - u) ** 2)
    return cm.shown(PULSE, radius / PULSE_RADIUS, loc=(0.0, 0.0, height), rot=(0.0, 0.0, 70.0 * u))


def slam(t: float, phase: int) -> dict:
    t0 = cf.SLAM_POSE * ps.BEAT_MS / 1000.0
    return {**cm.shockwave(SHOCK, RING_BONE, SLAB_BONES, SHOCK_RADIUS, t, t0, SLAM_REACH[phase], 0.6, SLAM_AT),
            **_mark(CRACKS[0], t, t0, 0.8, SLAM_AT, 1.25 if phase == 2 else 1.0),
            **cm.burst(DEBRIS[:8], t, t0, (0.0, SLAM_AT[1], 0.05), 1.3, 2.3, 0.7),
            **cm.puffs(DUST[:6], t, t0, SLAM_AT, 0.45, 0.7)}


def rush(t: float, phase: int) -> dict:
    """The loop: dust rolls away behind the whirl's foot and stones skip after it."""
    out = {}
    for i, name in enumerate(DUST[:4]):
        u = (t / cf.RUSH + i / 4.0) % 1.0
        out.update(cm.shown(name, (0.45 + 0.75 * u) * min(1.0, (1.0 - u) / 0.3),
                            loc=(0.22 if i % 2 else -0.22, 0.3 + 1.1 * u, 0.06 + 0.3 * u), rot=(0.0, 0.0, 57.0 * i)))
    for i, name in enumerate(DEBRIS[4:8]):
        u = (t / cf.RUSH + i / 4.0 + 0.13) % 1.0
        out[name] = {"loc": ((0.3 + 0.2 * u) * (1.0 if i % 2 else -1.0), 0.25 + 0.9 * u, 0.04 + 1.1 * u * (1.0 - u)),
                     "rot": (300.0 * u, 80.0 * i, 40.0 * i)}
    return out


def rush_start(t: float, phase: int) -> dict:
    return cm.puffs(DUST[:5], t, 0.2, (0.0, 0.1, GROUND), 0.35, 0.3, size=0.8)


def rush_stop(t: float, phase: int) -> dict:
    return {**cm.puffs(DUST[:5], t, 0.1, (0.0, -0.35, GROUND), 0.3, 0.5, size=0.9),
            **cm.burst(DEBRIS[4:8], t, 0.1, (0.0, -0.3, 0.05), 1.2, 1.6, 0.5, spread=120.0)}


def assemble(t: float, phase: int) -> dict:
    return cm.puffs(DUST[:6], t, 0.1, (0.0, 0.0, GROUND), 0.5, 0.8, size=0.9)


def fall_apart(t: float, phase: int) -> dict:
    return cm.puffs(DUST[:6], t, 0.9, (0.0, 0.0, GROUND), 0.55, 0.6, size=0.9)


def death(t: float, phase: int) -> dict:
    return {**_pulse(t, 0.1, 0.4, (0.3, 1.5), 0.9), **cm.burst(DEBRIS[:6], t, 0.1, (0.0, 0.0, 0.9), 1.6, 1.4, 0.7),
            **cm.puffs(DUST, t, 1.0, (0.0, 0.0, GROUND), 0.7, 0.6, size=1.1)}


def phase_change(t: float, phase: int) -> dict:
    return {**_pulse(t, 0.7, 0.5, (0.35, 1.9), 0.5), **cm.burst(DEBRIS[:8], t, 0.7, (0.0, 0.0, 0.06), 1.1, 2.6, 0.8),
            **cm.puffs(DUST[:6], t, 0.7, (0.0, 0.0, GROUND), 0.6, 0.7)}


def columns(t: float, phase: int) -> dict:
    """The body's part of the columns attack: the ground cracks in front of it as it heaves."""
    t0 = ce.HEAVE_POSE * ps.BEAT_MS / 1000.0
    front = (0.0, -0.8, GROUND)
    return {**_mark(CRACKS[0], t, t0, 0.8, front), **cm.puffs(DUST[:4], t, t0, front, 0.3, 0.6, size=0.8),
            **cm.burst(DEBRIS[:6], t, t0, (0.0, -0.8, 0.05), 1.2, 2.2, 0.7, spread=150.0)}


def shell(t: float, phase: int) -> dict:
    """Slabs of ground break out round it and lean in against it as a shell; with the burst they fly
    outward as a ring."""
    burst_at = ce.SHELL_PHASES["burst"][0] * ps.BEAT_MS / 1000.0
    out = {}
    width, _, height = PLATE_SIZE
    for i, name in enumerate(PLATES):
        angle = math.tau * i / len(PLATES) + 0.2
        turn = math.degrees(angle) - 90.0
        if t < burst_at - 1e-9:
            rise = ps.track(t, PLATE_RISE) * (0.86 + 0.14 * cm.varied(i))
            shake = ce.SHELL_SHAKE * math.sin(41.0 * t + 2.0 * i) if t >= 0.4 else 0.0
            out[name] = {"loc": ((PLATE_RING + shake) * math.cos(angle), (PLATE_RING + shake) * math.sin(angle), -height * (1.0 - min(rise, 1.0)) - 0.02),
                         "rot": (PLATE_LEAN * min(rise, 1.0), 0.0, turn), "scale": (1.0, 1.0, max(rise, 1.0))}
        elif t - burst_at <= PLATE_LIFE:
            dt = t - burst_at
            reach = PLATE_RING + PLATE_FLY * dt * (0.85 + 0.3 * (i % 2))
            lift = PLATE_LIFT * dt - 0.5 * cm.GRAVITY * dt * dt
            if lift > -0.2:
                out[name] = {"loc": (reach * math.cos(angle), reach * math.sin(angle), max(lift, 0.0)),
                             "rot": (-70.0 * min(dt * 4.0, 1.0) - 200.0 * dt, 30.0 * i * dt, turn)}
    reach = SLAM_REACH[phase]
    out.update(cm.shockwave(SHOCK, RING_BONE, SLAB_BONES, SHOCK_RADIUS, t, burst_at, reach, 0.5, (0.0, 0.0, GROUND)))
    out.update(cm.puffs(DUST[:4], t, 0.0, (0.0, 0.0, GROUND), PLATE_RING, 0.5, size=0.7))
    out.update(cm.puffs(DUST, t, burst_at, (0.0, 0.0, GROUND), 0.8, 0.6))
    out.update(cm.burst(DEBRIS, t, burst_at, (0.0, 0.0, 0.5), 2.0, 1.6, 0.6))
    return out


def fist_hit(t: float, phase: int) -> dict:
    """Under the free fist as it strikes: the ground cracks and stays cracked while the fist sticks."""
    return {**_mark(CRACKS[1], t, FIST_HIT_AT, 5.0, size=0.8), **cm.burst(DEBRIS[4:9], t, FIST_HIT_AT, (0.0, 0.0, 0.05), 1.0, 1.9, 0.25),
            **cm.puffs(DUST[:4], t, FIST_HIT_AT, (0.0, 0.0, GROUND), 0.2, 0.3, size=0.7)}


def fist_pull(t: float, phase: int) -> dict:
    """The crack closes as the fist works itself loose; a few stones jump with it."""
    return {**_mark(CRACKS[1], t, -1.0, 1.0 + cf.FIST_PULL, size=0.8), **cm.burst(DEBRIS[4:8], t, 0.2, (0.0, 0.0, 0.05), 0.8, 1.6, 0.1)}


def column(t: float, phase: int) -> dict:
    """A rock column of its own: the ground cracks, the column breaks out in two poses, stands, then
    shakes and sinks back while its foot crumbles."""
    rise = ps.track(t, COLUMN_RISE)
    shake = COLUMN_SHAKE * math.sin(47.0 * t) if t >= 0.85 else 0.0
    out = _mark(CRACKS[0], t, 0.0, COLUMN_CLIP)
    if rise > 0.0:
        out[COLUMN] = {"loc": (shake, 0.0, -COLUMN_HEIGHT * (1.0 - min(rise, 1.0))), "scale": (1.0, 1.0, max(rise, 1.0))}
    out.update(cm.burst(DEBRIS[:6], t, 0.1, (0.0, 0.0, 0.05), 1.1, 2.3, 0.6))
    out.update(cm.puffs(DUST[:4], t, 0.1, (0.0, 0.0, GROUND), COLUMN_RADIUS, 0.5, size=0.8))
    out.update(cm.burst(DEBRIS[6:], t, 0.9, (0.0, 0.0, 0.3), 0.9, 1.2, 0.3))
    out.update(cm.puffs(DUST[4:], t, 0.8, (0.0, 0.0, GROUND), COLUMN_RADIUS, 0.4, size=0.7))
    return out


def splinter(t: float, phase: int) -> dict:
    """A thrown amber splinter in flight, point first, turning about its length."""
    return {SHARD: {"loc": (0.0, SHARD_LENGTH / 2.0, SPLINTER_HEIGHT), "rot": (90.0, 900.0 * t, 0.0)}}


def nothing(t: float, phase: int = 1) -> dict:
    """No figure: the pose of a clip that shows an effect alone."""
    pose: dict = {}
    ps.gone(pose, "BODY", "WHIRL", "HAND.L", "HAND.R", *(f"CHIP_{index + 1}" for index in range(8)))
    return pose


# clip -> (motion of (seconds, phase), the objects it may show, it reaches below the ground)
FX = {
    "slam": (slam, [SHOCK, CRACKS[0], *DEBRIS[:8], *DUST[:6]], False),
    "rush_start": (rush_start, DUST[:5], False),
    "rush": (rush, [*DUST[:4], *DEBRIS[4:8]], False),
    "rush_stop": (rush_stop, [*DUST[:5], *DEBRIS[4:8]], False),
    "assemble": (assemble, DUST[:6], False),
    "fall_apart": (fall_apart, DUST[:6], False),
    "death": (death, [PULSE, *DEBRIS[:6], *DUST], False),
    "phase_change": (phase_change, [PULSE, *DEBRIS[:8], *DUST[:6]], False),
    "columns": (columns, [CRACKS[0], *DUST[:4], *DEBRIS[:6]], False),
    "shell": (shell, [*PLATES, SHOCK, *DUST, *DEBRIS], True),
    "fist_hit": (fist_hit, [CRACKS[1], *DEBRIS[4:9], *DUST[:4]], False),
    "fist_pull": (fist_pull, [CRACKS[1], *DEBRIS[4:8]], False),
    "column": (column, [CRACKS[0], COLUMN, *DEBRIS, *DUST], True),
    "splinter": (splinter, [SHARD], False),
}
# The effects that are actors of their own: clip -> (seconds, note, extras)
ALONE = {
    "column": (COLUMN_CLIP, "A rock column of the columns attack (the game sets a row of them toward the player): it breaks out, stands and crumbles",
               {"phases": {"crack": [0, 0], "rise": [1, 2], "stand": [3, 8], "crumble": [9, 11]}}),
    "splinter": (SPLINTER_CLIP, "A thrown amber splinter in flight (the game's projectile of the splinter throw)", {"loop": True}),
}
