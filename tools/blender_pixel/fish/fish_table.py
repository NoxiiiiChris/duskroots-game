"""The fish kinds' table for the game, `game/data/creatures/fish.json` (fish F2, plain Python).

Each kind's depth band (user 2026-10-25: after its real model; a band is a share of the water column at
the fish's place, so the bands close up in shallow water and spread in a deep lake) and how far its body
reaches above (its back) and below (its belly) the axis the export's pivot stands on (export_fish.pivot),
measured on the kind's anatomy without its fins. The game's FishSwim keeps the belly clear of the bed and
lets the back break the surface in wading water (user 2026-10-25).

Where each kind lives (fish F3, the waters table, user 2026-10-25): the waters it is planned in, the climates of
the ground round them, its group's size, whether it keeps to deep water and whether it is rare; and its export's
forms, the first (plain) morph first, from which a group takes its one form (FishHabitat).

    python3 tools/blender_pixel/fish/fish_table.py           # writes the table
    python3 tools/blender_pixel/fish/fish_table.py --check   # fails when the written one is stale
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import anatomy  # noqa: E402
import duskroot  # noqa: E402

REPO = Path(__file__).resolve().parents[3]
TABLE = REPO / "game/data/creatures/fish.json"
EXPORTS = REPO / "game/assets/runtime/creatures"
VERSION = "v1"
SCHEMA = 2
# The bands as shares of the water column, from the surface down (user 2026-10-25: thirds).
BANDS = {"surface": [0.0, 1.0 / 3.0], "middle": [1.0 / 3.0, 2.0 / 3.0], "bottom": [2.0 / 3.0, 1.0]}
# Each kind's band after its real model (user 2026-10-25).
BAND_OF = {
    "rudd": "surface", "grayling": "surface", "lantern": "surface",
    "trout": "middle", "perch": "middle", "pike": "middle", "cave_tetra": "middle", "veil": "middle",
    "carp": "bottom", "wels": "bottom", "sturgeon": "bottom", "bullhead": "bottom", "cave_loach": "bottom",
}
# The waters a kind is planned in (FishHabitat): a brook above the lakes' level, open water that flows, still
# open water, a crater, sinkhole or mountain lake, a cave's lakes and brooks.
STREAM, RIVER, LAKE, SPECIAL, CAVE = "stream", "river", "lake", "special", "cave"
CLIMATES = ["grass", "grove", "forest", "stone", "snow", "desert", "swamp", "ash"]
# The waters table (user 2026-10-25): waters, climates round them (none: any), group size [least, most], deep
# water only, rare (the large predators and the sturgeon, alone), a school (6 to 12, F4 keeps it together), a
# predator (it hunts and eats smaller fish with its snap, never the player; user 2026-10-24/26).
HABITAT = {
    "trout": {"waters": [STREAM, RIVER], "climates": ["stone", "grove", "ash"], "group": [2, 3]},
    "grayling": {"waters": [STREAM, RIVER], "climates": ["grass", "grove", "desert"], "group": [2, 4]},
    "bullhead": {"waters": [STREAM, RIVER], "climates": ["stone", "grove", "forest"], "group": [1, 2]},
    "rudd": {"waters": [LAKE, RIVER], "climates": ["grass", "grove", "swamp"], "group": [6, 12], "school": True},
    "perch": {"waters": [LAKE, RIVER], "climates": ["stone", "grass", "grove"], "group": [3, 5]},
    "carp": {"waters": [LAKE, RIVER], "climates": ["grass", "forest", "swamp"], "group": [2, 3]},
    "pike": {"waters": [LAKE], "climates": ["stone", "snow", "forest"], "group": [1, 1], "deep": True, "rare": True,
             "predator": True},
    "wels": {"waters": [LAKE], "climates": ["swamp", "forest", "grass"], "group": [1, 1], "deep": True, "rare": True,
             "predator": True},
    "sturgeon": {"waters": [LAKE], "climates": [c for c in CLIMATES if c != "desert"], "group": [1, 1], "deep": True,
                 "rare": True},
    "cave_tetra": {"waters": [CAVE], "climates": [], "group": [6, 12], "school": True},
    "cave_loach": {"waters": [CAVE], "climates": [], "group": [1, 3]},
    "lantern": {"waters": [SPECIAL], "climates": [], "group": [6, 12], "school": True},
    "veil": {"waters": [SPECIAL], "climates": [], "group": [1, 2]},
}
# Stations along the body the contour is read at, and the metres' precision written.
STATIONS = 200
DIGITS = 4


def reach(kind: duskroot.Kind) -> tuple[float, float]:
    """The body's reach above and below its axis (m): its deepest dorsal and ventral contour."""
    body = anatomy.Body(kind.anatomy)
    stations = [i / STATIONS for i in range(STATIONS + 1)]
    return max(body.top(s) for s in stations), max(body.bottom(s) for s in stations)


def forms(name: str) -> list[str]:
    """The forms of a kind's export (its library.json), the first (plain) morph first."""
    library = json.loads((EXPORTS / f"fish_{name}" / VERSION / "library.json").read_text())
    return list(library["forms"])


def table() -> dict:
    kinds = {}
    for name, kind in sorted(duskroot.KINDS.items()):
        back, belly = reach(kind)
        habitat = HABITAT[name]
        kinds[f"fish_{name}"] = {"band": BAND_OF[name], "back_m": round(back, DIGITS), "belly_m": round(belly, DIGITS),
                                 "forms": forms(name), "waters": habitat["waters"], "climates": habitat["climates"],
                                 "group": habitat["group"], "deep": habitat.get("deep", False),
                                 "rare": habitat.get("rare", False), "school": habitat.get("school", False),
                                 "predator": habitat.get("predator", False)}
    return {"schema": SCHEMA, "source": "tools/blender_pixel/fish/fish_table.py", "bands": BANDS, "kinds": kinds}


def text(data: dict) -> str:
    return json.dumps(data, indent=1, sort_keys=True) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--check", action="store_true", help="fail when the written table is stale")
    args = parser.parse_args()
    fresh = text(table())
    if args.check:
        current = TABLE.read_text() if TABLE.exists() else ""
        if current != fresh:
            print(f"FISH TABLE: {TABLE.relative_to(REPO)} is stale; run tools/blender_pixel/fish/fish_table.py")
            return 1
        print("FISH TABLE: current")
        return 0
    TABLE.write_text(fresh)
    print(f"Written: {TABLE.relative_to(REPO)} ({len(duskroot.KINDS)} kinds)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
