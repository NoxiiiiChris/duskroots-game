"""5x7 proportional pixel font for the book's cards, plus a rune script.

User 2026-09-29: card text must read clearly (Pixelify at 10 px rastered
into uneven strokes, "hieroglyphs"); undiscovered things may stay in an
unreadable rune script as a gimmick. Upper case only (text is upper-cased),
German umlauts, digits and the punctuation the cards use. One glyph pixel =
one page texel, so at 2x every stroke is a clean 2x2 block.
"""
from __future__ import annotations

SPACING = 1
SPACE_W = 3

G = {
    "A": [".XXX.", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
    "B": ["XXXX.", "X...X", "X...X", "XXXX.", "X...X", "X...X", "XXXX."],
    "C": [".XXX.", "X...X", "X....", "X....", "X....", "X...X", ".XXX."],
    "D": ["XXXX.", "X...X", "X...X", "X...X", "X...X", "X...X", "XXXX."],
    "E": ["XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "XXXXX"],
    "F": ["XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "X...."],
    "G": [".XXX.", "X...X", "X....", "X.XXX", "X...X", "X...X", ".XXXX"],
    "H": ["X...X", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
    "I": ["XXX", ".X.", ".X.", ".X.", ".X.", ".X.", "XXX"],
    "J": ["..XXX", "...X.", "...X.", "...X.", "...X.", "X..X.", ".XX.."],
    "K": ["X...X", "X..X.", "X.X..", "XX...", "X.X..", "X..X.", "X...X"],
    "L": ["X....", "X....", "X....", "X....", "X....", "X....", "XXXXX"],
    "M": ["X...X", "XX.XX", "X.X.X", "X.X.X", "X...X", "X...X", "X...X"],
    "N": ["X...X", "XX..X", "X.X.X", "X..XX", "X...X", "X...X", "X...X"],
    "O": [".XXX.", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
    "P": ["XXXX.", "X...X", "X...X", "XXXX.", "X....", "X....", "X...."],
    "Q": [".XXX.", "X...X", "X...X", "X...X", "X.X.X", "X..X.", ".XX.X"],
    "R": ["XXXX.", "X...X", "X...X", "XXXX.", "X.X..", "X..X.", "X...X"],
    "S": [".XXXX", "X....", "X....", ".XXX.", "....X", "....X", "XXXX."],
    "T": ["XXXXX", "..X..", "..X..", "..X..", "..X..", "..X..", "..X.."],
    "U": ["X...X", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
    "V": ["X...X", "X...X", "X...X", "X...X", "X...X", ".X.X.", "..X.."],
    "W": ["X...X", "X...X", "X...X", "X.X.X", "X.X.X", "XX.XX", "X...X"],
    "X": ["X...X", "X...X", ".X.X.", "..X..", ".X.X.", "X...X", "X...X"],
    "Y": ["X...X", "X...X", ".X.X.", "..X..", "..X..", "..X..", "..X.."],
    "Z": ["XXXXX", "....X", "...X.", "..X..", ".X...", "X....", "XXXXX"],
    "Ä": [".X.X.", ".....", ".XXX.", "X...X", "XXXXX", "X...X", "X...X"],
    "Ö": [".X.X.", ".....", ".XXX.", "X...X", "X...X", "X...X", ".XXX."],
    "Ü": [".X.X.", ".....", "X...X", "X...X", "X...X", "X...X", ".XXX."],
    "0": [".XXX.", "X...X", "X..XX", "X.X.X", "XX..X", "X...X", ".XXX."],
    "1": ["..X..", ".XX..", "..X..", "..X..", "..X..", "..X..", ".XXX."],
    "2": [".XXX.", "X...X", "....X", "...X.", "..X..", ".X...", "XXXXX"],
    "3": ["XXXX.", "....X", "....X", ".XXX.", "....X", "....X", "XXXX."],
    "4": ["...X.", "..XX.", ".X.X.", "X..X.", "XXXXX", "...X.", "...X."],
    "5": ["XXXXX", "X....", "XXXX.", "....X", "....X", "X...X", ".XXX."],
    "6": ["..XX.", ".X...", "X....", "XXXX.", "X...X", "X...X", ".XXX."],
    "7": ["XXXXX", "....X", "...X.", "..X..", ".X...", ".X...", ".X..."],
    "8": [".XXX.", "X...X", "X...X", ".XXX.", "X...X", "X...X", ".XXX."],
    "9": [".XXX.", "X...X", "X...X", ".XXXX", "....X", "...X.", ".XX.."],
    ".": [".", ".", ".", ".", ".", ".", "X"],
    ",": ["..", "..", "..", "..", ".X", ".X", "X."],
    ":": [".", ".", "X", ".", ".", "X", "."],
    "-": ["...", "...", "...", "XXX", "...", "...", "..."],
    "–": ["....", "....", "....", "XXXX", "....", "....", "...."],
    "—": [".....", ".....", ".....", "XXXXX", ".....", ".....", "....."],
    "…": [".....", ".....", ".....", ".....", ".....", ".....", "X.X.X"],
    ";": ["..", "..", ".X", "..", ".X", ".X", "X."],
    "%": ["XX..X", "XX.X.", "...X.", "..X..", ".X...", ".X.XX", "X..XX"],
    "+": [".....", "..X..", "..X..", "XXXXX", "..X..", "..X..", "....."],
    "×": [".....", "X...X", ".X.X.", "..X..", ".X.X.", "X...X", "....."],
    "→": [".....", "..X..", "...X.", "XXXXX", "...X.", "..X..", "....."],
    "·": [".", ".", ".", "X", ".", ".", "."],
    "?": [".XXX.", "X...X", "....X", "...X.", "..X..", ".....", "..X.."],
    "!": ["X", "X", "X", "X", "X", ".", "X"],
    "&": [".XX..", "X..X.", "X.X..", ".X...", "X.X.X", "X..X.", ".XX.X"],
    "/": ["....X", "...X.", "...X.", "..X..", ".X...", ".X...", "X...."],
    "\"": ["X.X", "X.X", "...", "...", "...", "...", "..."],
    "“": ["X.X", "X.X", "...", "...", "...", "...", "..."],
    "”": ["X.X", "X.X", "...", "...", "...", "...", "..."],
    "’": ["X", "X", ".", ".", ".", ".", "."],
    "„": ["...", "...", "...", "...", "...", "X.X", "X.X"],
    "'": ["X", "X", ".", ".", ".", ".", "."],
    "(": [".X", "X.", "X.", "X.", "X.", "X.", ".X"],
    ")": ["X.", ".X", ".X", ".X", ".X", ".X", "X."],
}
# Rune script for undiscovered things: angular marks picked per letter.
RUNES = [
    ["X...X", "XX.XX", "X.X.X", "X...X", "X...X", "X...X", "X...X"],
    ["XXXXX", "..X..", ".XXX.", "X.X.X", "..X..", "..X..", "..X.."],
    ["X....", "XX...", "X.X..", "X..X.", "X.X..", "XX...", "X...."],
    ["..X..", ".X.X.", "X...X", ".X.X.", "..X..", "..X..", "..X.."],
    ["X...X", ".X.X.", "..X..", "XXXXX", "..X..", ".X.X.", "X...X"],
    ["XXX..", "X..X.", "X...X", "X..X.", "XXX..", "X....", "X...."],
    ["..X..", "..X..", "X.X.X", ".XXX.", "..X..", ".X.X.", "X...X"],
    ["X.X.X", "X.X.X", ".XXX.", "..X..", "..X..", ".XXX.", "X...X"],
]


def glyph(ch: str, runes: bool = False) -> list[str] | None:
    if ch == " ":
        return None
    if runes and ch.isalnum():
        return RUNES[ord(ch) % len(RUNES)]
    if ch not in G:
        raise ValueError(f"pixel font has no glyph for {ch!r}: add one to pixelfont.G")
    return G[ch]


def expand(text: str) -> str:
    return text.upper().replace("ß", "SS")


def length(text: str, runes: bool = False, scale: int = 1) -> int:
    w = 0
    for ch in expand(text):
        g = glyph(ch, runes)
        w += (len(g[0]) if g else SPACE_W) + SPACING
    return max(0, w - SPACING) * scale


def draw(image_draw, xy, text: str, colour, runes: bool = False, scale: int = 1) -> None:
    """Draw text; `scale` makes every glyph pixel a scale x scale block (headings)."""
    x, y = xy
    for ch in expand(text):
        g = glyph(ch, runes)
        if g is None:
            x += (SPACE_W + SPACING) * scale
            continue
        for j, row in enumerate(g):
            for i, c in enumerate(row):
                if c == "X":
                    image_draw.rectangle((x + i * scale, y + j * scale, x + (i + 1) * scale - 1, y + (j + 1) * scale - 1),
                                         fill=colour)
        x += (len(g[0]) + SPACING) * scale
