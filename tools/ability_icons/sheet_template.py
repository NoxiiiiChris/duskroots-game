#!/usr/bin/env python3
"""Layout template for a generated ability icon sheet.

Equal square pictures on wide gutters of one flat key colour, the layout Codex
is told to reproduce and wheel_mockup.py cuts by (its --gutter is GUTTER here).
The template is attached to the generation run as image (L); it carries no art
(Documentation/plan/ability-icons.md §7).

Usage:
    python3 tools/ability_icons/sheet_template.py --grid 3x3 [--key ff00ff]
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent
PICTURE = 256               # edge of one picture in the template
GUTTER = 0.25               # gutter width as a share of a picture's edge
GROUND = (20, 26, 38)       # the dark ground a picture stands for


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--grid", default="3x3", help="pictures on the sheet, COLSxROWS")
    parser.add_argument("--key", default="ff00ff", help="key colour of the gutters, hex")
    args = parser.parse_args()

    cols, rows = (int(part) for part in args.grid.lower().split("x"))
    key = tuple(int(args.key[k:k + 2], 16) for k in (0, 2, 4))
    gutter = round(PICTURE * GUTTER)
    sheet = Image.new("RGB", (gutter + cols * (PICTURE + gutter), gutter + rows * (PICTURE + gutter)), key)
    draw = ImageDraw.Draw(sheet)
    for row in range(rows):
        for col in range(cols):
            left, top = gutter + col * (PICTURE + gutter), gutter + row * (PICTURE + gutter)
            draw.rectangle((left, top, left + PICTURE - 1, top + PICTURE - 1), fill=GROUND)
    target = ROOT / "template" / f"sheet_{cols}x{rows}_{args.key}.png"
    target.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(target)
    print(target, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
