"""The guide Codex draws the Riftweave's root system over: sockets and connections.

Usage: root_guide.py <worktree> <unused out dir> <guide png>
The guide is 1440 x 960 (720 x 480 art pixels); its top edge is the ground's surface.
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


def connections() -> list:
    """Every root as a polyline in guide pixels, with the key of the node it feeds."""
    positions = p.layout()
    lines = []
    for branch, entry, parent, _ in p.edges():
        key = f"{branch}.{entry['id']}"
        end = positions[key]
        if parent == "core":
            lines.append((key, [positions["core"], (end[0], TRUNK_Y), end]))
        else:
            lines.append((key, [positions[f"{branch}.{parent}"], end]))
    for i in range(5):  # a seam grows from the nearest ring II node of both strands
        x = m.W // 2 + round((i - 2) * p.COLUMN)
        left, right = m.BRANCH_ORDER[i], m.BRANCH_ORDER[i + 1]
        for parent in (f"{left}.{m.DATA['branches'][left]['nodes'][2]['id']}", f"{right}.{m.DATA['branches'][right]['nodes'][1]['id']}"):
            lines.append((f"seam.{i}", [positions[parent], (x, p.SEAM_Y)]))
    first, last = m.BRANCH_ORDER[0], m.BRANCH_ORDER[5]
    lines.append(("seam.5", [positions[f"{first}.{m.DATA['branches'][first]['nodes'][1]['id']}"], (34, p.SEAM_Y)]))
    lines.append(("seam.5", [positions[f"{last}.{m.DATA['branches'][last]['nodes'][2]['id']}"], (m.W - 34, p.SEAM_Y)]))
    return [(key, [(x, y - TOP) for x, y in points]) for key, points in lines]


def sockets() -> list:
    positions = p.layout()
    found = [(x, y - TOP, 30) for x, y in positions.values()]
    found += [(m.W // 2 + round((i - 2) * p.COLUMN), p.SEAM_Y - TOP, 32) for i in range(5)]
    found += [(34, p.SEAM_Y - TOP, 32), (m.W - 34, p.SEAM_Y - TOP, 32)]
    found += [(150 + i * 163, p.ANCIENT_Y - TOP, 31) for i in range(8)]
    return found


def main() -> None:
    guide = Image.new("RGB", SIZE, (255, 0, 255))
    draw = ImageDraw.Draw(guide)
    lines = connections()
    for _, points in lines:
        draw.line(points, fill=(0, 0, 0), width=6)
    for x, y, radius in sockets():
        draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=(0, 255, 255))
    guide.save(GUIDE)
    GUIDE.with_suffix(".json").write_text(json.dumps({"top": TOP, "lines": lines}))
    print(GUIDE)


if __name__ == "__main__":
    main()
