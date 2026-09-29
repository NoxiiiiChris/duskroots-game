"""Shared texture helpers of the Dämmerkodex (Pillow only): spec, palette,
board and page sizes, stable noise and pixel stamping. Used by textures.py
and cover_art.py.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image

from codes import palette

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
SPEC = json.loads((HERE / "codex.json").read_text())
PAL = {name: tuple(entry["rgb"]) for name, entry in palette(SPEC).items()}
L = SPEC["layout"]
PAGE_W, PAGE_H = L["page_w"], L["page_h"]
BLOCK_W = PAGE_W + L["fore_round"]
COVER_W = BLOCK_W + L["cover_over_x"]
COVER_H = PAGE_H + 2 * L["cover_over_y"]


def noise(x: int, y: int, salt: str) -> float:
    digest = hashlib.blake2b(f"{salt}:{x},{y}".encode(), digest_size=4).digest()
    return int.from_bytes(digest, "little") / 0xFFFFFFFF


def canvas(w: int, h: int, fill: str) -> Image.Image:
    return Image.new("RGBA", (w, h), PAL[fill] + (255,))


def put(img: Image.Image, x: int, y: int, name: str) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), PAL[name] + (255,))


def stamp(img: Image.Image, pattern: list[str], x0: int, y0: int, keys: dict, flip_x=False, flip_y=False) -> None:
    for j, row in enumerate(pattern):
        for i, ch in enumerate(row):
            if ch in keys:
                x = x0 - i if flip_x else x0 + i
                y = y0 - j if flip_y else y0 + j
                put(img, x, y, keys[ch])
