"""Glimmfalter pose parts (pure Python; keyed by actions.py).

Bone axes of the rig as built (creature_rig.roll_bone; .L = +X, the moth faces -Y):
- COG stands upright from the ground to the body: loc y lifts the whole moth (master metres).
- BODY points forward: rot x rears it up (head up), rot y rolls it.
- WING_* point straight out: rot x beats a wing up (both sides alike), rot z sweeps it back on the left
  and forward on the right, so a sweep is given per side.
- HEAD, ABDOMEN: rot x nods / curls up. ANTENNA.*: rot x raises it.
"""
from __future__ import annotations

HOVER_REAR = 58.0           # degrees the body rears up while it hovers (its wings then face the viewer)
HOVER_LIFT = 0.2            # master metres it hangs above the ground in the review postures
SIT_LIFT = 0.07             # master metres the sitting moth stands on its legs: its wings, folded to a roof,
                            # then rest on the ground like a tent's sides (lying flat they would reach through it)
BEAT_UP, BEAT_DOWN = 52.0, 40.0     # degrees of a wing at the top and at the bottom of its beat
TIP_LAG = 0.45              # the fore wing's outer part bends on by this share of the beat
HIND_SHARE = 0.8            # the hind wings beat this share of the fore wings' angle
ROOF_SWEEP, ROOF_DROP = 62.0, 28.0  # folded: the fore wings swept back and tilted down like a roof
ROOF_HIND_SWEEP = 30.0
ABDOMEN_HANG = 18.0         # degrees the abdomen hangs back while the body rears up
HIND_SWEEP_SHARE = 0.5      # a flight sweep takes the hind wings along by this share


def p(rear: float = 0.0, lift: float = 0.0, beat: float = 0.0, fold: float = 0.0, bank: float = 0.0, *,
      split: float = 0.0, sweep: float = 0.0, curl: float = 0.0, nod: float = 0.0, feel: float = 0.0) -> dict:
    """A pose: `rear` degrees the body rears up, `lift` master metres above the ground, `beat` from
    -1 (wings down) to 1 (wings up), `fold` from 0 (spread) to 1 (folded to a roof), `bank` degrees of
    roll (positive: the left wing down). Beside these: `split` = the left wing's beat ahead of the right
    one's (added on the left, taken off on the right: an uneven flutter), `sweep` = degrees both wing pairs
    are swept back in fast flight, `curl` / `nod` = degrees the abdomen curls up / the head nods beyond what
    the rearing gives them, `feel` = degrees the antennae rise."""
    drop = -ROOF_DROP * fold
    pose = {
        "COG": {"loc": (0.0, lift, 0.0)},
        "BODY": {"rot": (rear, bank, 0.0)},
        "ABDOMEN": {"rot": (-ABDOMEN_HANG * rear / HOVER_REAR + curl, 0.0, 0.0)},
        "HEAD": {"rot": (-0.25 * rear + nod, 0.0, 0.0)},
    }
    for side, sign in ((".L", 1.0), (".R", -1.0)):
        own = max(-1.0, min(1.0, beat + sign * split))
        angle = (BEAT_UP if own >= 0.0 else BEAT_DOWN) * own
        pose["WING_FORE" + side] = {"rot": (angle + drop, 0.0, sign * (ROOF_SWEEP * fold + sweep))}
        pose["WING_FORE_TIP" + side] = {"rot": (angle * TIP_LAG, 0.0, 0.0)}
        pose["WING_HIND" + side] = {"rot": (angle * HIND_SHARE + drop, 0.0,
                                            sign * (ROOF_HIND_SWEEP * fold + sweep * HIND_SWEEP_SHARE))}
        if feel:
            pose["ANTENNA" + side] = {"rot": (feel, 0.0, 0.0)}
    return pose


def lifted(pose: dict, lift: float) -> dict:
    """The pose held `lift` master metres higher (a clip's flight lift, which the game takes off again)."""
    x, y, z = pose["COG"]["loc"]
    return {**pose, "COG": {**pose["COG"], "loc": (x, y + lift, z)}}
