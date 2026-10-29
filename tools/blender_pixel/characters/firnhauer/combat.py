"""The Firnhauer's fight clips, keyed pose by pose (pure Python; actions.py keys the standing ones, gaits.py lays
CHARGE_HIT over the charge's planned stops). User decisions 2026-10-27 (character.json decisions.clips
"combat_built"): the stomp rears onto the hind legs and slams both forefeet into the snow together (the
shockwave of the FX package comes from that impact); trumpet as in, a threat hold the game keeps and out (the
trumpet sound on the hold's first beat); the standing tusk swing as tusk_swing_l and tusk_swing_r; the
charge's hit is its planned stop with a tusk thrust laid over the body, so no foot slides.

Every standing pose keeps the hind feet on the stance; the stomp's forefeet rise and come down on their own
spots. Values are offsets from the stance at the clip's pose-style level (deutlich, poses.Body.amp).
"""
from __future__ import annotations

TURNED = ("pelvis", "spine", "withers", "neck", "head")   # pose parts whose third value turns the body sideways


def mirrored(parts: dict) -> dict:
    """A pose's parts for the other side: every sideways turn, the roll and the swings negated, the ears
    swapped."""
    out = dict(parts)
    for key in TURNED:
        if key in out:
            x, y, z = out[key]
            out[key] = (x, -y, -z)
    for key in ("roll", "tail_wave"):
        if key in out:
            out[key] = -out[key]
    for key in ("trunk", "tail"):
        if key in out:
            out[key] = (out[key][0], -out[key][1])
    left, right = out.pop("ear_l", None), out.pop("ear_r", None)
    if right is not None:
        out["ear_l"] = right
    if left is not None:
        out["ear_r"] = left
    return out


THREAT = dict(drop=0.1, lean=-4, withers=(5, 0, 0), neck=(6, 0, 0), head=(14, 0, 0), jaw=16, trunk=(8, 0),
              trunk_lift=30, scoop=30, ears=(-10, 40), tail=(18, 0))   # the trumpet's hold


def trumpet_in(body) -> list[dict]:
    """Head up, the trunk thrown up steep, the ears spread wide, the mouth opening."""
    p = body.p
    return [
        p(drop=0.03, lean=-1, head=(4, 0, 0), trunk=(4, 0), trunk_lift=10, ears=(-2, 14), tail=(4, 0)),
        p(drop=0.06, lean=-2, withers=(2, 0, 0), neck=(3, 0, 0), head=(8, 0, 0), jaw=6, trunk=(6, 0),
          trunk_lift=20, scoop=14, ears=(-6, 26), tail=(10, 0)),
        p(drop=0.09, lean=-4, withers=(4, 0, 0), neck=(5, 0, 0), head=(12, 0, 0), jaw=12, trunk=(8, 0),
          trunk_lift=28, scoop=26, ears=(-9, 36), tail=(16, 0)),
        p(**THREAT),
    ]


def trumpet(body) -> list[dict]:
    """The threat hold: the trumpet blares on the first beat, the trunk bobs, the ears quiver."""
    p = body.p
    return [
        p(**{**THREAT, "jaw": 20, "trunk_lift": 32, "scoop": 34}),
        p(**{**THREAT, "trunk": (10, 4), "trunk_lift": 29, "ears": (-10, 42)}),
        p(**{**THREAT, "jaw": 14, "trunk": (8, 0), "trunk_lift": 31}),
        p(**{**THREAT, "trunk": (10, -4), "trunk_lift": 29, "ears": (-9, 38)}),
    ]


def trumpet_out(body) -> list[dict]:
    """The trunk and head come down, the ears fold back in."""
    p = body.p
    return [
        p(drop=0.06, lean=-2, withers=(2, 0, 0), neck=(3, 0, 0), head=(7, 0, 0), jaw=6, trunk=(6, 0), trunk_lift=16,
          scoop=12, ears=(-4, 22), tail=(8, 0)),
        p(drop=0.02, head=(2, 0, 0), trunk=(3, 0), trunk_lift=4, ears=(0, 8), tail=(2, 0)),
        p(),
    ]


def stomp(body) -> list[dict]:
    """The weight goes back over the hind legs, both forefeet rise high, slam down together on their own spots
    (the impact: the shockwave), the body sinks with the blow and settles."""
    p = body.p
    up = lambda h, fwd=0.0: {"FL": (fwd, h), "FR": (fwd, h)}  # noqa: E731  (both forefeet, adult m)
    return [
        p(drop=0.05, shift=-0.05, lean=-2, head=(4, 0, 0), trunk=(6, 0), ears=(-4, 18), tail=(4, 0)),      # gather
        p(drop=0.1, shift=-0.12, lean=-5, withers=(3, 0, 0), head=(9, 0, 0), trunk=(6, 0), trunk_lift=10,
          ears=(-6, 28), tail=(10, 0), feet=up(0.22, 0.04)),                                               # rear
        p(drop=0.14, shift=-0.18, lean=-8, withers=(5, 0, 0), neck=(4, 0, 0), head=(13, 0, 0), jaw=10, trunk=(8, 0),
          trunk_lift=18, scoop=18, ears=(-8, 36), tail=(14, 0), feet=up(0.48, 0.06)),                      # top
        p(drop=0.14, shift=-0.18, lean=-8, withers=(5, 0, 0), neck=(4, 0, 0), head=(13, 0, 0), jaw=12, trunk=(8, 2),
          trunk_lift=19, scoop=20, ears=(-8, 38), tail=(15, 0), feet=up(0.5, 0.06)),                       # held
        p(drop=0.1, shift=-0.06, lean=-2, head=(4, 0, 0), trunk=(6, 0), trunk_lift=8, ears=(-6, 30), tail=(10, 0),
          feet=up(0.24, 0.03)),                                                                            # down
        p(drop=0.24, shift=0.05, lean=6, withers=(-4, 0, 0), neck=(-3, 0, 0), head=(-6, 0, 0), jaw=6, trunk=(-2, 0),
          ears=(6, 22), tail=(6, 0)),                                                                      # slam
        p(drop=0.2, shift=0.03, lean=4, withers=(-3, 0, 0), head=(-4, 0, 0), trunk=(2, 0), ears=(4, 18), tail=(4, 0)),
        p(drop=0.12, lean=2, head=(-1, 0, 0), trunk=(2, 0), ears=(2, 12), tail=(2, 0)),
        p(drop=0.05, head=(1, 0, 0), ears=(0, 6)),
        p(),
    ]


SWING_L = (   # tusk_swing_l: the head winds up to its right and sweeps the tusks across to its left
    dict(roll=1, withers=(0, 0, -3), neck=(0, 0, -6), head=(2, 0, -6), trunk=(4, -6), ears=(-2, 20)),
    dict(drop=0.04, roll=2, withers=(0, 0, -6), neck=(0, 0, -12), head=(4, 0, -14), trunk=(6, -14), ears=(-4, 28),
         tail=(4, 8)),
    dict(drop=0.06, lean=2, withers=(0, 0, -2), neck=(-2, 0, -4), head=(-4, 0, -4), trunk=(4, -4), ears=(2, 24)),
    dict(drop=0.06, lean=3, roll=-2, withers=(0, 0, 6), neck=(-3, 0, 12), head=(-6, 0, 12), trunk=(6, 16),
         ears=(4, 20), tail=(6, -10)),                                                                    # the blow
    dict(drop=0.04, lean=2, roll=-2, withers=(0, 0, 7), neck=(0, 0, 14), head=(-2, 0, 18), trunk=(8, 22),
         ears=(2, 18)),
    dict(drop=0.03, roll=-1, withers=(0, 0, 4), neck=(0, 0, 8), head=(2, 0, 10), trunk=(6, 12), ears=(0, 14)),
    dict(drop=0.01, neck=(0, 0, 2), head=(1, 0, 3), trunk=(3, 4), ears=(0, 8)),
    dict(),
)


def tusk_swing_l(body) -> list[dict]:
    return [body.p(**parts) for parts in SWING_L]


def tusk_swing_r(body) -> list[dict]:
    return [body.p(**mirrored(parts)) for parts in SWING_L]


# the tusk thrust laid over the charge's planned stop (gaits.py), one pose per stop pose: the head goes in low
# with the tusks forward, drives in (the blow), tosses up and the body comes to rest while the feet run out
# (its drop stays within the charge's own crouch: the planner's max_drop holds the body above its feet)
CHARGE_HIT = (
    dict(drop=0.15, lean=6, withers=(-6, 0, 0), neck=(-6, 0, 0), head=(-12, 0, 0), trunk=(12, 0), scoop=10,
         ears=(30, -6), tail=(30, 0)),
    dict(drop=0.14, lean=3, withers=(-4, 0, 0), neck=(-2, 0, 0), head=(2, 0, 0), trunk=(16, 0), ears=(20, 10),
         tail=(24, 0)),
    dict(drop=0.1, lean=-4, withers=(4, 0, 0), neck=(6, 0, 0), head=(14, 0, 0), jaw=10, trunk=(10, 0), trunk_lift=14,
         ears=(-4, 30), tail=(16, 0)),
    dict(drop=0.08, lean=-5, withers=(4, 0, 0), neck=(5, 0, 0), head=(12, 0, 0), jaw=12, trunk=(8, 0), trunk_lift=16,
         ears=(-6, 32), tail=(12, 0)),
    dict(drop=0.06, lean=-2, withers=(2, 0, 0), head=(6, 0, 0), trunk=(6, 0), trunk_lift=8, ears=(-2, 24), tail=(8, 0)),
    dict(drop=0.04, head=(2, 0, 0), trunk=(4, 0), ears=(0, 16), tail=(4, 0)),
    dict(drop=0.03, head=(1, 0, 0), trunk=(3, 0), ears=(0, 12), tail=(2, 0)),
    dict(drop=0.02, trunk=(2, 0), ears=(0, 8)),
    dict(drop=0.02, ears=(0, 6)),
    dict(drop=0.01, ears=(0, 4)),
    dict(),
    dict(),
)
CHARGE_HIT_IMPACT_POSE = 1   # the tusks drive in on the second pose

# clip -> pose function (standing clips; charge_hit_l/r are planned in gaits.py)
CLIPS = {"trumpet_in": trumpet_in, "trumpet": trumpet, "trumpet_out": trumpet_out, "stomp": stomp,
         "tusk_swing_l": tusk_swing_l, "tusk_swing_r": tusk_swing_r}
