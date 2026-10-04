"""Contact sheet of a prop set's sprites (the last step of `prop_sets.build`)."""
from __future__ import annotations

from pathlib import Path

SHEET_SCALE = 3
SHEET_WIDTH = 1500
SHEET_GROUND = (86, 112, 74, 255)
SHEET_PAD = 8
SHEET_LABEL = 12
SHEET_LABEL_COLOUR = (235, 235, 215)
SHEET_GLYPH_PX = 6        # label width per character


def sheet(name: str, prefix: str, built: dict, folder: Path) -> Path:
    """All sprites of the set `name` at SHEET_SCALE, bottom-aligned rows, with
    their ids (without the id `prefix`)."""
    from PIL import Image, ImageDraw
    images = [(stem, Image.open(b["path"]).convert("RGBA")) for stem, b in sorted(built.items())]
    rows, row, x = [], [], SHEET_PAD
    for stem, image in images:
        w = max(image.width * SHEET_SCALE, len(stem) * SHEET_GLYPH_PX)
        if row and x + w + SHEET_PAD > SHEET_WIDTH:
            rows.append(row)
            row, x = [], SHEET_PAD
        row.append((stem, image, x))
        x += w + SHEET_PAD
    rows.append(row)
    heights = [max(im.height for _, im, _ in r) * SHEET_SCALE + SHEET_LABEL + 2 * SHEET_PAD for r in rows]
    result = Image.new("RGBA", (SHEET_WIDTH, sum(heights)), SHEET_GROUND)
    draw = ImageDraw.Draw(result)
    y = 0
    for r, h in zip(rows, heights):
        for stem, image, x in r:
            big = image.resize((image.width * SHEET_SCALE, image.height * SHEET_SCALE), Image.NEAREST)
            result.alpha_composite(big, (x, y + h - SHEET_LABEL - SHEET_PAD - big.height))
            draw.text((x, y + h - SHEET_LABEL - 2), stem.removeprefix(prefix + "_"), fill=SHEET_LABEL_COLOUR)
        y += h
    path = folder / f"sheet_{name}.png"
    result.save(path)
    return path
