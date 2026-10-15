"""Cover details of the Dämmerkodex (Pillow only, deterministic), used by textures.py.

The front cover's art and the slate live in cover_wreath.py since the cover of
2026-10-15 (stone cracks, the Ancients' wreath). Built here:
- a stitched seam along the free edges;
- where the open book's margin cracks start (cover_wreath draws them; the post
  lets energy pixels rise from them, cover_marks.json);
- the chapter tab atlas (one tab texture per chapter, codex.json "chapters").
"""
from __future__ import annotations

from PIL import Image

from texkit import COVER_H, COVER_W, L, PAL, SPEC, put, stamp

# Margin cracks of the board top: (x, row, angle) starting on the free edge.
MARGIN_CRACKS = [(30, COVER_H - 1, -80), (104, COVER_H - 1, -100), (158, COVER_H - 1, -70),
                 (COVER_W - 1, 70, 180), (COVER_W - 1, 178, 170), (64, 0, 95)]
STITCH_INSET = 2
STITCH = (2, 2)            # px on, px off
TAB_W = L["tab_root"] + L["tab_out"]   # from inside the board to the free end
ICON = 7                   # chapter icon size (codex.json "chapters" icons)
TAB_ICON_X = L["tab_root"] + (L["tab_out"] - ICON) // 2


def stitches(img) -> None:
    w, h = img.size
    on, off = STITCH
    for i in range(STITCH_INSET, w - STITCH_INSET):
        if i % (on + off) < on:
            put(img, i, STITCH_INSET, "stitch")
            put(img, i, h - 1 - STITCH_INSET, "stitch")
    for j in range(STITCH_INSET, h - STITCH_INSET):
        if j % (on + off) < on:
            put(img, w - 1 - STITCH_INSET, j, "stitch")


def tab_atlas():
    """One tab per chapter stacked top to bottom: leather in the chapter colour,
    a dark seam where it enters the pages, the chapter icon on the free end."""
    h = L["tab_h"]
    chapters = SPEC["chapters"]
    img = Image.new("RGBA", (TAB_W, h * len(chapters)), PAL["tab_seam"] + (255,))
    for i, chapter in enumerate(chapters):
        for y in range(i * h, (i + 1) * h):
            for x in range(1, TAB_W):
                put(img, x, y, f"tab_{i}")
        stamp(img, chapter["icon"], TAB_ICON_X, i * h + (h - ICON) // 2, {"X": "tab_mark"})
    return img
