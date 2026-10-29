"""The Firnhauer's hurt, recovery and lying clips, keyed pose by pose (pure Python; actions.py keys them).
User decisions 2026-10-29 (character.json decisions.clips "end_built"): hurt (a short flinch) and hurt_heavy
(a stagger with a snort) for light and hard blows; death (wild adults) to the knees, then onto the right flank;
exhausted (tamed adults, who never die) sagging onto the belly in, a hold and a laboured getting up, its lying
posture shared with the rest package's lying down; recovering as a tired idle of its own.

The lying postures were picked on a test sheet (user 2026-10-29): belly posture A (forelegs folded under the
chest) and the right flank with the upper legs bent down to the snow. The belly posture drops the body until the
IK folds the legs under it; the roll onto the flank turns the whole figure about the body's middle
(creature_reach.Legs.rigid) and lowers it, the legs keeping the shape the pose gave them. Values are offsets
from the stance at the clip's pose-style level; a lying depth is divided by it (_exact) so the body reaches the
snow and no further. A foot that moves on the ground is lifted on the way, so it never slides.
"""
from __future__ import annotations

import creature_reach as cr

BELLY_DROP = 1.5          # adult master m below the stance: the belly comes down onto the snow
FLANK_ROLL = -85.0        # deg: onto the right flank (creature_reach.world_rotation: + rolls onto the left side)
# lying, the trunk would hang far below the ground: it is raised forward to lie along the snow (the trunk's
# ground guard curls it at most 20 degrees more)
TRUNK_LYING = dict(trunk=(8, 0), trunk_lift=16)
# kneeling on the forelegs, the front comes down this far forward (deg) with the head held up: more lean put the
# tusks below the snow beyond the head's ground guard (30 degrees; first build 2026-10-29)
KNEEL_LEAN = 8


def hurt(body) -> list[dict]:
    """A light blow: the head flinches back, the ears lay back, the trunk jerks up, then it shakes it off."""
    p = body.p
    return [
        p(drop=0.03, lean=-3, shift=-0.03, withers=(2, 0, 0), head=(8, 0, 0), jaw=6, trunk=(10, 0), trunk_lift=6,
          ears=(12, -6), tail=(8, 0)),
        p(drop=0.05, lean=-2, shift=-0.04, head=(5, 0, 2), jaw=4, trunk=(8, 4), ears=(14, -8), tail=(6, 4)),
        p(drop=0.03, lean=-1, head=(2, 0, 0), trunk=(4, 0), ears=(8, 0), tail=(3, 0)),
        p(drop=0.01, ears=(2, 4)),
    ]


def hurt_heavy(body) -> list[dict]:
    """A hard blow: thrown back and to its right, it staggers, sags with a snort and steadies itself."""
    p = body.p
    return [
        p(drop=0.06, lean=-5, shift=-0.08, roll=-3, withers=(4, 0, 0), neck=(4, 0, 2), head=(12, 0, 4), jaw=10,
          trunk=(14, 6), trunk_lift=10, ears=(16, -10), tail=(12, 6)),
        p(drop=0.1, lean=-4, shift=-0.1, roll=-5, withers=(3, 0, -2), neck=(2, 0, 4), head=(8, 0, 8), jaw=8,
          trunk=(10, 10), trunk_lift=6, ears=(14, -8), tail=(10, 10)),
        p(drop=0.12, lean=-2, shift=-0.06, roll=-4, head=(2, 0, 6), jaw=4, trunk=(6, 6), ears=(10, -4), tail=(6, 6)),
        p(drop=0.14, lean=1, roll=-2, withers=(-2, 0, 0), head=(-4, 0, 2), jaw=6, trunk=(2, 0), scoop=-6,
          ears=(6, 4), tail=(4, 0)),                                                       # sag, snort
        p(drop=0.1, roll=1, head=(-2, 0, -2), jaw=2, trunk=(4, -4), ears=(4, 8), tail=(2, -4)),
        p(drop=0.05, roll=0.5, head=(0, 0, -1), trunk=(2, 0), ears=(2, 6)),
        p(drop=0.01),
    ]


TIRED = dict(drop=0.06, lean=2, withers=(-2, 0, 0), neck=(-4, 0, 0), head=(-8, 0, 0), trunk=(-2, 0), scoop=-4,
             ears=(8, -4), tail=(-2, 0))   # recovering: the head hangs lower than in the base idle


def recovering(body) -> list[dict]:
    """Tired after exhaustion: slow deep breaths with the head low, once a snort."""
    p = body.p
    return [
        p(**TIRED),
        p(**{**TIRED, "drop": 0.05, "withers": (-1, 0, 0), "head": (-7, 0, 0)}),            # breathing in
        p(**{**TIRED, "drop": 0.04, "withers": (0, 0, 0), "head": (-6, 0, 1), "ears": (6, -2)}),
        p(**{**TIRED, "drop": 0.05, "head": (-7, 0, 1)}),
        p(**{**TIRED, "drop": 0.07, "withers": (-3, 0, 0), "head": (-9, 0, 0)}),            # breathing out
        p(**{**TIRED, "drop": 0.06, "head": (-5, 0, 0), "jaw": 6, "trunk": (4, 0), "trunk_lift": 6,
             "ears": (4, 2)}),                                                              # snort
        p(**{**TIRED, "drop": 0.07, "head": (-8, 0, -1)}),
        p(**{**TIRED, "drop": 0.07, "withers": (-3, 0, 0), "head": (-9, 0, -1)}),
    ]


def _exact(body, metres: float) -> float:
    """A lying or kneeling depth the rig shows as named at any pose-style level (Body.p scales offsets by its
    amp): a lying body must reach the snow, not sink below it. A rig of other proportions than the adult's
    (the calf: a lower belly against its legs) scales it by its character.json pose_fit lying_depth."""
    return metres * float(body.char.get("pose_fit", {}).get("lying_depth", 1.0)) / body.amp


# belly posture A (user pick 2026-10-29 on the test sheet, over the forelegs stretched forward): the forelegs
# folded under the chest, the hind legs drawn back (the long thighs cannot fold tight enough to keep the hind
# feet under the belly: out of reach on the first test)
BELLY_FEET = {"FL": (0.2, 0.0), "FR": (0.2, 0.0), "HL": (-0.75, 0.0), "HR": (-0.75, 0.0)}
# lying on the right flank (user pick: the upper legs bent down to the snow, not sticking out stiffly): each
# foot (inward, forward, up) on the belly posture before the figure is turned; inward of a left leg turns
# toward the ground once the figure lies on its right side
FLANK_FEET = {"FL": (1.9, 0.2, 0.0), "HL": (1.9, -0.75, 0.0), "FR": (-0.3, 0.2, 0.0), "HR": (-0.3, -0.75, 0.0)}
FLANK_SINK = 0.7          # adult master m the body's middle comes down from the belly as it rolls onto the flank


def belly(body, **parts) -> dict:
    """The belly posture A with some parts changed (head, ears, breath)."""
    base = dict(drop=_exact(body, BELLY_DROP), head=(-6, 0, 0), **TRUNK_LYING, ears=(6, 4), tail=(-4, 0),
                feet=BELLY_FEET)
    return body.p(**{**base, **parts})


def _blend(a: dict, b: dict, t: float) -> dict:
    return {limb: tuple(x + (y - x) * t for x, y in zip((0.0, *a[limb]) if len(a[limb]) == 2 else a[limb],
                                                      (0.0, *b[limb]) if len(b[limb]) == 2 else b[limb]))
            for limb in a}


def rolled(body, share: float, **parts) -> dict:
    """The belly posture rolled `share` of the way onto the right flank about the body's middle, lowered as
    it goes, the upper legs coming down to the snow; off the ground plane (the ground guards do not fit it)."""
    plan = body.char["rig_setup"]["plan"]
    pose = belly(body, feet=_blend(BELLY_FEET, FLANK_FEET, share), **parts)
    sunk = -pose["COG"]["loc"][1]           # the COG's way down from the rest (the stance and the belly drop)
    middle = (plan["pivot"][0], plan["pivot"][1], plan["pivot"][2] - sunk)
    turned = body.legs.rigid(pose, cr.world_rotation(roll=FLANK_ROLL * share), middle,
                             (0.0, 0.0, -FLANK_SINK * share * body.scale))
    return {**turned, cr.OFF_GROUND: True}


def death(body) -> list[dict]:
    """Wild adults: it falters, the forelegs buckle to the knees, the hind legs give, it sinks onto the belly and
    rolls heavily onto its right flank; the game holds the last pose."""
    p = body.p
    return [
        p(drop=0.05, lean=2, head=(-4, 0, 0), trunk=(-2, 0), ears=(10, -6), tail=(-4, 0)),          # falter
        p(drop=_exact(body, 0.35), lean=8, withers=(-4, 0, 0), neck=(-2, 0, 0), head=(2, 0, 0), trunk=(2, 0),
          trunk_lift=4, ears=(12, -8), tail=(-4, 0), feet={"FL": (0.1, 0.12), "FR": (0.1, 0.12)}),   # buckling
        p(drop=_exact(body, 0.7), lean=KNEEL_LEAN, withers=(-2, 0, 0), neck=(4, 0, 0), head=(12, 0, 0),
          **TRUNK_LYING, ears=(14, -8), tail=(-4, 0), feet={"FL": (0.2, 0.0), "FR": (0.2, 0.0)}),    # knees
        p(drop=_exact(body, 0.72), lean=KNEEL_LEAN, withers=(-2, 0, 0), neck=(4, 0, 0), head=(10, 0, 0),
          **TRUNK_LYING, ears=(14, -10), tail=(-4, 0), feet={"FL": (0.2, 0.0), "FR": (0.2, 0.0)}),
        p(drop=_exact(body, 1.1), lean=6, head=(-2, 0, 0), **TRUNK_LYING, ears=(12, -8), tail=(-4, 0),
          feet={"FL": (0.2, 0.0), "FR": (0.2, 0.0), "HL": (-0.5, 0.2), "HR": (-0.5, 0.2)}),          # hind give
        belly(body, ears=(12, -8)),                                                                # belly
        rolled(body, 0.2, ears=(12, -8)),
        rolled(body, 0.45, head=(-2, 0, 0), ears=(14, -10)),
        rolled(body, 0.75, head=(0, 0, 0), ears=(14, -10), tail=(-6, 0)),
        rolled(body, 1.0, head=(-2, 0, 0), ears=(16, -12), tail=(-6, 0)),                          # on the flank
        rolled(body, 1.0, head=(-4, 0, 0), jaw=4, ears=(16, -12), tail=(-6, 0)),                   # last breath
        rolled(body, 1.0, head=(-5, 0, 0), ears=(18, -12), tail=(-8, 0)),
        rolled(body, 1.0, head=(-5, 0, 0), ears=(18, -14), tail=(-8, 0)),                          # still
    ]


EXHAUSTED = dict(head=(-10, 0, 0), ears=(14, -10), tail=(-6, 0))   # the hold: the head and trunk in the snow


def exhausted_in(body) -> list[dict]:
    """Tamed adults: the strength gives out, the forelegs fold first, then the hind legs, onto the belly."""
    p = body.p
    return [
        p(drop=0.05, lean=1, head=(-4, 0, 0), trunk=(-2, 0), ears=(10, -4), tail=(-4, 0)),           # sway
        p(drop=_exact(body, 0.25), lean=4, roll=2, head=(-2, 0, 0), ears=(12, -6), tail=(-4, 0),
          feet={"FL": (0.08, 0.12), "FR": (0.08, 0.12)}),                                          # front gives
        p(drop=_exact(body, 0.6), lean=KNEEL_LEAN, neck=(4, 0, 0), head=(12, 0, 0), **TRUNK_LYING, ears=(12, -8),
          tail=(-4, 0), feet={"FL": (0.2, 0.0), "FR": (0.2, 0.0)}),                                # knees
        p(drop=_exact(body, 0.62), lean=KNEEL_LEAN, neck=(4, 0, 0), head=(10, 0, 0), **TRUNK_LYING, ears=(12, -8),
          tail=(-4, 0), feet={"FL": (0.2, 0.0), "FR": (0.2, 0.0)}),
        p(drop=_exact(body, 1.1), lean=6, head=(-2, 0, 0), **TRUNK_LYING, ears=(12, -8), tail=(-4, 0),
          feet={"FL": (0.2, 0.0), "FR": (0.2, 0.0), "HL": (-0.5, 0.2), "HR": (-0.5, 0.2)}),          # hind sink
        belly(body, **EXHAUSTED),
    ]


def exhausted(body) -> list[dict]:
    """The hold the game keeps: heavy breaths, the chest rising and falling, a puff."""
    return [
        belly(body, **EXHAUSTED),
        belly(body, **EXHAUSTED, drop=_exact(body, BELLY_DROP - 0.03), withers=(2, 0, 0)),         # breathing in
        belly(body, **EXHAUSTED, drop=_exact(body, BELLY_DROP + 0.01), withers=(-1, 0, 0), jaw=4),  # puff
        belly(body, **EXHAUSTED, withers=(-1, 0, 0)),
    ]


def exhausted_out(body) -> list[dict]:
    """A laboured getting up: the forelegs push the chest up while the rump stays at its lying height (a
    steeper rise sank it lower and folded the hind legs out of reach: first build 2026-10-29), the hind legs
    step in and push, the forefeet step back onto the stance."""
    p = body.p
    return [
        belly(body, head=(0, 0, 0), ears=(8, 0), tail=(-4, 0)),
        p(drop=_exact(body, 1.25), lean=-3, head=(4, 0, 0), **TRUNK_LYING, ears=(8, 0), tail=(-2, 0),
          feet=BELLY_FEET),                                                                        # front pushes
        p(drop=_exact(body, 1.0), lean=-6, head=(6, 0, 0), trunk=(6, 0), trunk_lift=8, ears=(6, 2), tail=(0, 0),
          feet=BELLY_FEET),
        p(drop=_exact(body, 0.6), lean=-8, head=(4, 0, 0), trunk=(4, 0), trunk_lift=4, ears=(6, 2),
          feet={"FL": (0.2, 0.0), "FR": (0.2, 0.0), "HL": (-0.35, 0.2), "HR": (-0.35, 0.2)}),       # hind step in
        p(drop=_exact(body, 0.3), lean=-4, head=(2, 0, 0), trunk=(2, 0), ears=(4, 4),
          feet={"FL": (0.2, 0.0), "FR": (0.2, 0.0)}),                                              # hind push
        p(drop=0.15, lean=-1, head=(1, 0, 0), ears=(2, 4), feet={"FL": (0.1, 0.12), "FR": (0.1, 0.12)}),  # fore step
        p(drop=0.05, ears=(2, 4)),
        p(),
    ]


# clip -> pose function; durations and the rest of each spec in character.json "animations"
CLIPS = {"hurt": hurt, "hurt_heavy": hurt_heavy, "recovering": recovering, "death": death,
         "exhausted_in": exhausted_in, "exhausted": exhausted, "exhausted_out": exhausted_out}
