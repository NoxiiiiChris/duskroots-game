"""The guide Codex draws the Riftweave's bed over: the soil layers, fitted to the root layer.

Usage: bed_guide.py <roots.json of root_mask.py> <guide png>

The layers are the tree's rings, so every line between two layers runs midway between two
rows of sockets and no socket sits on a line. Writes the guide (flat bands, 1440 x 960) and
<guide>.json with the lines in texels.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

BANDS = ((112, 72, 44), (78, 52, 58), (44, 58, 84), (16, 22, 40))   # topsoil, earth, stone, the deep
LINE = (0, 0, 0)
ROW_OF = {"core": 0, "seam": 2, "ancient": 4}   # sockets that share a layer with a ring: the seams with ring II


def layer_lines(table: dict, rings: dict) -> list:
    """The y (texels) of the lines between layers: ring I | ring II and seams | ring III | the deep."""
    lowest, highest = {}, {}
    for key, (_, y) in table["sockets"].items():
        head = key.split(".")[0]
        layer = ROW_OF[head] if head in ROW_OF else rings[key]
        lowest[layer] = max(lowest.get(layer, y), y)
        highest[layer] = min(highest.get(layer, y), y)
    return [round((lowest[layer] + highest[layer + 1]) / 2) for layer in (1, 2, 3)]


def main() -> None:
    table = json.loads(Path(sys.argv[1]).read_text())
    target = Path(sys.argv[2])
    # A node's ring is its row in the drawing: rows from the top are core, I, II, seams, III, the Ancients.
    heights = sorted({y for key, (_, y) in table["sockets"].items() if key.split(".")[0] not in ROW_OF})
    rows = []
    for y in heights:
        if not rows or y - rows[-1][-1] > 20:
            rows.append([y])
        else:
            rows[-1].append(y)
    ring_of_y = {y: ring + 1 for ring, row in enumerate(rows) for y in row}
    rings = {key: ring_of_y[y] for key, (_, y) in table["sockets"].items() if key.split(".")[0] not in ROW_OF}
    lines = layer_lines(table, rings)
    scale = table["screen_pixels_per_texel"]
    width, height = (side * scale for side in table["texels"])
    guide = Image.new("RGB", (width, height), BANDS[0])
    draw = ImageDraw.Draw(guide)
    for band, top in zip(BANDS[1:], lines):
        draw.rectangle((0, top * scale, width, height), fill=band)
    for top in lines:
        draw.line((0, top * scale, width, top * scale), fill=LINE, width=4)
    guide.save(target)
    target.with_suffix(".json").write_text(json.dumps({"lines": lines, "texels": table["texels"]}))
    print(target, lines)


if __name__ == "__main__":
    main()
