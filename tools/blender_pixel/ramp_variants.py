"""Review sheet of a creature's colour variants (key ramps recoloured as the game will do it).

A self-modelled creature renders the parts the game recolours in a key ramp (character.json "ramps",
`ramp_palette.py`): the exact colours of that ramp are swapped for a variant's colours, step by step.
character.json "variants" lists them: name -> {"label": the sheet's caption, "ramps": {key ramp:
colours, dark to light, as many as the key ramp}, "bands": {band: colour} (a glow band's colour, which
the game tints), optional "glow": true}.

    python3 tools/blender_pixel/ramp_variants.py <creature> [--clip static] [--scale 2] [--views s,se,e] [--columns 1] [--frame 0]
    -> build/sprites/<creature>/variants_<clip>.png (one key pose of each view, on a mid and a dark ground)

A glowing variant gets a stepped halo here as a hint; the real glow is the game shader's.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
GROUNDS = ((86, 74, 58), (20, 18, 28))    # a mid ground and the caves' near black
TEXT = (238, 230, 214)
LABEL_H = 14                               # px of caption above each row (before scaling)
PAD = 4
HALO_ALPHA = (110, 64, 30)                 # a glowing variant's hint: rings of 1 px, fading


def recolour(frame: Image.Image, swap: dict[tuple, tuple]) -> Image.Image:
    out = frame.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in swap:
                px[x, y] = (*swap[(r, g, b)], a)
    return out


def halo(frame: Image.Image, colours: set[tuple]) -> Image.Image:
    """The frame with stepped rings of the brightest glow colour round its glowing pixels (never over the figure)."""
    px = frame.load()
    lit = {(x, y) for y in range(frame.height) for x in range(frame.width) if px[x, y][3] and px[x, y][:3] in colours}
    if not lit:
        return frame
    tint = max(colours, key=sum)
    out = frame.copy()
    opx = out.load()
    ring = lit
    for alpha in HALO_ALPHA:
        wider = {(x + dx, y + dy) for x, y in ring for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))} | ring
        for x, y in wider - ring:
            if 0 <= x < out.width and 0 <= y < out.height and not opx[x, y][3]:
                opx[x, y] = (*tint, alpha)
        ring = wider
    return out


def swaps(char: dict, name: str, variant: dict) -> dict[tuple, tuple]:
    """A variant's colour swap: every key ramp colour and band colour -> its new colour."""
    swap: dict[tuple, tuple] = {}
    for ramp, colours in variant.get("ramps", {}).items():
        key = char["ramps"][ramp]
        if len(colours) != len(key):
            raise SystemExit(f"variant {name}: {len(colours)} colours for the {len(key)} of ramp {ramp}")
        swap.update({tuple(old): tuple(new) for old, new in zip(key, colours)})
    for band, colour in variant.get("bands", {}).items():
        swap[tuple(char["bands"][band])] = tuple(colour)
    return swap


def build(creature: str, clip: str, scale: int, views: list[str], columns: int, frame: int = 0) -> Path:
    """One tile per variant (its views side by side, captioned), `columns` tiles a row; the whole grid once
    on each ground. `frame` picks the clip's key pose."""
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    root = REPO / "build" / "sprites" / creature
    frames = [Image.open(sorted((root / "exports" / "frames" / clip / view).glob("*.png"))[frame]).convert("RGBA")
              for view in views]
    boxes = [image.getbbox() for image in frames]
    box = (min(b[0] for b in boxes) - PAD, min(b[1] for b in boxes) - PAD,
           max(b[2] for b in boxes) + PAD, max(b[3] for b in boxes) + PAD)
    w, h = box[2] - box[0], box[3] - box[1]
    variants = list(char["variants"].items())
    rows = -(-len(variants) // columns)
    tile_w, tile_h = w * len(views), h + LABEL_H
    sheet = Image.new("RGB", (tile_w * columns, tile_h * rows * len(GROUNDS)), GROUNDS[0])
    captions = []
    for g, ground in enumerate(GROUNDS):
        for index, (name, variant) in enumerate(variants):
            swap = swaps(char, name, variant)
            left, top = (index % columns) * tile_w, (g * rows + index // columns) * tile_h
            captions.append(((left + PAD) * scale, top * scale, variant.get("label", name)))
            for v, image in enumerate(frames):
                tile = recolour(image, swap).crop(box)
                if variant.get("glow"):
                    tile = halo(tile, set(swap.values()))
                cell = Image.new("RGB", (w, tile_h), ground)
                cell.paste(tile, (0, LABEL_H), tile)
                sheet.paste(cell, (left + v * w, top))
    sheet = sheet.resize((sheet.width * scale, sheet.height * scale), Image.Resampling.NEAREST)
    draw = ImageDraw.Draw(sheet)
    for x, y, text in captions:
        draw.text((x, y + 4), text, fill=TEXT)
    out = root / f"variants_{clip}.png"
    sheet.save(out)
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("--clip", default="static")
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--views", default="s,se,e")
    ap.add_argument("--columns", type=int, default=1, help="variants per row")
    ap.add_argument("--frame", type=int, default=0, help="which key pose of the clip (0 = the first)")
    a = ap.parse_args()
    print(build(a.creature, a.clip, a.scale, a.views.split(","), a.columns, a.frame))


if __name__ == "__main__":
    main()
