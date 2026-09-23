#!/usr/bin/env python3
"""Assemble accepted direction frames without resampling."""

from __future__ import annotations

import argparse
from pathlib import Path
from PIL import Image

ORDER = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("directory", type=Path, help="Directory containing N.png, NE.png, ...")
    ap.add_argument("output", type=Path)
    ap.add_argument("--layout", choices=["row", "grid4x2"], default="row")
    args = ap.parse_args()

    frames = []
    for d in ORDER:
        p = args.directory / f"{d}.png"
        if not p.exists():
            raise SystemExit(f"Missing {p}")
        frames.append(Image.open(p).convert("RGBA"))

    size = frames[0].size
    if any(im.size != size for im in frames):
        raise SystemExit("All direction frames must have exactly the same pixel dimensions")

    w, h = size
    if args.layout == "row":
        sheet = Image.new("RGBA", (w * 8, h), (0, 0, 0, 0))
        for i, im in enumerate(frames):
            sheet.paste(im, (i * w, 0))
    else:
        sheet = Image.new("RGBA", (w * 4, h * 2), (0, 0, 0, 0))
        for i, im in enumerate(frames):
            x = (i % 4) * w
            y = (i // 4) * h
            sheet.paste(im, (x, y))

    args.output.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(args.output)
    print(args.output)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
