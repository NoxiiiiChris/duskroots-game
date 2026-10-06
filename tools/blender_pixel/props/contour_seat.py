"""Seat check: does a prop sprite's bottom contour lie on the ground?

    python3 tools/blender_pixel/props/contour_seat.py [--ids ruin_rubble,bp_rock_20] [--categories rock,ruin] [--strict]

A prop has to sit IN the ground like the rocks do. The standing cover roots
its rim tufts on the ground under the sprite's bottom contour
(`GroundCoverProps._rim`), so a contour that hangs a few centimetres up (a
lifted, tilted or bevelled model) stays uncovered where the cover is short:
stone's pebbles are 2-4 px. Measured against the stone biome's cover check
(`game/tests/capture_cover_props.gd`, 2026-10-02, 74 props; it fails below
50 % of the foot covered):

    SEATED  median <= 3 cm and upper quartile <= 4.5 cm   45 props, foot 67-95 %
    CHECK   neither seated nor hanging                    19 props, foot 52-88 %
    HANGS   median above 5 cm, or no contour near the     10 props, foot 30-69 %,
            ground at all                                 all five failures

A texel row is 3.4 cm of true height, so CHECK is within a row of the
ground: the cover check decides there (tall props get taller rim tufts).

Per sprite: the true height above the ground of every column's lowest solid
texel, from the depth map in the normal map's alpha (the maths of
`GroundCoverProps.true_point` and `_depth_at`; every column like the cover
check's foot, where the rim itself roots a tuft every second one). Columns
higher than `FLOAT_M` (crowns, overhangs, stacked blocks) are not part of
the foot, as in the cover. Reads the registry and the runtime sprites, needs
no Blender; exit 1 when a checked sprite HANGS, with `--strict` (new low
props: rubble, low rocks) when one is not SEATED.
"""
from __future__ import annotations

import argparse
import json
import math
import statistics
import sys

from PIL import Image

from world_props import ELEVATION_DEG, REGISTRY, REPO

# Limits (m): the contour's median and upper quartile of a seated prop, and
# the median a hanging one exceeds.
SEATED_MEDIAN_M = 0.03
SEATED_UPPER_M = 0.045
UPPER_SHARE = 0.75
HANG_MEDIAN_M = 0.05
SEATED, CHECK, HANGS = "SEATED", "CHECK", "HANGS"
# Twins of the game's constants: GroundCoverProps.RIM_FLOAT,
# PropGroundNest.ALPHA_SOLID, CardinalFacing.VIEW_SIN and VIEW_COS.
FLOAT_M = 0.15
ALPHA_SOLID = 0.5
VIEW_SIN = math.sin(math.radians(ELEVATION_DEG))
VIEW_COS = math.cos(math.radians(ELEVATION_DEG))
# Hard-based props standing on the ground; trees, bushes and plants spread
# roots and leaves over it, paving (`flat`) lies on it.
CATEGORIES = ("rock", "ruin")
STANDING_LAYER = "main"
RES = "res://"
ALPHA_MAX = 255
NEIGHBOURS = ((1, 0), (-1, 0), (0, 1), (0, -1))
CM = 100.0


def _alpha(res_path: str) -> Image.Image:
    return Image.open(REPO / "game" / res_path[len(RES):]).convert("RGBA").getchannel("A")


def _depth_at(depth, size: tuple[int, int], x: int, y: int) -> float:
    """Depth alpha of a texel; an outline texel takes its farthest neighbour's."""
    own = depth[x, y]
    if own > 0:
        return own / ALPHA_MAX
    around = [depth[x + dx, y + dy] for dx, dy in NEIGHBOURS
              if 0 <= x + dx < size[0] and 0 <= y + dy < size[1]]
    around = [alpha for alpha in around if alpha > 0]
    return min(around) / ALPHA_MAX if around else 0.0


def contour_heights(prop: dict) -> list[float]:
    """True height (m) above the ground of each column's lowest solid texel."""
    sprite = _alpha(prop["texture"])
    depth = _alpha(prop["normal_texture"])
    if depth.size != sprite.size:
        raise ValueError(f"{prop['id']}: sprite {sprite.size} and normal map {depth.size} differ in size")
    solid, alpha = sprite.load(), depth.load()
    width, height = sprite.size
    # The quad's rows stand taller than its texels are wide (WorldPropScatter.row_metres).
    row = prop["world_height_m"] / height / VIEW_COS
    heights = []
    for x in range(width):
        bottom = next((y for y in range(height - 1, -1, -1) if solid[x, y] >= ALPHA_SOLID * ALPHA_MAX), -1)
        if bottom < 0:
            continue
        share = _depth_at(alpha, depth.size, x, bottom)
        if share <= 0.0:
            continue
        above_anchor = (prop["anchor_px"][1] - bottom - 1) * row
        toward = prop["depth_origin_m"] - (1.0 - share) * prop["depth_m"] - above_anchor * VIEW_SIN
        heights.append(above_anchor + VIEW_SIN * toward)
    return heights


def _verdict(median: float, upper: float) -> str:
    if median > HANG_MEDIAN_M:
        return HANGS
    if median <= SEATED_MEDIAN_M and upper <= SEATED_UPPER_M:
        return SEATED
    return CHECK


def seat(prop: dict) -> dict:
    """Verdict of the standing contour, with its median and upper quartile
    (m; absent when no column lies within FLOAT_M of the ground)."""
    standing = sorted(h for h in contour_heights(prop) if h <= FLOAT_M)
    if not standing:
        return {"verdict": HANGS}
    median = statistics.median(standing)
    upper = standing[min(len(standing) - 1, int(len(standing) * UPPER_SHARE))]
    return {"median": median, "upper": upper, "verdict": _verdict(median, upper)}


def checked(prop: dict, prefixes: list[str], categories: list[str]) -> bool:
    if prop.get("layer") != STANDING_LAYER or prop.get("flat") or not prop.get("depth_m") or not prop.get("normal_texture"):
        return False
    if prefixes:
        return any(prop["id"].startswith(prefix) for prefix in prefixes)
    return prop.get("category") in categories


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--ids", default="", help="comma separated id prefixes (any category; standing props with a depth map)")
    parser.add_argument("--categories", default=",".join(CATEGORIES), help="comma separated categories when no ids are given")
    parser.add_argument("--strict", action="store_true", help="fail on every sprite that is not SEATED")
    args = parser.parse_args()
    prefixes = [part for part in args.ids.split(",") if part]
    categories = [part for part in args.categories.split(",") if part]
    props = [prop for prop in json.loads(REGISTRY.read_text())["props"] if checked(prop, prefixes, categories)]
    if not props:
        parser.error("no standing prop with a depth map matches")
    counts = {SEATED: 0, CHECK: 0, HANGS: 0}
    for prop in sorted(props, key=lambda entry: entry["id"]):
        result = seat(prop)
        counts[result["verdict"]] += 1
        measured = (f"median {result['median'] * CM:5.1f} cm  upper {result['upper'] * CM:5.1f} cm" if "median" in result
                    else "no contour near the ground")
        print(f"{prop['id']:<40} {measured}  {result['verdict']}")
    print(f"{len(props)} sprites: {counts[SEATED]} seated, {counts[CHECK]} to check in the cover, {counts[HANGS]} hang")
    sys.exit(1 if counts[HANGS] or (args.strict and counts[CHECK]) else 0)


if __name__ == "__main__":
    main()
