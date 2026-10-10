"""Writes the elementals' shared rig and preview clips into a figure's character.json.

    python3 tools/blender_pixel/elementals/rig.py elemental_earth

"rig_setup" comes from layout.py (one bone per part), "layers" (the free hands) too, and "animations"
from clips.py: the shared clips, the two attacks of the figure's "element" and the free hands' own
pictures, each with the hands' spots per pose ("hands_m"). All of it is generated, never edited in the
JSON.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS))
from elementals import clips, layout  # noqa: E402


def write(creature: str) -> dict:
    path = TOOLS / "characters" / creature / "character.json"
    raw = path.read_text()
    char = json.loads(raw)
    faults = clips.check(char["element"])
    if faults:
        raise SystemExit("the clips break their rules:\n" + "\n".join(faults))
    char["rig_setup"] = layout.rig_setup()
    char["layers"] = {layer: {"objects": [f"{char['prefix']}_GEO_{layer}"]} for layer in layout.HAND_LAYERS}
    char["animations"] = clips.specs(char["prefix"], char["element"], char["source_model"]["real_scale"])
    path.write_text(json.dumps(char, indent=1, ensure_ascii=raw.isascii()) + "\n")
    return {"creature": creature, "bones": len(char["rig_setup"]["bones"]), "clips": len(char["animations"]), "poses": sum(len(a["sample_frames"]) for a in char["animations"].values())}


if __name__ == "__main__":
    print("ELEMENTAL_RIG", json.dumps(write(sys.argv[1])))
