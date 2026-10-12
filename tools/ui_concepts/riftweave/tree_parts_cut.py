"""Review cut of the Riftweave parts sheet T1: snapped to the art grid, never into game/.

Usage: tree_parts_cut.py <worktree> <sheet> <out dir>
Writes one PNG per part and a preview (real size and four times) into <out dir>.
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(sys.argv[1])
SHEET = Path(sys.argv[2])
OUT = Path(sys.argv[3])
sys.path.insert(0, str(ROOT / "tools/ability_icons"))

import parts_export  # noqa: E402
from wheel_mockup import picture_spans  # noqa: E402

GRID = (3, 2)
ART = 64
TONES = 8
GUTTER = (255, 0, 255)
CELLS = ("seam", "keystone", "sealed", "core_ring", "small", "roots")


def columns_of(picture: Image.Image) -> list:
    """The picture split where fully transparent columns part its pieces."""
    alpha = picture.getchannel("A")
    filled = [alpha.crop((x, 0, x + 1, picture.height)).getbbox() is not None for x in range(picture.width)]
    pieces, start = [], None
    for x, on in enumerate(filled + [False]):
        if on and start is None:
            start = x
        if not on and start is not None:
            piece = picture.crop((start, 0, x, picture.height))
            pieces.append(piece.crop(piece.getbbox()))
            start = None
    return pieces


def build() -> dict:
    sheet = Image.open(SHEET).convert("RGB")
    columns, rows = picture_spans(sheet, GRID[0], GRID[1], 0.0, GUTTER)
    cells = [(left, top, right, bottom) for top, bottom in rows for left, right in columns]
    built = {}
    for name, cell in zip(CELLS, cells):
        flat = parts_export.snapped(sheet.crop(tuple(round(value) for value in cell)), (ART, ART), TONES)
        if name == "small":
            for part, piece in zip(("gem_empty", "gem_full", "lens"), columns_of(flat)):
                built[part] = piece
        elif name == "roots":
            for part, piece in zip(("root", "root_vein"), columns_of(flat)):
                built[part] = flat.crop((flat.getbbox()[0], 0, flat.getbbox()[2], ART)) if False else piece
        else:
            built[name] = flat.crop(flat.getbbox())
    return built


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    built = build()
    width = sum(part.width + 8 for part in built.values()) + 8
    preview = Image.new("RGBA", (max(width * 4, 400), 70 + 64 * 4 + 20), (16, 21, 32, 255))
    x = 8
    for name, part in built.items():
        part.save(OUT / f"{name}.png")
        print(name, part.size)
        preview.alpha_composite(part, (x * 4, 4))
        preview.alpha_composite(part.resize((part.width * 4, part.height * 4), Image.NEAREST), (x * 4, 80))
        x += part.width + 8
    preview.convert("RGB").save(OUT / "preview.png")


if __name__ == "__main__":
    main()
