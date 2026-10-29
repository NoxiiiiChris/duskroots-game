"""The Firnhauer's frost attacks, keyed pose by pose (pure Python; actions.py keys them). User decisions
2026-10-29 (character.json decisions.clips "frost_built"): frost_breath as in, a hold the game keeps while the
breath streams from the trunk and out; ice_spikes rams both tusks down onto the snow ahead, where the line of
spikes starts. Both are the body only: the frost cloud, the ice crust and the spikes are modelled effects of
the FX package, the crystals' brighter glow comes with the glow light.

The tusks cannot go into the ground: the rig's ground guard (rig_setup.ground_guards) lifts the head until the
tusks clear it, because a sprite has no ground to hide them behind; they strike the surface and the effect's
snow burst covers the contact. Values are offsets from the stance at the clip's pose-style level (deutlich).
"""
from __future__ import annotations

# the breath streaming forward from the trunk: frost_breath_in ends here, the hold sways round it
BREATH = dict(drop=0.05, lean=2, withers=(-1, 0, 0), neck=(1, 0, 0), head=(4, 0, 0), trunk=(-2, 0), trunk_lift=16,
              scoop=20, ears=(6, 12), tail=(8, 0))


def frost_breath_in(body) -> list[dict]:
    """The head lifts, a deep breath swells the chest, then the trunk aims straight ahead."""
    p = body.p
    return [
        p(drop=0.02, lean=-1, head=(4, 0, 0), trunk=(4, 0), trunk_lift=8, ears=(-2, 14), tail=(4, 0)),
        p(drop=0.03, lean=-2, withers=(2, 0, 0), neck=(3, 0, 0), head=(6, 0, 0), trunk=(6, 0), trunk_lift=16,
          scoop=10, ears=(-4, 22), tail=(8, 0)),
        p(drop=0.01, lean=-3, withers=(3, 0, 0), neck=(4, 0, 0), head=(8, 0, 0), trunk=(4, 0), trunk_lift=20,
          scoop=16, ears=(-6, 28), tail=(10, 0)),                                           # breath in
        p(**BREATH),                                                                      # aim
    ]


def frost_breath(body) -> list[dict]:
    """The hold: the breath streams, the trunk sweeps slowly a little to either side, the body leans into it."""
    p = body.p
    return [
        p(**BREATH),
        p(**{**BREATH, "neck": (1, 0, 2), "head": (4, 0, 3), "trunk": (-2, 6), "scoop": 22, "lean": 3}),
        p(**{**BREATH, "scoop": 24, "lean": 3}),
        p(**{**BREATH, "neck": (1, 0, -2), "head": (4, 0, -3), "trunk": (-2, -6), "scoop": 22, "lean": 3}),
    ]


def frost_breath_out(body) -> list[dict]:
    """The breath runs out, the trunk sinks back."""
    p = body.p
    return [
        p(drop=0.03, lean=1, head=(2, 0, 0), trunk=(2, 0), trunk_lift=8, scoop=8, ears=(2, 10), tail=(4, 0)),
        p(drop=0.01, head=(1, 0, 0), trunk=(2, 0), trunk_lift=2, ears=(0, 6), tail=(2, 0)),
        p(),
    ]


def ice_spikes(body) -> list[dict]:
    """The head rears high, the trunk curls out of the way, both tusks come down onto the snow ahead (the
    impact: the line of spikes), stay a moment and pull free."""
    p = body.p
    return [
        p(drop=0.02, lean=-2, withers=(2, 0, 0), neck=(4, 0, 0), head=(10, 0, 0), trunk=(10, 0), trunk_lift=10,
          ears=(-4, 24), tail=(6, 0)),                                                      # wind up
        p(lean=-4, withers=(4, 0, 0), neck=(6, 0, 0), head=(16, 0, 0), jaw=6, trunk=(16, 0), trunk_lift=16,
          scoop=12, ears=(-8, 32), tail=(12, 0)),                                          # high
        p(lean=-4, withers=(4, 0, 0), neck=(6, 0, 0), head=(17, 0, 0), jaw=8, trunk=(20, 0), trunk_lift=16,
          scoop=16, ears=(-8, 34), tail=(12, 0)),
        p(drop=0.08, lean=3, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-8, 0, 0), trunk=(18, 0), trunk_lift=12,
          ears=(2, 26), tail=(8, 0)),                                                      # coming down
        p(drop=0.16, lean=7, withers=(-6, 0, 0), neck=(-8, 0, 0), head=(-20, 0, 0), jaw=4, trunk=(22, 0),
          trunk_lift=14, scoop=16, ears=(8, 20), tail=(14, 0)),                            # the tusks strike
        p(drop=0.16, lean=7, withers=(-6, 0, 0), neck=(-8, 0, 0), head=(-21, 0, 0), jaw=4, trunk=(22, 2),
          trunk_lift=14, scoop=16, ears=(8, 22), tail=(10, 0)),
        p(drop=0.1, lean=4, withers=(-3, 0, 0), neck=(-4, 0, 0), head=(-10, 0, 0), trunk=(14, 0), trunk_lift=8,
          ears=(4, 16), tail=(6, 0)),                                                      # pull free
        p(drop=0.05, lean=1, head=(-2, 0, 0), trunk=(6, 0), ears=(2, 10), tail=(2, 0)),
        p(drop=0.02, head=(1, 0, 0), ears=(0, 6)),
        p(),
    ]


# clip -> pose function; durations and the rest of each spec in character.json "animations"
CLIPS = {"frost_breath_in": frost_breath_in, "frost_breath": frost_breath, "frost_breath_out": frost_breath_out,
         "ice_spikes": ice_spikes}
