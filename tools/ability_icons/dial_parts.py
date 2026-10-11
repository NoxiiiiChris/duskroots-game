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
import datetime
import hashlib
import json
import sys
import zipfile
from pathlib import Path

from PIL import Image

from wheel_mockup import picture_spans

ROOT = Path(__file__).resolve().parents[2]
RUNTIME = ROOT / "game/assets/runtime/ui/mode_wheel"
ARCHIVE = Path.home() / "Desktop/Duskroot_Archive"
INDEX = "index.json"
SHIPPED = "v1"              # the version WheelChain loads (game/scripts/presentation/wheel_chain.gd)
GRID = (3, 2)
ART = 64                    # art pixels along a picture's edge
TONES = 8
GUTTER = (255, 0, 255)
# The sheet's pictures in reading order; "" is a picture the wheel does not use.
PARTS = ("socket", "chosen", "hub", "small", "", "")
KEY_HIGH, KEY_LOW = 150, 130    # a key colour: two channels above the first, the third below the second


def fail(message: str) -> None:
    print(f"dial parts: {message}", file=sys.stderr)
    sys.exit(1)


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def keyed(colour: tuple[int, ...]) -> bool:
    """Magenta gutter or cyan cut-out."""
    r, g, b = colour[:3]
    return (g > KEY_HIGH and b > KEY_HIGH and r < KEY_LOW) or (r > KEY_HIGH and b > KEY_HIGH and g < KEY_LOW)


def snapped(picture: Image.Image) -> Image.Image:
    """`picture` as ART x ART pixels in the metal's own tones, the key colours transparent, cropped to the metal."""
    metal = [colour for colour in picture.get_flattened_data() if not keyed(colour)]
    strip = Image.new("RGB", (len(metal), 1))
    strip.putdata(metal)
    palette = strip.quantize(colors=TONES, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    mapped = picture.quantize(palette=palette, dither=Image.Dither.NONE).convert("RGB")
    flat = Image.new("RGBA", (ART, ART), (0, 0, 0, 0))
    step_x, step_y = picture.width / ART, picture.height / ART
    for y in range(ART):
        for x in range(ART):
            box = (round(x * step_x), round(y * step_y), round((x + 1) * step_x), round((y + 1) * step_y))
            raw = list(picture.crop(box).get_flattened_data())
            if sum(keyed(colour) for colour in raw) * 2 >= len(raw): continue
            tones = [tone for tone, colour in zip(mapped.crop(box).get_flattened_data(), raw) if not keyed(colour)]
            flat.putpixel((x, y), max(set(tones), key=tones.count) + (255,))
    return flat.crop(flat.getbbox())


def build(sheet_path: Path) -> dict[str, Image.Image]:
    sheet = Image.open(sheet_path).convert("RGB")
    columns, rows = picture_spans(sheet, GRID[0], GRID[1], 0.0, GUTTER)
    cells = [(left, top, right, bottom) for top, bottom in rows for left, right in columns]
    return {name: snapped(sheet.crop(tuple(round(value) for value in cell))) for name, cell in zip(PARTS, cells) if name}


def check(folder: Path, sheet_path: Path, built: dict[str, Image.Image]) -> None:
    if not (folder / INDEX).exists(): fail(f"{folder} is missing")
    stored = json.loads((folder / INDEX).read_text(encoding="utf-8"))
    if stored.get("source", {}).get("sha256") != digest(sheet_path): fail("the runtime folder was built from another sheet")
    for name, part in built.items():
        current = Image.open(folder / f"{name}.png").convert("RGBA")
        if current.size != part.size or current.tobytes() != part.tobytes(): fail(f"{name}.png differs from the sheet")
        if stored.get("sha256", {}).get(f"{name}.png") != digest(folder / f"{name}.png"): fail(f"{name}.png differs from its index")
    print(f"dial parts: {folder.name} matches the sheet")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheet", type=Path)
    parser.add_argument("version", nargs="?", default=SHIPPED)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--archive", type=Path, default=ARCHIVE, help="folder of the dated backup, outside game/")
    arguments = parser.parse_args()
    built, folder = build(arguments.sheet), RUNTIME / arguments.version
    if arguments.check:
        check(folder, arguments.sheet, built)
        return
    if folder.exists(): fail(f"{folder} exists; a changed part is the next version")
    if ROOT / "game" in arguments.archive.resolve().parents: fail("the backup belongs outside game/")
    folder.mkdir(parents=True)
    for name, part in built.items(): part.save(folder / f"{name}.png")
    index = {"version": int(arguments.version[1:]), "parts": {name: list(part.size) for name, part in built.items()},
             "source": {"file": arguments.sheet.name, "sha256": digest(arguments.sheet)},
             "sha256": {f"{name}.png": digest(folder / f"{name}.png") for name in built}}
    (folder / INDEX).write_text(json.dumps(index, indent=1) + "\n", encoding="utf-8")
    files = [folder / INDEX] + [folder / f"{name}.png" for name in built]
    target = arguments.archive / f"{datetime.date.today().isoformat()}_mode_wheel_parts_{arguments.version}.zip"
    if target.exists(): fail(f"{target} exists")
    arguments.archive.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as packed:
        packed.write(arguments.sheet, arguments.sheet.name)
        for path in files: packed.write(path, str(path.relative_to(ROOT)))
    with zipfile.ZipFile(target) as packed:
        if packed.testzip() is not None or any(hashlib.sha256(packed.read(str(path.relative_to(ROOT)))).hexdigest() != digest(path) for path in files):
            fail(f"{target} does not read back")
    print(f"dial parts: exported {folder}; backup {target} (sha256 {digest(target)})")


if __name__ == "__main__":
    main()
