#!/usr/bin/env python3
"""Bring a generated ability icon sheet onto a true pixel grid with few colours.

An image model paints soft edges, glow and an uneven pixel pitch. This step
makes real pixel art of each picture: the sheet's grid is measured from its
key-colour gutters, every picture is reduced to a small palette without
dither, and each cell of the target grid takes the colour most of its area
has. The result is a plain sheet of the pictures at one pixel per art pixel
(for wheel_mockup.py with --gutter 0) and an enlarged copy for the eye. Hand
repair and the tone slots follow (Documentation/plan/ability-icons.md §7);
nothing written here is shipped.

Usage:
    python3 tools/ability_icons/snap.py SHEET --grid 3x3 --art 24 --out OUT.png
        [--key ff00ff] [--colours 8] [--zoom 8]
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

from wheel_mockup import picture_spans

ZOOM_GAP = 2                # art pixels between pictures on the enlarged copy
PAPER = (20, 24, 30)


def snap_picture(picture: Image.Image, art: int, colours: int) -> Image.Image:
    """`picture` as art x art pixels: flat colours, each cell its majority colour."""
    flat = picture.quantize(colors=colours, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    palette = flat.getpalette()
    snapped = Image.new("RGB", (art, art))
    put = snapped.load()
    step_x, step_y = picture.width / art, picture.height / art
    for j in range(art):
        for i in range(art):
            cell = flat.crop((round(i * step_x), round(j * step_y), max(round((i + 1) * step_x), round(i * step_x) + 1),
                              max(round((j + 1) * step_y), round(j * step_y) + 1)))
            counts = cell.histogram()
            index = counts.index(max(counts))
            put[i, j] = (palette[index * 3], palette[index * 3 + 1], palette[index * 3 + 2])
    return snapped


def plain_pictures(sheet: Image.Image, cols: int, rows: int) -> list[Image.Image]:
    """The pictures of a plain sheet (equal squares, no gutters) in reading order."""
    art = sheet.width // cols
    if sheet.size != (cols * art, rows * art):
        raise SystemExit(f"a plain sheet of {cols}x{rows} squares does not measure {sheet.size}")
    return [sheet.crop((col * art, row * art, (col + 1) * art, (row + 1) * art)) for row in range(rows) for col in range(cols)]


def enlarged(pictures: list[Image.Image], cols: int, zoom: int) -> Image.Image:
    """Equal square `pictures` in rows of `cols` on paper, with hard pixels: the copy for the eye."""
    rows = -(-len(pictures) // cols)
    pitch = pictures[0].width + ZOOM_GAP
    large = Image.new("RGB", ((cols * pitch + ZOOM_GAP) * zoom, (rows * pitch + ZOOM_GAP) * zoom), PAPER)
    for index, picture in enumerate(pictures):
        large.paste(picture.resize((picture.width * zoom, picture.height * zoom), Image.NEAREST),
                    ((index % cols * pitch + ZOOM_GAP) * zoom, (index // cols * pitch + ZOOM_GAP) * zoom))
    return large


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheet", type=Path)
    parser.add_argument("--grid", default="3x3", help="pictures on the sheet, COLSxROWS")
    parser.add_argument("--key", default="ff00ff", help="key colour of the gutters, hex")
    parser.add_argument("--art", type=int, default=24, help="art pixels along a picture's edge")
    parser.add_argument("--colours", type=int, default=8, help="colours a picture is reduced to")
    parser.add_argument("--zoom", type=int, default=8, help="enlargement of the copy for the eye")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    cols, rows = (int(part) for part in args.grid.lower().split("x"))
    sheet = Image.open(args.sheet).convert("RGB")
    key = tuple(int(args.key[k:k + 2], 16) for k in (0, 2, 4))
    across, down = picture_spans(sheet, cols, rows, 0.0, key)
    plain = Image.new("RGB", (cols * args.art, rows * args.art))
    pictures = [snap_picture(sheet.crop((round(left), round(top), round(right), round(bottom))), args.art, args.colours)
                for top, bottom in down for left, right in across]
    for index, snapped in enumerate(pictures):
        plain.paste(snapped, (index % cols * args.art, index // cols * args.art))
    large = enlarged(pictures, cols, args.zoom)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    plain.save(args.out)
    large_path = args.out.with_name(args.out.stem + "_large.png")
    large.save(large_path)
    print(args.out, plain.size, large_path, large.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
