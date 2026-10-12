"""Turns the elemental stage captures into review GIFs (one per scene, a frame per 100 ms beat).

    uv run --with pillow python tools/blender_pixel/elementals/stage_gifs.py [scene ...]

Reads artifacts/elemental-stage/<scene>/f_NNN.png (game/tests/capture_elemental_stage.gd) and writes
artifacts/elemental-stage/<scene>.gif, cropped to CROP round the image centre, unscaled.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3] / "artifacts" / "elemental-stage"
CROP = (1000, 640)      # the part of a frame kept (px), round its centre
BEAT_MS = 100
COLOURS = 255


def gif(scene: Path) -> Path | None:
    frames = []
    for path in sorted(scene.glob("f_*.png")):
        image = Image.open(path).convert("RGB")
        left, top = (image.width - CROP[0]) // 2, (image.height - CROP[1]) // 2
        frames.append(image.crop((left, top, left + CROP[0], top + CROP[1])))
    if not frames:
        return None
    # One palette for the whole scene, so the ground does not flicker between frames.
    sheet = Image.new("RGB", (CROP[0], CROP[1] * min(len(frames), 8)))
    for index, frame in enumerate(frames[:: max(1, len(frames) // 8)][:8]):
        sheet.paste(frame, (0, index * CROP[1]))
    palette = sheet.quantize(COLOURS, dither=Image.Dither.NONE)
    out = ROOT / f"{scene.name}.gif"
    indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    indexed[0].save(out, save_all=True, append_images=indexed[1:], duration=BEAT_MS, loop=0)
    return out


if __name__ == "__main__":
    wanted = sys.argv[1:]
    for folder in sorted(p for p in ROOT.iterdir() if p.is_dir() and (not wanted or p.name in wanted)):
        made = gif(folder)
        print("STAGE_GIF", folder.name, made.name if made else "no frames")
