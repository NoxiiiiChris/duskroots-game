"""The Riftweave's parts cut out of a sheet Codex drew: snapped to the art grid, keyed, cropped.

Usage: parts_cut.py <sheet id> <sheet png> <out dir>

A sheet is a grid of cyan cells in magenta gutters; SHEETS says per cell what it holds, the
art size it is snapped to and into how many flat tones. A cell with several names holds
several pieces side by side, parted by empty columns. Writes one PNG per part and preview.png
(every part at its size and four times). This is the review cut and the first step of the
versioned export; nothing is written into game/ here.
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ability_icons"))

import parts_export  # noqa: E402
from wheel_mockup import picture_spans  # noqa: E402

GUTTER = (255, 0, 255)
PREVIEW_ZOOM = 4
PREVIEW_BACK = (16, 21, 32, 255)
# The drawn beetle has the topsoil's own browns and vanishes on it (user 2026-10-13: a lighter back).
BEETLE_TONES = ((24, 16, 15), (178, 132, 70))
RETONE = {"beetle_1": BEETLE_TONES, "beetle_2": BEETLE_TONES}
RETONE_SPLIT = 240              # r + g + b above which a texel is a light one
GLIMMER_REACH = 22             # texels from the seal's middle within which its lid lies
# frame name, the seams' tone, the rivet's middle (None: unlit)
GLIMMER_FRAMES = (("sealed_glimmer_1", (44, 74, 110), None), ("sealed_glimmer_2", (96, 160, 204), (190, 232, 248)))
# sheet id -> (columns, rows, cells in reading order); a cell is (part names, art side, tones)
SHEETS = {
    "T1": (3, 2, ((("seam",), 64, 8), (("keystone",), 64, 8), (("sealed",), 64, 8), (("core_ring",), 64, 8),
                  (("gem_empty", "gem_full", "lens"), 64, 8), (("root", "root_vein"), 64, 8))),
    # 0 tones: a mostly blue slab with small gold studs keeps its accents (parts_export.snapped)
    "P3": (3, 2, ((("slab",), 64, 0), (("plaque",), 64, 0), (("tablet",), 64, 0), (("seal",), 64, 8),
                  (("clasp_closed", "clasp_open"), 64, 8), (("card",), 64, 0))),
    # Codex drew every sprite of L1 with art pixels of its own size: the sides are read from the sheet.
    "L1": (4, 2, ((("beetle_1",), 22, 4), (("beetle_2",), 22, 4), (("worm_1",), 15, 3), (("worm_2",), 15, 3),
                  (("glint_1",), 13, 3), (("glint_2",), 11, 3), (("spore_1",), 11, 3), (("spore_2",), 11, 3))),
}


def columns_of(picture: Image.Image) -> list:
    """The picture split where fully transparent columns part its pieces, each cropped to itself."""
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


def build(sheet_id: str, sheet_path: Path) -> dict:
    columns, rows, cells = SHEETS[sheet_id]
    sheet = Image.open(sheet_path).convert("RGB")
    across, down = picture_spans(sheet, columns, rows, 0.0, GUTTER)
    boxes = [(left, top, right, bottom) for top, bottom in down for left, right in across]
    built = {}
    for (names, side, tones), box in zip(cells, boxes):
        flat = parts_export.snapped(sheet.crop(tuple(round(value) for value in box)), (side, side), tones)
        if flat.getbbox() is None:
            parts_export.fail(f"{sheet_id}: the cell of {names[0]} is empty")
        pieces = columns_of(flat) if len(names) > 1 else [flat.crop(flat.getbbox())]
        if len(pieces) != len(names):
            parts_export.fail(f"{sheet_id}: {len(pieces)} pieces where {names} are expected")
        built.update(zip(names, pieces))
    return built


def retoned(part: Image.Image, dark: tuple, light: tuple) -> Image.Image:
    """`part` in two tones: its light texels in `light`, the others in `dark`."""
    out = part.copy()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = out.getpixel((x, y))
            if a:
                out.putpixel((x, y), (light if r + g + b > RETONE_SPLIT else dark) + (255,))
    return out


def glimmer(sealed: Image.Image) -> dict:
    """The sealed socket's glimmer frames: light leaks through the seams beside the lid's bars.

    A seam is a texel of the lid's dark plate that touches a bar; the rivet's middle lights last.
    Made here because a drawn glimmer does not survive the cut: sheet T2 (2026-10-13, never
    exported) had it, and its pale blue was keyed away with the cyan.
    """
    width, height = sealed.size
    centre = (width // 2, height // 2)
    inside = [(x, y) for y in range(height) for x in range(width)
              if (x - centre[0]) ** 2 + (y - centre[1]) ** 2 < GLIMMER_REACH ** 2 and sealed.getpixel((x, y))[3]]
    tones = [sealed.getpixel(place) for place in inside]
    plate = max(set(tones), key=tones.count)
    seams = [(x, y) for x, y in inside if sealed.getpixel((x, y)) == plate
             and any(sealed.getpixel((x + dx, y + dy)) != plate for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))]
    frames = {}
    for name, seam_tone, rivet_tone in GLIMMER_FRAMES:
        frame = sealed.copy()
        for place in seams:
            frame.putpixel(place, seam_tone + (255,))
        if rivet_tone:
            for dx in (-1, 0):
                for dy in (-1, 0):
                    frame.putpixel((centre[0] + dx, centre[1] + dy), rivet_tone + (255,))
        frames[name] = frame
    return frames


def preview(built: dict) -> Image.Image:
    gap = 8
    width = sum(part.width + gap for part in built.values()) + gap
    tallest = max(part.height for part in built.values())
    sheet = Image.new("RGBA", (width * PREVIEW_ZOOM, tallest * (PREVIEW_ZOOM + 1) + 3 * gap), PREVIEW_BACK)
    x = gap
    for part in built.values():
        sheet.alpha_composite(part, (x * PREVIEW_ZOOM, gap))
        sheet.alpha_composite(part.resize((part.width * PREVIEW_ZOOM, part.height * PREVIEW_ZOOM), Image.NEAREST),
                              (x * PREVIEW_ZOOM, tallest + 2 * gap))
        x += part.width + gap
    return sheet.convert("RGB")


def main() -> None:
    sheet_id, sheet_path, out = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    built = build(sheet_id, sheet_path)
    if "sealed" in built:
        built.update(glimmer(built["sealed"]))
    for name, tones in RETONE.items():
        if name in built:
            built[name] = retoned(built[name], *tones)
    for name, part in built.items():
        part.save(out / f"{name}.png")
        print(name, part.size)
    preview(built).save(out / "preview.png")


if __name__ == "__main__":
    main()
