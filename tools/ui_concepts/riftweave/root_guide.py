"""The guide Codex draws the Riftweave's root system over: sockets and connections.

Usage: root_guide.py <worktree> <unused out dir> <guide png>
The guide is 1440 x 960 (720 x 480 art pixels); its top edge is the ground's surface.
Beside it goes <guide>.json: every socket and every root by the tree model's ids, which
`tools/riftweave/root_mask.py` reads to tell the drawing's sockets and veins apart.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import tree_mockups as m
import tree_mockups_r3 as p

GUIDE = Path(sys.argv[3])
SIZE = (1440, 960)
TOP = p.SURFACE             # page y of the guide's top edge
TRUNK_Y = 342
TWIN_APPROACH = (36, 62)    # where a twin root turns towards its socket, from the socket's centre
TWIN_RIM = (25, 17)         # where it meets the rim (the socket's radius is 30)
EDGE_SEAM_X = 34            # the sixth seam stands at both screen edges
ANCIENT_X = (150, 163)      # first sealed socket and their spacing


def seam_id(i: int) -> str:
    """The tree model's id of the seam between strand i and the next one."""
    return f"seam.{m.BRANCH_ORDER[i]}|{m.BRANCH_ORDER[(i + 1) % len(m.BRANCH_ORDER)]}"


def ring_two(branch: str, index: int) -> str:
    return f"{branch}.{m.DATA['branches'][branch]['nodes'][index]['id']}"


def sockets() -> dict:
    """Every socket's (x, y, radius) in guide pixels by its key; the sixth seam stands twice."""
    found = {key: (x, y - TOP, 30) for key, (x, y) in p.layout().items()}
    for i in range(5):
        found[seam_id(i)] = (m.W // 2 + round((i - 2) * p.COLUMN), p.SEAM_Y - TOP, 32)
    found[seam_id(5) + ":west"] = (EDGE_SEAM_X, p.SEAM_Y - TOP, 32)
    found[seam_id(5) + ":east"] = (m.W - EDGE_SEAM_X, p.SEAM_Y - TOP, 32)
    for i in range(8):
        found[f"ancient.{i}"] = (ANCIENT_X[0] + i * ANCIENT_X[1], p.ANCIENT_Y - TOP, 31)
    return found


def connections() -> list:
    """Every root as (socket it feeds, socket it grows from, polyline in guide pixels)."""
    places = sockets()
    lines = []
    for branch, entry, parent, _ in p.edges():
        key = f"{branch}.{entry['id']}"
        end = places[key]
        if parent == "core":
            lines.append((key, "core", [places["core"][:2], (end[0], TRUNK_Y - TOP), end[:2]]))
            continue
        start = places[f"{branch}.{parent}"]
        if len(entry["from"]) > 1:
            # Two roots feed this node: each comes down on its parent's side and stops at the
            # socket's rim, so their veins never meet (a node opens when any parent is taken).
            side = -1 if start[0] < end[0] else 1
            lines.append((key, f"{branch}.{parent}",
                          [start[:2], (end[0] + side * TWIN_APPROACH[0], end[1] - TWIN_APPROACH[1]),
                           (end[0] + side * TWIN_RIM[0], end[1] - TWIN_RIM[1])]))
        else:
            lines.append((key, f"{branch}.{parent}", [start[:2], end[:2]]))
    for i in range(5):  # a seam grows from the nearest ring II node of both strands
        for parent in (ring_two(m.BRANCH_ORDER[i], 2), ring_two(m.BRANCH_ORDER[i + 1], 1)):
            lines.append((seam_id(i), parent, [places[parent][:2], places[seam_id(i)][:2]]))
    for side, parent in ((":west", ring_two(m.BRANCH_ORDER[0], 1)), (":east", ring_two(m.BRANCH_ORDER[5], 2))):
        lines.append((seam_id(5) + side, parent, [places[parent][:2], places[seam_id(5) + side][:2]]))
    return lines


def main() -> None:
    guide = Image.new("RGB", SIZE, (255, 0, 255))
    draw = ImageDraw.Draw(guide)
    lines = connections()
    for _, _, points in lines:
        draw.line(points, fill=(0, 0, 0), width=6)
    places = sockets()
    for x, y, radius in places.values():
        draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=(0, 255, 255))
    guide.save(GUIDE)
    GUIDE.with_suffix(".json").write_text(json.dumps({
        "top": TOP, "size": SIZE, "sockets": places,
        "roots": [{"to": key, "from": parent, "line": points} for key, parent, points in lines]}))
    print(GUIDE)


if __name__ == "__main__":
    main()
