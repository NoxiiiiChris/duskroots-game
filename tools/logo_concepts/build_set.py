#!/usr/bin/env -S uv run --quiet --with numpy --with pillow python
"""Derive the Duskroot logo set from approved Codex concept sheets.

Input: raw concept sheets on the flat key colour (see generate.py). Output
under brand/duskroot_logo_v2/ (outside game/; nothing here is runtime art):

  master/    cut-out masters, painterly (soft source pixels) and grid (hard
             pixel grid, limited palette), plus integer-scaled grid exports
  mono/      one-colour wordmark (cream for dark, ink for light backgrounds)
  platforms/ ready-made formats composed on the night plate

Usage:
    uv run tools/logo_concepts/build_set.py --main E --wide F --square G --word I
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import random
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

PROJECT = Path(__file__).resolve().parents[2]
CONCEPT_DIR = Path.home() / "Downloads" / "Inspo" / "logo_concepts"
OUT_DIR = PROJECT / "brand" / "duskroot_logo_v2"

KEY = np.array([255, 0, 255], dtype=np.float32)
KEY_STRENGTH_MIN = 24.0      # magenta-ness below this is real artwork
KEY_STRENGTH_FULL = 235.0    # magenta-ness at/above this is pure key
ALPHA_HARD_CUT = 0.5         # grid master: coverage needed to stay opaque
GRID_FACTOR = 4              # source pixels per logical pixel
GRID_COLOURS = 56            # palette size of the grid master
TRIM_MARGIN_LOGICAL = 3      # transparent margin around a master, logical px
CREAM = (243, 230, 196)
INK = (16, 19, 31)
PLATE_TOP = (9, 13, 30)
PLATE_BOTTOM = (24, 33, 66)
STAR_COUNT_PER_MEGAPIXEL = 70
STAR_COLOUR = (214, 224, 255)
MONO_LUMA_CUT = 150          # luminance above this counts as lettering
MONO_SATURATION_MAX = 0.42   # cream lettering and roots; moss and leaves are saturated
MONO_DESPECKLE_PASSES = 2    # drop pixels without a 4-neighbour, this many times
INTEGER_FIT_MIN = 0.85       # integer scale is used when it keeps this share of the fit
LIGHT_OUTLINE_LOGICAL = 1    # outline added around the light-background variant


@dataclass(frozen=True)
class Format:
    name: str
    width: int
    height: int
    source: str          # "main" | "wide" | "square" | "word"
    fill: float          # share of the safe box the logo may occupy
    plate: bool = True   # False: transparent canvas (Steam library logo)
    safe: tuple[int, int] | None = None  # platform safe zone; defaults to the canvas


FORMATS: tuple[Format, ...] = (
    # TikTok / Reels / Shorts
    Format("tiktok_endcard_1080x1920", 1080, 1920, "main", 0.80),
    Format("tiktok_profile_200x200", 200, 200, "square", 0.92),
    # Instagram + X
    Format("instagram_post_1080x1080", 1080, 1080, "square", 0.92),
    Format("instagram_portrait_1080x1350", 1080, 1350, "main", 0.84),
    Format("social_landscape_og_1200x630", 1200, 630, "main", 0.88),
    Format("x_profile_400x400", 400, 400, "square", 0.92),
    # YouTube / X banner / Discord
    Format("youtube_banner_2560x1440", 2560, 1440, "wide", 0.92, safe=(1546, 423)),
    Format("x_header_1500x500", 1500, 500, "wide", 0.80),
    Format("discord_icon_512x512", 512, 512, "square", 0.94),
    Format("discord_banner_960x540", 960, 540, "main", 0.86),
    # Steam
    Format("steam_header_capsule_920x430", 920, 430, "main", 0.88),
    Format("steam_small_capsule_462x174", 462, 174, "wide", 0.82),
    Format("steam_main_capsule_1232x706", 1232, 706, "main", 0.88),
    Format("steam_vertical_capsule_748x896", 748, 896, "main", 0.84),
    Format("steam_library_capsule_600x900", 600, 900, "main", 0.84),
    Format("steam_library_hero_3840x1240", 3840, 1240, "main", 0.80),
    Format("steam_library_logo_1280x720", 1280, 720, "main", 0.96, plate=False),
)


def key_strength(rgb: np.ndarray) -> np.ndarray:
    """How much of each pixel is the key colour, 0..255 (min(R,B) - G)."""
    return np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]


def cut_out(path: Path) -> Image.Image:
    """Remove the flat key colour; decontaminate edge pixels (soft alpha)."""
    rgb = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32)
    strength = np.clip(key_strength(rgb), 0.0, 255.0)
    span = KEY_STRENGTH_FULL - KEY_STRENGTH_MIN
    alpha = 1.0 - np.clip((strength - KEY_STRENGTH_MIN) / span, 0.0, 1.0)
    safe = np.maximum(alpha, 1e-3)[..., None]
    colour = (rgb - (1.0 - alpha[..., None]) * KEY) / safe
    colour = np.clip(colour, 0.0, 255.0)
    out = np.dstack([colour, alpha * 255.0]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def trim(image: Image.Image, margin: int) -> Image.Image:
    box = image.getchannel("A").point(lambda v: 255 if v > 16 else 0).getbbox()
    if box is None:
        raise ValueError("cut-out is empty")
    padded = (box[0] - margin, box[1] - margin, box[2] + margin, box[3] + margin)
    canvas = Image.new("RGBA", (padded[2] - padded[0], padded[3] - padded[1]))
    canvas.paste(image.crop(box), (margin, margin))
    return canvas


def to_grid(cutout: Image.Image, factor: int, colours: int) -> Image.Image:
    """Hard pixel grid: area-average to logical pixels, quantise, cut alpha."""
    width = max(1, cutout.width // factor)
    height = max(1, cutout.height // factor)
    arr = np.asarray(cutout, dtype=np.float32)
    premult = arr[..., :3] * (arr[..., 3:4] / 255.0)
    pm = Image.fromarray(np.dstack([premult, arr[..., 3:4]]).astype(np.uint8), "RGBA")
    small = np.asarray(pm.resize((width, height), Image.Resampling.BOX), dtype=np.float32)
    alpha = small[..., 3] / 255.0
    rgb = small[..., :3] / np.maximum(alpha, 1e-3)[..., None]
    solid = alpha >= ALPHA_HARD_CUT
    rgb_img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")
    quant = rgb_img.quantize(colors=colours, method=Image.Quantize.MEDIANCUT,
                             dither=Image.Dither.NONE).convert("RGB")
    out = np.dstack([np.asarray(quant), np.where(solid, 255, 0).astype(np.uint8)])
    return Image.fromarray(out, "RGBA")


def scale_nearest(image: Image.Image, factor: int) -> Image.Image:
    return image.resize((image.width * factor, image.height * factor),
                        Image.Resampling.NEAREST)


def add_outline(image: Image.Image, thickness: int, colour: tuple[int, int, int]) -> Image.Image:
    """Dark outline around the silhouette, for light backgrounds (grid pixels)."""
    pad = thickness + 1
    canvas = Image.new("RGBA", (image.width + 2 * pad, image.height + 2 * pad))
    canvas.paste(image, (pad, pad))
    alpha = canvas.getchannel("A")
    grown = alpha.filter(ImageFilter.MaxFilter(2 * thickness + 1))
    base = Image.new("RGBA", canvas.size, colour + (0,))
    base.putalpha(grown)
    base.alpha_composite(canvas)
    return base


def monochrome(image: Image.Image, colour: tuple[int, int, int]) -> Image.Image:
    """One-colour silhouette of the cream lettering and roots (no moss, no leaves)."""
    arr = np.asarray(image, dtype=np.float32)
    rgb = arr[..., :3]
    luma = rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114
    peak = rgb.max(axis=2)
    saturation = (peak - rgb.min(axis=2)) / np.maximum(peak, 1.0)
    keep = (luma >= MONO_LUMA_CUT) & (saturation <= MONO_SATURATION_MAX) & (arr[..., 3] > 127)
    for _ in range(MONO_DESPECKLE_PASSES):
        padded = np.pad(keep, 1)
        neighbours = (padded[:-2, 1:-1] | padded[2:, 1:-1]
                      | padded[1:-1, :-2] | padded[1:-1, 2:])
        keep &= neighbours
    solid = np.zeros(arr.shape, dtype=np.uint8)
    solid[..., :3] = colour
    solid[..., 3] = np.where(keep, 255, 0).astype(np.uint8)
    return Image.fromarray(solid, "RGBA")


def night_plate(width: int, height: int, seed: int) -> Image.Image:
    """Flat night gradient with a few hard square stars; no filter, no blur."""
    rows = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    top = np.array(PLATE_TOP, dtype=np.float32)
    bottom = np.array(PLATE_BOTTOM, dtype=np.float32)
    band = np.round(rows * 24.0) / 24.0  # stepped bands, like the game's sky
    grad = (top + (bottom - top) * band) * np.ones((1, width, 1), dtype=np.float32)
    plate = Image.fromarray(grad.astype(np.uint8), "RGB").convert("RGBA")
    rng = random.Random(seed)
    unit = max(2, width // 400)
    count = int(STAR_COUNT_PER_MEGAPIXEL * width * height / 1_000_000)
    pixels = plate.load()
    for _ in range(count):
        x = rng.randrange(0, width - unit)
        y = rng.randrange(0, int(height * 0.8))
        for dx in range(unit):
            for dy in range(unit):
                pixels[x + dx, y + dy] = STAR_COLOUR + (255,)
    return plate


def place(logo: Image.Image, fmt: Format, plate: Image.Image) -> Image.Image:
    """Centre the logo in the safe zone: integer scale if it fits well, else crisp fit."""
    safe_w, safe_h = fmt.safe or (fmt.width, fmt.height)
    box_w, box_h = safe_w * fmt.fill, safe_h * fmt.fill
    ratio = min(box_w / logo.width, box_h / logo.height)
    floor = int(ratio)
    if floor >= 1 and floor / ratio >= INTEGER_FIT_MIN:
        scaled = scale_nearest(logo, floor)
    elif ratio >= 1:
        # Enlarge by the next whole factor, then area-average down to the exact fit.
        up = scale_nearest(logo, floor + 1)
        size = (max(1, round(logo.width * ratio)), max(1, round(logo.height * ratio)))
        scaled = up.resize(size, Image.Resampling.BOX)
    else:
        size = (max(1, round(logo.width * ratio)), max(1, round(logo.height * ratio)))
        scaled = logo.resize(size, Image.Resampling.LANCZOS)
    canvas = plate.copy()
    canvas.alpha_composite(
        scaled, ((fmt.width - scaled.width) // 2, (fmt.height - scaled.height) // 2))
    return canvas


def build(sources: dict[str, Path], stamp: str) -> dict[str, object]:
    master_dir = OUT_DIR / "master"
    mono_dir = OUT_DIR / "mono"
    platform_dir = OUT_DIR / "platforms"
    for folder in (master_dir, mono_dir, platform_dir):
        folder.mkdir(parents=True, exist_ok=True)

    grid: dict[str, Image.Image] = {}
    report: dict[str, object] = {"date": stamp, "sources": {k: str(v) for k, v in sources.items()}}
    for role, path in sources.items():
        cutout = trim(cut_out(path), TRIM_MARGIN_LOGICAL * GRID_FACTOR)
        cutout.save(master_dir / f"duskroot_{role}_painterly.png")
        master = to_grid(cutout, GRID_FACTOR, GRID_COLOURS)
        grid[role] = master
        master.save(master_dir / f"duskroot_{role}_grid.png")
        for factor in (2, 3, 4):
            scale_nearest(master, factor).save(master_dir / f"duskroot_{role}_grid_x{factor}.png")
        add_outline(master, LIGHT_OUTLINE_LOGICAL, INK).save(
            master_dir / f"duskroot_{role}_grid_for_light_bg.png")
        report[role] = {"grid_px": list(master.size), "painterly_px": list(cutout.size)}

    word = grid.get("word")
    if word is not None:
        monochrome(word, CREAM).save(mono_dir / "duskroot_wordmark_cream.png")
        monochrome(word, INK).save(mono_dir / "duskroot_wordmark_ink.png")

    for index, fmt in enumerate(FORMATS):
        logo = grid[fmt.source]
        plate = (night_plate(fmt.width, fmt.height, seed=index) if fmt.plate
                 else Image.new("RGBA", (fmt.width, fmt.height)))
        place(logo, fmt, plate).save(platform_dir / f"{fmt.name}.png")
    report["formats"] = [fmt.name for fmt in FORMATS]
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--main", required=True, help="concept letter for the full logo")
    parser.add_argument("--wide", required=True, help="concept letter for the wordmark with companion")
    parser.add_argument("--square", required=True, help="concept letter for the square emblem")
    parser.add_argument("--word", required=True, help="concept letter for the wordmark only")
    parser.add_argument("--candidate", type=int, default=1)
    args = parser.parse_args()

    stamp = dt.date.today().isoformat()
    sources = {}
    for role, letter in (("main", args.main), ("wide", args.wide),
                         ("square", args.square), ("word", args.word)):
        path = CONCEPT_DIR / f"{stamp}_codex_{letter}_c{args.candidate}.png"
        if not path.exists():
            raise FileNotFoundError(path)
        sources[role] = path
    report = build(sources, stamp)
    (OUT_DIR / "build_report.json").write_text(json.dumps(report, indent=2))
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
