"""The elementals' clips of waking, falling apart, being hit, changing phase and dying (pure Python).

Motions as functions of time (seconds) and phase, sampled at the 100 ms beat by `clips.py`. A clip
that ends in the hover reaches the hover's first pose at its end; `fall_apart` ends on the heap of
`poses.rubble()` exactly, `death` on a wider heap with the core rolled out in front of it.
"""
from __future__ import annotations

import math

from elementals import layout
from elementals import poses as ps

# --- assemble: the heap trembles, the whirl grows out of the ground, then part after part lifts off,
# is carried round the axis and sets itself in its place (from the tail up, head and hands last).
ASSEMBLE = 2.1
TREMBLE, TREMBLE_END = 0.014, 0.3
WHIRL_GROWS = (0.1, 0.7)            # when the funnel starts and stops growing (s)
LIFT_FROM, LIFT_GAP, FLIGHT = 0.3, 0.04, 0.6        # the first lift-off, the gap to the next, a part's flight (s)
SWING = 0.14                        # how far a part swings out on its way (m)
ORDER = ("tail_2", "tail_1", "belly", "loin.L", "loin.R", "back", "flank.R", "flank.L", "chest.L", "chest.R", "core",
         "hump", "collar.L", "collar.R", "shoulder.R", "shoulder.L", "head", "hand.L", "hand.R",
         "chip_6", "chip_1", "chip_7", "chip_2", "chip_8", "chip_3", "chip_5", "chip_4")
INNER_GROWS = (0.8, 1.4)
SETTLE_DIP, SETTLE_LEAD = 0.06, 0.2 # the figure dips this far (m) as the head sets, from this long before (s)
HOVER_FROM = 1.7                    # from here the hover's first pose fades in
# --- falling: the figure slumps, its whirl dies, then part after part drops onto the heap (chips and
# hands first, then from the head down), tumbles and bounces once.
FALL_APART = 1.6
SLUMP = 0.3                         # the body has come to rest over the heap by the first landing
DROP_FROM, DROP_GAP, DROP = 0.2, 0.03, 0.3
TUMBLE, BOUNCE, BOUNCE_TIME = 70.0, 0.05, 0.25
WHIRL_DIES = (0.1, 0.9)
INNER_GOES = (0.3, 0.9)
FALL_ORDER = tuple(reversed(ORDER))
# --- hit: thrown back for a beat, its stones jump apart.
HIT = 0.4
HIT_KEYS = [(0.0, 1.0), (0.1, 0.75, "lin"), (0.2, 0.3, "lin"), (0.3, 0.08, "lin"), (HIT, 0.0, "lin")]
JOLT = 0.05                         # how far the stones jump apart on a blow (m)
# --- death: thrown back, its stones burst apart and hang for a moment while the whirl collapses, then
# everything rains down on a wide heap; the core rolls out in front of it.
DEATH = 1.7
DEATH_HANG = 0.5
DEATH_BURST = 0.13
DEATH_GAP, DEATH_WIDE = 0.02, 1.25
DEATH_WHIRL = (0.2, 0.7)
CORE_LIES = (0.06, -0.66, 0.09, (60, 0, 25))
# --- phase change: it staggers, sags as if it were beaten, then rears up with a roar; the whirl
# widens and the figure settles into its second stance.
PHASE_CHANGE = 1.6
SAG = [(0.0, 0.0), (0.2, 0.25, "out"), (0.5, 1.0, "smooth"), (0.6, 1.0), (0.7, 0.0, "snap")]
ROAR = [(0.6, 0.0), (0.7, 1.0, "snap"), (1.1, 0.95, "lin"), (PHASE_CHANGE, 0.0, "smooth")]
REARED = [(0.6, 0.0), (0.7, 1.0, "snap")]
ROAR_SHAKE = 0.012


def recoil(pose: dict, share: float) -> None:
    """Thrown back: the torso and head snap back, the stones jump apart, the hands and chips fly up."""
    ps.put(pose, "COG", loc=(0.0, 0.0, -0.08 * share))
    ps.put(pose, "BODY", rot=(-15.0 * share, 0.0, 0.0))
    ps.part(pose, "head", rot=(-12.0 * share, 0.0, 0.0))
    ps.part(pose, "jaw", loc=(0.0, 0.0, -0.035 * share), rot=(12.0 * share, 0.0, 0.0))
    ps.spread(pose, JOLT * share)
    for side in (".L", ".R"):
        ps.hand(pose, side, to=(0.12 * share, -0.12 * share, 0.14 * share), rot=(-25.0 * share, 0.0, 18.0 * share), curl=-28.0 * share)
        ps.part(pose, "brow" + side, rot=(0.0, (-12.0 if side == ".L" else 12.0) * share, 0.0))
    for index, (x, y, _, _) in enumerate(layout.CHIPS):
        ps.part(pose, f"chip_{index + 1}", loc=(x * 0.14 * share, y * 0.14 * share + 0.05 * share, 0.03 * share))


def _flight(name: str, share: float) -> tuple[tuple, tuple]:
    """A part on its way from the heap to its place (`share` 0 to 1): carried round the axis
    counter-clockwise, swung out, lifted early; it turns upright as it goes."""
    gx, gy, gz, turn = ps.RUBBLE[name]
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


def assemble_at(t: float, phase: int = 1) -> dict:
    """The heap puts itself together: it trembles, the whirl grows out of the ground and carries the
    parts up one after another, each sets itself in its place, the figure settles into its hover."""
    pose: dict = {}
    shake = TREMBLE * (1.0 - ps.ramp(t, 0.0, TREMBLE_END) * 0.5)
    for index, name in enumerate(ORDER):
        start = LIFT_FROM + LIFT_GAP * index
        if t <= start:
            loc, turn = ps.lying(name)
            jitter = ps.wobble(index, t + 0.05)
            ps.part(pose, name, loc=(loc[0] + jitter[0] * shake, loc[1] + jitter[1] * shake, loc[2]), rot=turn)
        else:
            loc, turn = _flight(name, ps.out_back(ps.ramp(t, start, start + FLIGHT)))
            ps.part(pose, name, loc=loc, rot=turn)
    grown = ps.smooth(ps.ramp(t, *INNER_GROWS))
    ps.part(pose, "inner", loc=tuple(v * (1.0 - grown) for v in ps.buried("inner")), scale=(max(grown, ps.HIDDEN),) * 3)
    done = LIFT_FROM + LIFT_GAP * ORDER.index("head") + FLIGHT
    ps.put(pose, "COG", loc=(0.0, -SETTLE_DIP * math.sin(math.pi * ps.ramp(t, done - SETTLE_LEAD, ASSEMBLE)), 0.0))
    ps.add(pose, ps.drift(0.0), ps.smooth(ps.ramp(t, HOVER_FROM, ASSEMBLE)))
    ps.whirl(pose, t, ASSEMBLE, ps.BUSY, grow=ps.smooth(ps.ramp(t, *WHIRL_GROWS)))
    return pose


def _collapse(pose: dict, t: float, start: float, gap: float, wide: float = 1.0, lies: dict | None = None) -> None:
    """Lets the parts of `pose` drop onto the heap one after another from `start` on (`gap` seconds
    apart): each falls from where the pose has it, tumbles, lands on its spot and bounces once. The
    body comes to rest over the heap by the first landing; the dark inner mass shrinks away."""
    calm = 1.0 - ps.smooth(ps.ramp(t, 0.0, start + SLUMP))
    for bone in ("COG", "BODY"):
        if bone in pose:
            pose[bone] = {key: tuple(v * calm for v in value) for key, value in pose[bone].items()}
    for index, name in enumerate(FALL_ORDER):
        begin = start + gap * index
        share = ps.ramp(t, begin, begin + DROP)
        if share <= 0.0:
            continue
        if lies and name in lies:
            x, y, z, turn = lies[name]
            goal = tuple(a - b for a, b in zip((x, y, z), layout.rest(name)))
        else:
            goal, turn = ps.lying(name, wide)
        bone = layout.rig_name(name)
        now = pose.get(bone, {})
        loc, rot = now.get("loc", (0.0, 0.0, 0.0)), now.get("rot", (0.0, 0.0, 0.0))
        bounce = BOUNCE * math.sin(math.pi * ps.ramp(t, begin + DROP, begin + DROP + BOUNCE_TIME))
        spin = TUMBLE * math.sin(math.pi * share) * (1.0 if index % 2 else -1.0)
        pose[bone] = {
            "loc": (loc[0] + (goal[0] - loc[0]) * share, loc[1] + (goal[1] - loc[1]) * share,
                    loc[2] + (goal[2] - loc[2]) * share * share + bounce),
            "rot": (rot[0] + (turn[0] - rot[0]) * share + spin, rot[1] + (turn[1] - rot[1]) * share,
                    rot[2] + (turn[2] - rot[2]) * share + spin * 0.5),
        }
        for finger in layout.FINGERS if name.startswith("hand") else ():
            limp = layout.rig_name(finger + name[-2:])
            if limp in pose:   # the claws go limp as the hand drops
                pose[limp] = {"rot": tuple(v * (1.0 - share) for v in pose[limp].get("rot", (0.0, 0.0, 0.0)))}
    gone = ps.smooth(ps.ramp(t, start + INNER_GOES[0] - DROP_FROM, start + INNER_GOES[1] - DROP_FROM))
    ps.part(pose, "inner", loc=tuple(v * gone for v in ps.buried("inner")), scale=(max(1.0 - gone, ps.HIDDEN),) * 3)
    # what is set on a part lies with it; jaw and brows close
    for name in ("jaw", "brow.L", "brow.R"):
        bone = layout.rig_name(name)
        if bone in pose:
            still = 1.0 - ps.ramp(t, start, start + SLUMP)
            pose[bone] = {key: tuple(v * still for v in value) for key, value in pose[bone].items()}


def fall_apart_at(t: float, phase: int = 1) -> dict:
    """It gives up its shape: the whirl dies down and the stones drop onto the heap it rests as."""
    pose = ps.drift(0.0, phase)
    shake = TREMBLE * (1.0 - ps.ramp(t, 0.0, DROP_FROM))
    ps.put(pose, "COG", loc=(ps.wobble(3, t + 0.05)[0] * shake, 0.0, 0.0))
    _collapse(pose, t, DROP_FROM, DROP_GAP)
    look = ps.funnel(phase)
    fade = ps.smooth(ps.ramp(t, *WHIRL_DIES))
    ps.whirl(pose, t, FALL_APART, look["table"], grow=1.0 - fade, wide=1.0 + (look.get("wide", 1.0) - 1.0) * (1.0 - fade),
             tall=1.0 + (look.get("tall", 1.0) - 1.0) * (1.0 - fade))
    return pose


def hit_at(t: float, phase: int = 1) -> dict:
    """A blow lands on it: thrown back at once, then it gathers itself over three poses."""
    pose = ps.drift(0.0, phase)
    share = ps.track(t, HIT_KEYS)
    recoil(pose, share)
    ps.whirl(pose, t, HIT, lean=(0.0, -0.07 * share), **ps.funnel(phase))
    return pose


def death_at(t: float, phase: int = 2) -> dict:
    """The last blow: thrown back, its stones burst apart and hang while the whirl collapses under them,
    then they rain down on a wide heap and the core rolls out in front of it."""
    pose = ps.drift(0.0, phase)
    burst = ps.track(t, [(0.0, 0.6), (0.1, 1.0, "lin"), (DEATH_HANG, 1.0)])
    recoil(pose, burst)
    ps.spread(pose, DEATH_BURST * ps.track(t, [(0.0, 0.2), (0.1, 0.8, "lin"), (0.2, 1.0, "out"), (DEATH_HANG, 1.1, "lin")]))
    shake = TREMBLE * (1.0 - ps.ramp(t, 0.0, DEATH_HANG))
    for index, name in enumerate(ps.stones()):
        jitter = ps.wobble(index, t + 0.05)
        ps.part(pose, name, loc=(jitter[0] * shake, jitter[1] * shake, jitter[2] * shake))
    _collapse(pose, t, DEATH_HANG, DEATH_GAP, DEATH_WIDE, {"core": CORE_LIES})
    look = ps.funnel(phase)
    fade = ps.smooth(ps.ramp(t, *DEATH_WHIRL))
    ps.whirl(pose, t, DEATH, look["table"], grow=1.0 - fade, wide=look.get("wide", 1.0) * (1.0 + 0.3 * math.sin(math.pi * fade)),
             tall=look.get("tall", 1.0) * (1.0 - 0.5 * fade))
    return pose


def dead() -> dict:
    """The heap a slain elemental leaves: scattered wide, its core in front of it."""
    return death_at(DEATH)


def phase_change_at(t: float, phase: int = 1) -> dict:
    """Below half health: it staggers and sags as if beaten, then rears up with a roar; its whirl
    widens and quickens and it settles into its second stance."""
    reared = ps.track(t, REARED)
    pose = ps.blend(ps.drift(0.0, 1), ps.drift(0.0, 2), reared)
    recoil(pose, ps.track(t, [(0.0, 0.8), (0.1, 0.5, "lin"), (0.2, 0.0, "lin")]))
    sag, roar = ps.track(t, SAG), ps.track(t, ROAR)
    ps.put(pose, "COG", loc=(0.0, -0.15 * sag - 0.04 * roar, 0.03 * sag - 0.04 * roar))
    ps.put(pose, "BODY", rot=(16.0 * sag - 8.0 * roar, 0.0, 0.0))
    ps.part(pose, "head", rot=(16.0 * sag - 16.0 * roar, 0.0, 0.0))
    ps.part(pose, "jaw", loc=(0.0, 0.0, -0.04 * roar), rot=(14.0 * roar, 0.0, 0.0))
    ps.spread(pose, 0.04 * sag + 0.07 * roar)
    shake = ROAR_SHAKE * roar
    for side, sign in ((".L", 1.0), (".R", -1.0)):
        jitter = ps.wobble(7 if sign > 0 else 11, t)
        ps.hand(pose, side, to=(-0.06 * sag + 0.22 * roar + jitter[0] * shake, 0.1 * sag - 0.08 * roar, -0.24 * sag + 0.18 * roar + jitter[2] * shake),
                rot=(20.0 * sag - 45.0 * roar, 0.0, 25.0 * roar), curl=25.0 * sag - 30.0 * roar)
        ps.part(pose, "brow" + side, rot=(0.0, sign * 14.0 * roar, 0.0))
    for index, (x, y, _, _) in enumerate(layout.CHIPS):
        ps.part(pose, f"chip_{index + 1}", loc=(x * (0.12 * roar - 0.1 * sag), y * (0.2 * roar - 0.1 * sag), -0.12 * sag - 0.05 * roar))
    for index, name in enumerate(ps.stones()):
        jitter = ps.wobble(index, t)
        ps.part(pose, name, loc=tuple(v * shake for v in jitter))
    wide = 1.0 - 0.22 * sag + (ps.P2_WIDE - 1.0) * reared + 0.25 * roar
    tall = 1.0 - 0.15 * sag + (ps.P2_TALL - 1.0) * reared + 0.1 * roar
    ps.whirl(pose, t, PHASE_CHANGE, ps.BUSY, wide=wide, tall=tall)
    return pose
