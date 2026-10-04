"""Gaiathyr movement clips as functions of time (seconds): stance, idle, emerging from and sinking into the
ground, stagger, hit reaction, the calming at the end of a boss fight, the rock shell and the tectonic leap.
Event times come from timeline.py (Timeline.at); the gaits and turns are planned in gaits.py. Effects are the
objects of fx_layout.py, placed in the direction root's space (+X his left, -Y the facing, +Z up).
"""
from __future__ import annotations

import math

import fx_layout as fxl
import timeline
from creature_gait import BEAT
from clip_motion import VISIBLE, burst, envelope as env, fall, fx_pose, merge, puffs, ring, shown, step, wave
from fx_layout import GROUND, shock
from poses import CURL_SHARE, REST_SPOT, SIDES, STEP_LIFT, body, feet, fists, shoulders, stance, swung, trunk

FIST_SEAT_LIFT = 0.05     # the idle's reseated fist rises this high (m master)


def stance_at(t: float) -> dict:
    """The natural knuckle stance every clip starts from (the rest reference of the review page)."""
    return stance()


# ---------------------------------------------------------------- IDLE_AMBIENT (loop)
def idle_at(t: float) -> dict:
    """Primordial breathing: the trunk swells and sinks, the weight wanders from fist to fist, the head
    drifts; once per cycle the right fist is lifted a little and set down again (stone finding its seat)."""
    clip = timeline.CLIPS["idle_ambient"]
    T = clip.seconds
    b = wave(t, T)                                  # the breath: +1 at the top of the inhale
    lean = wave(t, T, 0.3)                          # the weight: +1 on the left fist
    seat0, seat1 = clip.at("shift_fist"), clip.at("settle")
    u = (t - seat0) / (seat1 - seat0)
    lifted = math.sin(math.pi * u) if 0.0 < u < 1.0 else 0.0
    return merge(
        body(rise=0.02 * b, sway=0.035 * lean + 0.02 * lifted, spine=(-2.5 * b, 2.0 * wave(t, T, 0.45), -1.5 * lean),
             pelvis=(0.8 * b, 0, 0), head=(2.0 * wave(t, T, 0.15) - 2.0 * lifted, 5.0 * wave(t, T, 0.4), 0),
             jaw=2.0 + 2.0 * b),
        shoulders(shrug_l=3.0 * b + 2.0 * max(lean, 0.0), shrug_r=3.0 * b + 2.0 * max(-lean, 0.0) + 4.0 * lifted),
        fists(r=(0.0, 0.02 * lifted, FIST_SEAT_LIFT * lifted, 0.0, 6.0 * lifted)),
        feet(),
    )


# ---------------------------------------------------------------- EMERGE / SUBMERGE (one-shots)
BURIED = 2.8              # m the whole figure lies below the ground before he emerges (and after he sank)
MOUND_AT = (0.0, 0.1, GROUND)
EMERGE_BURST = dict(speed=1.4, lift=2.6, life=1.2)
SUBMERGE_BURST = dict(speed=1.1, lift=2.0, life=1.0)
FISTS_OUT = (0.12, 0.22)  # where the fists punch out of the ground: outward and forward of their rest spots
EMERGE_STEP = 0.25        # s a fist takes to step back onto its rest spot
EMERGE_STEP_GAP = 0.1     # the left fist lifts this long before he has settled, the right one ends the clip


def _mound(swell: float, height: float) -> dict:
    """The heaved ground: its width swells, its height follows separately (it flattens as it closes)."""
    return shown(fxl.MOUND, (swell, swell, height), loc=MOUND_AT)


def emerge_at(t: float) -> dict:
    """The Buried Colossus breaks out: the ground heaves, the crystal crest breaks through, then head and
    shoulders; the fists punch out and plant, he pushes himself up, steps out of the hole and sets the fists
    back onto their rest spots."""
    clip = timeline.CLIPS["emerge"]
    crest, fists_out, push, out, settle = (clip.at(m) for m in ("crest_breaks", "fists_out", "push_up", "step_out",
                                                                 "settle"))
    depth = env(t, [(0.0, BURIED), (crest, 2.3), (clip.at("shoulders"), 1.7), (fists_out, 1.25), (push, 0.9),
                    (out, 0.35), (settle, 0.0)])
    bend = env(t, [(0.0, 22), (fists_out, 18), (push, 26), (out, 12), (settle, 2), (clip.seconds, 0)])
    # the fists: with the body until they punch out, up into the air, then down onto the ground, wide of
    # their rest spots; they stand there while he pushes up and step back once he is out
    fist_up = env(t, [(0.0, -BURIED), (fists_out - 0.3, -1.3), (fists_out + 0.1, 0.5), (fists_out + 0.4, 0.0)])
    spread = env(t, [(fists_out - 0.3, 0.0), (fists_out + 0.1, 1.0)])
    braced = env(t, [(fists_out - 0.3, 0.0), (fists_out + 0.1, 1.0), (out, 1.0), (clip.seconds, 0.0)])
    wide, ahead = FISTS_OUT[0] * spread, FISTS_OUT[1] * spread
    back_l = step(t, (settle - EMERGE_STEP_GAP, settle - EMERGE_STEP_GAP + EMERGE_STEP), (-wide, ahead, fist_up),
                  REST_SPOT, STEP_LIFT)
    back_r = step(t, (clip.seconds - BEAT - EMERGE_STEP, clip.seconds - BEAT), (wide, ahead, fist_up), REST_SPOT,
                  STEP_LIFT)
    foot_up = -env(t, [(0.0, BURIED), (fists_out, 1.25), (push, 0.55), (out, 0.08), (settle, 0.0)])
    step_out = step(t, (out, settle), (0.0, 0.0, foot_up), REST_SPOT, STEP_LIFT)
    return merge(
        trunk(bend, CURL_SHARE, rise=-depth, head=(env(t, [(0.0, 26), (push, 14), (out, -8), (clip.seconds, 0)]), 0, 0),
              jaw=env(t, [(push, 0), (out, 14), (clip.seconds, 2)])),
        shoulders(shrug=10 * braced), fists(l=back_l, r=back_r), feet(l=(0.0, 0.0, foot_up), r=step_out),
        fx_pose(**_mound(env(t, [(0.0, 0.25), (crest, 0.85), (1.0, 1.0), (out, 1.0), (settle, 0.7),
                                 (clip.seconds, 0.0)]),
                         env(t, [(0.0, 0.5), (crest, 1.0), (out, 1.0), (clip.seconds, 0.3)])),
                **shock(t, crest, 1.9, 1.5, MOUND_AT),
                **burst(fxl.DEBRIS_NAMES[:6], t, crest, (0.0, 0.2, 0.1), **EMERGE_BURST),
                **burst(fxl.DEBRIS_NAMES[6:], t, fists_out + 0.1, (0.0, -0.8, 0.1), **EMERGE_BURST),
                **puffs(fxl.DUST_NAMES[:4], t, crest, MOUND_AT, 1.0, 1.4),
                **puffs(fxl.DUST_NAMES[4:], t, fists_out + 0.3, (0.0, -0.8, GROUND), 0.9, 1.2)),
    )


def submerge_at(t: float) -> dict:
    """He withdraws into the ground: lowers himself, the ground opens and he sinks, the crystal crest last;
    the mound settles over him."""
    clip = timeline.CLIPS["submerge"]
    opens, sink, last, closed = (clip.at(m) for m in ("ground_opens", "sink", "crest_last", "closed"))
    depth = env(t, [(0.0, 0.0), (opens, 0.12), (sink, 0.3), (1.6, 1.1), (last, 2.05), (closed, BURIED)])
    bend = env(t, [(0.0, 0), (opens, 14), (sink, 22), (clip.seconds, 26)])
    sunk = -max(depth - 0.12, 0.0)                  # the limbs stand until the ground gives way, then sink with him
    return merge(
        trunk(bend, CURL_SHARE, rise=-depth, head=(env(t, [(0.0, 0), (sink, 20), (clip.seconds, 28)]), 0, 0)),
        shoulders(),
        fists(l=(0.0, 0.0, sunk), r=(0.0, 0.0, sunk)),
        feet(l=(0.0, 0.0, sunk), r=(0.0, 0.0, sunk)),
        fx_pose(**_mound(env(t, [(0.0, 0.0), (opens - 0.2, 0.0), (opens, 0.6), (sink, 1.0), (closed, 0.9),
                                 (clip.seconds, 0.75)]),
                         env(t, [(opens - 0.2, 0.3), (sink, 1.0), (last, 1.0), (clip.seconds, 0.45)])),
                **burst(fxl.DEBRIS_NAMES[:8], t, opens, (0.0, 0.0, 0.1), **SUBMERGE_BURST),
                **puffs(fxl.DUST_NAMES[:4], t, opens, MOUND_AT, 1.1, 1.3),
                **puffs(fxl.DUST_NAMES[4:], t, last, MOUND_AT, 0.7, 1.0)),
    )


# ---------------------------------------------------------------- STAGGER / HIT_REACT / CALM (one-shots)
CHEST_FRONT = (0.0, -0.75, 1.7)     # where a blow from the front meets him (m master)
CHIPS = dict(speed=1.3, lift=1.4, life=0.7, spread=140, heading=0)
STAGGER_RING = (1.5, 2.2)           # spring (Hz, 1/s) of the head after the blow
STAGGER_BACK = 0.3                  # m the blow throws the body back
STAGGER_PITCH = -24.0               # deg it rears him


def stagger_at(t: float) -> dict:
    """Hit hard from the front: he is thrown back onto his haunches, both fists come off the ground and the
    arms fling out, the head whips; then he drops forward onto his fists again."""
    clip = timeline.CLIPS["stagger"]
    rock, brace, pull, settle = (clip.at(m) for m in ("rock_back", "brace", "pull_forward", "settle"))
    back = env(t, [(0.0, 0.0), (rock, 0.18), (brace, STAGGER_BACK), (pull, 0.2), (settle, 0.03), (clip.seconds, 0.0)])
    pitch = env(t, [(0.0, 0), (rock, -15), (brace, STAGGER_PITCH), (pull, -10), (settle, 6), (clip.seconds, 0)])
    free = env(t, [(0.0, 0.0), (0.1, 1.0), (pull + 0.1, 1.0), (settle, 0.0)])
    whip = ring(t, 0.0, 1.0, *STAGGER_RING)
    flung = merge(*(swung(side, pitch, env(t, [(0.0, 12), (rock, 26), (brace, 22), (settle, 12)]),
                          raise_=env(t, [(0.0, 0), (rock, 30), (brace, 22), (settle, 0)]),
                          elbow=env(t, [(0.0, 0), (rock, 18), (settle, 4)]), pin=1.0 - free)
                    for side in SIDES)) if free else {}
    return merge(
        trunk(pitch, spine=(0, 6 * whip, 0),
              rise=-env(t, [(0.0, 0.0), (brace, 0.16), (pull, 0.1), (settle, 0.12), (clip.seconds, 0.0)]), ahead=-back,
              head=(-12 * env(t, [(0.0, 0), (rock, 1), (pull, 0.3), (clip.seconds, 0)]) - 6 * whip, 8 * whip, 0),
              jaw=env(t, [(0.0, 0), (rock, 14), (settle, 2), (clip.seconds, 0)])),
        shoulders(shrug=10 * free), fists(), feet(), flung,
        fx_pose(**burst(fxl.CHIP_NAMES, t, 0.0, CHEST_FRONT, **CHIPS),
                **puffs(fxl.DUST_NAMES[:2], t, settle, (0.0, -0.6, GROUND), 0.8, 0.5, rise=0.2)),
    )


def hit_at(t: float) -> dict:
    """A short flinch from a blow: the chest jolts back, the head turns away, a few stone chips fly."""
    jolt = env(t, [(0.0, 0.0), (0.1, 1.0), (0.3, 0.35), (0.6, 0.0)])
    return merge(
        body(ahead=-0.05 * jolt, rise=-0.03 * jolt, spine=(-6 * jolt, 5 * jolt, 0),
             head=(-5 * jolt, -12 * jolt, 4 * jolt), jaw=6 * jolt),
        shoulders(shrug_l=6 * jolt, shrug_r=3 * jolt), fists(), feet(),
        fx_pose(**burst(fxl.CHIP_NAMES[:3], t, 0.0, CHEST_FRONT, **CHIPS)),
    )


CALM_SWAY = 0.9           # s of the first unsteady sway
CALM_DOWN = 0.56          # m he lowers himself to rest
CALM_SHARE = 0.35         # the pelvis' share of his slump (the spine sags a little more than in a curl)


def calm_at(t: float) -> dict:
    """The end of a boss fight: the force leaves him, he sways, lowers himself onto his forearms and comes to
    rest like a mountain, the head bows; pebbles settle round him. Calming, never death."""
    clip = timeline.CLIPS["calm"]
    sink, fold, rest, bow, still = (clip.at(m) for m in ("sink", "fists_fold", "rest_down", "bow", "still"))
    down = env(t, [(0.0, 0.0), (sink, 0.05), (fold, 0.3), (rest, 0.5), (bow, CALM_DOWN), (clip.seconds, CALM_DOWN)])
    bend = env(t, [(0.0, 0), (sink, 3), (fold, 10), (rest, 19), (bow, 23), (clip.seconds, 24)])
    nod = env(t, [(0.0, 0), (sink, 6), (rest, 12), (bow, 24), (still, 30), (clip.seconds, 30)])
    return merge(
        trunk(bend, CALM_SHARE, rise=-down, sway=0.045 * math.sin(2 * math.pi * min(t, CALM_SWAY) / CALM_SWAY),
              head=(nod, 0, 0)),
        shoulders(shrug=12 * down / CALM_DOWN), fists(), feet(),
        fx_pose(**fall(fxl.DEBRIS_NAMES[4:10], t, fold, 2.0, top=1.5, spread=1.7),
                **puffs(fxl.DUST_NAMES[:2], t, rest, (0.0, -0.3, GROUND), 1.3, 1.2, rise=0.2)),
    )


# ---------------------------------------------------------------- ROCK_SHELL (close, held loop, open)
SHELL_DOWN = 0.4          # the closed shell crouches this low
SHELL_BEND = 22.0
SHELL_NOD = 32.0
SHELL_TUCK = 0.24         # the fists are set this far inward and back, under the chest
PLATE_RING = 1.6          # the slabs stand on this radius round him (m master)
PLATE_LEAN = 12.0         # deg a slab leans in over him
PLATE_STAGGER = 0.06      # s between one slab and the next
PLATE_SECONDS = 0.45      # a slab's way up or down
SHELL_CENTRE = (0.0, 0.05)
SHELL_TREMOR = 0.04       # share of their height the slabs shiver by in the held loop
SHELL_OPEN_DUST = 0.3     # s into the opening that the sinking slabs raise their dust
_TUCKED = {"l": (SHELL_TUCK, -SHELL_TUCK, 0.0), "r": (-SHELL_TUCK, -SHELL_TUCK, 0.0)}


def _plates(raised: list[float]) -> dict:
    """The slabs of ground round him, each thrust up out of the ground by its share and leaning in over him."""
    out = {}
    for i, (name, k) in enumerate(zip(fxl.PLATE_NAMES, raised)):
        if k <= VISIBLE:
            continue
        a = 2.0 * math.pi * (i + 0.5) / len(fxl.PLATE_NAMES)
        at = (SHELL_CENTRE[0] + PLATE_RING * math.cos(a), SHELL_CENTRE[1] + PLATE_RING * math.sin(a),
              -fxl.PLATE_SIZE[2] * (1.0 - k))
        out[name] = {"loc": at, "rot": (-PLATE_LEAN * k, 0, math.degrees(a) + 90.0)}   # its +Y toward him
    return out


def _shell(k: float, tuck_l: tuple, tuck_r: tuple) -> dict:
    """The body `k` of the way into the closed shell (0 = the stance), the fists where their steps have them."""
    return merge(
        trunk(SHELL_BEND * k, CURL_SHARE, rise=-SHELL_DOWN * k, head=(SHELL_NOD * k, 0, 0)),
        shoulders(shrug=14 * k, fwd=10 * k),
        fists(l=tuck_l, r=tuck_r), feet(),
    )


def shell_close_at(t: float) -> dict:
    """He draws the fists in under the chest, tucks the head and crouches flat; slabs of ground thrust up
    round him and lean in: a closed heap of rock."""
    clip = timeline.CLIPS["rock_shell_close"]
    rise, closed = clip.at("plates_rise"), clip.at("closed")
    k = env(t, [(0.0, 0.0), (rise, 0.75), (closed, 1.0)])
    raised = [env(t, [(rise + PLATE_STAGGER * i, 0.0), (rise + PLATE_STAGGER * i + PLATE_SECONDS, 1.0)])
              for i in range(len(fxl.PLATE_NAMES))]
    return merge(
        _shell(k, step(t, (0.05, 0.35), REST_SPOT, _TUCKED["l"], STEP_LIFT),
               step(t, (0.2, 0.5), REST_SPOT, _TUCKED["r"], STEP_LIFT)),
        fx_pose(**_plates(raised), **puffs(fxl.DUST_NAMES[:4], t, rise, (*SHELL_CENTRE, GROUND), PLATE_RING, 0.8)),
    )


def shell_hold_at(t: float) -> dict:
    """The closed shell, breathing faintly; the slabs shiver once per cycle."""
    clip = timeline.CLIPS["rock_shell_hold"]
    b = wave(t, clip.seconds)
    shiver = ring(t, clip.at("tremor"), 1.0, 5.0, 6.0)
    pose = _shell(1.0, _TUCKED["l"], _TUCKED["r"])
    pose["Body"] = {"loc": (0.0, pose["Body"]["loc"][1] + 0.012 * b, 0.0), "rot": (0, 0, 0)}
    raised = [1.0 - SHELL_TREMOR * abs(shiver) * (1 if i % 2 else 0.5) for i in range(len(fxl.PLATE_NAMES))]
    return merge(pose, fx_pose(**_plates(raised)))


def shell_open_at(t: float) -> dict:
    """The slabs sink back into the ground, he unfolds, sets the fists out again and rises into the stance."""
    clip = timeline.CLIPS["rock_shell_open"]
    unfold, rise = clip.at("unfold"), clip.at("rise")   # the slabs sink from the start
    k = env(t, [(0.0, 1.0), (unfold, 0.9), (rise, 0.3), (clip.seconds, 0.0)])
    raised = [env(t, [(PLATE_STAGGER * i, 1.0), (PLATE_STAGGER * i + PLATE_SECONDS, 0.0)])
              for i in range(len(fxl.PLATE_NAMES))]
    return merge(
        _shell(k, step(t, (unfold, unfold + 0.35), _TUCKED["l"], REST_SPOT, STEP_LIFT),
               step(t, (unfold + 0.2, unfold + 0.55), _TUCKED["r"], REST_SPOT, STEP_LIFT)),
        fx_pose(**_plates(raised),
                **puffs(fxl.DUST_NAMES[:4], t, SHELL_OPEN_DUST, (*SHELL_CENTRE, GROUND), PLATE_RING + 0.5, 0.8)),
    )


# ---------------------------------------------------------------- TECTONIC_LEAP (one-shot, travels)
LEAP_WAY = 1.8            # m master the leap carries him forward (4 m in the game)
LEAP_HEIGHT = 0.85        # the body's rise at the top of the flight
LEAP_GATHER = 0.3         # he comes out of a crouch this deep, so the flight lifts the body that much more
LEAP_TUCK = (0.14, 0.22)  # the fists and the feet drawn up under the flying body
LEAP_SHARE = 0.5          # the pelvis' share of the flying trunk's pitch
LEAP_WAVE = 2.7           # the landing's shockwave radius (m master)
LEAP_BURST = dict(speed=1.7, lift=2.5, life=1.1)
LEAP_LAND_AT = (0.0, -0.1, GROUND)


def _leap_window() -> tuple[float, float]:
    """The seconds between the last pose that stands and the first that has landed."""
    clip = timeline.CLIPS["tectonic_leap"]
    return clip.at("push_off"), clip.at("impact")


def leap_travel() -> list[float]:
    """Master metres the body moves forward from each key pose to the next: an even pace while he is in the
    air, none while a limb stands."""
    clip = timeline.CLIPS["tectonic_leap"]
    off, land = _leap_window()
    moving = [i for i in range(clip.poses()) if off - 1e-9 <= i * BEAT < land - 1e-9]
    return [round(LEAP_WAY / len(moving), 5) if i in moving else 0.0 for i in range(clip.poses())]


def leap_at(t: float) -> dict:
    """He gathers himself, pushes off with fists and feet, flies about 4 m with the limbs drawn up and comes
    down on all fours: a crater ring, slabs tipping up, dust."""
    clip = timeline.CLIPS["tectonic_leap"]
    off, land = _leap_window()
    recover, settle = clip.at("recover"), clip.at("settle")
    u = (t - off) / (land - off)                    # 0..1 through the flight
    air = math.sin(math.pi * u) if 0.0 < u < 1.0 else 0.0
    behind = LEAP_WAY * min(max(u, 0.0), 1.0)       # how far the spot he left lies behind him by now
    lift = (LEAP_HEIGHT + LEAP_GATHER) * air        # the flight's arc, which the limbs fly along with the body
    rise = env(t, [(0.0, 0.0), (off - 0.1, -LEAP_GATHER), (off, -0.22), (land, -0.34), (land + 0.2, -0.3),
                   (recover, -0.16), (settle, -0.03), (clip.seconds, 0.0)]) + lift
    pitch = env(t, [(0.0, 0), (off - 0.1, 14), (off + 0.15, -16), (land - 0.2, 6), (land, 22), (recover, 12),
                    (clip.seconds, 0)])
    fist = (0.0, 0.3 * air, lift + LEAP_TUCK[0] * air, 0.0, 14 * air)
    foot = (0.0, 0.1 * air, lift + LEAP_TUCK[1] * air, 0.0, -12 * air)
    return merge(
        trunk(pitch, LEAP_SHARE, rise=rise,
              ahead=env(t, [(0.0, 0.0), (off - 0.1, -0.1), (off, 0.05), (land, 0.1), (clip.seconds, 0.0)]),
              head=(env(t, [(0.0, 0), (off, -10), (land - 0.2, -14), (land, 14), (clip.seconds, 0)]), 0, 0),
              jaw=env(t, [(off, 0), (off + 0.3, 16), (land, 6), (clip.seconds, 0)])),
        shoulders(shrug=10 * air, fwd=12 * air), fists(l=fist, r=fist), feet(l=foot, r=foot),
        fx_pose(**burst(fxl.DEBRIS_NAMES[8:], t, off + 0.05, (0.0, 0.2 + behind, 0.1), speed=0.9, lift=1.8, life=0.7,
                        spread=120, heading=180),
                **shock(t, land, LEAP_WAVE, 1.0, LEAP_LAND_AT),
                **burst(fxl.DEBRIS_NAMES[:8], t, land, (0.0, -0.1, 0.1), **LEAP_BURST),
                **puffs(fxl.DUST_NAMES, t, land, LEAP_LAND_AT, 1.5, 1.2)),
    )


CLIPS = {"stance": stance_at, "idle_ambient": idle_at, "emerge": emerge_at, "submerge": submerge_at,
         "stagger": stagger_at, "hit_react": hit_at, "calm": calm_at, "rock_shell_close": shell_close_at,
         "rock_shell_hold": shell_hold_at, "rock_shell_open": shell_open_at, "tectonic_leap": leap_at}
TRAVEL = {"tectonic_leap": leap_travel}   # authored clips in which the game moves the body
