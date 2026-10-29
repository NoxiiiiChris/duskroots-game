"""The Firnhauer's idles, keyed pose by pose (pure Python; actions.py keys them, character.json holds their
specs). User decisions 2026-10-27: the base idle is the pose-style test idle as approved (idle);
grazing is graze_in, a graze loop the game holds and graze_out; the snow shower's snow is a modelled effect of
the FX package (this clip is the body); scent (also the alarm's lead-in) and twitch as proposed; the trunk
helicopter of joy as in, a loop and out.

Every pose stands on the stance with all four feet planted (poses.Body.p); values are offsets from it at the
clip's pose-style level (deutlich, poses.Body.amp). The trunk's curl is shared out from root to tip
(poses.TRUNK_CURL_SHARE), so a curl of 30 degrees already lifts the tip above the head.
"""
from __future__ import annotations

import math

# the head down at the snow, the scoop opened: graze_in ends here, the graze loop starts and ends near it and
# graze_out leaves from it (the rig gate's graze stress pose)
GRAZE = dict(drop=0.08, lean=5, withers=(-4, 0, 0), neck=(-6, 0, 0), head=(-12, 0, 0), jaw=6, trunk=(4, 4),
             scoop=-24, ears=(6, 6))


def _over(base: dict, **parts) -> dict:
    """`base` with some pose parts replaced (a new dict: a pose helper never hands out a shared one)."""
    return {**base, **parts}


def idle(body) -> list[dict]:
    """The pose-style test idle (rig gate decision: walk and idle in neutral, deutlich and stark): breathing,
    a weight shift from side to side, the trunk swinging and curling, the ears flapping, the tail swishing.
    The base idle keys the same poses (user 2026-10-27); the test clip itself (style_idle) is never exported."""
    p = body.p
    return [
        p(),
        p(drop=0.01, withers=(1, 0, 0), head=(1, 0, 0), trunk=(3, 4), ears=(0, 4), tail=(2, 6)),
        p(drop=0.02, roll=0.8, withers=(2, 0, 0), head=(2, 0, 2), trunk=(6, 8), ear_l=(0, 10), ear_r=(0, 4),
          tail=(3, 10), tail_wave=4),
        p(drop=0.015, roll=1.0, head=(1, 0, 3), trunk=(5, 4), scoop=6, ear_l=(-2, 14), ear_r=(0, 6), tail=(2, 4),
          tail_wave=6),
        p(drop=0.005, roll=0.5, head=(0, 0, 1), trunk=(2, -2), ears=(0, 6), tail=(1, -4)),
        p(roll=-0.6, head=(-1, 0, -2), trunk=(3, -8), ear_l=(0, 4), ear_r=(-2, 12), tail=(2, -10), tail_wave=-4),
        p(drop=0.01, roll=-0.8, head=(-2, 0, -3), trunk=(6, -6), scoop=-8, ears=(0, 8), tail=(3, -6)),
        p(drop=0.01, head=(0, 0, -1), trunk=(4, -2), ears=(0, 4), tail=(2, 0)),
    ]


def graze_in(body) -> list[dict]:
    """From the stance down to the snow: the neck lowers, the trunk reaches down, the scoop opens."""
    p = body.p
    return [
        p(drop=0.02, lean=1, withers=(-1, 0, 0), neck=(-2, 0, 0), head=(-3, 0, 0), trunk=(-1, 0), ears=(2, 2)),
        p(drop=0.05, lean=3, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-8, 0, 0), trunk=(-2, 0), scoop=-8,
          ears=(4, 4), tail=(1, 2)),
        p(drop=0.07, lean=4, withers=(-4, 0, 0), neck=(-6, 0, 0), head=(-11, 0, 0), jaw=4, trunk=(2, 2), scoop=-18,
          ears=(6, 6), tail=(1, 4)),
        p(**_over(GRAZE, tail=(1, 2))),
    ]


def graze(body) -> list[dict]:
    """The loop: the scoop sweeps the snow aside twice, plucks and tugs, the trunk lifts the bite to the mouth,
    three chews, back down to the snow."""
    p = body.p
    return [
        p(**_over(GRAZE, head=(-12, 0, 4), trunk=(4, 18), ears=(6, 8))),                    # sweep to its left
        p(**_over(GRAZE, trunk=(3, 0), scoop=-28)),                                         # through
        p(**_over(GRAZE, head=(-12, 0, -4), trunk=(4, -18), ears=(6, 4), tail=(1, -4))),     # to its right
        p(**_over(GRAZE, trunk=(3, 0), scoop=-26)),                                         # back
        p(**_over(GRAZE, head=(-12, 0, 3), trunk=(4, 16), ear_l=(4, 10), ear_r=(6, 6))),   # left again
        p(**_over(GRAZE, head=(-12, 0, -3), trunk=(4, -16), tail=(1, 4))),                  # right again
        p(**_over(GRAZE, head=(-13, 0, 0), trunk=(10, 0), scoop=-10)),                      # pluck
        p(**_over(GRAZE, drop=0.07, head=(-9, 0, 0), trunk=(14, 0), scoop=6)),              # tug
        p(drop=0.06, lean=3, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-6, 0, 0), jaw=10,  # to the mouth
          trunk=(24, 0), scoop=14, ears=(4, 6)),
        p(drop=0.06, lean=3, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-5, 0, 1), jaw=2,   # chew
          trunk=(20, 0), scoop=10, ears=(4, 8), tail=(1, 6)),
        p(drop=0.06, lean=3, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-6, 0, 0), jaw=10,
          trunk=(18, 0), scoop=8, ears=(4, 6)),
        p(drop=0.06, lean=3, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-5, 0, -1), jaw=2,
          trunk=(16, 0), scoop=6, ears=(4, 8), tail=(1, -6)),
        p(drop=0.07, lean=4, withers=(-3, 0, 0), neck=(-5, 0, 0), head=(-7, 0, 0), jaw=8,
          trunk=(10, 2), scoop=-6, ears=(5, 6)),
        p(**_over(GRAZE, head=(-10, 0, 0), trunk=(6, 4), scoop=-18)),                       # back to the snow
    ]


def graze_out(body) -> list[dict]:
    """From the snow back up to the stance, the head lifting a touch past it before it settles."""
    p = body.p
    return [
        p(drop=0.07, lean=4, withers=(-4, 0, 0), neck=(-5, 0, 0), head=(-9, 0, 0), jaw=2, trunk=(4, 2), scoop=-10,
          ears=(5, 5)),
        p(drop=0.04, lean=2, withers=(-2, 0, 0), neck=(-2, 0, 0), head=(-4, 0, 0), trunk=(2, 0), scoop=-2,
          ears=(3, 3), tail=(1, 3)),
        p(drop=0.01, withers=(0, 0, 0), head=(2, 0, 0), trunk=(1, 0), ears=(0, 4)),
        p(head=(1, 0, 0), ears=(0, 2)),
    ]


def clear_patch(body) -> list[dict]:
    """Standing, the trunk clears a spot before the forefeet (before grazing or for a bed; user 2026-10-29:
    the trunk sweeps, one clip from stance to stance, about 2.4 s): down to the snow with the scoop opened wide,
    four hard shoves to either side, larger than the graze's sweeps, the weight going into each, then the trunk
    gathers under the chest and flings the last snow forward, and back up (the snow itself: the FX package)."""
    p = body.p
    low = dict(drop=0.09, lean=5, withers=(-4, 0, 0), neck=(-6, 0, 0), jaw=4, scoop=-30)

    def side(k: float, swing: float, scoop: float = -32.0, **parts) -> dict:
        """The trunk swept to its left (k = 1) or its right (k = -1): head, neck and the weight follow."""
        return p(**_over(low, roll=-1.0 * k, neck=(-6, 0, 4 * k), head=(-12, 0, 6 * k), trunk=(4, swing * k),
                         scoop=scoop, ears=(6, 6 + 4 * k), ear_r=(6, 6 - 4 * k), tail=(1, -4 * k), **parts))

    return [
        p(drop=0.03, lean=2, withers=(-2, 0, 0), neck=(-3, 0, 0), head=(-5, 0, 0), trunk=(-1, 0), scoop=-10,
          ears=(3, 3)),                                                                    # head lowers
        p(drop=0.06, lean=4, withers=(-3, 0, 0), neck=(-5, 0, 0), head=(-10, 0, 0), trunk=(1, 0), scoop=-22,
          ears=(5, 5)),                                                                    # scoop opens
        side(-1, 18, scoop=-30),                                                           # wound up to its right
        side(1, 26, scoop=-34),                                                            # shove to its left
        side(1, 30, scoop=-26, trunk_lift=4),                                              # swept, the tip lifts
        side(-1, 26, scoop=-34),                                                           # shove to its right
        side(-1, 30, scoop=-26, trunk_lift=4),
        side(1, 26, scoop=-34),                                                            # left again
        side(1, 30, scoop=-26, trunk_lift=4),
        side(-1, 26, scoop=-34),                                                           # right again
        # gathered under the chest: the head comes up a little so the drawn-back tip stays on the snow (the
        # trunk's ground guard refused it at the sweeps' depth, first build 2026-10-29)
        p(drop=0.07, lean=4, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-7, 0, 0), jaw=4, trunk=(1, 0), scoop=-30,
          ears=(6, 4)),
        p(drop=0.06, lean=2, withers=(-2, 0, 0), neck=(-3, 0, 0), head=(-5, 0, 0), jaw=6, trunk=(18, 0),
          trunk_lift=6, scoop=16, ears=(2, 10), tail=(3, 0)),                              # flung forward
        p(drop=0.02, head=(1, 0, 0), trunk=(6, 0), trunk_lift=2, scoop=4, ears=(0, 6), tail=(2, 2)),
        p(),
    ]


def snow_shower(body) -> list[dict]:
    """The trunk sucks up snow, rises from its root and curls back over the head and blows it over back and
    crest, sweeping both ways, then a shake and back to the stance (the snow itself: the FX package)."""
    p = body.p
    return [
        p(drop=0.04, lean=3, withers=(-2, 0, 0), neck=(-3, 0, 0), head=(-8, 0, 0), trunk=(0, 0), scoop=-16,
          ears=(4, 4)),                                                                    # down to the snow
        p(drop=0.06, lean=4, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-10, 0, 0), trunk=(2, 0), scoop=-26,
          ears=(4, 8)),
        p(drop=0.06, lean=4, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-10, 0, 0), trunk=(4, 0), scoop=-14,
          ears=(2, 12), tail=(2, 0)),                                                      # suck
        p(drop=0.02, lean=-1, withers=(1, 0, 0), neck=(3, 0, 0), head=(6, 0, 0), trunk=(4, 0), trunk_lift=16,
          scoop=10, ears=(0, 12)),                                                         # lift
        p(drop=0.01, lean=-2, withers=(2, 0, 0), neck=(5, 0, 0), head=(12, 0, 0), trunk=(8, 0), trunk_lift=28,
          scoop=20, ears=(-2, 14), tail=(4, 0)),                                           # over the head
        p(lean=-3, withers=(2, 0, 0), neck=(6, 0, 0), head=(14, 0, 0), jaw=6, trunk=(12, 2), trunk_lift=32,
          scoop=30, ears=(-4, 22), tail=(6, 4)),                                           # blow
        p(lean=-3, withers=(2, 0, 0), neck=(6, 0, -2), head=(14, 0, -4), jaw=6, trunk=(12, -14), trunk_lift=31,
          scoop=30, ears=(-4, 22), tail=(6, -6)),                                          # sweep right
        p(lean=-3, withers=(2, 0, 0), neck=(6, 0, 2), head=(14, 0, 4), jaw=6, trunk=(12, 14), trunk_lift=31,
          scoop=28, ears=(-4, 22), tail=(6, 6)),                                           # sweep left
        p(drop=0.02, roll=2, head=(4, 0, 2), trunk=(8, 6), trunk_lift=8, scoop=8, ears=(-2, 24), tail=(4, 12),
          tail_wave=8),                                                                    # shake
        p(drop=0.02, roll=-2, head=(2, 0, -2), trunk=(6, -6), trunk_lift=2, scoop=4, ears=(0, 18), tail=(4, -12),
          tail_wave=-8),
        p(drop=0.01, head=(1, 0, 0), trunk=(4, 0), ears=(0, 6), tail=(2, 2)),              # settle
        p(),
    ]


def scent(body) -> list[dict]:
    """The trunk rises high from its root, the head lifts, the ears spread, the tip sniffs to either side,
    then back down (the alarm's lead-in in the herd package)."""
    p = body.p
    return [
        p(head=(4, 0, 0), trunk=(2, 0), trunk_lift=10, ears=(0, 10)),
        p(lean=-1, neck=(3, 0, 0), head=(8, 0, 0), trunk=(3, 0), trunk_lift=20, scoop=10, ears=(-4, 20)),
        p(lean=-2, withers=(2, 0, 0), neck=(5, 0, 0), head=(12, 0, 0), trunk=(4, 0), trunk_lift=27, scoop=18,
          ears=(-6, 30), tail=(6, 0)),
        p(lean=-2, withers=(2, 0, 0), neck=(5, 0, 2), head=(12, 0, 4), trunk=(6, 12), trunk_lift=27, scoop=24,
          ears=(-6, 30), tail=(6, 2)),                                                     # sniff left
        p(lean=-2, withers=(2, 0, 0), neck=(5, 0, -2), head=(12, 0, -4), trunk=(6, -12), trunk_lift=26, scoop=14,
          ears=(-6, 30), tail=(6, -2)),                                                    # sniff right
        p(lean=-2, withers=(2, 0, 0), neck=(5, 0, 1), head=(12, 0, 3), trunk=(6, 10), trunk_lift=28, scoop=22,
          ears=(-6, 32), tail=(6, 2)),
        p(lean=-2, withers=(2, 0, 0), neck=(5, 0, -1), head=(12, 0, -3), trunk=(6, -10), trunk_lift=27, scoop=16,
          ears=(-6, 30), tail=(6, -2)),
        p(lean=-1, neck=(3, 0, 0), head=(7, 0, 0), trunk=(4, 0), trunk_lift=16, scoop=8, ears=(-2, 18),
          tail=(3, 0)),
        p(head=(2, 0, 0), trunk=(3, 0), trunk_lift=6, ears=(0, 8)),
        p(),
    ]


def twitch(body) -> list[dict]:
    """One ear flaps, the tail's tuft swishes."""
    p = body.p
    return [
        p(ear_l=(-4, 18), tail=(2, 6)),
        p(ear_l=(6, -2), tail=(4, 14), tail_wave=8),
        p(ear_l=(-2, 14), tail=(4, -10), tail_wave=-8),
        p(ear_l=(2, 4), tail=(3, 10), tail_wave=6),
        p(ear_l=(0, 6), tail=(2, -4)),
        p(),
    ]


HELICOPTER_POSES = 8          # the loop's poses: the trunk circles once
HELICOPTER = dict(swing=20.0, curl=8.0, curl_wave=6.0, lift=22.0, lift_wave=4.0, head_turn=5.0, neck_turn=3.0,
                  drop=0.03, bob=0.015, ear_flap=8.0, roll=1.0, tail=10.0)   # the circle's sizes (deg, adult m)


def trunk_helicopter_in(body) -> list[dict]:
    """Joy (tamed adults; calves very rarely): the trunk rises and starts to swing (user 2026-10-27: in, a
    loop the game holds for two or three rounds, out)."""
    p = body.p
    return [
        p(head=(4, 0, 0), trunk=(4, 0), trunk_lift=10, ears=(0, 12), tail=(2, 4)),
        p(drop=0.02, head=(7, 0, 2), trunk=(6, 10), trunk_lift=18, ears=(-2, 18), tail=(4, 8)),
        p(drop=0.03, head=(9, 0, 4), trunk=(8, 18), trunk_lift=22, ears=(-2, 22), tail=(4, 10)),
    ]


def trunk_helicopter(body) -> list[dict]:
    """The trunk circles once (to its left, up, to its right, down), the body bobbing twice, the ears flapping
    in turn, the tail swinging along."""
    h, out = HELICOPTER, []
    for k in range(HELICOPTER_POSES):
        a = 2.0 * math.pi * k / HELICOPTER_POSES
        c, s = math.cos(a), math.sin(a)
        out.append(body.p(drop=h["drop"] + h["bob"] * math.cos(2.0 * a), roll=h["roll"] * s,
                          neck=(0, 0, h["neck_turn"] * c), head=(9, 0, h["head_turn"] * c),
                          trunk=(h["curl"] + h["curl_wave"] * s, h["swing"] * c),
                          trunk_lift=h["lift"] + h["lift_wave"] * s,
                          ear_l=(-2, 22 + h["ear_flap"] * s), ear_r=(-2, 22 - h["ear_flap"] * s),
                          tail=(4, h["tail"] * c)))
    return out


def trunk_helicopter_out(body) -> list[dict]:
    """The swing runs out and the trunk comes down."""
    p = body.p
    return [
        p(drop=0.02, head=(6, 0, 2), trunk=(6, 12), trunk_lift=14, ears=(-2, 16), tail=(3, 6)),
        p(drop=0.01, head=(3, 0, 0), trunk=(4, 4), trunk_lift=6, ears=(0, 8), tail=(2, 2)),
        p(),
    ]


# clip -> pose function; durations and the rest of each spec in character.json "animations"
CLIPS = {"graze_in": graze_in, "graze": graze, "graze_out": graze_out, "clear_patch": clear_patch,
         "snow_shower": snow_shower,
         "scent": scent, "twitch": twitch, "trunk_helicopter_in": trunk_helicopter_in,
         "trunk_helicopter": trunk_helicopter, "trunk_helicopter_out": trunk_helicopter_out}
