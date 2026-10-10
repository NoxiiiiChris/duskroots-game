#!/usr/bin/env python3
"""Proof sheets: masters painted in every element's ramp, on discs and on the dial.

OUT_discs.png has one row per element: its twelve tones, then the chosen icons
as discs enlarged with hard pixels and at the real size. OUT_dial.png shows
the dial of wheel_mockup.py in every element, enlarged and at the real size.
The run also reports how far the lit symbol stands from what surrounds it,
against the rift ramp the pictures were approved in, so a pale element that
loses its silhouette shows as a number too and fails the run
(Documentation/plan/ability-icons.md §5). With --own each icon is shown once
in its own colour (OUT_own.png), and OUT_plain.png is the same as a plain
sheet for wheel_mockup.py. A review tool: nothing it writes is shipped.

Usage:
    python3 tools/ability_icons/proof_sheet.py --out OUT.png
        [--masters DIR] [--icons strike,blade,force,thread,shard | all] [--elements rift,flame]
        [--own [--cols 6]]
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from tone_slots import (AUTOMATIC, ELEMENTS, GROUND, LIT, MASTERS, NEIGHBOURS, OUTLINE, PLAYER_FAMILY, SLOTS, Colour, family,
                        load_icons, load_master, load_ramps, oklab, paint)
from wheel_mockup import INK, PANEL, PAPER, PX, TITLE, VISIBLE, ZOOM, Picture, draw_disc, draw_panel

FIGHT = "strike,blade,force,thread,shard"
EVERY = "all"               # --icons: every icon of icons.json
GAP = 16
HEAD = 64                   # room above a block for its title
NAME = 30                   # room above a dial for its element's name
LABEL = 250                 # width of a row's name and tones
SWATCH = 18
DIAL_ZOOM = 2
DIAL_COLS = 3
SURROUND = GROUND + (OUTLINE,)      # what the lit symbol has to stand against
# The silhouette is weak below this share of the rift ramp's lightness step.
WEAK_SHARE = 0.9
FONT = "/System/Library/Fonts/Helvetica.ttc"


def font(size: int) -> ImageFont.ImageFont:
    try:
        return ImageFont.truetype(FONT, size)
    except OSError:
        return ImageFont.load_default()


def picture_of(image: Image.Image) -> Picture:
    pixels = image.load()
    return [[pixels[x, y] for x in range(image.width)] for y in range(image.height)]


def edge_pairs(masters: list[Image.Image]) -> dict[tuple[int, int], int]:
    """How often a lit slot stands beside the ground or the outline, over all `masters`."""
    pairs: dict[tuple[int, int], int] = {}
    for master in masters:
        slots = master.load()
        for y in range(master.height):
            for x in range(master.width):
                if slots[x, y] not in LIT: continue
                for dx, dy in NEIGHBOURS:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < master.width and 0 <= ny < master.height and slots[nx, ny] in SURROUND:
                        pairs[(slots[x, y], slots[nx, ny])] = pairs.get((slots[x, y], slots[nx, ny]), 0) + 1
    return pairs


def silhouette(pairs: dict[tuple[int, int], int], ramp: list[Colour]) -> tuple[float, float, tuple[int, int]]:
    """The mean and the smallest lightness step across the symbol's edge in `ramp`, and where the smallest is."""
    step = {pair: oklab(ramp[pair[0]])[0] - oklab(ramp[pair[1]])[0] for pair in pairs}
    weakest = min(step, key=step.get)
    return sum(step[pair] * count for pair, count in pairs.items()) / sum(pairs.values()), step[weakest], weakest


def report(pairs: dict[tuple[int, int], int], ramps: dict[str, list[Colour]], elements: list[str]) -> list[str]:
    """One line per element; the elements whose silhouette is weaker than the rift's allow come back."""
    base_mean, base_least, _ = silhouette(pairs, ramps[PLAYER_FAMILY])
    weak: list[str] = []
    print("silhouette: lightness step from the lit symbol to the ground and outline beside it (OKLab), mean and smallest")
    for element in elements:
        mean, least, pair = silhouette(pairs, ramps[element])
        low = mean < base_mean * WEAK_SHARE or least < base_least * WEAK_SHARE
        if low: weak.append(element)
        print(f"  {element:7s} mean {mean:.3f}  smallest {least:.3f} ({SLOTS[pair[0]]} on {SLOTS[pair[1]]}){'  WEAK' if low else ''}")
    return weak


def disc_block(masters: list[Image.Image], ramps: dict[str, list[Colour]], elements: list[str], disc: int) -> Image.Image:
    """Rows of an element's tones and the icons on discs, enlarged and at the real size."""
    large = disc * ZOOM
    row = large + GAP
    width = GAP + LABEL + len(masters) * (large + GAP) + GAP + len(masters) * (disc + GAP)
    block = Image.new("RGB", (width, HEAD + len(elements) * row), PAPER)
    draw = ImageDraw.Draw(block)
    draw.text((GAP, 16), f"Element ramps on the icons: enlarged x{ZOOM} and at the real size ({disc} px)", fill=TITLE, font=font(26))
    for index, element in enumerate(elements):
        top = HEAD + index * row
        draw.text((GAP, top + 8), element, fill=INK, font=font(24))
        for slot, colour in enumerate(ramps[element]):
            left = GAP + slot * SWATCH
            draw.rectangle((left, top + 48, left + SWATCH - 1, top + 48 + SWATCH * 2 - 1), fill=colour)
        for column, master in enumerate(masters):
            shown = draw_disc(picture_of(paint(master, ramps[element])), disc)
            block.paste(shown.resize((large, large), Image.NEAREST), (GAP + LABEL + column * (large + GAP), top))
            block.paste(shown, (GAP + LABEL + len(masters) * (large + GAP) + GAP + column * (disc + GAP), top + (large - disc) // 2))
    return block


def dial_block(masters: list[Image.Image], ramps: dict[str, list[Colour]], elements: list[str], disc: int) -> Image.Image:
    """The resting dial in every element: enlarged on the left, at the real size on the right."""
    small = PANEL * PX
    large = small * DIAL_ZOOM
    rows = -(-len(elements) // DIAL_COLS)
    aside = GAP + DIAL_COLS * (large + GAP) + GAP
    block = Image.new("RGB", (aside + DIAL_COLS * (small + GAP), HEAD + rows * (NAME + large + GAP)), PAPER)
    draw = ImageDraw.Draw(block)
    draw.text((GAP, 16), f"On the dial: enlarged x{DIAL_ZOOM}, and at the real size on the right", fill=TITLE, font=font(26))
    for index, element in enumerate(elements):
        pictures = [picture_of(paint(master, ramps[element])) for master in masters]
        panel = draw_panel((pictures * VISIBLE)[:VISIBLE], disc, 0.0, 1.0)
        col, line = index % DIAL_COLS, index // DIAL_COLS
        for edge, left in ((large, GAP + col * (large + GAP)), (small, aside + col * (small + GAP))):
            top = HEAD + line * (NAME + edge + GAP)
            draw.text((left, top), element, fill=INK, font=font(22))
            block.paste(panel.resize((edge, edge), Image.NEAREST), (left, top + NAME))
    return block


def own_block(icons: list[dict], masters: list[Image.Image], ramps: dict[str, list[Colour]], disc: int, cols: int) -> Image.Image:
    """Every icon in its own colour (the rift's for the player's): its name, the disc enlarged and at the real size."""
    large = disc * ZOOM
    cell, row = large + GAP + disc + GAP * 2, NAME + large + GAP
    block = Image.new("RGB", (GAP + cols * cell, HEAD + -(-len(icons) // cols) * row), PAPER)
    draw = ImageDraw.Draw(block)
    draw.text((GAP, 16), f"Every icon in its own colour: enlarged x{ZOOM} and at the real size ({disc} px)", fill=TITLE, font=font(26))
    for index, (icon, master) in enumerate(zip(icons, masters)):
        left, top = GAP + index % cols * cell, HEAD + index // cols * row
        draw.text((left, top), f"{icon['name']} · {icon['colour']}", fill=INK, font=font(18))
        shown = draw_disc(picture_of(paint(master, ramps[family(icon)])), disc)
        block.paste(shown.resize((large, large), Image.NEAREST), (left, top + NAME))
        block.paste(shown, (left + large + GAP, top + NAME + (large - disc) // 2))
    return block


def plain_sheet(icons: list[dict], masters: list[Image.Image], ramps: dict[str, list[Colour]], cols: int) -> Image.Image:
    """The icons in their own colour as a plain sheet, for wheel_mockup.py with --gutter 0."""
    art = masters[0].width
    sheet = Image.new("RGB", (cols * art, -(-len(icons) // cols) * art), PAPER)
    for index, (icon, master) in enumerate(zip(icons, masters)):
        sheet.paste(paint(master, ramps[family(icon)]), (index % cols * art, index // cols * art))
    return sheet


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--masters", type=Path, default=MASTERS / AUTOMATIC, help="folder of the masters")
    parser.add_argument("--icons", default=FIGHT, help=f"comma-separated icon ids, the columns; {EVERY!r} for every icon")
    parser.add_argument("--elements", default=",".join(ELEMENTS), help="comma-separated elements, the rows")
    parser.add_argument("--own", action="store_true", help="each icon once in its own colour instead of the elements")
    parser.add_argument("--cols", type=int, default=6, help="with --own: icons in a row")
    parser.add_argument("--disc", type=int, default=48, help="disc size in screen pixels")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    ramps, listed = load_ramps(), load_icons()
    by_id = {icon["id"]: icon for icon in listed["icons"]}
    names = list(by_id) if args.icons == EVERY else args.icons.split(",")
    elements = args.elements.split(",")
    if any(element not in ramps for element in elements) or any(name not in by_id for name in names):
        raise SystemExit(f"unknown element or icon in {elements} {names}")
    icons = [by_id[name] for name in names]
    masters = [load_master(args.masters / f"{name}.png", listed["art"]) for name in names]
    args.out.parent.mkdir(parents=True, exist_ok=True)
    if args.own:
        blocks = (("own", own_block(icons, masters, ramps, args.disc, args.cols)), ("plain", plain_sheet(icons, masters, ramps, args.cols)))
        weak: list[str] = []
    else:
        weak = report(edge_pairs(masters), ramps, elements)
        blocks = (("discs", disc_block(masters, ramps, elements, args.disc)), ("dial", dial_block(masters, ramps, elements, args.disc)))
    for name, block in blocks:
        target = args.out.with_name(f"{args.out.stem}_{name}.png")
        block.save(target)
        print(target, block.size)
    return 1 if weak else 0


if __name__ == "__main__":
    raise SystemExit(main())
