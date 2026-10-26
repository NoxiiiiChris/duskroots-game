"""Firnhauer Blender Actions (keying in tools/blender_pixel/creature_actions.py).

Rig gate (2026-10-25): the stance every clip stands on and the stress poses. Gaits, idles and the other clips
come after the gate. Pose parts, bone axes, the stance and the gate's poses: poses.py (the calf keys the same
poses on its own rig, characters/firnhauer_calf/actions.py).

A rig without rig_setup.plan (the first build, before plan_measure.py has measured it) keys both clips on the
rig's rest pose: the plan is what the stance is made from.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

poses, = ca.local_modules(HERE, ["poses"])
CHAR = json.loads((HERE / "character.json").read_text())
PREFIX = CHAR["prefix"]
ANIMS = CHAR["animations"]
PLANNED = "plan" in CHAR["rig_setup"]


def action_keys() -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}."""
    if not PLANNED:
        return {ANIMS["stance"]["action"]: ca.keyed([{}]),
                ANIMS["rig_stress"]["action"]: ca.keyed([{}] * len(ANIMS["rig_stress"]["sample_frames"]))}
    body = poses.Body(CHAR)
    return {ANIMS["stance"]["action"]: ca.keyed([body.p()]),
            ANIMS["rig_stress"]["action"]: ca.keyed(poses.stress_poses(body))}


def planned_frames() -> dict[str, list[int]]:
    """Action name -> key frames whose feet the legs must reach (checked after the build: creature_rig.ik_misses)."""
    if not PLANNED:
        return {}
    return {ANIMS[clip]["action"]: ANIMS[clip]["sample_frames"] for clip in ("stance", "rig_stress")}


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, action_keys(), style)
