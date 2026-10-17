"""The Riftweave's drawn bed on the texel grid, its layer lines moved to where the guide has them.

Usage: bed_fit.py <bed drawing> <guide json of bed_guide.py> <out dir>

Codex keeps the guide's layers but moves their lines by up to a few dozen pixels, and a socket
must not sit on a line. So the lines are read from the drawing (the darkest row near each
expected line), every layer is stretched to its guide height while the picture is still large
and soft, and only then is it reduced to the grid in a few flat tones.
Writes bed.png (texels), bed.json (the lines) and preview.png (x2).
"""
import json
import sys
from pathlib import Path

from PIL import Image

TONES = 10                      # per layer
SEARCH = 0.06                   # a line is looked for within this share of the height round its place
DARKEN = 0.75                   # the bed stays behind bright discs (the mockups' value)


def drawn_lines(raw: Image.Image, expected: list, texel_height: int) -> list:
    """The rows (raw pixels) of the dark seams between layers."""
    grey = raw.convert("L").resize((1, raw.height), Image.BOX)
    rows = list(grey.get_flattened_data())
    reach = round(SEARCH * raw.height)
    found = []
    for line in expected:
        centre = round(line * raw.height / texel_height)
        window = range(max(1, centre - reach), min(raw.height - 1, centre + reach))
        # the seam is the sharpest drop into dark: the row darker than both rows a little away
        found.append(min(window, key=lambda y: rows[y] * 2 - rows[max(0, y - 12)] - rows[min(raw.height - 1, y + 12)]))
    return found


def main() -> None:
    raw = Image.open(sys.argv[1]).convert("RGB")
    guide = json.loads(Path(sys.argv[2]).read_text())
    out = Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    width, height = guide["texels"]
    found = drawn_lines(raw, guide["lines"], height)
    wanted = [round(line * raw.height / height) for line in guide["lines"]]
    fitted = Image.new("RGB", raw.size)
    for top, bottom, new_top, new_bottom in zip([0] + found, found + [raw.height], [0] + wanted, wanted + [raw.height]):
        band = raw.crop((0, top, raw.width, bottom)).resize((raw.width, new_bottom - new_top), Image.LANCZOS)
        fitted.paste(band, (0, new_top))
    reduced = fitted.resize((width, height), Image.BOX)
    small = Image.new("RGB", (width, height))
    edges = [0] + guide["lines"] + [height]
    for top, bottom in zip(edges, edges[1:]):   # a layer keeps its own tones: one palette for all greys the stone brown
        band = reduced.crop((0, top, width, bottom)).quantize(TONES, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
        small.paste(band.convert("RGB"), (0, top))
    small = small.point(lambda value: int(value * DARKEN))
    small.save(out / "bed.png")
    (out / "bed.json").write_text(json.dumps({"texels": [width, height], "lines": guide["lines"]}))
    small.resize((width * 2, height * 2), Image.NEAREST).save(out / "preview.png")
    print("lines drawn at", [round(y * height / raw.height) for y in found], "moved to", guide["lines"])


if __name__ == "__main__":
    main()
