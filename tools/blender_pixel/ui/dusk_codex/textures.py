"""Pixel textures of the Dämmerkodex (Pillow only, deterministic).

    python3 tools/blender_pixel/ui/dusk_codex/textures.py

Every texture is authored at one texel per output pixel on the surface it
covers (flat pages and covers land 1:1 in the render, see codex.json
"layout_notes") and uses only the named colours of codex.json "palette", so
the pixel post can map each rendered colour back to its material ramp.
Writes art/blender/ui/dusk_codex/textures/*.png.
"""
from __future__ import annotations

import json

from PIL import Image

import cover_art
import cover_wreath
from texkit import COVER_H, COVER_W, L, PAGE_H, PAGE_W, PAL, REPO, SPEC, BLOCK_W, canvas, noise, put, stamp

# Parchment shading bands (texels): gutter valley from the spine outward,
# aged border on the three free edges.
GUTTER = ["paper_gutter_deep", "paper_gutter", "paper_gutter", "paper_edge", "paper_edge", "paper_edge",
          "paper_aged", "paper_aged", "paper_aged"]
AGED_EDGE = ["paper_edge", "paper_aged", "paper_aged"]
EDGE_JITTER = 0.35        # share of 2-texel edge runs that are one texel wider (hand-drawn border)
# Corner ornament (top-left corner of a right page; X line, o dot, t teal diamond).
CORNER = [
    "XXXXXXXXXXXXX.....",
    "X.o.o.o.o.oX......",
    "Xo.o.o.o.oX.......",
    "X.o.o.o.oX........",
    "Xo.o.o.oX.........",
    "X.o.o.oX..........",
    "Xo.o.oX...........",
    "X.o.oX............",
    "Xo.oX.............",
    "X.oX..............",
    "XoX...........t...",
    "XX...........ttt..",
    "X.............t...",
]
CORNER_INSET = 6
CORNER_KEYS = {"X": "ink_soft", "o": "ink", "t": "ink_teal"}
# Page-number cartouche at the bottom: two rules with a diamond at the inner
# ends, a gap in the middle for the number the game prints.
NUMBER_ROW = PAGE_H - 12
NUMBER_GAP = 9
NUMBER_RULE = 18
# The boards (dark slate since 2026-10-15, cover_wreath): rune line and
# tooled groove insets from the free edges.
RUNE_INSET = 3
GROOVE_INSET = 5
COVER_RUNE_INSET = 8
COVER_GROOVE_INSET = 11
HINGE_GROOVE = (8, 9)
# The front margin's eight element symbols: their spacing and the margin row they stand on.
SYMBOL_SPACING = 22
SYMBOL_ROW = COVER_H - 11          # the band's first row that shows below the closed cover
# The spine and the boards' edges: slate this many texels round the spine's arc.
SPINE_W = 24
# The corner caps' face: a bronze square whose upper right half is the cap,
# an engraved line CAP_ENGRAVE texels inside its edges.
CAP_ENGRAVE = 3
# The clasp's lens (texels): its radius and its highlight.
LENS_R = 3.5


def page_right() -> Image.Image:
    """Right page: spine on the left (x = 0), free edges top, right, bottom."""
    img = canvas(PAGE_W, PAGE_H, "paper")
    for y in range(PAGE_H):
        # Gutter valley, its steps jittered in 2-row runs so the band reads drawn.
        wide = noise(0, y // 2, "gutter") < EDGE_JITTER
        for x, name in enumerate(GUTTER + (["paper_aged"] if wide else [])):
            put(img, x, y, name)
    for x in range(PAGE_W):
        for edge_y, step in ((0, 1), (PAGE_H - 1, -1)):
            bands = AGED_EDGE + (["paper_aged"] if noise(x // 2, edge_y, "edge") < EDGE_JITTER else [])
            for k, name in enumerate(bands):
                y = edge_y + step * k
                if img.getpixel((x, y))[:3] == PAL["paper"]:
                    put(img, x, y, name)
    for y in range(PAGE_H):
        bands = AGED_EDGE + (["paper_aged"] if noise(y // 2, 0, "fore") < EDGE_JITTER else [])
        for k, name in enumerate(bands):
            x = PAGE_W - 1 - k
            if img.getpixel((x, y))[:3] == PAL["paper"]:
                put(img, x, y, name)
    # Corner ornaments: the pattern's corner sits at the page corner (inset).
    left, right = len(GUTTER) + 3, PAGE_W - 1 - CORNER_INSET
    top, bottom = CORNER_INSET, PAGE_H - 1 - CORNER_INSET
    stamp(img, CORNER, left, top, CORNER_KEYS)
    stamp(img, CORNER, right, top, CORNER_KEYS, flip_x=True)
    stamp(img, CORNER, left, bottom, CORNER_KEYS, flip_y=True)
    stamp(img, CORNER, right, bottom, CORNER_KEYS, flip_x=True, flip_y=True)
    # Page-number cartouche.
    cx = (len(GUTTER) + PAGE_W) // 2
    for side in (-1, 1):
        for k in range(NUMBER_RULE):
            put(img, cx + side * (NUMBER_GAP + k), NUMBER_ROW, "ink_soft")
        tip = cx + side * NUMBER_GAP
        for dx, dy in ((0, -1), (0, 1), (-side, 0)):
            put(img, tip + dx, NUMBER_ROW + dy, "ink")
        end = cx + side * (NUMBER_GAP + NUMBER_RULE)
        put(img, end, NUMBER_ROW, "ink")
    return img


def free_edges(img: Image.Image, inset: int, name: str, spine_inset: int | None = None) -> None:
    """A 1-px line `inset` texels in from the free edges (back row 0, front
    row h-1, fore-edge column w-1); runs to the spine unless spine_inset."""
    w, h = img.size
    x0 = spine_inset if spine_inset is not None else 0
    for x in range(x0, w - inset):
        put(img, x, inset, name)
        put(img, x, h - 1 - inset, name)
    for y in range(inset, h - inset):
        put(img, w - 1 - inset, y, name)
        if spine_inset is not None:
            put(img, spine_inset, y, name)


def leather_in(marks: dict) -> Image.Image:
    """Board top (the turn-in margin around the open pages): spine at x = 0;
    slate, the free edges' lines, short stone cracks in from the edges and the
    eight element symbols in the front margin."""
    img = canvas(COVER_W, COVER_H, "slate_3")
    cover_wreath.slate(img)
    free_edges(img, 0, "slate_5")
    free_edges(img, GROOVE_INSET, "slate_0")
    free_edges(img, RUNE_INSET, "rune")
    cover_art.stitches(img)
    marks.update(cover_wreath.margin(img, cover_art.MARGIN_CRACKS))
    xs = list(range(SYMBOL_SPACING // 2 + 6, COVER_W - 14, SYMBOL_SPACING))
    cover_wreath.front_margin_symbols(img, xs, SYMBOL_ROW)
    return img


def leather_out(marks: dict) -> Image.Image:
    """Front cover outside (seen when closed): slate, the hinge groove at the
    spine, the tooled border with its rune line, and the wreath of the
    Ancients with its cracks and diamonds (cover_wreath)."""
    img = canvas(COVER_W, COVER_H, "slate_3")
    cover_wreath.slate(img)
    free_edges(img, 0, "slate_5")
    for x in HINGE_GROOVE:
        for y in range(COVER_H):
            put(img, x, y, "slate_0")
    free_edges(img, COVER_GROOVE_INSET, "slate_0", spine_inset=HINGE_GROOVE[1] + COVER_GROOVE_INSET - 5)
    free_edges(img, COVER_RUNE_INSET, "rune", spine_inset=HINGE_GROOVE[1] + COVER_RUNE_INSET - 5)
    cover_art.stitches(img)
    marks.update(cover_wreath.front(img))
    return img


def spine() -> Image.Image:
    """The spine's arc and the boards' edges: slate."""
    img = canvas(SPINE_W, COVER_H, "slate_3")
    cover_wreath.slate(img)
    return img


def cap() -> Image.Image:
    """The corner caps' face: bronze, its upper right half the cap (the corner
    at the top right), an engraved line inside its edges."""
    n = L["corner_cap"]
    img = canvas(n, n, "bronze")
    for i in range(n):
        for j in range(n):
            # inside the triangle above the diagonal, CAP_ENGRAVE texels from each edge
            if i - j == CAP_ENGRAVE or (j == CAP_ENGRAVE and i > j + CAP_ENGRAVE) or (i == n - 1 - CAP_ENGRAVE and j < i - CAP_ENGRAVE):
                put(img, i, j, "gilt_dark")
            elif i - j == CAP_ENGRAVE + 1 and j > CAP_ENGRAVE:
                put(img, i, j, "gilt_light")
    return img


def page_edge_front() -> Image.Image:
    """Front face of a page block (gutter x = 0 .. fore-edge), rows top to
    bottom: gilt edge with lighter page lines."""
    img = canvas(BLOCK_W, L["block_band"], "gilt")
    for x in range(BLOCK_W):
        put(img, x, 0, "gilt_light")
        put(img, x, L["block_band"] - 1, "gilt_dark")
        for row, offset in ((2, 0), (3, 4)):
            if (x + offset) % 8 < 5:
                put(img, x, row, "gilt_light")
    for x in range(3):
        for y in range(L["block_band"]):
            put(img, x, y, "gilt_dark")
    return img


def page_edge_fore() -> Image.Image:
    """Fore-edge rounding seen from above: columns from the page (x = 0)
    outward, page lines along y."""
    cols = ["gilt_light", "gilt", "gilt_light", "gilt", "gilt_light", "gilt", "gilt_dark", "gilt_dark"]
    img = canvas(L["fore_round"], PAGE_H, "gilt")
    for y in range(PAGE_H):
        for x, name in enumerate(cols[:L["fore_round"]]):
            dash = name == "gilt_light" and (y + 3 * x) % 9 >= 6
            put(img, x, y, "gilt" if dash else name)
    return img


def band(w: int, h: int, fill: str, edge: str | None = None, axis: str = "y") -> Image.Image:
    img = canvas(w, h, fill)
    if edge:
        for i in range(w if axis == "y" else h):
            if axis == "y":
                put(img, i, 0, edge)
                put(img, i, h - 1, edge)
            else:
                put(img, 0, i, edge)
                put(img, w - 1, i, edge)
    return img


def clasp() -> Image.Image:
    """The clasp: a bronze band with a lens like the wreath's sockets."""
    img = band(L["clasp_len"], L["strap_w"], "bronze", "bronze_light")
    cx, cy = (L["clasp_len"] - 1) / 2, (L["strap_w"] - 1) / 2
    for y in range(L["strap_w"]):
        for x in range(L["clasp_len"]):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if d <= LENS_R - 1:
                put(img, x, y, "slate_0")
            elif d <= LENS_R:
                put(img, x, y, "bronze_dark")
            elif d <= LENS_R + 1:
                put(img, x, y, "tab_seam")
    put(img, round(cx - 1), round(cy - 1), "tab_mark")
    return img


def textures() -> tuple[dict[str, Image.Image], dict]:
    """All textures, plus the cover marks (crack ends and starts: geometry shards, post energy pixels)."""
    right = page_right()
    marks: dict = {}
    images = {
        "page_right": right,
        "page_left": right.transpose(Image.Transpose.FLIP_LEFT_RIGHT),
        "page_edge_front": page_edge_front(),
        "page_edge_fore": page_edge_fore(),
        "leather_in": leather_in(marks),
        "leather_out": leather_out(marks),
        "leather_edge": spine(),
        "bronze": canvas(4, 4, "bronze"),
        "cap": cap(),
        "crystal": canvas(4, 4, "crystal"),
        "strap": band(L["strap_len"] * 4, L["strap_w"], "strap", "strap_edge"),
        "clasp": clasp(),
        "ribbon": band(L["ribbon_w"], 40, "ribbon", "ribbon_edge", axis="x"),
        "tabs": cover_art.tab_atlas(),
    }
    return images, marks


def main() -> None:
    out = REPO / SPEC["textures"]
    out.mkdir(parents=True, exist_ok=True)
    used = set()
    images, marks = textures()
    for name, img in images.items():
        img.save(out / f"{name}.png")
        used |= {c[:3] for c in img.get_flattened_data()}
    unknown = used - set(PAL.values())
    if unknown:
        raise SystemExit(f"colours outside the palette: {sorted(unknown)[:5]}")
    if len(set(PAL.values())) != len(PAL):
        raise SystemExit("palette colours must be unique (the post maps colours back to materials)")
    (out / "cover_marks.json").write_text(json.dumps(marks, indent=2))
    print(f"textures -> {out}")


if __name__ == "__main__":
    main()
