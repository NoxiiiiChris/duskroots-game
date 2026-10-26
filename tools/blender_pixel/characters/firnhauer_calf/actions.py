"""Firnhauer calf Blender Actions (keying in tools/blender_pixel/creature_actions.py).

Rig gate (2026-10-25): the calf has the adult's bone scheme on guide points of its own
(characters/firnhauer/rig_scheme.py) and keys the adult's poses (characters/firnhauer/poses.py) on its rig,
their distances scaled by CALF_SCALE (user 2026-10-25: the adult's pose and gait modules at scale 0.42).

A rig without rig_setup.plan (the first build, before plan_measure.py has measured it) keys every clip on the
rig's rest pose: the plan is what the stance is made from.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

poses, = ca.local_modules(HERE.parent / "firnhauer", ["poses"])
CHAR = json.loads((HERE / "character.json").read_text())
ANIMS = CHAR["animations"]
PLANNED = "plan" in CHAR["rig_setup"]
GATE_CLIPS = ("stance", "rig_stress")
CALF_SCALE = 0.42           # the calf's distances against the adult's: 1.1 m against 2.6 m at the shoulder


def action_keys() -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}."""
    if not PLANNED:
        return {ANIMS[clip]["action"]: ca.keyed([{}] * len(ANIMS[clip]["sample_frames"])) for clip in GATE_CLIPS}
    body = poses.Body(CHAR, CALF_SCALE)
    return {ANIMS["stance"]["action"]: ca.keyed([body.p()]),
            ANIMS["rig_stress"]["action"]: ca.keyed(poses.stress_poses(body))}


def planned_frames() -> dict[str, list[int]]:
    """Action name -> key frames whose feet the legs must reach (checked after the build: creature_rig.ik_misses)."""
    if not PLANNED:
        return {}
    return {ANIMS[clip]["action"]: ANIMS[clip]["sample_frames"] for clip in GATE_CLIPS}


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, action_keys(), style)
