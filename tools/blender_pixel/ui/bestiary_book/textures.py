"""Pixel textures of the bestiary book (Pillow only, deterministic).

    python3 tools/blender_pixel/ui/bestiary_book/textures.py

Every texture is authored at one texel per output pixel on the surface it
covers (flat pages and covers land 1:1 in the render, see book.json
"layout_notes") and uses only the named colours of book.json "palette", so
the pixel post can map each rendered colour back to its material ramp.
Writes art/blender/ui/bestiary_book/textures/*.png.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
SPEC = json.loads((HERE / "book.json").read_text())
PAL = {name: tuple(entry["rgb"]) for name, entry in SPEC["palette"].items() if name != "notes"}
L = SPEC["layout"]
PAGE_W, PAGE_H = L["page_w"], L["page_h"]
BLOCK_W = PAGE_W + L["fore_round"]
COVER_W = BLOCK_W + L["cover_over_x"]
COVER_H = PAGE_H + 2 * L["cover_over_y"]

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
# Leather: grain clumps, rune line and tooled groove insets from the free edges.
GRAIN_SHARE = 0.10
LIGHT_SHARE = 0.025
RUNE_INSET = 3
GROOVE_INSET = 5
COVER_RUNE_INSET = 8
COVER_GROOVE_INSET = 11
HINGE_GROOVE = (8, 9)
RUNE_CIRCLE_R = 32
GLYPH_SPACING = 22
# 3x5 rune glyphs (X = rune), placed along the bottom margin and the cover circle.
GLYPHS = [
    ["X.X", "XXX", ".X.", ".X.", ".X."],
    [".X.", "XX.", ".XX", "XX.", ".X."],
    ["X..", "XX.", "X.X", "XX.", "X.."],
    ["XXX", ".X.", "X.X", ".X.", "XXX"],
]


def noise(x: int, y: int, salt: str) -> float:
    digest = hashlib.blake2b(f"{salt}:{x},{y}".encode(), digest_size=4).digest()
    return int.from_bytes(digest, "little") / 0xFFFFFFFF


def canvas(w: int, h: int, fill: str) -> Image.Image:
    return Image.new("RGBA", (w, h), PAL[fill] + (255,))


def put(img: Image.Image, x: int, y: int, name: str) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), PAL[name] + (255,))


def stamp(img: Image.Image, pattern: list[str], x0: int, y0: int, keys: dict, flip_x=False, flip_y=False) -> None:
    for j, row in enumerate(pattern):
        for i, ch in enumerate(row):
            if ch in keys:
                x = x0 - i if flip_x else x0 + i
                y = y0 - j if flip_y else y0 + j
                put(img, x, y, keys[ch])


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


def leather_grain(img: Image.Image, salt: str) -> None:
    for y in range(0, img.height, 2):
        for x in range(0, img.width, 2):
            n = noise(x, y, salt)
            name = "leather_grain" if n < GRAIN_SHARE else "leather_light" if n > 1 - LIGHT_SHARE else None
            if name:
                for dx, dy in ((0, 0), (1, 0), (0, 1)) if n < GRAIN_SHARE / 2 else ((0, 0),):
                    put(img, x + dx, y + dy, name)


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


def leather_in() -> Image.Image:
    """Board top (the turn-in margin around the open pages): spine at x = 0."""
    img = canvas(COVER_W, COVER_H, "leather")
    leather_grain(img, "in")
    free_edges(img, 0, "leather_light")
    free_edges(img, GROOVE_INSET, "leather_groove")
    free_edges(img, RUNE_INSET, "rune")
    # Rune glyphs in the front margin, between the groove and the page block.
    y0 = COVER_H - 1 - GROOVE_INSET - 1 - 5
    for i, x in enumerate(range(GLYPH_SPACING // 2 + 6, COVER_W - 14, GLYPH_SPACING)):
        stamp(img, GLYPHS[i % len(GLYPHS)], x, y0, {"X": "rune"})
    return img


def leather_out() -> Image.Image:
    """Front cover outside (seen when closed): hinge groove at the spine,
    tooled border with a rune line, rune circle round the medallion."""
    img = canvas(COVER_W, COVER_H, "leather")
    leather_grain(img, "out")
    free_edges(img, 0, "leather_light")
    for x in HINGE_GROOVE:
        for y in range(COVER_H):
            put(img, x, y, "leather_groove")
    free_edges(img, COVER_GROOVE_INSET, "leather_groove", spine_inset=HINGE_GROOVE[1] + COVER_GROOVE_INSET - 5)
    free_edges(img, COVER_RUNE_INSET, "rune", spine_inset=HINGE_GROOVE[1] + COVER_RUNE_INSET - 5)
    cx, cy = COVER_W // 2, COVER_H // 2
    r2_in, r2_out = (RUNE_CIRCLE_R - 0.5) ** 2, (RUNE_CIRCLE_R + 0.5) ** 2
    for y in range(cy - RUNE_CIRCLE_R - 1, cy + RUNE_CIRCLE_R + 2):
        for x in range(cx - RUNE_CIRCLE_R - 1, cx + RUNE_CIRCLE_R + 2):
            if r2_in <= (x - cx + 0.5) ** 2 + (y - cy + 0.5) ** 2 < r2_out:
                put(img, x, y, "rune")
    reach = RUNE_CIRCLE_R + 5
    for i, (dx, dy) in enumerate(((0, -reach), (reach, 0), (0, reach), (-reach, 0))):
        stamp(img, GLYPHS[i], cx + dx - 1, cy + dy - 2, {"X": "rune_bright"})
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
    img = band(L["clasp_len"], L["strap_w"], "bronze", "bronze_light")
    for y in range(L["strap_w"] // 2 - 2, L["strap_w"] // 2 + 2):
        for x in range(3, 6):
            put(img, x, y, "bronze_dark")
    return img


def textures() -> dict[str, Image.Image]:
    right = page_right()
    return {
        "page_right": right,
        "page_left": right.transpose(Image.Transpose.FLIP_LEFT_RIGHT),
        "page_edge_front": page_edge_front(),
        "page_edge_fore": page_edge_fore(),
        "leather_in": leather_in(),
        "leather_out": leather_out(),
        "leather_edge": canvas(COVER_W, 2, "leather_edge"),
        "bronze": canvas(4, 4, "bronze"),
        "crystal": canvas(4, 4, "crystal"),
        "strap": band(L["strap_len"] * 4, L["strap_w"], "strap", "strap_edge"),
        "clasp": clasp(),
        "ribbon": band(L["ribbon_w"], 40, "ribbon", "ribbon_edge", axis="x"),
    }


def main() -> None:
    out = REPO / SPEC["textures"]
    out.mkdir(parents=True, exist_ok=True)
    used = set()
    for name, img in textures().items():
        img.save(out / f"{name}.png")
        used |= {c[:3] for c in img.get_flattened_data()}
    unknown = used - set(PAL.values())
    if unknown:
        raise SystemExit(f"colours outside the palette: {sorted(unknown)[:5]}")
    if len(set(PAL.values())) != len(PAL):
        raise SystemExit("palette colours must be unique (the post maps colours back to materials)")
    print(f"textures -> {out}")


if __name__ == "__main__":
    main()
