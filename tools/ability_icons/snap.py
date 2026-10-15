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

The cells split each picture evenly by default. `--mesh ppa` takes the pixel
borders proper-pixel-art finds instead (the model's own, uneven pitch) and
fits them to exactly --art cells: while there are too many, the narrowest cell
merges with its narrower neighbour; while there are too few, the widest is
split in half (user 2026-10-15). It needs the pinned package through uv.

Usage:
    python3 tools/ability_icons/snap.py SHEET --grid 3x3 --art 24 --out OUT.png
        [--key ff00ff] [--colours 8] [--zoom 8]
    uv run --no-project --with proper-pixel-art==2.0.0 python tools/ability_icons/snap.py SHEET ... --mesh ppa
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

from wheel_mockup import picture_spans

ZOOM_GAP = 2                # art pixels between pictures on the enlarged copy
PAPER = (20, 24, 30)
PPA_PIN = "proper-pixel-art==2.0.0"  # the release --mesh ppa was measured with (2026-10-15)
EDGE_SLIVER = 0.5           # a measured border nearer a picture edge than this share of the median cell joins the edge

Lines = list[int]


def even_lines(length: int, cells: int) -> Lines:
    """Cell borders of an even split of `length` pixels into `cells` cells."""
    step = length / cells
    return [round(i * step) for i in range(cells + 1)]


def fit_lines(lines: list[float], length: int, cells: int) -> tuple[Lines, int]:
    """Measured cell borders brought to exactly `cells` cells over 0..`length`, and the count measured.

    Borders closer to an edge than EDGE_SLIVER of the median cell join that edge. Then the narrowest cell merges
    with its narrower neighbour while there are too many cells, and the widest is split in half while there are
    too few.
    """
    inner = sorted(x for x in lines if 0 < x < length)
    widths = [b - a for a, b in zip([0.0] + inner, inner + [float(length)])]
    sliver = EDGE_SLIVER * sorted(widths)[len(widths) // 2]
    borders = [0.0] + [x for x in inner if sliver <= x <= length - sliver] + [float(length)]
    measured = len(borders) - 1
    while len(borders) - 1 > cells:
        widths = [b - a for a, b in zip(borders, borders[1:])]
        k = widths.index(min(widths))
        if k == 0 or (k < len(widths) - 1 and widths[k + 1] < widths[k - 1]):
            del borders[k + 1]
        else:
            del borders[k]
    while len(borders) - 1 < cells:
        widths = [b - a for a, b in zip(borders, borders[1:])]
        k = widths.index(max(widths))
        borders.insert(k + 1, (borders[k] + borders[k + 1]) / 2)
    return [round(x) for x in borders], measured


def ppa_lines(picture: Image.Image) -> tuple[list[float], list[float]]:
    """The pixel borders proper-pixel-art finds in `picture`, in picture pixels (x, then y)."""
    try:
        from proper_pixel_art import pixelate
    except ImportError:
        raise SystemExit(f"--mesh ppa needs {PPA_PIN}: uv run --no-project --with {PPA_PIN} "
                         "python tools/ability_icons/snap.py ...") from None
    result = pixelate(picture)
    lines_x, lines_y = result.mesh
    return [x / result.upscale_factor for x in lines_x], [y / result.upscale_factor for y in lines_y]


def snap_picture(picture: Image.Image, art: int, colours: int,
                 lines: tuple[Lines, Lines] | None = None) -> Image.Image:
    """`picture` as art x art pixels: flat colours, each cell its majority colour.

    `lines` are the art + 1 cell borders along x and y; without them the picture is split evenly.
    """
    flat = picture.quantize(colors=colours, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    palette = flat.getpalette()
    snapped = Image.new("RGB", (art, art))
    put = snapped.load()
    xs, ys = lines or (even_lines(picture.width, art), even_lines(picture.height, art))
    for j in range(art):
        for i in range(art):
            cell = flat.crop((xs[i], ys[j], max(xs[i + 1], xs[i] + 1), max(ys[j + 1], ys[j] + 1)))
            counts = cell.histogram()
            index = counts.index(max(counts))
            put[i, j] = (palette[index * 3], palette[index * 3 + 1], palette[index * 3 + 2])
    return snapped


def ppa_snap(picture: Image.Image, art: int, colours: int, number: int) -> Image.Image:
    """`snap_picture` on proper-pixel-art's borders fitted to art x art cells; reports what was measured."""
    measured_x, measured_y = ppa_lines(picture)
    xs, found_x = fit_lines(measured_x, picture.width, art)
    ys, found_y = fit_lines(measured_y, picture.height, art)
    print(f"picture {number}: ppa {found_x}x{found_y} cells -> {art}x{art}")
    return snap_picture(picture, art, colours, (xs, ys))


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
    parser.add_argument("--mesh", choices=("even", "ppa"), default="even",
                        help="cell borders: an even split, or proper-pixel-art's borders fitted to --art cells")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    cols, rows = (int(part) for part in args.grid.lower().split("x"))
    sheet = Image.open(args.sheet).convert("RGB")
    key = tuple(int(args.key[k:k + 2], 16) for k in (0, 2, 4))
    across, down = picture_spans(sheet, cols, rows, 0.0, key)
    plain = Image.new("RGB", (cols * args.art, rows * args.art))
    crops = [sheet.crop((round(left), round(top), round(right), round(bottom))) for top, bottom in down for left, right in across]
    if args.mesh == "ppa":
        pictures = [ppa_snap(crop, args.art, args.colours, number) for number, crop in enumerate(crops, 1)]
    else:
        pictures = [snap_picture(crop, args.art, args.colours) for crop in crops]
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
