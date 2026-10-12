"""Review cut of the detail panel's parts sheet P3: snapped to the art grid, never into game/.

Usage: detail_parts_cut.py <worktree> <sheet> <out dir>
Writes one PNG per part and a preview (real size at two screen pixels per texel, and enlarged).
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(sys.argv[1])
SHEET = Path(sys.argv[2])
OUT = Path(sys.argv[3])
sys.path.insert(0, str(ROOT / "tools/ability_icons"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

import parts_export  # noqa: E402
from tree_parts_cut_lib import columns_of  # noqa: E402
from wheel_mockup import picture_spans  # noqa: E402

GRID = (3, 2)
ART = 64
TONES = 10
GUTTER = (255, 0, 255)
CELLS = ("slab", "plaque", "tablet", "seal", "clasps", "card")


def build() -> dict:
    sheet = Image.open(SHEET).convert("RGB")
    columns, rows = picture_spans(sheet, GRID[0], GRID[1], 0.0, GUTTER)
    cells = [(left, top, right, bottom) for top, bottom in rows for left, right in columns]
    built = {}
    for name, cell in zip(CELLS, cells):
        flat = parts_export.snapped(sheet.crop(tuple(round(value) for value in cell)), (ART, ART), TONES)
        if name == "clasps":
            for part, piece in zip(("clasp_closed", "clasp_open"), columns_of(flat)):
                built[part] = piece
        else:
            built[name] = flat.crop(flat.getbbox())
    return built


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    built = build()
    width = sum(part.width + 6 for part in built.values()) + 6
    preview = Image.new("RGBA", (width * 6, 64 * 2 + 64 * 6 + 30), (16, 21, 32, 255))
    x = 6
    for name, part in built.items():
        part.save(OUT / f"{name}.png")
        print(name, part.size)
        preview.alpha_composite(part.resize((part.width * 2, part.height * 2), Image.NEAREST), (x * 6, 6))
        preview.alpha_composite(part.resize((part.width * 6, part.height * 6), Image.NEAREST), (x * 6, 64 * 2 + 20))
        x += part.width + 6
    preview.convert("RGB").save(OUT / "preview.png")


if __name__ == "__main__":
    main()
