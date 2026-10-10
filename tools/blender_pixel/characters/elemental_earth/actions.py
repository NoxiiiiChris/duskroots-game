"""Earth elemental Blender Actions (keying in tools/blender_pixel/creature_actions.py).

Every elemental moves on the shared rig (tools/blender_pixel/elementals/layout.py), so its motions
are the shared ones of elementals/poses.py: functions of time, sampled at the 100 ms beat into one key
pose per exported frame.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402
from elementals import poses  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())
METRES = poses.master_scale(HERE)

ACTION_KEYS = {spec["action"]: ca.keyed(poses.clip(name, spec["frame_durations_ms"], METRES))
               for name, spec in CHAR["animations"].items() if name in poses.MOTIONS}


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, ACTION_KEYS, style)
