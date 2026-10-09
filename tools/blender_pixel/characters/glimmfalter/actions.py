"""Glimmfalter Blender Actions (keying in tools/blender_pixel/creature_actions.py).

Every pose is built by `poses.p` from a few named angles on the rest pose (the moth lying flat with
spread wings): how far the body rears up, how high it hangs, where the wings stand in their beat.
Pose parts and bone axes: poses.py.
"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

# its own helpers, loaded fresh from this folder (another character's poses may be cached in a live session)
(poses,) = ca.local_modules(HERE, ["poses"])
_p = poses.p

# --- POSTURES (rig gate only, never exported to the game): the rest pose, then the postures the clips
# will be built from: hovering upright with the wings level, at the top and at the bottom of a beat,
# sitting with the wings folded to a roof, sitting with them half open, and a banked hover.
POSTURE_POSES = [
    {},
    _p(rear=poses.HOVER_REAR, lift=poses.HOVER_LIFT, beat=0.0),
    _p(rear=poses.HOVER_REAR, lift=poses.HOVER_LIFT, beat=1.0),
    _p(rear=poses.HOVER_REAR, lift=poses.HOVER_LIFT, beat=-1.0),
    _p(fold=1.0),
    _p(fold=0.45),
    _p(rear=poses.HOVER_REAR, lift=poses.HOVER_LIFT, beat=0.4, bank=18.0),
]

ACTION_KEYS = {
    "GLIMMFALTER_POSTURES": ca.keyed(POSTURE_POSES),
}


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, ACTION_KEYS, style)
