"""Model-gate review sheet for a creature (plain Python + Pillow).

    python3 tools/blender_pixel/model_gate.py <creature> [--scale 2] [--looks]
    -> build/sprites/<creature>/model_gate.png (--looks: look_compare.png, rows A + style variants + reference;
       a C+ variant ("post": "cplus") reads build/sprites/<creature>/pixel/<variant>/static, posted by
       creature_layers.post_character from the static render with its data pass)

Three rows per direction column (S, SE, E, NE, N, NW, W, SW): the clay turnaround
(clay_poses.py --animation static, angles 0..315 in the same order), the static pixel render
(build.py <creature> static) and the user's reference framed at the render's South height
(creature_reference.py --frame). Pixel rows are scaled with nearest neighbour.

The clay row comes from (ortho / centre-z framed on the creature's master size):
    Blender --background <master.blend> --python tools/blender_pixel/clay_poses.py -- --character <creature> \
        --animation static --out build/sprites/<creature>/clay_static.png \
        --angles 0,45,90,135,180,225,270,315 --size 256 --ortho <2.0..2.6> --centre-z <0.35..0.75>
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw

import creature_layers
from creature_reference import NAMES

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
ORDER = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
BG, CHECK, TEXT = (70, 86, 72, 255), (80, 97, 82, 255), (235, 235, 225, 255)
CHECKER = 16
LABEL_H = 18


def build(creature: str, scale: int, looks: bool = False) -> Path:
    """looks: rows = the main build (A), every character.json style variant and the reference
    (look_compare.png) instead of clay / pixel / reference (model_gate.png)."""
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    sprites = REPO / "build" / "sprites"
    out_dir = sprites / creature
    tok = prof["direction_file_tokens"]
    frame = prof["output_width"]
    cell = frame * scale
    if looks:
        variants = char.get("style_variants", {})
        # a creature-post variant has its own sheet build (build.py --style-variant), a C+ variant its frames
        # from creature_layers.post_character (its look key)
        pixel_rows = [("A Standard", out_dir)] + [
            (v["label"], k if v.get("post") == creature_layers.POST_CPLUS else sprites / f"{creature}_{k}")
            for k, v in variants.items()]
        static_raw = json.loads((out_dir / "renders" / "raw" / "static" / "manifest.json").read_text())
        rows = [label for label, _ in pixel_rows] + ["Referenz"]
    else:
        clay = Image.open(out_dir / "clay_static.png").convert("RGBA")
        clay_size = clay.height
        pixel_rows = [("Pixel (static)", out_dir)]
        rows = ["Clay", "Pixel (static)", "Referenz"]
    sheet = Image.new("RGBA", (cell * len(ORDER), LABEL_H + len(rows) * (cell + LABEL_H)), BG)
    d = ImageDraw.Draw(sheet)
    for y in range(0, sheet.height, CHECKER):
        for x in range(0, sheet.width, CHECKER):
            if (x // CHECKER + y // CHECKER) % 2:
                d.rectangle([x, y, x + CHECKER - 1, y + CHECKER - 1], fill=CHECK)
    for c, direction in enumerate(ORDER):
        x = c * cell
        d.text((x + 4, 2), direction, fill=TEXT)
        tiles = [] if looks else [clay.crop((c * clay_size, 0, (c + 1) * clay_size, clay_size))
                                  .resize((cell, cell), Image.LANCZOS)]
        for _label, root in pixel_rows:
            if isinstance(root, str):   # a C+ look: posted by creature_layers from the static render
                raw = static_raw["frames"][direction][0]
                pix = creature_layers.pixel_frame(creature, f"{root}/static", raw)
            else:
                pix = root / "exports" / "frames" / "static" / tok[direction] / f"{creature}_static_{tok[direction]}_000.png"
            tiles.append(Image.open(pix).convert("RGBA").resize((cell, cell), Image.NEAREST))
        ref = REPO / char["reference_dir"] / f"{NAMES[direction]}.png"
        tiles.append(Image.open(ref).convert("RGBA").resize((cell, cell), Image.NEAREST) if ref.exists() else None)
        for r, tile in enumerate(tiles):
            y = LABEL_H + r * (cell + LABEL_H)
            if c == 0:
                d.text((4, y + 2), rows[r], fill=TEXT)
            if tile is not None:
                sheet.alpha_composite(tile, (x, y + LABEL_H))
            else:
                d.text((x + 8, y + LABEL_H + cell // 2), "(keine Ansicht)", fill=TEXT)
    path = out_dir / ("look_compare.png" if looks else "model_gate.png")
    sheet.save(path)
    return path


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--looks", action="store_true", help="look variants instead of the model gate")
    a = ap.parse_args()
    print(build(a.creature, a.scale, a.looks))
