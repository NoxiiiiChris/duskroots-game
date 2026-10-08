"""Codex pixel font for the game: the 5x7 font of the codex cards as a bitmap font.

    python3 tools/blender_pixel/ui/dusk_codex/export_font.py           # write game/art/fonts/codex_pixel.{png,fnt}
    python3 tools/blender_pixel/ui/dusk_codex/export_font.py --check   # the files match the glyphs (check suite)

The codex cards draw their text with pixelfont.py (user 2026-09-29: Pixelify
at 10 px rastered into uneven strokes). The menus' codex pages (A4.95) use
the same glyphs through Godot's BMFont import: one glyph pixel is one page
texel, advance = glyph width + pixelfont.SPACING, the space is SPACE_W wide.
The font is upper case; lower-case letters and umlauts point at the same
glyphs, so typed text shows without a conversion. Other characters fall back
to the lore font (game/art/fonts/codex.tres). The rune script of the cards
(pixelfont.RUNES, for what is not discovered yet) sits at the private-use
code points RUNE_BASE + index.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import pixelfont  # noqa: E402

REPO = HERE.parents[3]
FOLDER = REPO / "game/art/fonts"
ATLAS = "codex_pixel.png"
FONT = "codex_pixel.fnt"
FACE = "Duskroot Codex"
GLYPH_HEIGHT = 7
# Two free rows between lines, as the cards set their text.
LINE_HEIGHT = GLYPH_HEIGHT + 2
ATLAS_COLUMNS = 16
CELL = (7 + 1, GLYPH_HEIGHT + 1)   # widest glyph (a rune) and the height, one free pixel each
RUNE_BASE = 0xE000
INK = (255, 255, 255, 255)


def characters() -> list[tuple[int, str]]:
    """(code point, glyph key): every glyph, plus the lower case of the letters."""
    result = []
    for key in glyphs():
        result.append((ord(key), key))
        lower = key.lower()
        if lower != key and len(lower) == 1 and lower not in pixelfont.G:
            result.append((ord(lower), key))
    return sorted(result)


def glyphs() -> dict:
    """Glyph key -> rows; a rune (shorter than a letter) stands on the base line."""
    result = dict(pixelfont.G)
    for index, rune in enumerate(pixelfont.RUNES):
        blank = "." * len(rune[0])
        result[chr(RUNE_BASE + index)] = [blank] * (GLYPH_HEIGHT - len(rune)) + list(rune)
    return result


def build() -> tuple[Image.Image, str]:
    table = glyphs()
    keys = list(table)
    rows = -(-len(keys) // ATLAS_COLUMNS)
    atlas = Image.new("RGBA", (ATLAS_COLUMNS * CELL[0], rows * CELL[1]), (0, 0, 0, 0))
    place = {}
    for index, key in enumerate(keys):
        glyph = table[key]
        if len(glyph) != GLYPH_HEIGHT or len({len(row) for row in glyph}) != 1 or not 1 <= len(glyph[0]) <= CELL[0] - 1:
            raise SystemExit(f"glyph {key!r} is not {GLYPH_HEIGHT} rows of one width (1..{CELL[0] - 1})")
        x, y = (index % ATLAS_COLUMNS) * CELL[0], (index // ATLAS_COLUMNS) * CELL[1]
        place[key] = (x, y, len(glyph[0]))
        for j, row in enumerate(glyph):
            for i, mark in enumerate(row):
                if mark == "X":
                    atlas.putpixel((x + i, y + j), INK)
    chars = characters()
    lines = [
        f'info face="{FACE}" size={GLYPH_HEIGHT} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        f"common lineHeight={LINE_HEIGHT} base={GLYPH_HEIGHT} scaleW={atlas.width} scaleH={atlas.height} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4",
        f'page id=0 file="{ATLAS}"',
        f"chars count={len(chars) + 1}",
        f"char id=32 x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance={pixelfont.SPACE_W + pixelfont.SPACING} page=0 chnl=15",
    ]
    for code, key in chars:
        x, y, width = place[key]
        lines.append(f"char id={code} x={x} y={y} width={width} height={GLYPH_HEIGHT} xoffset=0 yoffset=0 "
                     f"xadvance={width + pixelfont.SPACING} page=0 chnl=15")
    return atlas, "\n".join(lines) + "\n"


def main() -> int:
    atlas, font = build()
    if "--check" in sys.argv:
        # Pixels, not file bytes: a PNG's bytes depend on the zlib that wrote it.
        stored = Image.open(FOLDER / ATLAS).convert("RGBA")
        if stored.size != atlas.size or stored.tobytes() != atlas.tobytes() or (FOLDER / FONT).read_text() != font:
            print("CODEX FONT FAILED: the exported font differs from pixelfont.py; run export_font.py and review", file=sys.stderr)
            return 1
        print(f"CODEX FONT: {len(characters())} characters match pixelfont.py")
        return 0
    atlas.save(FOLDER / ATLAS, "PNG", optimize=False, compress_level=9)
    (FOLDER / FONT).write_text(font)
    print(f"CODEX FONT: wrote {len(characters())} characters to {FOLDER.relative_to(REPO)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
