#!/usr/bin/env python3
"""Review sheet: ability icons as discs on the mode wheel, at the wheel's measures.

Cuts square pictures out of a sheet (a generated sheet on key-colour gutters, a
plain grid, or a reference used as a stand-in) and shows them on the dial as the
game would: resting, in the middle of a turn and collapsed, enlarged with hard
pixels and at the real size. The dial's numbers mirror
game/scripts/presentation/mode_wheel_hud.gd; this is a review tool, nothing it
writes is shipped (Documentation/plan/ability-icons.md).

Usage:
    python3 tools/ability_icons/wheel_mockup.py SHEET --grid 3x3 --out OUT.png
        [--key ff00ff | --gutter 0.25] [--crop 1.0] [--art 48] [--disc 48] [--pick 0,1,2,3,4,5,6]
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

# The dial, in HUD units (mode_wheel_hud.gd); PX screen pixels per unit (HUD scale 2).
PX = 2
MARGIN = 38.0
HUB = 22.0
BAND_RADIUS, BAND = 67.0, 26.0
POINTER_DEG, STEP_DEG = 225.0, 24.0
ARC_DEG = (166.0, 284.0)
SPAN_DEG, FADE_DEG = 62.0, 12.0
WEDGE_HALF_DEG = STEP_DEG * 0.5 - 1.5
WEDGE_FILL = 0.42
NEAR_ALPHA, SLOT_FADE, FAR_ALPHA = 0.8, 0.12, 0.35
REST_GAP, REST_DISC, REST_ALPHA = 20.0, 15.0, 0.8
RIM = 0.75
BAND_ALPHA, FILL_ALPHA = 0.72, 0.9
MARKER_GAP, MARKER_LENGTH, MARKER_HALF = 1.5, 5.0, 3.0
TURN_OFFSET = 0.33          # the second of the turn's four stepped frames
VISIBLE = 7                 # entries drawn around the pointer

PANEL = 132                 # panel edge in units
ZOOM = 3                    # enlargement of the large panels
WORLD = (38, 52, 47)
FILL = (15, 20, 33)
BRONZE, BRONZE_DARK = (200, 138, 74), (130, 90, 48)
GOLD, TEAL, SELECT = (232, 180, 90), (31, 140, 140), (255, 215, 106)
PAPER, INK, TITLE = (20, 24, 30), (206, 200, 178), (225, 198, 130)
STATES = (("resting", 0.0, 1.0), ("turning", TURN_OFFSET, 1.0), ("collapsed", 0.0, 0.0))

# Measuring a generated sheet's grid from its key-colour gutters.
KEY_TOLERANCE = 48          # grey distance below which a pixel counts as key colour
GUTTER_SHARE = 230          # of 255: a line this full of key colour is gutter
MIN_PICTURE = 3.0           # a run shorter than a picture's share / this is noise

Colour = tuple[int, int, int]
Picture = list[list[Colour]]
Span = tuple[float, float]


def plain_spans(length: int, count: int, gutter: float) -> list[Span]:
    """`count` equal pictures along `length`, gutters a share of a picture's edge."""
    edge = length / (count + (count + 1) * gutter)
    return [((gutter + index * (1.0 + gutter)) * edge, (gutter + index * (1.0 + gutter) + 1.0) * edge) for index in range(count)]


def measured_spans(key_share: list[int], count: int) -> list[Span]:
    """The picture runs along one axis: where a line is not gutter (key colour)."""
    spans: list[Span] = []
    start = -1
    for at, share in enumerate(key_share + [255]):
        gutter = share >= GUTTER_SHARE
        if not gutter and start < 0: start = at
        elif gutter and start >= 0:
            if at - start >= len(key_share) / (count * MIN_PICTURE): spans.append((float(start), float(at)))
            start = -1
    if len(spans) != count:
        raise SystemExit(f"measured {len(spans)} pictures along an axis, expected {count}: the sheet's gutters are not clean")
    return spans


def picture_spans(sheet: Image.Image, cols: int, rows: int, gutter: float, key: Colour | None) -> tuple[list[Span], list[Span]]:
    """Columns and rows of the pictures: measured from the key-colour gutters, or a plain grid."""
    if key is None:
        return plain_spans(sheet.width, cols, gutter), plain_spans(sheet.height, rows, gutter)
    away = ImageChops.difference(sheet, Image.new("RGB", sheet.size, key)).convert("L")
    mask = away.point(lambda value: 255 if value < KEY_TOLERANCE else 0)
    across = list(mask.resize((sheet.width, 1), Image.BOX).tobytes())
    down = list(mask.resize((1, sheet.height), Image.BOX).tobytes())
    return measured_spans(across, cols), measured_spans(down, rows)


def cut_pictures(sheet: Image.Image, spans: tuple[list[Span], list[Span]], crop: float, art: int) -> list[Picture]:
    """The sheet's pictures in reading order, each sampled to art x art pixels.

    `crop` is the centred share of a picture that is used.
    """
    pictures: list[Picture] = []
    for top, bottom in spans[1]:
        for left, right in spans[0]:
            x, y = left + (right - left) * (1.0 - crop) * 0.5, top + (bottom - top) * (1.0 - crop) * 0.5
            step_x, step_y = (right - left) * crop / art, (bottom - top) * crop / art
            pictures.append([[sheet.getpixel((min(int(x + (i + 0.5) * step_x), sheet.width - 1),
                                              min(int(y + (j + 0.5) * step_y), sheet.height - 1)))
                              for i in range(art)] for j in range(art)])
    return pictures


def mix(a: Colour, b: Colour, t: float) -> Colour:
    return (round(a[0] + (b[0] - a[0]) * t), round(a[1] + (b[1] - a[1]) * t), round(a[2] + (b[2] - a[2]) * t))


def turn(a: float, b: float) -> float:
    return (a - b + 180.0) % 360.0 - 180.0


def on_dial(centre: tuple[float, float], degrees: float, radius: float) -> tuple[float, float]:
    return (centre[0] + math.cos(math.radians(degrees)) * radius, centre[1] + math.sin(math.radians(degrees)) * radius)


def draw_panel(pictures: list[Picture], disc: int, offset: float, openness: float) -> Image.Image:
    """One dial in screen pixels: the band with its discs, or the collapsed hub."""
    size = PANEL * PX
    centre = (PANEL - MARGIN, PANEL - MARGIN)
    inner, outer = BAND_RADIUS - BAND * 0.5, BAND_RADIUS + BAND * 0.5
    image = Image.new("RGB", (size, size), WORLD)
    put = image.load()
    line = RIM
    whole = 1.0 if openness > 0.0 else REST_ALPHA
    for py in range(size):
        for px in range(size):
            x, y = (px + 0.5) / PX, (py + 0.5) / PX
            radius = math.hypot(x - centre[0], y - centre[1])
            theta = math.degrees(math.atan2(y - centre[1], x - centre[0])) % 360.0
            colour = WORLD
            if openness > 0.0 and ARC_DEG[0] <= theta <= ARC_DEG[1] and inner <= radius <= outer:
                colour = mix(colour, FILL, BAND_ALPHA)
                if abs(turn(theta, POINTER_DEG)) <= WEDGE_HALF_DEG:
                    colour = mix(colour, TEAL, WEDGE_FILL)
                    if min(radius - inner, outer - radius) < line or \
                            (WEDGE_HALF_DEG - abs(turn(theta, POINTER_DEG))) * math.radians(1) * radius < line:
                        colour = GOLD
                elif outer - radius < line: colour = BRONZE
                elif radius - inner < line: colour = BRONZE_DARK
            if radius <= HUB:
                colour = mix(WORLD, FILL, FILL_ALPHA * whole)
                if HUB - radius < line: colour = mix(colour, BRONZE, whole)
            put[px, py] = colour
    chosen = len(pictures) // 2
    rest_radius = HUB + REST_GAP + (BAND_RADIUS - HUB - REST_GAP) * openness
    if openness <= 0.0:
        at = on_dial(centre, POINTER_DEG, rest_radius)
        for py in range(size):
            for px in range(size):
                d = math.hypot((px + 0.5) / PX - at[0], (py + 0.5) / PX - at[1])
                if d <= REST_DISC:
                    put[px, py] = mix(put[px, py], SELECT if REST_DISC - d < line else FILL, FILL_ALPHA * whole)
    for index, picture in enumerate(pictures):
        place = index - chosen + offset
        seen = min(max((SPAN_DEG - abs(place) * STEP_DEG) / FADE_DEG, 0.0), 1.0)
        shade = whole if index == chosen else seen * openness * max(FAR_ALPHA, NEAR_ALPHA - SLOT_FADE * abs(place))
        if shade <= 0.0: continue
        at = on_dial(centre, POINTER_DEG + place * STEP_DEG, rest_radius if index == chosen else BAND_RADIUS)
        # A disc stands on whole screen pixels, as the HUD places its detail icons.
        left, top = round(at[0] * PX - disc * 0.5), round(at[1] * PX - disc * 0.5)
        art = len(picture)
        for j in range(disc):
            for i in range(disc):
                if math.hypot(i + 0.5 - disc * 0.5, j + 0.5 - disc * 0.5) > disc * 0.5: continue
                px, py = left + i, top + j
                if 0 <= px < size and 0 <= py < size:
                    put[px, py] = mix(put[px, py], picture[j * art // disc][i * art // disc], shade)
    draw = ImageDraw.Draw(image)
    tip = on_dial(centre, POINTER_DEG, rest_radius + BAND * 0.5 + MARKER_GAP)
    out = (math.cos(math.radians(POINTER_DEG)), math.sin(math.radians(POINTER_DEG)))
    side = (-out[1], out[0])
    draw.polygon([(p[0] * PX, p[1] * PX) for p in (tip, (tip[0] + out[0] * MARKER_LENGTH + side[0] * MARKER_HALF, tip[1] + out[1] * MARKER_LENGTH + side[1] * MARKER_HALF),
                                                     (tip[0] + out[0] * MARKER_LENGTH - side[0] * MARKER_HALF, tip[1] + out[1] * MARKER_LENGTH - side[1] * MARKER_HALF))], fill=SELECT)
    return image


def draw_disc(picture: Picture, disc: int) -> Image.Image:
    """One picture cut to its disc, in screen pixels."""
    image = Image.new("RGB", (disc, disc), PAPER)
    put = image.load()
    art = len(picture)
    for j in range(disc):
        for i in range(disc):
            if math.hypot(i + 0.5 - disc * 0.5, j + 0.5 - disc * 0.5) <= disc * 0.5:
                put[i, j] = picture[j * art // disc][i * art // disc]
    return image


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheet", type=Path)
    parser.add_argument("--grid", default="3x3", help="pictures on the sheet, COLSxROWS")
    parser.add_argument("--key", default="", help="key colour of the gutters, hex: the grid is measured from them")
    parser.add_argument("--gutter", type=float, default=0.25, help="without --key: gutter width as a share of a picture's edge")
    parser.add_argument("--crop", type=float, default=1.0, help="centred share of each picture that is used")
    parser.add_argument("--art", type=int, default=48, help="art pixels a picture is sampled to")
    parser.add_argument("--disc", type=int, default=48, help="disc size in screen pixels")
    parser.add_argument("--pick", default="", help="comma-separated picture numbers around the pointer")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    cols, rows = (int(part) for part in args.grid.lower().split("x"))
    sheet_image = Image.open(args.sheet).convert("RGB")
    key = tuple(int(args.key[k:k + 2], 16) for k in (0, 2, 4)) if args.key else None
    pictures = cut_pictures(sheet_image, picture_spans(sheet_image, cols, rows, args.gutter, key), args.crop, args.art)
    order = [int(part) for part in args.pick.split(",")] if args.pick else list(range(len(pictures)))
    shown = [pictures[index % len(pictures)] for index in (order * VISIBLE)[:VISIBLE]]

    small, large, gap, head = PANEL * PX, PANEL * PX * ZOOM, 24, 56
    strip_top = head + large + gap + small + gap
    sheet = Image.new("RGB", (gap + len(STATES) * (large + gap), strip_top + args.disc * ZOOM + gap + args.disc + gap), PAPER)
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 26)
    except OSError:
        font = ImageFont.load_default()
    for column, (name, offset, openness) in enumerate(STATES):
        panel = draw_panel(shown, args.disc, offset, openness)
        x = gap + column * (large + gap)
        draw.text((x, 14), name, fill=TITLE, font=font)
        sheet.paste(panel.resize((large, large), Image.NEAREST), (x, head))
        sheet.paste(panel, (x, head + large + gap))
    draw.text((gap + small + gap, head + large + gap + small - 30), f"real size at HUD scale 2, disc {args.disc} px", fill=INK, font=font)
    # Every picture of the sheet on its disc, enlarged and at the real size.
    for index, picture in enumerate(pictures):
        disc = draw_disc(picture, args.disc)
        x = gap + index * (args.disc * ZOOM + gap)
        sheet.paste(disc.resize((args.disc * ZOOM, args.disc * ZOOM), Image.NEAREST), (x, strip_top))
        sheet.paste(disc, (x, strip_top + args.disc * ZOOM + gap))
    args.out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(args.out)
    print(args.out, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
