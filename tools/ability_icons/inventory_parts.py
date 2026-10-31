#!/usr/bin/env python3
"""Cut the inventory's glass rims out of generated sheet N2 for the concept, with the pixel rework.

The sheet holds five pieces of the bronze thread (prompts/inventory_v1.md). Generated,
then pixel rework (Documentation/plan/ability-icons.md): the image's own grid is uneven,
so a snap leaves flecks on straight runs and breaks the small studs. What is taken from
the sheet is each thread's profile (the most common column or row of its run, so flecks
vote themselves out) and its tones; the studs and diamonds are set again on whole texels
in those tones, to the geometry the briefing names. A long edge repeats that one profile,
so a corner and its edge cannot step. Only the rims are art: the glass under them is the
tint the game lays by itself. One texel is one screen pixel at HUD scale 2, like the
wheel's sockets and the discs they frame. Nothing here enters game/: the runtime version
comes with the user's review of the look (I3).

  inventory_parts.py SHEET OUT [--preview FILE]
"""
from __future__ import annotations

import argparse
import collections
from pathlib import Path

from PIL import Image

import parts_export

ART = (240, 160)            # texels of the sheet: 6.4 sheet pixels per texel, measured on the stud
TOP_ROW, BOTTOM_ROW = (0, 80), (80, 160)
PIECES = ("corner_top", "corner_bottom", "cell", "chosen", "divider")
# Sizes of what is assembled, in texels.
PANEL = (1056, 344)
CELL = (60, 54)
STUD = 14                   # the panel's corner stud
CELL_STUD = 8               # a compartment's corner stud
RIVET = 4                   # the rivet in a panel stud
RUN_MARGIN = 18             # how far from a piece's corners its straight run is read
DIAMOND = 11                # the chosen frame's diamond, side length
KNOB = 15                   # the divider's knob, side length
CELL_TONES = ("#10141e", "#5f7fc0", "#2f5498", "#1f3c74")   # outline, light, mid, shade of the blue studs, as briefed


def rgba(value: str) -> tuple[int, int, int, int]:
    return tuple(int(value[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


def key_colour(colour: tuple[int, ...]) -> bool:
    r, g, b = colour[:3]
    return parts_export.magenta(colour) or (r < 90 and g > 215 and b > 215)


def spans_of(row: Image.Image) -> list[tuple[int, int]]:
    """Columns of texels with anything drawn, split at the empty ones."""
    alpha = row.getchannel("A")
    used = [alpha.crop((x, 0, x + 1, row.height)).getbbox() is not None for x in range(row.width)]
    spans, start = [], None
    for x, on in enumerate(used + [False]):
        if on and start is None: start = x
        elif not on and start is not None:
            spans.append((start, x))
            start = None
    return spans


def pieces_of(flat: Image.Image) -> dict[str, Image.Image]:
    result = []
    for top, bottom in (TOP_ROW, BOTTOM_ROW):
        row = flat.crop((0, top, flat.width, bottom))
        for left, right in spans_of(row):
            piece = row.crop((left, 0, right, row.height))
            result.append(piece.crop(piece.getbbox()))
    if len(result) != len(PIECES):
        parts_export.fail(f"expected {len(PIECES)} pieces, found {len(result)}")
    return dict(zip(PIECES, result))


def profile(piece: Image.Image, box: tuple[int, int, int, int], along_x: bool) -> list[tuple[int, ...]]:
    """The most common cross-section of a straight run, without the empty texels on either side."""
    region = piece.crop(box)
    if not along_x: region = region.transpose(Image.TRANSPOSE)
    votes = collections.Counter()
    px = region.load()
    for x in range(region.width):
        votes[tuple(px[x, y] for y in range(region.height))] += 1
    best = votes.most_common(1)[0][0]
    drawn = [i for i, colour in enumerate(best) if colour[3] > 0]
    return list(best[drawn[0]:drawn[-1] + 1])


def tones_of(thread: list[tuple[int, ...]]) -> tuple[tuple[int, ...], tuple[int, ...], tuple[int, ...], tuple[int, ...]]:
    """Outline, light, mid and shade of a thread, by brightness."""
    unique = sorted(set(thread), key=lambda c: c[0] + c[1] + c[2])
    outline, inner = unique[0], unique[1:]
    return outline, inner[-1], inner[len(inner) // 2], inner[0]


def stud(size: int, tones, rivet: int = 0, rivet_tones=None) -> Image.Image:
    """A square stud: outline, light on its top and left, shade on its bottom and right, a rivet in its middle."""
    outline, light, mid, shade = tones
    image = Image.new("RGBA", (size, size), mid)
    px = image.load()
    last = size - 1
    for i in range(size):
        px[i, 1] = px[1, i] = light
        px[i, last - 1] = px[last - 1, i] = shade
    for i in range(size):
        px[i, 0] = px[i, last] = px[0, i] = px[last, i] = outline
    if rivet:
        start = (size - rivet) // 2
        dark, shine = rivet_tones or (outline, light)
        for y in range(start, start + rivet):
            for x in range(start, start + rivet):
                edge = x in (start, start + rivet - 1) or y in (start, start + rivet - 1)
                px[x, y] = dark if edge else shine
    return image


def diamond(size: int, tones) -> Image.Image:
    """A stepped diamond of odd `size`: outline, light on its upper left, shade on its lower right."""
    outline, light, mid, shade = tones
    image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = image.load()
    c = size // 2
    for y in range(size):
        for x in range(size):
            d = abs(x - c) + abs(y - c)
            if d > c: continue
            if d == c: px[x, y] = outline
            elif d == c - 1: px[x, y] = light if x + y <= size - 1 else shade
            else: px[x, y] = mid
    return image


def run(image: Image.Image, thread: list[tuple[int, ...]], at: tuple[int, int], length: int, along_x: bool) -> None:
    """Lays a thread's profile along `length` texels from `at`."""
    x0, y0 = at
    px = image.load()
    for i in range(length):
        for j, colour in enumerate(thread):
            if along_x: px[x0 + i, y0 + j] = colour
            else: px[x0 + j, y0 + i] = colour


def mirrored(thread: list[tuple[int, ...]]) -> list[tuple[int, ...]]:
    return list(reversed(thread))


def panel_frame(parts: dict[str, Image.Image]) -> Image.Image:
    """The panel's rim: four studs, each edge one thread profile, lit from above and the sides mirrored."""
    width, height = PANEL
    result = Image.new("RGBA", PANEL, (0, 0, 0, 0))
    top, bottom, divider = parts["corner_top"], parts["corner_bottom"], parts["divider"]
    top_thread = profile(top, (RUN_MARGIN, 0, top.width - 2, RUN_MARGIN), True)
    bottom_thread = profile(bottom, (RUN_MARGIN, bottom.height - RUN_MARGIN, bottom.width - 2, bottom.height), True)
    left_thread = profile(top, (0, RUN_MARGIN, RUN_MARGIN, top.height - 2), False)
    inset = (STUD - len(top_thread)) // 2
    run(result, top_thread, (STUD, inset), width - 2 * STUD, True)
    run(result, bottom_thread, (STUD, height - inset - len(bottom_thread)), width - 2 * STUD, True)
    run(result, left_thread, (inset, STUD), height - 2 * STUD, False)
    run(result, mirrored(left_thread), (width - inset - len(left_thread), STUD), height - 2 * STUD, False)
    tones = tones_of(top_thread)
    corner = stud(STUD, tones, RIVET)
    for at in ((0, 0), (width - STUD, 0), (0, height - STUD), (width - STUD, height - STUD)):
        result.paste(corner, at)
    # The divider: its thread between the frame's rims, the sheet's knob in the middle.
    divider_thread = profile(divider, (0, 2, divider.width, divider.height // 2 - KNOB // 2 - 2), False)
    x = width // 2 - len(divider_thread) // 2
    run(result, divider_thread, (x, STUD), height - 2 * STUD, False)
    result.alpha_composite(diamond(KNOB, tones), (width // 2 - KNOB // 2, height // 2 - KNOB // 2))
    return result


def compartment(piece: Image.Image, tones, diamonds: bool) -> Image.Image:
    """A compartment at CELL: one rim profile on all sides, a stud on each corner, and for the chosen one its diamonds."""
    width, height = CELL
    result = Image.new("RGBA", CELL, (0, 0, 0, 0))
    margin = RUN_MARGIN
    thread = profile(piece, (margin, 0, piece.width // 2 - DIAMOND, margin), True)
    inset = (CELL_STUD - len(thread)) // 2
    run(result, thread, (CELL_STUD, inset), width - 2 * CELL_STUD, True)
    run(result, thread, (CELL_STUD, height - inset - len(thread)), width - 2 * CELL_STUD, True)
    run(result, thread, (inset, CELL_STUD), height - 2 * CELL_STUD, False)
    run(result, thread, (width - inset - len(thread), CELL_STUD), height - 2 * CELL_STUD, False)
    corner = stud(CELL_STUD, tones)
    for at in ((0, 0), (width - CELL_STUD, 0), (0, height - CELL_STUD), (width - CELL_STUD, height - CELL_STUD)):
        result.paste(corner, at)
    if diamonds:
        mark = diamond(DIAMOND, tones)
        result.alpha_composite(mark, (width // 2 - DIAMOND // 2, inset + len(thread) // 2 - DIAMOND // 2))
        result.alpha_composite(mark, (width // 2 - DIAMOND // 2, height - inset - len(thread) // 2 - DIAMOND // 2 - 1))
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheet", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--preview", type=Path, help="also write the frame's corners and the compartments, enlarged, on dark ground")
    arguments = parser.parse_args()
    flat = parts_export.snapped(Image.open(arguments.sheet).convert("RGB"), ART, key=key_colour)
    parts = pieces_of(flat)
    print({key: value.size for key, value in parts.items()})
    arguments.out.mkdir(parents=True, exist_ok=True)
    frame = panel_frame(parts)
    bronze = tones_of(profile(parts["corner_top"], (RUN_MARGIN, 0, parts["corner_top"].width - 2, RUN_MARGIN), True))
    cell = compartment(parts["cell"], tuple(rgba(tone) for tone in CELL_TONES), False)
    chosen = compartment(parts["chosen"], bronze, True)
    frame.save(arguments.out / "frame.png")
    cell.save(arguments.out / "cell.png")
    chosen.save(arguments.out / "chosen.png")
    if arguments.preview:
        scale, c = 5, 60
        view = Image.new("RGBA", (1000, 1000), (58, 78, 58, 255))
        w, h = frame.size
        for i, box in enumerate(((0, 0, c, c), (w - c, 0, w, c), (0, h - c, c, h), (w - c, h - c, w, h))):
            view.alpha_composite(frame.crop(box).resize((c * scale, c * scale), Image.NEAREST), ((i % 2) * (c * scale + 10), (i // 2) * (c * scale + 10)))
        view.alpha_composite(frame.crop((w // 2 - 20, h // 2 - 30, w // 2 + 20, h // 2 + 30)).resize((160, 240), Image.NEAREST), (640, 0))
        view.alpha_composite(cell.resize((cell.width * scale, cell.height * scale), Image.NEAREST), (0, 640))
        view.alpha_composite(chosen.resize((chosen.width * scale, chosen.height * scale), Image.NEAREST), (320, 640))
        view.save(arguments.preview)


if __name__ == "__main__":
    main()
