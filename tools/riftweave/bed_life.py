"""Where the bed's life sits: the stones that breathe and the crystals that twinkle in the deep.

Approved on the animation sample (user 2026-10-13, `tools/ui_concepts/riftweave/bed_sample.py`):
single stones of the upper layers breathe between their tone and a lighter one, crystals of the
deep twinkle. Both are found in the bed itself, so they follow a redrawn bed. Shared by the sample
and the export, which need numpy (run with `uv run`).
"""
from __future__ import annotations

import random

import numpy as np

STONES = 16                       # breathing stones on the whole bed
STONE_GAIN = 1.22                 # how much lighter a stone breathes in
STONE_SHARE = 86                  # percentile of a layer's brightness above which a texel is stone
CRYSTAL_SHARE = 97.5              # percentile of the deep's brightness above which a texel is crystal
STONE_TEXELS = (30, 700)          # the size range of a stone, in texels
CRYSTAL_TEXELS = (5, 80)
LAYER_MARGIN = 4                  # texels kept clear of a layer's lines
DEEP_LAYER = 3                    # the layer below ring III
BEETLE_AT, WORM_AT = (218, 96), (252, 72)   # texels where they start, in open topsoil between two strands
SPORE_MARGIN, SPORE_TOP = 20, 40  # texels kept clear at the sides, and the spores' highest start; they rise to ring II's line


def labels(mask: np.ndarray, least: int, most: int) -> list:
    """Connected clusters of a boolean map as lists of (y, x), within a size range."""
    seen = np.zeros_like(mask)
    found = []
    for y, x in zip(*np.nonzero(mask)):
        if seen[y, x]:
            continue
        seen[y, x] = True
        stack, cells = [(y, x)], []
        while stack:
            cy, cx = stack.pop()
            cells.append((cy, cx))
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < mask.shape[0] and 0 <= nx < mask.shape[1] and mask[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    stack.append((ny, nx))
        if least <= len(cells) <= most:
            found.append(cells)
    return found


def stones_and_crystals(bed: np.ndarray, lines: list, rng: random.Random) -> tuple:
    """The breathing stones (shuffled by `rng`, the first STONES) and the crystals, as cell lists."""
    grey = bed.mean(axis=2)
    edges = [0] + list(lines) + [bed.shape[0]]
    stones, crystals = [], []
    for layer, (top, bottom) in enumerate(zip(edges, edges[1:])):
        band = np.zeros(grey.shape, dtype=bool)
        inner = grey[top + LAYER_MARGIN:bottom - LAYER_MARGIN]
        band[top + LAYER_MARGIN:bottom - LAYER_MARGIN] = inner > np.percentile(inner, STONE_SHARE)
        if layer == DEEP_LAYER:
            # The deep is snapped to a few dark tones and its brightest is the percentile itself: a
            # strict ">" found no crystal at all (the sample of 2026-10-13 had none), so it is ">=".
            band[top:bottom] = grey[top:bottom] >= np.percentile(grey[top:bottom], CRYSTAL_SHARE)
            crystals += labels(band, *CRYSTAL_TEXELS)
        else:
            stones += labels(band, *STONE_TEXELS)
    rng.shuffle(stones)
    return stones[:STONES], crystals
