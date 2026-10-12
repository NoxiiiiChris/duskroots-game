#!/usr/bin/env python3
"""Cut the chest menu's casket out of a generated sheet into its segments, as a new version folder.

The casket (user 2026-10-11) is drawn for the 48 px material discs and built
from stacked segments, so that a chest with more rows needs no new art: the
open lid, one row of compartments that repeats, and the front wall with the
two grooves of the player's matter. One texel is one HUD unit (two screen
pixels), like the other panel art.

  chest_parts.py SHEET CLOSED [VERSION]          writes game/assets/runtime/ui/chest/VERSION
                                          (never over an existing one) and a dated
                                          backup of sheet and export outside game/
  chest_parts.py SHEET CLOSED [VERSION] --check  the runtime folder matches the sheet
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

import parts_export

RUNTIME = parts_export.ROOT / "game/assets/runtime/ui/chest"
SHIPPED = "v1"              # the version ChestPanel loads (game/scripts/presentation/chest_panel.gd)
ART = 251                   # texels across the sheet
# Texel rows of the sheet: where the lid ends, the one row that repeats, where the front wall starts.
LID_END, ROW, FRONT_START = 86, (116, 146), 176


def build(sheet_path: Path, closed_path: Path) -> dict[str, Image.Image]:
    sheet = Image.open(sheet_path).convert("RGB")
    flat = parts_export.snapped(sheet, (ART, round(ART * sheet.height / sheet.width)))
    left, top, right, bottom = flat.getbbox()
    shut = Image.open(closed_path).convert("RGB")
    closed = parts_export.snapped(shut, (ART, round(ART * shut.height / shut.width)))
    return {"lid": flat.crop((left, top, right, LID_END)), "row": flat.crop((left, ROW[0], right, ROW[1])),
            "front": flat.crop((left, FRONT_START, right, bottom)), "closed": closed.crop(closed.getbbox())}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheet", type=Path, help="the open casket")
    parser.add_argument("closed", type=Path, help="the closed casket, drawn at the same scale")
    parser.add_argument("version", nargs="?", default=SHIPPED)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--preview", type=Path, help="write the segments stacked with three rows, enlarged, and stop")
    parser.add_argument("--archive", type=Path, default=parts_export.ARCHIVE, help="folder of the dated backup, outside game/")
    arguments = parser.parse_args()
    built, folder = build(arguments.sheet, arguments.closed), RUNTIME / arguments.version
    if arguments.preview:
        rows = 3
        stacked = Image.new("RGBA", (built["lid"].width, built["lid"].height + rows * built["row"].height + built["front"].height), (38, 52, 47, 255))
        stacked.alpha_composite(built["lid"])
        for at in range(rows): stacked.alpha_composite(built["row"], (0, built["lid"].height + at * built["row"].height))
        stacked.alpha_composite(built["front"], (0, built["lid"].height + rows * built["row"].height))
        stacked.resize((stacked.width * 4, stacked.height * 4), Image.NEAREST).save(arguments.preview)
        print(arguments.preview, {name: part.size for name, part in built.items()})
    elif arguments.check: parts_export.check(folder, arguments.sheet, built, (arguments.closed,))
    else: parts_export.write(folder, arguments.sheet, built, arguments.archive, "chest_parts", (arguments.closed,))


if __name__ == "__main__":
    main()
