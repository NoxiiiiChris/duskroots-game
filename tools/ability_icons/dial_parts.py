#!/usr/bin/env python3
"""Cut the mode wheel's bronze parts out of a generated sheet, as a new version folder.

The wheel is a chain of medallions (user 2026-10-11, mockup A): every disc
sits in a socket, the chosen one in a notched gold one, the mode's disc in
the hub frame and a layer's half disc in a small socket. The sheet holds the
parts on key-colour gutters with a second key colour for everything that is
not metal; each picture is snapped to its art grid in at most eight flat
tones of its own and cropped to the metal.

  dial_parts.py SHEET [VERSION]          writes game/assets/runtime/ui/mode_wheel/VERSION
                                         (never over an existing one) and a dated
                                         backup of sheet and export outside game/
  dial_parts.py SHEET [VERSION] --check  the runtime folder matches the sheet
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

import parts_export
from wheel_mockup import picture_spans

RUNTIME = parts_export.ROOT / "game/assets/runtime/ui/mode_wheel"
SHIPPED = "v1"              # the version WheelChain loads (game/scripts/presentation/wheel_chain.gd)
GRID = (3, 2)
ART = 64                    # art pixels along a picture's edge
TONES = 8
GUTTER = (255, 0, 255)
# The sheet's pictures in reading order; "" is a picture the wheel does not use.
PARTS = ("socket", "chosen", "hub", "small", "", "")


def build(sheet_path: Path) -> dict[str, Image.Image]:
    sheet = Image.open(sheet_path).convert("RGB")
    columns, rows = picture_spans(sheet, GRID[0], GRID[1], 0.0, GUTTER)
    cells = [(left, top, right, bottom) for top, bottom in rows for left, right in columns]
    built = {}
    for name, cell in zip(PARTS, cells):
        if not name: continue
        flat = parts_export.snapped(sheet.crop(tuple(round(value) for value in cell)), (ART, ART), TONES)
        built[name] = flat.crop(flat.getbbox())
    return built


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheet", type=Path)
    parser.add_argument("version", nargs="?", default=SHIPPED)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--archive", type=Path, default=parts_export.ARCHIVE, help="folder of the dated backup, outside game/")
    arguments = parser.parse_args()
    built, folder = build(arguments.sheet), RUNTIME / arguments.version
    if arguments.check: parts_export.check(folder, arguments.sheet, built)
    else: parts_export.write(folder, arguments.sheet, built, arguments.archive, "mode_wheel_parts")


if __name__ == "__main__":
    main()
