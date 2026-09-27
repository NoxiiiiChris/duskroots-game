"""Derive the Fadenfuchs sprite palette from the reference views (plain Python + Pillow).

    python3 tools/blender_pixel/characters/fadenfuchs/derive_palette.py [--colours 24] [--write]

Frequency-weighted median cut over every opaque pixel of the cut reference views
(reference/views/, all 8 directions), so the dominant near-black fur keeps several
steps. The reserved bands (outline, thread, no_face) are appended unchanged; the
material renders them exactly and pixelpost keeps them out of the quantisation. A
derived colour equal to a reserved band is dropped (the thread band must stay unique:
the game glow matches it exactly, the cream tail tip must never become a thread).
--write stores the result as character.json "palette".
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
CHAR_PATH = HERE / "character.json"
RESERVED = ("outline", "thread", "no_face")


def derive(colours: int) -> list[list[int]]:
    char = json.loads(CHAR_PATH.read_text())
    pixels = []
    for view in sorted((REPO / char["reference"]["dir"] / "views").glob("*.png")):
        pixels += [p[:3] for p in Image.open(view).convert("RGBA").get_flattened_data() if p[3] >= 128]
    strip = Image.new("RGB", (len(pixels), 1))
    strip.putdata(pixels)
    q = strip.quantize(colors=colours, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = q.getpalette()[: colours * 3]
    derived = sorted({tuple(pal[i:i + 3]) for i in range(0, len(pal), 3)})
    reserved = [tuple(char["bands"][k]) for k in RESERVED]
    return [list(c) for c in derived if c not in reserved] + [list(c) for c in reserved]


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--colours", type=int, default=24)
    ap.add_argument("--write", action="store_true")
    a = ap.parse_args()
    palette = derive(a.colours)
    print(json.dumps(palette))
    if a.write:
        char = json.loads(CHAR_PATH.read_text())
        char["palette"] = palette
        char["palette_note"] = (f"derive_palette.py --colours {a.colours}: frequency-weighted median cut of the "
                                "8 cut reference views + the reserved bands (outline, thread, no_face)")
        CHAR_PATH.write_text(json.dumps(char, indent=1) + "\n")


if __name__ == "__main__":
    main()
