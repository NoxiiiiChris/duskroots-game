"""The Firnhauer's rest, keyed pose by pose (pure Python; actions.py keys them). User decisions 2026-10-29
(character.json decisions.clips "rest_built"): dozing standing by day as doze_in, a hold the game keeps and a
short startle out; lying down at night calmly into belly posture A (the exhausted clips' posture, endings.py),
lying asleep with the trunk curled before the chest, and standing up calmer than the laboured rise.

The lying parts come from endings.py (belly posture A, its feet, the exact depth), so lying and exhausted share
one posture on the ground. A foot that moves on the ground is lifted on the way.
"""
from __future__ import annotations

import endings

# dozing: the head sinks, the trunk hangs slack, the ears droop, a hind foot rests on its toe
DOZE = dict(drop=0.06, lean=1, withers=(-2, 0, 0), neck=(-3, 0, 0), head=(-11, 0, 0), trunk=(-6, 0), scoop=-8,
            ears=(10, -8), tail=(-5, 0), feet={"HR": (0.0, 0.06)})
SLEEP = dict(head=(-8, 0, 0), trunk=(20, 0), trunk_lift=8, ears=(14, -10), tail=(-6, 0))   # lying asleep


def doze_in(body) -> list[dict]:
    p = body.p
    return [
        p(drop=0.02, head=(-3, 0, 0), trunk=(-2, 0), ears=(4, -2), tail=(-2, 0)),
        p(drop=0.04, lean=1, withers=(-1, 0, 0), neck=(-2, 0, 0), head=(-7, 0, 0), trunk=(-4, 0), scoop=-6,
          ears=(8, -6), tail=(-4, 0)),
        p(drop=0.05, lean=1, withers=(-2, 0, 0), neck=(-3, 0, 0), head=(-10, 0, 0), trunk=(-5, 0), scoop=-8,
          ears=(10, -8), tail=(-5, 0), feet={"HR": (0.0, 0.03)}),
        p(**DOZE),
    ]


def doze(body) -> list[dict]:
    """The hold: a very slow sway with deep breaths."""
    p = body.p
    return [
        p(**DOZE),
        p(**{**DOZE, "drop": 0.05, "roll": 1, "head": (-10, 0, 1)}),
        p(**{**DOZE, "drop": 0.07}),
        p(**{**DOZE, "drop": 0.06, "roll": -1, "head": (-11, 0, -1)}),
    ]


def doze_out(body) -> list[dict]:
    """A short startle: the head comes up, the ears flap, the resting foot sets down."""
    p = body.p
    return [
        p(drop=0.02, head=(4, 0, 0), trunk=(4, 0), ears=(-4, 24), tail=(4, 0)),
        p(drop=0.01, head=(2, 0, 2), ears=(4, 6), ear_l=(-2, 16)),
        p(),
    ]


def lie_down(body) -> list[dict]:
    """Calmly down: the forefeet step a little forward, the forelegs kneel, the hind legs step back and the
    rump sinks into belly posture A."""
    p, e = body.p, endings._exact
    front = {"FL": (0.2, 0.0), "FR": (0.2, 0.0)}
    return [
        p(drop=0.03, head=(-3, 0, 0), ears=(4, 2)),
        p(drop=e(body, 0.15), lean=2, head=(-2, 0, 0), ears=(4, 2), feet={"FL": (0.1, 0.12), "FR": (0.1, 0.12)}),
        p(drop=e(body, 0.35), lean=4, neck=(2, 0, 0), head=(6, 0, 0), ears=(4, 4), feet=front),
        p(drop=e(body, 0.6), lean=endings.KNEEL_LEAN, neck=(4, 0, 0), head=(12, 0, 0), **endings.TRUNK_LYING,
          ears=(6, 4), feet=front),                                                               # kneeling
        p(drop=e(body, 0.65), lean=endings.KNEEL_LEAN, neck=(4, 0, 0), head=(10, 0, 0), **endings.TRUNK_LYING,
          ears=(6, 4), feet=front),
        p(drop=e(body, 1.0), lean=5, head=(0, 0, 0), **endings.TRUNK_LYING, ears=(6, 4),
          feet={**front, "HL": (-0.45, 0.2), "HR": (-0.45, 0.2)}),                                # hind step back
        p(drop=e(body, 1.3), lean=2, head=(-4, 0, 0), **endings.TRUNK_LYING, ears=(8, 0),
          feet=endings.BELLY_FEET),
        endings.belly(body, **SLEEP),
    ]


def lying(body) -> list[dict]:
    """Asleep in belly posture A: slow breaths, once an ear flicks."""
    e = endings._exact
    return [
        endings.belly(body, **SLEEP),
        endings.belly(body, **SLEEP, drop=e(body, endings.BELLY_DROP - 0.02), withers=(1, 0, 0)),   # in
        endings.belly(body, **{**SLEEP, "ears": (14, -10)}, ear_r=(6, 4)),                         # ear flick
        endings.belly(body, **SLEEP, withers=(-1, 0, 0)),                                          # out
    ]


def stand_up(body) -> list[dict]:
    """Calmly up: the forelegs push the chest up with the rump at its lying height, the hind legs step in and
    push, the forefeet step back onto the stance."""
    p, e = body.p, endings._exact
    return [
        endings.belly(body, head=(-2, 0, 0), ears=(6, 2), tail=(-4, 0)),
        p(drop=e(body, 1.25), lean=-3, head=(4, 0, 0), **endings.TRUNK_LYING, ears=(4, 4), tail=(-2, 0),
          feet=endings.BELLY_FEET),
        p(drop=e(body, 1.0), lean=-6, head=(6, 0, 0), trunk=(6, 0), trunk_lift=8, ears=(2, 6),
          feet=endings.BELLY_FEET),
        p(drop=e(body, 0.6), lean=-6, head=(4, 0, 0), trunk=(4, 0), trunk_lift=4, ears=(2, 6),
          feet={"FL": (0.2, 0.0), "FR": (0.2, 0.0), "HL": (-0.35, 0.2), "HR": (-0.35, 0.2)}),
        p(drop=e(body, 0.3), lean=-3, head=(2, 0, 0), trunk=(2, 0), ears=(2, 6), feet={"FL": (0.2, 0.0), "FR": (0.2, 0.0)}),
        p(drop=0.15, lean=-1, head=(1, 0, 0), ears=(0, 6), feet={"FL": (0.1, 0.12), "FR": (0.1, 0.12)}),
        p(drop=0.05, ears=(0, 4)),
        p(),
    ]


# clip -> pose function; durations and the rest of each spec in character.json "animations"
CLIPS = {"doze_in": doze_in, "doze": doze, "doze_out": doze_out, "lie_down": lie_down, "lying": lying,
         "stand_up": stand_up}
