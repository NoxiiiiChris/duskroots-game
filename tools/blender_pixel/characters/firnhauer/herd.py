"""The Firnhauer's herd clips and the trunk lift, keyed pose by pose (pure Python; actions.py keys them). User
decisions 2026-10-29 (character.json decisions.clips "herd_built"): the lead animal's alarm as one call clip
(after the scent); the ring around the calves as ring_in, a hold the game keeps and ring_out; one trunk
greeting for the herd and the player; mounting and dismounting with the trunk with the rider in front of the
head (decisions.riding "mount_up"): the trunk comes down, curls its tip into a step, lifts the rider in an arc
over the tusks to the neck seat, and back.

Each mount clip names per pose what the rider does (character.json spec game "rider", RIDER_PHASES); the scoop
anchor (character.json "mount" "points", seat_anchors.py) says where the step is in every
frame. Values are offsets from the stance at the clip's pose-style level (deutlich).
"""
from __future__ import annotations

RING = dict(drop=0.08, lean=4, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-6, 0, 0), trunk=(16, 0), trunk_lift=6,
            scoop=10, ears=(-6, 34), tail=(10, 0))   # facing out round the calves: head low, tusks forward


def alarm(body) -> list[dict]:
    """The lead animal's call: head and trunk up toward the danger, ears wide, a short hard blast, a forefoot
    stamps; the herd closes up meanwhile (the game)."""
    p = body.p
    return [
        p(drop=0.02, lean=-2, neck=(4, 0, 0), head=(10, 0, 0), trunk=(4, 0), trunk_lift=18, scoop=12, ears=(-6, 30),
          tail=(8, 0)),
        p(drop=0.04, lean=-4, withers=(3, 0, 0), neck=(6, 0, 0), head=(14, 0, 0), jaw=8, trunk=(6, 0), trunk_lift=26,
          scoop=24, ears=(-8, 38), tail=(14, 0)),
        p(drop=0.05, lean=-4, withers=(3, 0, 0), neck=(6, 0, 0), head=(15, 0, 0), jaw=20, trunk=(8, 0),
          trunk_lift=30, scoop=34, ears=(-10, 42), tail=(18, 0)),                         # the call
        p(drop=0.05, lean=-4, withers=(3, 0, 0), neck=(6, 0, 0), head=(14, 0, 0), jaw=16, trunk=(8, 0),
          trunk_lift=28, scoop=30, ears=(-10, 40), tail=(16, 0)),
        p(drop=0.04, lean=-3, neck=(3, 0, 0), head=(10, 0, 0), jaw=8, trunk=(6, 0), trunk_lift=20, scoop=16,
          ears=(-8, 36), tail=(12, 0), feet={"FL": (0.0, 0.3)}),                          # forefoot up
        p(drop=0.07, lean=2, head=(4, 0, 0), jaw=4, trunk=(4, 0), trunk_lift=12, scoop=8, ears=(-4, 30),
          tail=(8, 0)),                                                                    # stamp
        p(drop=0.05, lean=1, head=(4, 0, 0), trunk=(2, 0), trunk_lift=8, ears=(-4, 26), tail=(6, 0)),
        p(drop=0.03, head=(3, 0, 0), trunk=(2, 0), trunk_lift=4, ears=(-2, 20), tail=(4, 0)),
        p(drop=0.01, head=(1, 0, 0), ears=(0, 10)),
        p(),
    ]


def ring_in(body) -> list[dict]:
    p = body.p
    return [
        p(drop=0.03, lean=1, head=(-2, 0, 0), trunk=(6, 0), ears=(-2, 16), tail=(4, 0)),
        p(drop=0.06, lean=3, withers=(-2, 0, 0), neck=(-2, 0, 0), head=(-4, 0, 0), trunk=(12, 0), trunk_lift=4,
          scoop=6, ears=(-4, 28), tail=(8, 0)),
        p(**RING),
    ]


def ring(body) -> list[dict]:
    """The hold: the weight sways from foot to foot, a low rumble, the ears quiver."""
    p = body.p
    return [
        p(**RING),
        p(**{**RING, "roll": 1.5, "head": (-6, 0, 2), "ears": (-6, 36)}),
        p(**{**RING, "drop": 0.09, "jaw": 3}),
        p(**{**RING, "roll": -1.5, "head": (-6, 0, -2), "ears": (-6, 32)}),
    ]


def ring_out(body) -> list[dict]:
    p = body.p
    return [
        p(drop=0.05, lean=2, withers=(-1, 0, 0), head=(-3, 0, 0), trunk=(8, 0), ears=(-3, 20), tail=(6, 0)),
        p(drop=0.02, head=(-1, 0, 0), trunk=(3, 0), ears=(-1, 8), tail=(2, 0)),
        p(),
    ]


def greet(body) -> list[dict]:
    """The trunk reaches forward to the other's head, touches, curls briefly and draws back (herd and player)."""
    p = body.p
    reach = dict(lean=2, shift=0.04, head=(5, 0, 0), ears=(-4, 22))
    return [
        p(head=(2, 0, 0), trunk=(2, 0), trunk_lift=8, ears=(0, 12)),
        p(lean=1, head=(4, 0, 0), trunk=(0, 0), trunk_lift=14, scoop=6, ears=(-2, 16)),
        p(lean=2, shift=0.03, head=(5, 0, 0), trunk=(-2, 0), trunk_lift=20, scoop=12, ears=(-2, 20)),
        p(**reach, trunk=(-4, 0), trunk_lift=23, scoop=18, tail=(4, 6)),                  # touch
        p(**reach, trunk=(6, 4), trunk_lift=22, scoop=22, tail=(4, -6)),                  # curl
        p(**reach, trunk=(10, -4), trunk_lift=21, scoop=16, tail=(4, 4)),
        p(**reach, trunk=(6, 4), trunk_lift=22, scoop=18),
        p(lean=1, head=(4, 0, 0), trunk=(4, 0), trunk_lift=14, scoop=8, ears=(-2, 16)),      # withdraw
        p(head=(2, 0, 0), trunk=(2, 0), trunk_lift=8, ears=(0, 10)),
        p(head=(1, 0, 0), trunk_lift=3, ears=(0, 6)),
        p(ears=(0, 4)),
        p(),
    ]


# the lift's stations: the trunk down in front with its tip curled into a step, and the tip up over the head at
# the neck seat (the seat: character.json mount seat at_m)
PICKUP = dict(drop=0.05, lean=3, neck=(-2, 0, 0), head=(-8, 0, 0), trunk=(-6, 0), trunk_lift=16, scoop=30,
              ears=(0, 12), tail=(2, 0))
HANDOVER = dict(drop=0.02, lean=-3, withers=(2, 0, 0), neck=(6, 0, 0), head=(14, 0, 0), trunk=(22, 0), trunk_lift=40,
                scoop=26, ears=(-4, 20), tail=(4, 0))


def _toward(a: dict, b: dict, t: float) -> dict:
    """Pose parts between two stations (numbers and tuples blended)."""
    out = {}
    for key in set(a) | set(b):
        x, y = a.get(key, 0), b.get(key, 0)
        if isinstance(x, tuple) or isinstance(y, tuple):
            x = x if isinstance(x, tuple) else (0,) * len(y)
            y = y if isinstance(y, tuple) else (0,) * len(x)
            out[key] = tuple(u + (v - u) * t for u, v in zip(x, y))
        else:
            out[key] = x + (y - x) * t
    return out


LIFT = (0.0, 0.3, 0.6, 0.85, 1.0)        # the arc from the step to the seat, a share per pose


def mount_up(body) -> list[dict]:
    """The rider in front of the head: the trunk comes down and curls its tip into a step, the rider steps on,
    the trunk lifts them in an arc over the tusks to the neck seat, the rider climbs on, the trunk comes back."""
    p = body.p
    return [
        p(drop=0.02, lean=1, head=(-3, 0, 0), trunk=(-2, 0), trunk_lift=6, scoop=10, ears=(0, 8)),    # ground
        p(**_toward(PICKUP, {}, 0.3)),                                                              # ground
        p(**PICKUP),                                                                                # ground
        p(**{**PICKUP, "scoop": 34}),                                                               # scoop: on
        *(p(**_toward(PICKUP, HANDOVER, t)) for t in LIFT[1:]),                                     # scoop: arc
        p(**{**HANDOVER, "scoop": 20}),                                                             # seat: off
        p(**_toward(HANDOVER, {}, 0.5)),                                                            # seat
        p(**_toward(HANDOVER, {}, 0.8)),                                                            # seat
        p(),                                                                                        # seat
    ]


def dismount(body) -> list[dict]:
    """The way back: the trunk rises to the seat, the rider steps onto the scoop, the arc down over the tusks to
    the ground in front, the rider steps off, the trunk comes back."""
    p = body.p
    return [
        p(**_toward(HANDOVER, {}, 0.6)),                                                            # seat
        p(**{**HANDOVER, "scoop": 20}),                                                             # seat
        p(**HANDOVER),                                                                              # scoop: on
        *(p(**_toward(PICKUP, HANDOVER, t)) for t in reversed(LIFT[:-1])),                          # scoop: arc
        p(**{**PICKUP, "scoop": 24}),                                                               # ground: off
        p(**_toward(PICKUP, {}, 0.4)),                                                              # ground
        p(),                                                                                        # ground
    ]


# what the rider does in each pose of the mount clips (the riding system picks the rider's pose and anchor by
# it; user 2026-10-29, finer after the first stand-in stood stiffly): standing on the ground in front, a foot on
# the step, crouched on the step while lifted, climbing over onto the neck, settling into the seat, seated
RIDER_PHASES = ("ground", "step", "lift", "climb", "settle", "seat")
RIDER = {"mount_up": ["ground"] * 3 + ["step"] + ["lift"] * 3 + ["climb", "settle"] + ["seat"] * 3,
         "dismount": ["seat", "settle", "climb"] + ["lift"] * 4 + ["step"] + ["ground"] * 2}

# clip -> pose function; durations and the rest of each spec in character.json "animations"
CLIPS = {"alarm": alarm, "ring_in": ring_in, "ring": ring, "ring_out": ring_out, "greet": greet,
         "mount_up": mount_up, "dismount": dismount}
