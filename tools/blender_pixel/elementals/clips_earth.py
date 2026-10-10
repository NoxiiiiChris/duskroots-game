"""The earth elemental's own two attacks (pure Python; user 2026-10-09).

- columns: a row of rock columns breaks out of the ground toward the player. It sinks and digs its
  claws toward the ground, then heaves them up.
- shell: it pulls its stones tight (hardly vulnerable for a moment) and bursts them outward as a ring.

Hand values are written for the left hand and mirrored; `to` is (out from the body, forward, up).
"""
from __future__ import annotations

from elementals import layout
from elementals import poses as ps
from elementals.clips_life import JOLT

# --- columns: four poses of digging in, the heave in one, held while the columns break out, let go.
COLUMNS = 1.4
HEAVE_POSE = 5              # the pose the first column breaks out on
DIG_KEYS = [(0.0, 0.3), (0.1, 0.65, "lin"), (0.2, 0.9, "lin"), (0.3, 1.0, "lin"), (0.4, 1.08, "lin"), (0.5, 0.0, "snap")]
HEAVE_KEYS = [(0.4, 0.0), (0.5, 1.0, "snap"), (0.6, 1.1, "lin"), (0.9, 0.95, "lin"), (1.0, 0.6, "lin"), (1.1, 0.3, "lin"),
              (1.2, 0.12, "lin"), (COLUMNS, 0.0, "lin")]
DIG_HAND = ((0.02, 0.3, -0.5), (22.0, 0.0, -20.0), 26.0)
HEAVE_HAND = ((-0.08, 0.38, 0.4), (-20.0, 170.0, 10.0), -34.0)
COLUMNS_SHAKE = 0.012
# --- shell: pulled tight over five poses, held for six, burst in one, settled over six.
SHELL = 1.8
SHELL_PHASES = {"pull": [0, 4], "hold": [5, 10], "burst": [11, 11], "settle": [12, 17]}
TIGHT_KEYS = [(0.0, 0.25), (0.1, 0.55, "lin"), (0.2, 0.8, "lin"), (0.3, 0.95, "lin"), (0.4, 1.0, "lin"), (1.0, 1.0), (1.1, 0.0, "snap")]
BURST_KEYS = [(1.0, 0.0), (1.1, 1.0, "snap"), (1.2, 0.8, "lin"), (1.3, 0.5, "lin"), (1.4, 0.3, "lin"), (1.5, 0.16, "lin"),
              (1.6, 0.08, "lin"), (SHELL, 0.0, "lin")]
TIGHT, BURST = -0.075, 0.11         # how far the stones are pulled in and thrown out (m)
TIGHT_HAND = ((-0.44, 0.34, 0.3), (0.0, 0.0, -55.0), 60.0)
BURST_HAND = ((0.34, -0.04, 0.3), (-30.0, 0.0, 30.0), -40.0)
CHIPS_RISE = 0.3                    # how much of their height above the body's middle the chips' way keeps (the frame ends above them)
CHIPS_IN, CHIPS_OUT = -0.62, 0.4    # the chips' way toward the body and out from it, as shares of their distance
SHELL_SHAKE = 0.01


def _weigh(hand: tuple, share: float) -> tuple:
    return tuple(tuple(v * share for v in value) if isinstance(value, tuple) else value * share for value in hand)


def _sum(*hands: tuple) -> tuple:
    return tuple(tuple(sum(vs) for vs in zip(*values)) if isinstance(values[0], tuple) else sum(values) for values in zip(*hands))


def columns_at(t: float, phase: int = 1) -> dict:
    dig, heave = ps.track(t, DIG_KEYS), ps.track(t, HEAVE_KEYS)
    pose = ps.drift(0.0, phase, hands=1.0 - max(min(dig * 2.0, 1.0), heave))
    shake = COLUMNS_SHAKE * max(dig, ps.ramp(t, 1.0, 0.5) if heave else 0.0)
    jitter = ps.wobble(9, t + 0.05)
    ps.put(pose, "COG", loc=(jitter[0] * shake, -0.13 * dig - 0.02 * heave, 0.05 * dig - 0.03 * heave))
    ps.put(pose, "BODY", rot=(13.0 * dig - 9.0 * heave, 0.0, 0.0))
    ps.part(pose, "head", rot=(8.0 * dig - 12.0 * heave, 0.0, 0.0))
    ps.part(pose, "jaw", loc=(0.0, 0.0, -0.04 * heave), rot=(13.0 * heave, 0.0, 0.0))
    ps.spread(pose, JOLT * (-0.4 * dig + 0.9 * heave))
    to, rot, curl = _sum(_weigh(DIG_HAND, dig), _weigh(HEAVE_HAND, heave))
    for side, sign in ((".L", 1.0), (".R", -1.0)):
        quiver = ps.wobble(4 if sign > 0 else 6, t + 0.05)
        ps.hand(pose, side, to=(to[0] + quiver[0] * shake, to[1], to[2] + quiver[2] * shake), rot=rot, curl=curl)
        ps.part(pose, "brow" + side, rot=(0.0, sign * 12.0 * max(dig, heave), 0.0))
    for index in range(len(layout.CHIPS)):
        ps.part(pose, f"chip_{index + 1}", loc=(0.0, 0.0, -0.08 * dig))
    look = ps.funnel(phase)
    ps.whirl(pose, t, COLUMNS, look["table"], wide=look.get("wide", 1.0) * (1.0 + 0.1 * dig - 0.06 * heave),
             tall=look.get("tall", 1.0) * (1.0 - 0.12 * dig + 0.12 * heave))
    return pose


def shell_at(t: float, phase: int = 1) -> dict:
    tight, burst = ps.track(t, TIGHT_KEYS), ps.track(t, BURST_KEYS)
    pose = ps.drift(0.0, phase, hands=1.0 - max(tight, burst), chips=1.0 - max(tight, burst))
    shake = SHELL_SHAKE * (tight if t >= 0.4 else 0.0)
    jitter = ps.wobble(2, t + 0.05)
    ps.put(pose, "COG", loc=(jitter[0] * shake, -0.09 * tight - 0.1 * burst, 0.0))
    ps.put(pose, "BODY", rot=(11.0 * tight - 8.0 * burst, 0.0, 0.0))
    ps.part(pose, "head", rot=(10.0 * tight - 14.0 * burst, 0.0, 0.0))
    ps.part(pose, "jaw", loc=(0.0, 0.0, -0.045 * burst), rot=(15.0 * burst, 0.0, 0.0))
    ps.spread(pose, TIGHT * tight + BURST * burst)
    if phase == 2:      # the second stance's own spread closes with the shell
        ps.spread(pose, -ps.P2_SPREAD * tight)
    to, rot, curl = _sum(_weigh(TIGHT_HAND, tight), _weigh(BURST_HAND, burst))
    for side, sign in ((".L", 1.0), (".R", -1.0)):
        ps.hand(pose, side, to=to, rot=rot, curl=curl)
        ps.part(pose, "brow" + side, rot=(0.0, sign * 13.0 * burst, 0.0))
    pivot = layout.PARTS["body"][0]
    for index, (x, y, z, _) in enumerate(layout.CHIPS):
        way = (x - pivot[0], y - pivot[1], (z - pivot[2]) * CHIPS_RISE)
        share = CHIPS_IN * tight + CHIPS_OUT * burst
        quiver = ps.wobble(index, t + 0.05)
        ps.part(pose, f"chip_{index + 1}", loc=tuple(v * share + q * shake for v, q in zip(way, quiver)), rot=(0.0, 0.0, 240.0 * burst))
    look = ps.funnel(phase)
    ps.whirl(pose, t, SHELL, ps.BUSY, wide=look.get("wide", 1.0) * (1.0 - 0.24 * tight + 0.3 * burst),
             tall=look.get("tall", 1.0) * (1.0 - 0.06 * tight + 0.08 * burst))
    return pose


CLIPS = {
    "columns": (columns_at, COLUMNS, "Earth's first attack: it digs its claws toward the ground and heaves a row of rock columns out of it",
                {"phases": {"dig": [0, HEAVE_POSE - 1], "heave": [HEAVE_POSE, HEAVE_POSE], "hold": [HEAVE_POSE + 1, 9], "release": [10, 13]}}),
    "shell": (shell_at, SHELL, "Earth's second attack: it pulls its stones tight (hardly vulnerable), then bursts them outward as a ring",
              {"phases": SHELL_PHASES}),
}
