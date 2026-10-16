"""Flame elemental Blender Actions (keying in tools/blender_pixel/creature_actions.py).

Every elemental moves on the shared rig (tools/blender_pixel/elementals/layout.py), so its motions
are those of elementals/clips.py (the shared clips and flame's two attacks): functions of time, sampled at
the 100 ms beat into one key pose per exported frame.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402
import creature_fx  # noqa: E402
from elementals import clips, fx_flame, poses  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())
METRES = poses.master_scale(HERE)

ACTION_KEYS = {spec["action"]: ca.keyed(clips.clip(name, CHAR["element"], METRES)) for name, spec in CHAR["animations"].items()}


def build_all(rig, style: dict | None = None) -> list[str]:
    rig_keys, fx_keys = {}, {}
    for action, keys in ACTION_KEYS.items():
        rig_keys[action], fx_keys[action] = ca.split_fx(keys)
    fx_flame.build(CHAR, rig.parent, METRES)
    return ca.build_all(rig, HERE, rig_keys, style) + creature_fx.build_fx_actions(CHAR, fx_keys)
