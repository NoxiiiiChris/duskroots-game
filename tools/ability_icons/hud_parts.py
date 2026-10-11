#!/usr/bin/env python3
"""Cut the player HUD's free-standing art out of its generated sheets, as a new version folder.

Three sheets on flat magenta (user 2026-10-11): the 24 status effect icons
(6 x 4), the vials' symbols (3 x 2: heart, bolt, moon / cracked heart,
crystal, wing; heart, bolt and wing are used), and the clock plaque with its
three small symbols below it. Every picture is cut at its sheet's own pixel
pitch into a few flat tones, magenta keyed out (cyan is an icon colour
here), its drop shadow kept as translucent black, then the hand repairs
(REPAIRS) are applied. The status icons become one atlas of CELL x CELL
cells in the order of STATUS; the game shows them at two screen pixels per
texel, the plaque at one texel per HUD unit, the symbols at one per screen
pixel.

  hud_parts.py STATUS VITALS PLAQUE [VERSION] [--retakes SHEET]   writes game/assets/runtime/ui/hud/VERSION
                                                (never over an existing one) and a dated
                                                backup of sheets and export outside game/
  hud_parts.py STATUS VITALS PLAQUE [VERSION] --check  the runtime folder matches the sheets
  ... --preview OUT.png                            the parts enlarged, nothing written
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

import parts_export

RUNTIME = parts_export.ROOT / "game/assets/runtime/ui/hud"
SHIPPED = "v2"              # the version HudParts loads (game/scripts/presentation/hud_parts.gd)
# The status atlas' cells in reading order; HudParts.STATUS mirrors it.
STATUS = ("burn", "poisoned", "chilled", "wet", "webbed", "slag",
          "stagger", "frozen", "bleed", "blind", "weak", "vulnerable",
          "exhausted", "rested", "fed", "strength", "haste", "ward",
          "regeneration", "fire_ward", "frost_ward", "poison_ward", "rift_charged", "unknown")
STATUS_GRID, CELL = (6, 4), 26
STATUS_PITCH, VITALS_PITCH, PLAQUE_PITCH = 8.09, 11.87, 12.0     # sheet pixels per texel, measured
STATUS_TONES, VITALS_TONES = 8, 14
VITALS_GRID = (3, 2)
VITALS = {"vital_health": (0, 0), "vital_energy": (1, 0), "vital_stamina": (2, 1)}
PLAQUE_SPLIT = 0.625        # share of the plaque sheet's height above the row of symbols
SYMBOLS = ("symbol_clock", "symbol_compass", "symbol_place")
# v2 (user 2026-10-11): two icons drawn again on a sheet of their own (4 x 1), which of its
# pictures replaces which cell of the atlas.
RETAKES_GRID, RETAKES_PITCH = (4, 1), 14.9      # coarser than drawn: the widest icon fills its cell
RETAKES = {"blind": 0, "exhausted": 2}
SHADOW = (0, 0, 0, 120)
BAND_GAP = 12               # sheet pixels of key colour that still belong to one picture
# Hand repairs of the status atlas: icon -> rows of (y, first x, letters of REPAIR_TONES).
REPAIR_TONES = {"e": (220, 251, 105), "g": (14, 34, 17), "w": (255, 255, 255)}
REPAIRS = {
    "poisoned": [(15, 9, "eegeee"), (16, 9, "eeeeee"), (17, 9, "egegeg"), (18, 9, "gggggg")],     # a skull, not a face
    "regeneration": [(13, 16, "ww"), (14, 16, "ww"), (15, 14, "wwwwww"), (16, 14, "wwwwww"), (17, 16, "ww"), (18, 16, "w")],
}

Colour = tuple[int, int, int]


def is_key(colour: Colour) -> bool:
    return colour[0] > 200 and colour[2] > 200 and colour[1] < 90


def is_shadow(colour: Colour) -> bool:
    return colour[1] < 60 and 70 < colour[0] < 200 and 70 < colour[2] < 200 and abs(colour[0] - colour[2]) < 50


def bands(filled: list[bool], count: int) -> list[tuple[int, int]]:
    """The `count` longest runs of filled lines, in order; small gaps inside a picture are bridged."""
    runs, start, gap = [], -1, 0
    for at, on in enumerate(filled + [False] * (BAND_GAP + 2)):
        if on:
            if start < 0: start = at
            gap = 0
        elif start >= 0:
            gap += 1
            if gap > BAND_GAP:
                runs.append((start, at - gap + 1))
                start = -1
    runs = sorted(sorted(runs, key=lambda run: run[0] - run[1])[:count])
    if len(runs) != count: parts_export.fail(f"found {len(runs)} pictures along an axis, expected {count}")
    return runs


def snapped(picture: Image.Image, art: tuple[int, int], tones: int) -> Image.Image:
    """`picture` as art pixels in `tones` flat tones of its own, magenta transparent."""
    body = [colour for colour in picture.get_flattened_data() if not is_key(colour)]
    strip = Image.new("RGB", (len(body), 1))
    strip.putdata(body)
    palette = strip.quantize(colors=tones, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    mapped = picture.quantize(palette=palette, dither=Image.Dither.NONE).convert("RGB")
    flat = Image.new("RGBA", art, (0, 0, 0, 0))
    step_x, step_y = picture.width / art[0], picture.height / art[1]
    for y in range(art[1]):
        for x in range(art[0]):
            box = (round(x * step_x), round(y * step_y), round((x + 1) * step_x), round((y + 1) * step_y))
            raw = list(picture.crop(box).get_flattened_data())
            if sum(is_key(colour) for colour in raw) * 2 >= len(raw): continue
            found = [tone for tone, colour in zip(mapped.crop(box).get_flattened_data(), raw) if not is_key(colour)]
            flat.putpixel((x, y), max(set(found), key=found.count) + (255,))
    return flat


def pictures(sheet: Image.Image, grid: tuple[int, int], pitch: float, tones: int) -> list[Image.Image]:
    """The sheet's pictures in reading order, each trimmed to its own art pixels."""
    px = sheet.load()
    found = []
    rows = bands([any(not is_key(px[x, y]) for x in range(0, sheet.width, 2)) for y in range(sheet.height)], grid[1])
    for top, bottom in rows:
        for left, right in bands([any(not is_key(px[x, y]) for y in range(top, bottom, 2)) for x in range(sheet.width)], grid[0]):
            xs = [x for x in range(left, right) if any(not is_key(px[x, y]) for y in range(top, bottom, 2))]
            ys = [y for y in range(top, bottom) if any(not is_key(px[x, y]) for x in range(left, right, 2))]
            picture = sheet.crop((min(xs), min(ys), max(xs) + 1, max(ys) + 1))
            art = (max(1, round(picture.width / pitch)), max(1, round(picture.height / pitch)))
            # The shadow is keyed before the tones are cut and returns translucent.
            mask = Image.new("L", picture.size, 0)
            pp, mp = picture.load(), mask.load()
            for y in range(picture.height):
                for x in range(picture.width):
                    if is_shadow(pp[x, y]):
                        mp[x, y] = 255
                        pp[x, y] = (255, 0, 255)
            flat = snapped(picture, art, tones)
            small = mask.resize(art, Image.BOX)
            for y in range(art[1]):
                for x in range(art[0]):
                    if flat.getpixel((x, y))[3] == 0 and small.getpixel((x, y)) > 127: flat.putpixel((x, y), SHADOW)
            found.append(flat)
    return found


def build(status_path: Path, vitals_path: Path, plaque_path: Path, retakes_path: Path | None = None) -> dict[str, Image.Image]:
    icons = pictures(Image.open(status_path).convert("RGB"), STATUS_GRID, STATUS_PITCH, STATUS_TONES)
    if retakes_path is not None:
        again = pictures(Image.open(retakes_path).convert("RGB"), RETAKES_GRID, RETAKES_PITCH, STATUS_TONES)
        for name, picture in RETAKES.items(): icons[STATUS.index(name)] = again[picture]
    atlas = Image.new("RGBA", (STATUS_GRID[0] * CELL, STATUS_GRID[1] * CELL), (0, 0, 0, 0))
    for index, icon in enumerate(icons):
        if max(icon.size) > CELL: parts_export.fail(f"status icon {STATUS[index]} is {icon.size}, larger than its cell")
        ox, oy = index % STATUS_GRID[0] * CELL, index // STATUS_GRID[0] * CELL
        atlas.alpha_composite(icon, (ox + (CELL - icon.width) // 2, oy + (CELL - icon.height) // 2))
        for y, x, letters in REPAIRS.get(STATUS[index], []):
            for k, letter in enumerate(letters): atlas.putpixel((ox + x + k, oy + y), REPAIR_TONES[letter] + (255,))
    built = {"status": atlas}
    symbols = pictures(Image.open(vitals_path).convert("RGB"), VITALS_GRID, VITALS_PITCH, VITALS_TONES)
    for name, (column, row) in VITALS.items(): built[name] = symbols[row * VITALS_GRID[0] + column]
    sheet = Image.open(plaque_path).convert("RGB")
    split = round(sheet.height * PLAQUE_SPLIT)
    built["plaque"] = pictures(sheet.crop((0, 0, sheet.width, split)), (1, 1), PLAQUE_PITCH, STATUS_TONES)[0]
    small = pictures(sheet.crop((0, split, sheet.width, sheet.height)), (len(SYMBOLS), 1), PLAQUE_PITCH, STATUS_TONES)
    built.update(dict(zip(SYMBOLS, small)))
    return built


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("status", type=Path, help="the 6 x 4 sheet of status icons")
    parser.add_argument("vitals", type=Path, help="the 3 x 2 sheet of vial symbols")
    parser.add_argument("plaque", type=Path, help="the plaque with its row of three symbols")
    parser.add_argument("version", nargs="?", default=SHIPPED)
    parser.add_argument("--retakes", type=Path, help="the sheet of icons drawn again (v2: blinded, exhausted)")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--preview", type=Path, help="write the parts enlarged and stop")
    parser.add_argument("--archive", type=Path, default=parts_export.ARCHIVE, help="folder of the dated backup, outside game/")
    arguments = parser.parse_args()
    built, folder = build(arguments.status, arguments.vitals, arguments.plaque, arguments.retakes), RUNTIME / arguments.version
    more = (arguments.vitals, arguments.plaque) + ((arguments.retakes,) if arguments.retakes else ())
    if arguments.preview:
        zoom, gap = 4, 8
        sheet = Image.new("RGBA", (max(part.width for part in built.values()) * zoom + gap * 2,
                                   sum(part.height * zoom + gap for part in built.values()) + gap), (72, 74, 77, 255))
        at = gap
        for part in built.values():
            sheet.alpha_composite(part.resize((part.width * zoom, part.height * zoom), Image.NEAREST), (gap, at))
            at += part.height * zoom + gap
        sheet.save(arguments.preview)
        print(arguments.preview, {name: part.size for name, part in built.items()})
    elif arguments.check: parts_export.check(folder, arguments.status, built, more)
    else: parts_export.write(folder, arguments.status, built, arguments.archive, "hud_parts", more)


if __name__ == "__main__":
    main()
