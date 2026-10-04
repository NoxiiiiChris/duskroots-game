"""Gaiathyr combat clips as functions of time (seconds): resonance awakening, the two-fist ground slam, the
fist combo, basalt pillars, the boulder throw, the crystal volley, the roar with its quake and the chest drum.
Event times come from timeline.py (Timeline.at); effects are the objects of fx_layout.py in the direction
root's space (+X his left, -Y the facing, +Z up).

He fights out of the knuckle stance and rears up on his hind legs for the big blows. A reared trunk carries
the arms with it, so an arm swung free is given by its angle in the world (0 = hanging straight down, 90 =
pointing ahead, 180 = straight up): swung() takes the trunk's pitch off again.
"""
from __future__ import annotations

import math

import fx_layout as fxl
import timeline
from creature_gait import BEAT
from clip_motion import GRAVITY, VISIBLE, burst, envelope as env, fx_pose, merge, puffs, ring, shown, step, swirl
from fx_layout import GROUND, shock
from poses import FISTS, REST_SPOT, SIDES, STEP_LIFT, body, feet, fists, held, shoulders, swung, trunk


def _mark(name: str, t: float, t0: float, at: tuple, size: float, until: float) -> dict:
    """A crack star torn open at t0: it snaps to `size`, stays and closes shortly before `until`."""
    grown = env(t, [(t0, 0.0), (t0 + 0.1, size), (until - 0.4, size), (until, 0.0)]) if t >= t0 else 0.0
    return shown(name, grown, loc=(at[0], at[1], GROUND))


# ---------------------------------------------------------------- RESONANCE_AWAKEN
PULSE_AT = (0.0, 0.1, 1.9)        # the bared chest core, where the pulse leaves him (m master)
PULSE_SPAN = (0.8, 3.6)           # the ring's radius as it leaves and as it dies (it is 1 m at rest)
PEBBLES = dict(radius=(1.4, 1.9), height=(0.1, 1.5), turns=0.22)


def awaken_at(t: float) -> dict:
    """The dormant slump stirs, he rears up and spreads the arms, baring the chest core; the force pulses
    outward as an amber ring while pebbles rise round him; then he comes down into a raised, alert stance."""
    clip = timeline.CLIPS["resonance_awaken"]
    stir, rear, hold, pulse, down, land, alert = (clip.at(m) for m in ("stir", "rear", "open_hold", "pulse",
                                                                         "come_down", "fists_land", "alert"))
    pitch = env(t, [(0.0, 14), (stir, 10), (rear, 2), (hold, -44), (pulse, -48), (down, -30), (land, 2), (alert, 6),
                    (clip.seconds, 0)])
    free = env(t, [(rear, 0.0), (rear + 0.3, 1.0), (land - 0.4, 1.0), (land, 0.0)])     # the fists off the ground
    wide = env(t, [(rear, 0), (hold, 58), (pulse, 70), (down, 44), (land, 0)])
    hang = env(t, [(rear, 14), (hold, 30), (pulse, 20), (land, 14)])
    bent = env(t, [(rear, 0), (hold, 34), (pulse, 18), (land, 0)])
    grown = env(t, [(pulse, 0.0), (pulse + 0.1, PULSE_SPAN[0]), (land, PULSE_SPAN[1]), (land + 0.2, 0.0)])
    limbs = {}
    if free:
        limbs = merge(*(swung(side, pitch, hang, raise_=wide, elbow=bent, pin=1.0 - free) for side in SIDES))
    return merge(
        trunk(pitch, rise=env(t, [(0.0, -0.18), (stir, -0.14), (rear, -0.06), (hold, -0.1), (land, -0.06),
                                   (alert, -0.14), (clip.seconds, 0.03)]),
               head=(env(t, [(0.0, 26), (stir, 16), (rear, 2), (hold, -14), (pulse, -6), (land, 8),
                             (clip.seconds, -7)]),
                     env(t, [(stir, 0), (stir + 0.4, 7), (rear, 0)]), 0),
               jaw=env(t, [(hold, 0), (pulse, 16), (down, 8), (clip.seconds, 2)])),
        shoulders(shrug=env(t, [(rear, 0), (hold, 12), (land, 0)])), fists(), feet(), limbs,
        fx_pose(**shown(fxl.PULSE, grown, loc=PULSE_AT),
                **swirl(fxl.DEBRIS_NAMES[4:], t, hold - 0.1, 1.9, **PEBBLES),
                **puffs(fxl.DUST_NAMES[:2], t, land, (0.0, -0.6, GROUND), 0.8, 0.9, rise=0.2)),
    )


# ---------------------------------------------------------------- ATTACK_PRIMORDIAL: the two-fist slam
SLAM_LAND = {"L": (0.36, 0.5, 0.0), "R": (-0.36, 0.45, 0.0)}   # where the fists come down (inward, ahead of rest)
SLAM_AT = (0.0, -1.1, GROUND)     # between them: the shockwave's centre
SLAM_WAVE = 3.4                   # its radius (m master: about 7.5 m in the game)
SLAM_BURST = dict(speed=1.9, lift=2.9, life=1.2)


def attack_at(t: float) -> dict:
    """Both fists swing up over the head, the hold at the top is the telegraph, then they crash into the
    ground in front of him; a tectonic shockwave runs out, slabs stand up, chunks and dust fly."""
    clip = timeline.CLIPS["attack_primordial"]
    rear, hold, fall, impact, recover, settle = (clip.at(m) for m in ("rear", "telegraph_hold", "fall", "impact",
                                                                       "recover", "settle"))
    pitch = env(t, [(0.0, 0), (rear, 7), (hold, -50), (fall, -55), (impact - 0.1, -8), (impact, 26), (recover, 20),
                    (settle, 5), (clip.seconds, 0)])
    limbs = {}
    if rear - 0.1 < t < impact:
        free = env(t, [(rear - 0.1, 0.0), (rear + 0.2, 1.0)])
        up = env(t, [(rear - 0.1, 16), (hold, 176), (fall, 186), (impact - 0.1, 70), (impact, 22)])
        limbs = merge(*(swung(side, pitch, up, raise_=env(t, [(rear, 0), (hold, -4), (fall, -7)]),
                             elbow=env(t, [(rear, 0), (hold, 22), (fall, 30), (impact, 4)]),
                             fist=(env(t, [(hold, 0), (fall, -20), (impact, 0)]), 0, 0), pin=1.0 - free)
                        for side in SIDES))
    spots = {"l": REST_SPOT, "r": REST_SPOT}
    if t >= impact:   # the fists lie where they struck, then step back to their rest spots one after the other
        spots = {"l": step(t, (recover, recover + 0.4), SLAM_LAND["L"], REST_SPOT, STEP_LIFT),
                 "r": step(t, (recover + 0.25, settle + 0.15), SLAM_LAND["R"], REST_SPOT, STEP_LIFT)}
    return merge(
        trunk(pitch, rise=env(t, [(0.0, 0.0), (rear, -0.12), (hold, -0.04), (fall, -0.02), (impact, -0.3),
                                   (recover, -0.2), (settle, -0.05), (clip.seconds, 0.0)]),
               ahead=env(t, [(0.0, 0.0), (hold, -0.05), (impact, 0.18), (recover, 0.1), (clip.seconds, 0.0)]),
               head=(env(t, [(0.0, 0), (hold, -16), (fall, -18), (impact, 16), (recover, 8), (clip.seconds, 0)]), 0, 0),
               jaw=env(t, [(rear, 0), (hold, 6), (fall, 16), (impact, 4), (clip.seconds, 0)])),
        shoulders(shrug=env(t, [(rear, 0), (hold, 14), (impact, 0)])), fists(**spots), feet(), limbs,
        fx_pose(**shock(t, impact, SLAM_WAVE, 1.0, SLAM_AT),
                **burst(fxl.DEBRIS_NAMES, t, impact, (SLAM_AT[0], SLAM_AT[1], 0.1), **SLAM_BURST),
                **puffs(fxl.DUST_NAMES, t, impact, SLAM_AT, 0.9, 1.3, drift=0.9)),
    )


# ---------------------------------------------------------------- FIST_COMBO
COMBO_LAND = {"R": (-0.2, 0.55, 0.0), "L": (0.2, 0.5, 0.0)}     # the single blows (inward, ahead of rest)
COMBO_BOTH = {"L": (0.34, 0.5, 0.0), "R": (-0.34, 0.5, 0.0)}    # the last blow with both fists
COMBO_WIND = 150.0                # deg a winding fist is raised to
COMBO_STEP = 0.25                 # s a fist takes to step back onto its rest spot at the end
COMBO_MARKS = ((-0.59, -1.18), (0.55, -1.07), (0.0, -1.14))     # where the three blows strike (x, y)
COMBO_BURST = dict(speed=1.2, lift=2.0, life=0.8, spread=160)


def _blow(t: float, side: str, pitch: float, lift: float, top: float, hit: float, start: tuple, land: tuple) -> dict:
    """One arm leaves the ground at `lift` from the spot `start`, is wound up by `top` and comes down at `hit`
    onto `land`."""
    if not lift < t < hit:
        return {}
    free = env(t, [(lift, 0.0), (lift + 0.15, 1.0), (hit - 0.05, 1.0), (hit, 0.0)])
    return swung(side, pitch, env(t, [(lift, 12), (top, COMBO_WIND), (hit - 0.08, COMBO_WIND), (hit, 24)]),
                raise_=env(t, [(lift, 0), (top, 14), (hit, 0)]), elbow=env(t, [(lift, 0), (top, 40), (hit, 6)]),
                pin=1.0 - free, at=land if t > top else start)


def combo_at(t: float) -> dict:
    """Three hammer blows: the right fist winds up and smashes down, the left answers, then he half rears and
    brings both down together; each tears a crack star into the ground."""
    clip = timeline.CLIPS["fist_combo"]
    hit_r, wind_l, hit_l, rear, hit_b, settle = (clip.at(m) for m in ("hit_R", "wind_L", "hit_L", "rear", "hit_both",
                                                                       "settle"))
    pitch = env(t, [(0.0, 0), (0.45, -8), (hit_r, 13), (wind_l + 0.3, -6), (hit_l, 13), (rear + 0.45, -36),
                    (hit_b - 0.1, -30), (hit_b, 22), (settle, 14), (clip.seconds, 0)])
    turn = env(t, [(0.0, 0), (0.45, -15), (hit_r, 10), (wind_l + 0.3, 15), (hit_l, -10), (rear + 0.3, 0)])
    limbs = merge(_blow(t, "R", pitch, 0.05, 0.5, hit_r, REST_SPOT, COMBO_LAND["R"]),
                  _blow(t, "L", pitch, wind_l, wind_l + 0.35, hit_l, REST_SPOT, COMBO_LAND["L"]),
                  _blow(t, "R", pitch, rear, rear + 0.45, hit_b, COMBO_LAND["R"], COMBO_BOTH["R"]),
                  _blow(t, "L", pitch, rear, rear + 0.45, hit_b, COMBO_LAND["L"], COMBO_BOTH["L"]))
    spot_r = COMBO_LAND["R"] if hit_r <= t < hit_b else REST_SPOT
    spot_l = COMBO_LAND["L"] if hit_l <= t < hit_b else REST_SPOT
    if t >= hit_b:    # both lie where they struck, then step back to their rest spots; the right ends the clip
        last = clip.seconds - BEAT
        spot_l = step(t, (last - 2 * COMBO_STEP, last - COMBO_STEP), COMBO_BOTH["L"], REST_SPOT, STEP_LIFT)
        spot_r = step(t, (last - COMBO_STEP, last), COMBO_BOTH["R"], REST_SPOT, STEP_LIFT)
    hits = ((hit_r, COMBO_MARKS[0], 1.0, fxl.DEBRIS_NAMES[4:7], fxl.DUST_NAMES[:2]),
            (hit_l, COMBO_MARKS[1], 1.0, fxl.DEBRIS_NAMES[7:10], fxl.DUST_NAMES[2:4]),
            (hit_b, COMBO_MARKS[2], 1.5, fxl.DEBRIS_NAMES[10:], fxl.DUST_NAMES[4:6]))
    effects = {}
    for (when, at, size, chunks, dust), name in zip(hits, fxl.CRACK_NAMES):
        effects.update(_mark(name, t, when, at, size, clip.seconds))
        effects.update(burst(chunks, t, when, (at[0], at[1], 0.1), **COMBO_BURST))
        effects.update(puffs(dust, t, when, (at[0], at[1], GROUND), 0.35 * size, 0.8))
    return merge(
        trunk(pitch, spine=(0, turn, 0),
               rise=env(t, [(0.0, 0.0), (hit_r, -0.16), (wind_l + 0.3, -0.08), (hit_l, -0.16), (rear + 0.45, -0.08),
                            (hit_b, -0.26), (settle, -0.16), (clip.seconds, 0.0)]),
               ahead=env(t, [(0.0, 0.0), (hit_r, 0.1), (hit_b, 0.14), (clip.seconds, 0.0)]),
               head=(env(t, [(0.0, 0), (hit_r, 10), (rear + 0.45, -10), (hit_b, 14), (clip.seconds, 0)]),
                     -0.5 * turn, 0),
               jaw=env(t, [(rear, 2), (rear + 0.45, 12), (hit_b, 4), (clip.seconds, 0)])),
        shoulders(), fists(l=spot_l, r=spot_r), feet(), limbs,
        fx_pose(**effects),
    )


# ---------------------------------------------------------------- BASALT_PILLARS
RAM_LAND = (-0.34, 0.6, -0.14)    # the right fist rammed into the ground (inward, ahead, below the surface)
RAM_AT = (-0.45, -1.23)           # where it strikes (x, y)
RAM_LIFT, RAM_TOP = 0.1, 0.6      # s the fist leaves the ground and is raised highest
PILLAR_LINE = (-1.7, -2.4, -3.1, -3.8, -4.45)  # the columns' places in front of him (y, m master)
PILLAR_ZIGZAG = 0.3               # they alternate this far to either side of the line
PILLAR_TURN = 37.0                # each is turned this much further (deg), so no two look alike
PILLAR_TILT = (5.0, 7.0)          # and tipped a little forward or back and to its side (deg)
PILLAR_RISE = 0.25                # s a column takes to break out
PILLAR_AFTER = (0.0, 0.15, 0.4, 0.55, 0.8)     # each column's delay after the first breaks out
PILLAR_SINK = 0.5                 # s a column takes to sink back
PILLAR_BURST = dict(speed=0.9, lift=2.1, life=0.8, spread=200, heading=0)


def _pillar(i: int, t: float, first: float, sink: float) -> dict:
    t0 = first + PILLAR_AFTER[i]
    t1 = sink + 0.08 * i
    up = env(t, [(t0, 0.0), (t0 + PILLAR_RISE * 0.5, 0.7), (t0 + PILLAR_RISE, 1.0), (t1, 1.0),
                 (t1 + PILLAR_SINK, 0.0)])
    if up <= VISIBLE:
        return {}
    side = 1 if i % 2 else -1
    return {fxl.PILLAR_NAMES[i]: {"loc": (PILLAR_ZIGZAG * side, PILLAR_LINE[i], -fxl.PILLAR_HEIGHT[i] * (1.0 - up)),
                                  "rot": (PILLAR_TILT[0] * (i % 3 - 1), PILLAR_TILT[1] * side, PILLAR_TURN * i)}}


def pillars_at(t: float) -> dict:
    """He raises the right fist high and rams it into the ground; a line of basalt columns breaks out in front
    of him one after another, holds and sinks back while he pulls the fist free."""
    clip = timeline.CLIPS["basalt_pillars"]
    ram, first, hold, sink, settle = (clip.at(m) for m in ("ram", "pillars_1_2", "hold", "pillars_sink", "settle"))
    lift, top = RAM_LIFT, RAM_TOP
    pitch = env(t, [(0.0, 0), (top, -22), (ram - 0.1, -24), (ram, 24), (hold, 20), (sink, 12), (settle, 3),
                    (clip.seconds, 0)])
    limbs = {}
    if lift < t < ram:
        free = env(t, [(lift, 0.0), (lift + 0.2, 1.0), (ram - 0.05, 1.0), (ram, 0.0)])
        limbs = swung("R", pitch, env(t, [(lift, 12), (top, 164), (ram - 0.1, 172), (ram, 26)]),
                     raise_=env(t, [(lift, 0), (top, 12), (ram, 0)]), elbow=env(t, [(lift, 0), (top, 34), (ram, 4)]),
                     pin=1.0 - free, at=RAM_LAND if t > top else REST_SPOT)
    spot = RAM_LAND if t >= ram else REST_SPOT
    if t >= sink - 0.3:
        spot = step(t, (sink - 0.3, sink + 0.2), RAM_LAND, REST_SPOT, STEP_LIFT + 0.1)
    effects = {}
    for i in range(len(fxl.PILLAR_NAMES)):
        effects.update(_pillar(i, t, first, sink))
        at = (PILLAR_ZIGZAG * (1 if i % 2 else -1), PILLAR_LINE[i])
        effects.update(burst(fxl.DEBRIS_NAMES[2 * i:2 * i + 2], t, first + PILLAR_AFTER[i], (at[0], at[1], 0.1),
                             **PILLAR_BURST))
        effects.update(puffs(fxl.DUST_NAMES[i:i + 1], t, first + PILLAR_AFTER[i], (at[0], at[1], GROUND), 0.45, 0.9))
    return merge(
        trunk(pitch, spine=(0, env(t, [(0.0, 0), (top, -13), (ram, 9), (hold, 6), (settle, 0)]), 0),
               rise=env(t, [(0.0, 0.0), (top, -0.04), (ram, -0.28), (sink, -0.22), (settle, -0.04),
                            (clip.seconds, 0.0)]),
               ahead=env(t, [(0.0, 0.0), (ram, 0.14), (sink, 0.1), (clip.seconds, 0.0)]),
               head=(env(t, [(0.0, 0), (top, -10), (ram, 12), (hold, -4), (clip.seconds, 0)]), 0, 0),
               jaw=env(t, [(top, 0), (ram, 12), (hold, 4), (clip.seconds, 0)])),
        shoulders(shrug_r=env(t, [(lift, 0), (top, 12), (ram, 0)])), fists(r=spot), feet(), limbs,
        fx_pose(**effects, **_mark(fxl.CRACK_NAMES[0], t, ram, RAM_AT, 1.1, sink + 0.6),
                **puffs(fxl.DUST_NAMES[5:7], t, ram, (*RAM_AT, GROUND), 0.4, 0.8)),
    )


# ---------------------------------------------------------------- BOULDER_THROW
TEAR_AT = (0.0, -1.15)            # where the boulder sits in the ground
GRIP = 0.6                        # each fist holds it this far from its middle
GRIP_DROP = 0.1                   # and this far below it
GRIP_GROUND = 0.26                # the fists' height as they dig in beside it
BOULDER_BURIED = 0.5              # the boulder's centre lies this deep before he tears it out
# where the carried boulder is at each of the clip's marks; the last is where it leaves his fists
BOULDER_WAY = (("tear_out", (*TEAR_AT, -BOULDER_BURIED)), ("heave_up", (0.0, -1.0, 0.8)),
               ("aim_hold", (0.0, -0.4, 3.0)), ("throw", (0.0, -0.22, 3.1)), ("release", (0.0, -1.0, 2.85)))
# where the boulder comes down (about 8 m ahead in the game): its burst and dust stay inside the FX canvas,
# which reaches the profile's ortho_scale x fx_canvas_scale / 2 to either side of him
BOULDER_LAND = (0.0, -3.5, 0.25)
BOULDER_SPIN = 200.0              # deg/s it tumbles in flight
SHATTER = dict(speed=1.6, lift=2.2, life=0.6, spread=220, heading=0)
TEAR_BURST = dict(speed=1.0, lift=1.9, life=0.8)


def _carried(clip: timeline.Timeline, t: float) -> tuple:
    """The boulder while he holds it."""
    return tuple(env(t, [(clip.at(mark), at[axis]) for mark, at in BOULDER_WAY]) for axis in range(3))


def _thrown(t: float, release: float, lands: float) -> tuple:
    """The boulder in flight: ballistic from where it leaves his fists to where it lands."""
    start, span, dt = BOULDER_WAY[-1][1], lands - release, t - release
    rise = (BOULDER_LAND[2] - start[2] + 0.5 * GRAVITY * span * span) / span
    return (start[0], start[1] + (BOULDER_LAND[1] - start[1]) * dt / span,
            start[2] + rise * dt - 0.5 * GRAVITY * dt * dt)


def boulder_at(t: float) -> dict:
    """Both fists dig into the ground and tear a boulder out, he heaves it overhead, aims and hurls it; it
    bursts where it lands."""
    clip = timeline.CLIPS["boulder_throw"]
    tear, heave, aim, throw, release, lands, settle = (clip.at(m) for m in (
        "tear_out", "heave_up", "aim_hold", "throw", "release", "boulder_lands", "settle"))
    pitch = env(t, [(0.0, 0), (tear - 0.1, 22), (tear, 26), (heave, -4), (aim, -44), (throw, -52), (release, -10),
                    (release + 0.2, 14), (settle, 6), (clip.seconds, 0)])
    grab = {"l": held(FISTS[0], (GRIP, TEAR_AT[1], GRIP_GROUND)), "r": held(FISTS[1], (-GRIP, TEAR_AT[1], GRIP_GROUND))}
    if t < tear:      # the fists step to the boulder and dig in beside it
        spots = {"l": step(t, (0.1, 0.4), REST_SPOT, grab["l"][:3], STEP_LIFT),
                 "r": step(t, (0.25, 0.55), REST_SPOT, grab["r"][:3], STEP_LIFT)}
    elif t < release:  # they carry it
        at = _carried(clip, t)
        tip = env(t, [(tear, 0), (aim, -70), (release, -40)])
        grip = max(at[2] - GRIP_DROP, GRIP_GROUND)    # the fists stay on the ground while it breaks out
        spots = {"l": held(FISTS[0], (at[0] + GRIP, at[1], grip), -25, tip),
                 "r": held(FISTS[1], (at[0] - GRIP, at[1], grip), 25, tip)}
    else:             # they follow through and come down on their rest spots
        end = _carried(clip, release)
        spots = {"l": step(t, (release, lands), held(FISTS[0], (end[0] + GRIP, end[1], end[2] - GRIP_DROP))[:3],
                           REST_SPOT, 0.0),
                 "r": step(t, (release, lands + 0.1), held(FISTS[1], (end[0] - GRIP, end[1], end[2] - GRIP_DROP))[:3],
                           REST_SPOT, 0.0)}
    effects = {}
    if tear <= t < release:
        effects[fxl.BOULDER] = {"loc": _carried(clip, t), "rot": (0, 0, 20)}
    elif release <= t < lands:
        spin = BOULDER_SPIN * (t - release)
        effects[fxl.BOULDER] = {"loc": _thrown(t, release, lands), "rot": (spin, 0.4 * spin, 20)}
    return merge(
        trunk(pitch, rise=env(t, [(0.0, 0.0), (tear, -0.3), (heave, -0.2), (aim, -0.08), (release, -0.14),
                                   (settle, -0.06), (clip.seconds, 0.0)]),
               ahead=env(t, [(0.0, 0.0), (tear, 0.15), (aim, -0.06), (release, 0.14), (clip.seconds, 0.0)]),
               head=(env(t, [(0.0, 0), (tear, 16), (aim, -16), (release, 6), (clip.seconds, 0)]), 0, 0),
               jaw=env(t, [(heave, 2), (aim, 8), (throw, 18), (release + 0.2, 6), (clip.seconds, 0)])),
        shoulders(shrug=env(t, [(heave, 0), (aim, 14), (release, 0)])), fists(**spots), feet(),
        fx_pose(**effects, **_mark(fxl.CRACK_NAMES[0], t, tear, TEAR_AT, 1.2, clip.seconds),
                **burst(fxl.DEBRIS_NAMES[8:], t, tear + 0.1, (TEAR_AT[0], TEAR_AT[1], 0.1), **TEAR_BURST),
                **puffs(fxl.DUST_NAMES[:2], t, tear, (*TEAR_AT, GROUND), 0.5, 0.9),
                **burst(fxl.DEBRIS_NAMES[:8], t, lands, BOULDER_LAND, **SHATTER),
                **puffs(fxl.DUST_NAMES[2:6], t, lands, (BOULDER_LAND[0], BOULDER_LAND[1], GROUND), 0.5, 0.6)),
    )


# ---------------------------------------------------------------- CRYSTAL_VOLLEY
CREST = (0.0, -0.1, 2.5)          # the crystal crest when he arches his back, where the shards leave it
VOLLEY_FAN = 70.0                 # deg the shards fan out over
VOLLEY_NEAR, VOLLEY_STEP = 2.2, 0.19   # the nearest shard's landing distance and each further one's extra (m)
VOLLEY_FLIGHT = (0.62, 0.8)       # s the first and the last shard fly
BRACE_OUT = 0.16                  # the fists are set this much wider to brace
SHARD_STUCK = 0.9                 # share of a stuck shard's length that stands out of the ground


def _shards(t: float, fire: float, fade: float, gone: float) -> dict:
    """The volley: each shard flies a ballistic arc from the crest, point first, to its place in the fan and
    stays stuck there until all of them shrink away."""
    out = {}
    n = len(fxl.SHARD_NAMES)
    small = env(t, [(fade, 1.0), (gone, 0.0)])
    for i, name in enumerate(fxl.SHARD_NAMES):
        k = (i * 5) % n                             # neighbours in the fan land at different distances
        a = math.radians(-VOLLEY_FAN / 2 + VOLLEY_FAN * (i + 0.5) / n)
        span = VOLLEY_FLIGHT[0] + (VOLLEY_FLIGHT[1] - VOLLEY_FLIGHT[0]) * k / (n - 1)
        reach = VOLLEY_NEAR + VOLLEY_STEP * k
        dt = min(max(t - fire, 0.0), span)
        if t < fire or small <= VISIBLE:
            continue
        speed = reach / span
        rise = (0.5 * GRAVITY * span * span - CREST[2]) / span
        z = CREST[2] + rise * dt - 0.5 * GRAVITY * dt * dt
        vz = rise - GRAVITY * dt
        tilt = math.degrees(math.atan2(speed, vz))  # the shard's +Z (its point) along its way
        length = fxl.SHARD_LENGTH if dt >= span else 0.0
        out[name] = {"loc": (CREST[0] + math.sin(a) * speed * dt, CREST[1] - math.cos(a) * speed * dt,
                             max(z, 0.0) + length * SHARD_STUCK * abs(math.cos(math.radians(tilt)))),
                     "rot": (tilt, 0, math.degrees(a)), "scale": small}
    return out


def volley_at(t: float) -> dict:
    """He sets the fists wide, lowers the head and arches the back so the crest points ahead; it fires a fan
    of amber shards that rain down in front of him and stick in the ground."""
    clip = timeline.CLIPS["crystal_volley"]
    charge, fire, fly, lands, fade, settle = (clip.at(m) for m in ("charge_hold", "fire", "shards_fly", "shards_land",
                                                                    "shards_fade", "settle"))
    kick = ring(t, fire, 1.0, 2.2, 3.0)
    wide_l = step(t, (0.1, 0.35), REST_SPOT, (-BRACE_OUT, 0.05, 0.0), STEP_LIFT)
    wide_r = step(t, (0.25, 0.5), REST_SPOT, (BRACE_OUT, 0.05, 0.0), STEP_LIFT)
    if t >= settle - 0.3:
        wide_l = step(t, (settle - 0.3, settle - 0.05), (-BRACE_OUT, 0.05, 0.0), REST_SPOT, STEP_LIFT)
        wide_r = step(t, (settle - 0.1, settle + 0.15), (BRACE_OUT, 0.05, 0.0), REST_SPOT, STEP_LIFT)
    return merge(
        body(rise=env(t, [(0.0, 0.0), (charge, -0.16), (fire, -0.2), (fly, -0.27), (lands, -0.1), (clip.seconds, 0.0)]),
             ahead=env(t, [(0.0, 0.0), (fire, 0.06), (fly, -0.05), (clip.seconds, 0.0)]),
             pelvis=(env(t, [(0.0, 0), (charge, 7), (fire, 9), (clip.seconds, 0)]) - 3 * kick, 0, 0),
             spine=(env(t, [(0.0, 0), (charge, 12), (fire, 15), (clip.seconds, 0)]) - 5 * kick, 0, 0),
             head=(env(t, [(0.0, 0), (charge, 26), (fire, 30), (fly + 0.2, 8), (clip.seconds, 0)]), 0, 0),
             jaw=env(t, [(charge, 0), (fire, 10), (clip.seconds, 0)])),
        shoulders(shrug=env(t, [(0.0, 0), (charge, 10), (fly, 16), (clip.seconds, 0)])),
        fists(l=wide_l, r=wide_r), feet(),
        fx_pose(**_shards(t, fire, fade, settle)),
    )


# ---------------------------------------------------------------- ROAR
ROAR_SHAKE = (2.4, 6.0)           # deg and Hz of the roaring shudder
ROAR_WAVE = 3.0                   # the quake's crack ring (m master)
ROAR_AT = (0.0, -0.1, GROUND)
HOP_RING = (1.5, 2.6)             # the hopping stones lie between these radii
HOP_HEIGHT = 0.28
HOP_RATE = 3.2                    # hops per second
HOP_REST = 0.06                   # a lying stone's centre above the ground
HOP_CALM = 0.5                    # s over which the hopping dies down at the end


def _hops(t: float, t0: float, t1: float) -> dict:
    """Stones round him hop on the quaking ground between t0 and t1."""
    if not t0 <= t <= t1:
        return {}
    out = {}
    names = fxl.DEBRIS_NAMES[4:]
    calm = min(1.0, (t1 - t) / HOP_CALM)
    for i, name in enumerate(names):
        a = 2.0 * math.pi * (i + 0.3 * (i % 3)) / len(names)
        r = HOP_RING[0] + (HOP_RING[1] - HOP_RING[0]) * ((i * 3) % len(names)) / (len(names) - 1)
        hop = abs(math.sin(math.pi * (HOP_RATE * (t - t0) + 0.37 * i)))
        out[name] = {"loc": (ROAR_AT[0] + r * math.cos(a), ROAR_AT[1] + r * math.sin(a),
                             HOP_REST + HOP_HEIGHT * hop * calm),
                     "rot": (70 * hop, 40 * i, 25 * i)}
    return out


def roar_at(t: float) -> dict:
    """He draws back and fills himself, then throws the head forward and roars with the jaw wide; the ground
    quakes: crack rings run outward, stones hop, dust rises."""
    clip = timeline.CLIPS["roar"]
    roar, quake, ebb, settle = (clip.at(m) for m in ("roar", "quake", "ebb", "settle"))
    loud = env(t, [(roar - 0.1, 0.0), (roar, 1.0), (ebb, 1.0), (settle, 0.0)])
    shake = ROAR_SHAKE[0] * loud * math.sin(2 * math.pi * ROAR_SHAKE[1] * (t - roar))
    return merge(
        body(rise=env(t, [(0.0, 0.0), (0.5, -0.1), (roar - 0.1, -0.14), (roar, -0.04), (ebb, -0.06),
                          (clip.seconds, 0.0)]),
             ahead=env(t, [(0.0, 0.0), (roar - 0.1, -0.12), (roar, 0.14), (ebb, 0.1), (clip.seconds, 0.0)]),
             pelvis=(env(t, [(0.0, 0), (roar - 0.1, -5), (roar, 5), (clip.seconds, 0)]), 0, 0),
             spine=(env(t, [(0.0, 0), (roar - 0.1, -7), (roar, 9), (ebb, 7), (clip.seconds, 0)]), shake, 0),
             head=(env(t, [(0.0, 0), (0.5, 14), (roar - 0.1, 18), (roar, -20), (ebb, -16), (settle, -4),
                           (clip.seconds, 0)]), 0, shake),
             jaw=env(t, [(roar - 0.1, 0), (roar, 30), (ebb, 26), (settle, 4), (clip.seconds, 0)])),
        shoulders(shrug=10 * loud, fwd=8 * loud), fists(), feet(),
        fx_pose(**shock(t, quake, ROAR_WAVE, 1.3, ROAR_AT), **_hops(t, quake, settle),
                **puffs(fxl.DUST_NAMES[:6], t, quake, ROAR_AT, 1.9, 1.5, rise=0.5)),
    )


# ---------------------------------------------------------------- CHEST_DRUM
DRUM_PITCH = -42.0                # he stands reared while he drums
DRUM_CORE = (0.0, -0.35, 1.95)    # the chest core in that pose, where the fists land and the ring flashes
DRUM_FLASH = (0.25, 0.85)         # the light ring's radius as a beat lands and as it fades (it is 1 m at rest)
DRUM_FLASH_SECONDS = 0.22
DRUM_FLASH_TILT = (78, 0, 0)      # the ring stands nearly upright in front of the chest (deg)
# a drumming arm between beats: its angle in the world, raised outward, elbow bent, turned inward (deg)
DRUM_ARM = (34.0, 30.0, 82.0, 62.0)
DRUM_BEAT = (-14.0, 26.0, 10.0)   # what a beat adds as the fist lands: raised less, bent more, turned further in
DRUM_BACK = 0.1                   # s before its beat a fist is drawn back furthest, and after it that it rests again
DRUM_JOLT = 3.0                   # deg a landing beat jolts the trunk
DRUM_CHIPS = dict(speed=1.2, lift=1.2, life=0.5, spread=150, heading=0)


def _beats(clip: timeline.Timeline) -> list[tuple[float, str]]:
    """(seconds, which arms) of every beat."""
    return [(clip.at("beat_R"), "R"), (clip.at("beat_L"), "L"), (clip.at("beat_R2"), "R"), (clip.at("beat_L2"), "L"),
            (clip.at("beat_both"), "LR")]


def _beat(t: float, side: str, beats: list[tuple[float, str]]) -> float:
    """-1 as a fist is drawn back before its beat, +1 as it lands on the chest, 0 between beats."""
    for when, sides in beats:
        if side in sides and when - 2 * DRUM_BACK < t < when + DRUM_BACK:
            return env(t, [(when - 2 * DRUM_BACK, 0.0), (when - DRUM_BACK, -1.0), (when, 1.0), (when + DRUM_BACK, 0.0)])
    return 0.0


def drum_at(t: float) -> dict:
    """Reared up, the fists drum on the chest core in turn, then both together; every beat flashes the core
    as a small amber ring and knocks stone chips loose. Then he comes down onto his fists."""
    clip = timeline.CLIPS["chest_drum"]
    beats = _beats(clip)
    down, settle = clip.at("come_down"), clip.at("settle")
    pitch = env(t, [(0.0, 0), (0.25, 5), (beats[0][0] - 0.1, DRUM_PITCH), (down, DRUM_PITCH - 2), (settle - 0.1, 2),
                    (settle, 6), (clip.seconds, 0)])
    free = env(t, [(0.15, 0.0), (0.4, 1.0), (settle - 0.35, 1.0), (settle - 0.05, 0.0)])
    beat = {side: _beat(t, side, beats) for side in SIDES}
    thud = max(beat.values())
    limbs = {}
    if free:
        limbs = merge(*(swung(side, pitch, DRUM_ARM[0], raise_=DRUM_ARM[1] + DRUM_BEAT[0] * b,
                              elbow=DRUM_ARM[2] + DRUM_BEAT[1] * b, twist=DRUM_ARM[3] + DRUM_BEAT[2] * b,
                              pin=1.0 - free) for side, b in beat.items()))
    effects = {}
    for i, (when, _) in enumerate(beats):
        if when <= t < when + DRUM_FLASH_SECONDS:
            u = (t - when) / DRUM_FLASH_SECONDS
            effects[fxl.PULSE] = {"loc": DRUM_CORE, "rot": DRUM_FLASH_TILT,
                                  "scale": DRUM_FLASH[0] + (DRUM_FLASH[1] - DRUM_FLASH[0]) * u}
        effects.update(burst(fxl.CHIP_NAMES[2 * (i % 3):2 * (i % 3) + 2], t, when, DRUM_CORE, **DRUM_CHIPS))
    return merge(
        trunk(pitch + DRUM_JOLT * max(thud, 0.0),
               rise=env(t, [(0.0, 0.0), (0.25, -0.12), (beats[0][0] - 0.1, -0.08), (down, -0.08), (settle, -0.14),
                            (clip.seconds, 0.0)]),
               head=(env(t, [(0.0, 0), (beats[0][0] - 0.1, -16), (down, -18), (settle, 8), (clip.seconds, 0)]), 0, 0),
               jaw=env(t, [(0.4, 0), (beats[0][0], 16), (down, 20), (settle, 4), (clip.seconds, 0)])),
        shoulders(shrug=8 * free), fists(), feet(), limbs,
        fx_pose(**effects, **puffs(fxl.DUST_NAMES[:2], t, settle - 0.05, (0.0, -0.6, GROUND), 0.8, 0.5, rise=0.2)),
    )


CLIPS = {"resonance_awaken": awaken_at, "attack_primordial": attack_at, "fist_combo": combo_at,
         "basalt_pillars": pillars_at, "boulder_throw": boulder_at, "crystal_volley": volley_at, "roar": roar_at,
         "chest_drum": drum_at}
