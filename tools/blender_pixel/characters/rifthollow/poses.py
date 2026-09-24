"""Rifthollow pose library: rig stress tests (brief section 44) and animation key poses.

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Bone local axes (build_master aligns rolls): on spine and limb bones local Y
runs along the bone and local Z points forward, so rot X bends forward/back and
rot Z swings sideways. COG loc: local Y = up. IK_FOOT loc: local Z = up,
local Y = forward (verified: walk played backwards with the opposite sign).
"""
from __future__ import annotations

import math

STRESS_POSES = {
    "arms_raised": {
        "UPPERARM.L": {"rot": (0, 0, 150)}, "UPPERARM.R": {"rot": (0, 0, -150)},
        "FOREARM.L": {"rot": (0, 0, 20)}, "FOREARM.R": {"rot": (0, 0, -20)},
    },
    "deep_crouch": {
        "COG": {"loc": (0, -0.16, 0)},  # bone-space: COG points up, local -Y = down
        "SPINE": {"rot": (25, 0, 0)}, "CHEST": {"rot": (10, 0, 0)}, "NECK": {"rot": (-25, 0, 0)},
        "UPPERARM.L": {"rot": (-35, 0, 10)}, "UPPERARM.R": {"rot": (-35, 0, -10)},
    },
    "one_leg_lift": {
        "IK_FOOT.L": {"loc": (0, 0, 0.20)},  # IK_FOOT points -Y (forward); local Z = up? verified by render
        "COG": {"rot": (0, 0, 0)},
        "UPPERARM.R": {"rot": (0, 0, -40)},
    },
    "torso_twist": {
        "SPINE": {"rot": (0, 20, 0)}, "CHEST": {"rot": (0, 25, 0)}, "NECK": {"rot": (0, -15, 0)},
        "UPPERARM.L": {"rot": (40, 0, 0)}, "UPPERARM.R": {"rot": (-40, 0, 0)},
    },
    "jump_anticipation": {
        "COG": {"loc": (0, -0.10, 0), "scale": (1.08, 0.90, 1.08)},
        "SPINE": {"rot": (20, 0, 0)}, "HEAD": {"rot": (-10, 0, 0)},
        "UPPERARM.L": {"rot": (-50, 0, 15)}, "UPPERARM.R": {"rot": (-50, 0, -15)},
    },
    "attack_anticipation": {
        "SPINE": {"rot": (-8, -20, 0)}, "CHEST": {"rot": (0, -20, 0)},
        "UPPERARM.R": {"rot": (-70, 0, -60)}, "FOREARM.R": {"rot": (-60, 0, 0)},
        "UPPERARM.L": {"rot": (30, 0, 20)},
        "IK_FOOT.L": {"loc": (0, -0.08, 0)}, "IK_FOOT.R": {"loc": (0, 0.08, 0)},
    },
}


def reset_pose(rig) -> None:
    for pb in rig.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_euler = (0, 0, 0)
        pb.scale = (1, 1, 1)


def apply_pose(rig, pose: dict, reset: bool = True) -> None:
    if reset:
        reset_pose(rig)
    for bone, ch in pose.items():
        pb = rig.pose.bones[bone]
        pb.rotation_mode = "XYZ"
        if "rot" in ch:
            pb.rotation_euler = tuple(math.radians(a) for a in ch["rot"])
        if "loc" in ch:
            pb.location = ch["loc"]
        if "scale" in ch:
            pb.scale = ch["scale"]
