"""Placeholder matter icons of the fragment-mob materials (plain Python + Pillow).

    python3 tools/fragment_ui_icons.py   -> game/art/2d/ui/fragment/mat_<id>{,_sm,_hd}.png

Like the A4.5 placeholders (game/art/2d/ui/a45/README.md): 16 px pixel silhouettes with the navy outline,
scaled with nearest neighbour to the rift-tool icon sizes (24 px "_sm", 40 px "_hd"), until the user's
generated icons are reviewed. Basalt (the Glutkaefer's matter, buildable) and the three rare element
ingredients: Glimmender Splitter (flame), Frostdaune (frost), Sedimentkern (earth).
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[1]
OUT = REPO / "game" / "art" / "2d" / "ui" / "fragment"
SIZE = 16
SCALES = {"": 16, "_sm": 24, "_hd": 40}
OUTLINE = (22, 26, 48, 255)
ICONS = {
    "basalt": ({"a": (38, 40, 48), "b": (62, 64, 74), "c": (92, 96, 108), "d": (130, 134, 146)}, [
        "................",
        "......dddd......",
        "....ddccccdd....",
        "..ddccccccccdd..",
        ".bdccccccccccda.",
        ".bbbddccccddaaa.",
        ".bbbbbddddaaaaa.",
        ".bbabbbbaaaabaa.",
        ".bbabbbbaaaabaa.",
        ".bbabbbbaaaabaa.",
        ".bbabbbbaaaabaa.",
        ".bbabbbbaaaabaa.",
        "..bbabbbaaabaa..",
        "....bbbbaaaa....",
        "......bbaa......",
        "................"]),
    "glimmer_shard": ({"a": (120, 36, 20), "b": (220, 90, 30), "c": (255, 160, 60), "d": (255, 232, 150)}, [
        "................",
        "........a.......",
        ".......aba......",
        ".......abca.....",
        "......abcca.....",
        "......abdca.....",
        ".....abcdca.....",
        ".....abddcba....",
        "....abcddcba....",
        "....abcdccba....",
        "....abccccba....",
        ".....abcccba....",
        ".....abbccba....",
        "......abbba.....",
        ".......aaa......",
        "................"]),
    "frost_down": ({"a": (70, 120, 170), "b": (140, 200, 240), "c": (200, 236, 255), "d": (255, 255, 255)}, [
        "................",
        "...........cd...",
        "..........cdc...",
        ".........bcdb...",
        "........bcdcb...",
        ".......bccdb....",
        "......bccdcb....",
        ".....bbcdcb.....",
        "....bbcdcbb.....",
        "...bbcdcbb......",
        "...bcdcbb.......",
        "..bbdbbb........",
        "..bdab..........",
        ".ada............",
        ".a..............",
        "................"]),
    "sediment_core": ({"a": (92, 70, 48), "b": (140, 108, 72), "c": (190, 156, 110), "d": (220, 196, 150)}, [
        "................",
        "......aaaa......",
        "....aabbbbaa....",
        "...abbccccbba...",
        "..abccccccccba..",
        "..adddddddddda..",
        ".abbbbbbbbbbbba.",
        ".abccccccccccba.",
        ".adddddddddddda.",
        ".abbbbbbbbbbbba.",
        "..acccccccccca..",
        "..abbbbbbbbbba..",
        "...adddddddda...",
        "....aabbbbaa....",
        "......aaaa......",
        "................"]),
}


def icon(colours: dict, rows: list[str]) -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows):
        for x, mark in enumerate(row):
            if mark != ".":
                px[x, y] = colours[mark] + (255,)
    out = img.copy()
    o = out.load()
    for y in range(SIZE):
        for x in range(SIZE):
            if px[x, y][3]:
                continue
            if any(0 <= x + dx < SIZE and 0 <= y + dy < SIZE and px[x + dx, y + dy][3]
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                o[x, y] = OUTLINE
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (colours, rows) in ICONS.items():
        assert len(rows) == SIZE and all(len(r) == SIZE for r in rows), name
        base = icon(colours, rows)
        for suffix, size in SCALES.items():
            base.resize((size, size), Image.NEAREST).save(OUT / f"mat_{name}{suffix}.png")
    print(sorted(p.name for p in OUT.glob("*.png")))


if __name__ == "__main__":
    main()
