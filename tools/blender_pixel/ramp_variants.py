"""Review sheet of a creature's colour variants (key ramps recoloured as the game will do it).

A self-modelled creature renders the parts the game recolours in a key ramp (character.json "ramps",
`ramp_palette.py`): the exact colours of that ramp are swapped for a variant's colours, step by step.
character.json "variants" lists them: name -> {"ramp": key ramp, "colours": dark to light, as many as
the key ramp, "label": the sheet's caption, optional "glow": true}.

    python3 tools/blender_pixel/ramp_variants.py <creature> [--clip static] [--scale 2] [--views s,se,e]
    -> build/sprites/<creature>/variants_<clip>.png (first frame of each view, on a mid and a dark ground)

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


def build(creature: str, clip: str, scale: int, views: list[str]) -> Path:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    root = REPO / "build" / "sprites" / creature
    frames = [Image.open(sorted((root / "exports" / "frames" / clip / view).glob("*.png"))[0]).convert("RGBA")
              for view in views]
    boxes = [frame.getbbox() for frame in frames]
    box = (min(b[0] for b in boxes) - PAD, min(b[1] for b in boxes) - PAD,
           max(b[2] for b in boxes) + PAD, max(b[3] for b in boxes) + PAD)
    w, h = box[2] - box[0], box[3] - box[1]
    variants = char["variants"]
    sheet = Image.new("RGB", (w * len(views) * len(GROUNDS), (h + LABEL_H) * len(variants)), GROUNDS[0])
    captions = []
    for row, (name, variant) in enumerate(variants.items()):
        key = [tuple(c) for c in char["ramps"][variant["ramp"]]]
        new = [tuple(c) for c in variant["colours"]]
        if len(new) != len(key):
            raise SystemExit(f"variant {name}: {len(new)} colours for the {len(key)} of ramp {variant['ramp']}")
        top = row * (h + LABEL_H)
        captions.append((PAD * scale, top * scale, variant.get("label", name)))
        for g, ground in enumerate(GROUNDS):
            for v, frame in enumerate(frames):
                tile = recolour(frame, dict(zip(key, new))).crop(box)
                if variant.get("glow"):
                    tile = halo(tile, set(new))
                cell = Image.new("RGB", (w, h + LABEL_H), ground)
                cell.paste(tile, (0, LABEL_H), tile)
                sheet.paste(cell, ((g * len(views) + v) * w, top))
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
    a = ap.parse_args()
    print(build(a.creature, a.clip, a.scale, a.views.split(",")))


if __name__ == "__main__":
    main()
