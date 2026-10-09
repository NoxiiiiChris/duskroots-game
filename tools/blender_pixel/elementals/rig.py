"""Writes the elementals' shared rig and preview clips into a figure's character.json.

    python3 tools/blender_pixel/elementals/rig.py elemental_earth

"rig_setup" comes from layout.py (one bone per part), the rig gate's preview clips ("animations":
idle, assemble, strike) from poses.py; both are the same for every element, so they are generated,
never edited in the JSON. A figure's own clips, once the user has decided the clip list, stay in its
character.json beside them.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
from elementals import layout, poses  # noqa: E402


def write(creature: str) -> dict:
    path = TOOLS / "characters" / creature / "character.json"
    raw = path.read_text()
    char = json.loads(raw)
    char["rig_setup"] = layout.rig_setup()
    char["animations"] = {**char.get("animations", {}), **poses.specs(char["prefix"])}
    path.write_text(json.dumps(char, indent=1, ensure_ascii=raw.isascii()) + "\n")
    return {"creature": creature, "bones": len(char["rig_setup"]["bones"]), "clips": list(char["animations"])}


if __name__ == "__main__":
    print("ELEMENTAL_RIG", json.dumps(write(sys.argv[1])))
