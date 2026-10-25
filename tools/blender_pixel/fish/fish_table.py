"""The fish kinds' table for the game, `game/data/creatures/fish.json` (fish F2, plain Python).

Each kind's depth band (user 2026-10-25: after its real model; a band is a share of the water column at
the fish's place, so the bands close up in shallow water and spread in a deep lake) and how far its body
reaches above (its back) and below (its belly) the axis the export's pivot stands on (export_fish.pivot),
measured on the kind's anatomy without its fins. The game's FishSwim keeps the belly clear of the bed and
lets the back break the surface in wading water (user 2026-10-25).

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
SCHEMA = 1
# The bands as shares of the water column, from the surface down (user 2026-10-25: thirds).
BANDS = {"surface": [0.0, 1.0 / 3.0], "middle": [1.0 / 3.0, 2.0 / 3.0], "bottom": [2.0 / 3.0, 1.0]}
# Each kind's band after its real model (user 2026-10-25).
BAND_OF = {
    "rudd": "surface", "grayling": "surface", "lantern": "surface",
    "trout": "middle", "perch": "middle", "pike": "middle", "cave_tetra": "middle", "veil": "middle",
    "carp": "bottom", "wels": "bottom", "sturgeon": "bottom", "bullhead": "bottom", "cave_loach": "bottom",
}
# Stations along the body the contour is read at, and the metres' precision written.
STATIONS = 200
DIGITS = 4


def reach(kind: duskroot.Kind) -> tuple[float, float]:
    """The body's reach above and below its axis (m): its deepest dorsal and ventral contour."""
    body = anatomy.Body(kind.anatomy)
    stations = [i / STATIONS for i in range(STATIONS + 1)]
    return max(body.top(s) for s in stations), max(body.bottom(s) for s in stations)


def table() -> dict:
    kinds = {}
    for name, kind in sorted(duskroot.KINDS.items()):
        back, belly = reach(kind)
        kinds[f"fish_{name}"] = {"band": BAND_OF[name], "back_m": round(back, DIGITS), "belly_m": round(belly, DIGITS)}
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
