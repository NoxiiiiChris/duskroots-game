"""Deterministic pixel post-processing (plain Python + Pillow, no Blender needed).

raw logical render -> alpha cleanup -> palette quantization -> NN integer upscale
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image


def clean_alpha(img: Image.Image, threshold: int) -> Image.Image:
    """Binary alpha: {0,255}. Colour of dropped pixels is zeroed for clean PNGs."""
    img = img.convert("RGBA")
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= threshold else (0, 0, 0, 0)
    return img


def build_palette(images: list[Image.Image], limit: int) -> list[tuple[int, int, int]]:
    """One deterministic palette shared by every frame of a character (median cut over all opaque pixels)."""
    counts: dict[tuple[int, int, int], int] = {}
    for img in images:
        for r, g, b, a in img.get_flattened_data():
            if a:
                counts[(r, g, b)] = counts.get((r, g, b), 0) + 1
    colours = sorted(counts)
    if len(colours) <= limit:
        return colours
    strip = Image.new("RGB", (len(colours), 1))
    strip.putdata(colours)
    # weight by frequency by repeating rows proportional to log count would be non-trivial; median cut
    # on the unique colour set keeps rare bright marks/gloss, which matters for this character.
    q = strip.quantize(colors=limit, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = q.getpalette()[: limit * 3]
    return sorted({tuple(pal[i:i + 3]) for i in range(0, len(pal), 3)})


def apply_palette(img: Image.Image, palette: list[tuple[int, int, int]]) -> Image.Image:
    out = img.copy()
    px = out.load()
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if not a:
                continue
            key = (r, g, b)
            if key not in cache:
                cache[key] = min(palette, key=lambda p: (p[0] - r) ** 2 + (p[1] - g) ** 2 + (p[2] - b) ** 2)
            px[x, y] = (*cache[key], 255)
    return out


def upscale(img: Image.Image, factor: int) -> Image.Image:
    return img.resize((img.width * factor, img.height * factor), Image.Resampling.NEAREST)


def process_frames(raw_paths: list[Path], profile: dict, fixed_palette: list | None = None
                   ) -> tuple[list[Image.Image], list[Image.Image], list]:
    """Returns (logical_frames, final_frames, palette).

    A character-level fixed palette (character.json "palette") keeps every
    animation on identical colours; without one, a shared median-cut palette is
    derived from this frame set.
    """
    cleaned = [clean_alpha(Image.open(p), profile["alpha_threshold"]) for p in raw_paths]
    if fixed_palette:
        palette = [tuple(c) for c in fixed_palette]
    else:
        palette = build_palette(cleaned, profile["palette_limit"])
    logical = [apply_palette(c, palette) for c in cleaned]
    final = [upscale(l, profile["integer_scale"]) for l in logical]
    return logical, final, palette
