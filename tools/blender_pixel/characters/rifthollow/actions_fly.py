"""Rifthollow flight clips on the rift wings (movement package III, user 2026-10-29, plan/flight.md).

In place: the game lifts and carries the body (PlayerFlight); the wings themselves are the game's rift lightning
(GlideLightning, look "wings"), hung on the hands, so the arms are the wings' leading edges. Eight directions.
User picks 2026-10-29: a beat of 4 poses (0.4 s at the 100 ms beat: wings raised, the downstroke, the bottom with
the lift, back into the spread), a hold of 4 poses at 200 ms (more upright than the glide), a dive of 2 (the wings
fold in, the held dive) and a landing of 3 (the flare from about 1 m, the touch-down, the arms drawn in). The
opening stays the glide's wings opening (glide_wings_in). Stepped keys 3 timeline frames apart; phases in
character.json.
"""
from __future__ import annotations

from pose_kit import _foot, _limb, spaced_keys

# Legs hanging under a body in the air (the glide's trail is flatter): [y, z, pitch] for L and R.
HANG_L = (-0.03, 0.06, -24)
HANG_R = (-0.06, 0.08, -28)


def _hang(lift: float = 0.0, back: float = 0.0, pitch: float = 0.0) -> dict:
    return {**_foot("L", y=HANG_L[0] - back, z=HANG_L[1] + lift, pitch=HANG_L[2] + pitch),
            **_foot("R", y=HANG_R[0] - back, z=HANG_R[1] + lift, pitch=HANG_R[2] + pitch)}


# --- BEAT: one downstroke a press (0.4 s). The hands lead the wings: high and out, down through the side,
# under the body with the lift, back out into the spread.
BEAT_POSES = [
    # 0 wings raised: the arms high out to the sides, a little back; the body sinks a touch under them
    {"COG": {"loc": (0, -0.01, 0)}, "SPINE": {"rot": (8, 0, 0)}, "HEAD": {"rot": (-14, 0, 0)},
     **_limb("L", (-20, 0, 110), (10, 0, 0)), **_limb("R", (-20, 0, 110), (10, 0, 0)), **_hang()},
    # 1 downstroke: the arms beat down through the level, the body begins to rise
    {"COG": {"loc": (0, 0.02, 0)}, "SPINE": {"rot": (14, 0, 0)}, "HEAD": {"rot": (-16, 0, 0)},
     **_limb("L", (-6, 0, 66), (16, 0, 0)), **_limb("R", (-6, 0, 66), (16, 0, 0)), **_hang(0.02)},
    # 2 bottom: the arms swept down and forward, the body stretched up by the lift, the legs drawn in
    {"COG": {"loc": (0, 0.05, 0), "scale": (0.97, 1.04, 0.97)}, "SPINE": {"rot": (18, 0, 0)},
     "HEAD": {"rot": (-18, 0, 0)}, **_limb("L", (18, 0, 28), (28, 0, 0)), **_limb("R", (18, 0, 28), (28, 0, 0)),
     **_hang(0.06, 0.0, -6)},
    # 3 back into the spread the hold starts from
    {"COG": {"loc": (0, 0.03, -0.01)}, "SPINE": {"rot": (12, 0, 0)}, "HEAD": {"rot": (-16, 0, 0)},
     **_limb("L", (-24, 0, 90), (6, 0, 0)), **_limb("R", (-24, 0, 90), (6, 0, 0)), **_hang(0.02)},
]


# --- HOLD: the spread wings carry the sinking body, more upright than the glide; a slow breath of the arms.
def _hold(beat: float) -> dict:
    return {"COG": {"loc": (0, 0.02 + 0.008 * beat, 0)}, "SPINE": {"rot": (10, 0, 0)}, "CHEST": {"rot": (4, 0, 0)},
            "HEAD": {"rot": (-16, 0, 0)},
            **_limb("L", (-24 + 3 * beat, 0, 88 + 8 * beat), (6, 0, 0)),
            **_limb("R", (-24 + 3 * beat, 0, 88 + 8 * beat), (6, 0, 0)), **_hang(0.01 * beat)}


HOLD_POSES = [_hold(1.0), _hold(0.0), _hold(-1.0), _hold(0.0)]

# --- DIVE: the wings fold in along the body and it pitches head first; the second pose is held until a beat.
DIVE_POSES = [
    # 0 folding: the arms swing back toward the body, the body tips forward
    {"COG": {"loc": (0, 0.02, -0.02)}, "SPINE": {"rot": (30, 0, 0)}, "CHEST": {"rot": (6, 0, 0)},
     "HEAD": {"rot": (-24, 0, 0)}, **_limb("L", (-50, 0, 40), (10, 0, 0)), **_limb("R", (-50, 0, 40), (10, 0, 0)),
     **_hang(0.04, 0.05, -16)},
    # 1 the dive (held): arms laid back along the body, head first, the legs trailing high behind
    {"COG": {"loc": (0, 0.03, -0.04)}, "SPINE": {"rot": (52, 0, 0)}, "CHEST": {"rot": (10, 0, 0)},
     "HEAD": {"rot": (-36, 0, 0)}, **_limb("L", (-72, 0, 18), (6, 0, 0)), **_limb("R", (-72, 0, 18), (6, 0, 0)),
     **_hang(0.12, 0.11, -38)},
]

# --- LANDING: the flare from about 1 m over the ground (held until the feet touch), the touch-down, the arms
# drawn in (the last pose meets the jump's recovery).
LAND_POSES = [
    # 0 flare: upright and leaning back, the wings braking forward and up, the legs reaching down ahead
    {"COG": {"loc": (0, 0.0, 0.01)}, "SPINE": {"rot": (-6, 0, 0)}, "HEAD": {"rot": (-6, 0, 0)},
     **_limb("L", (36, 0, 82), (12, 0, 0)), **_limb("R", (36, 0, 82), (12, 0, 0)),
     **_foot("L", y=0.06, z=0.02, pitch=6), **_foot("R", y=0.04, z=0.03, pitch=4)},
    # 1 touch-down: a clear squash, the arms out and down for balance
    {"COG": {"loc": (0, -0.07, 0), "scale": (1.06, 0.92, 1.06)}, "SPINE": {"rot": (14, 0, 0)},
     "HEAD": {"rot": (-6, 0, 0)}, **_limb("L", (24, 0, 46), (24, 0, 0)), **_limb("R", (24, 0, 46), (24, 0, 0))},
    # 2 drawn in: standing up, the arms come down
    {"COG": {"loc": (0, -0.02, 0)}, "SPINE": {"rot": (4, 0, 0)},
     **_limb("L", (6, 0, 14), (10, 0, 0)), **_limb("R", (6, 0, 14), (10, 0, 0))},
]

KEYS = {
    "RIFTHOLLOW_FLY_BEAT": spaced_keys(BEAT_POSES),
    "RIFTHOLLOW_FLY_HOLD": spaced_keys(HOLD_POSES),
    "RIFTHOLLOW_FLY_DIVE": spaced_keys(DIVE_POSES),
    "RIFTHOLLOW_FLY_LAND": spaced_keys(LAND_POSES),
}
