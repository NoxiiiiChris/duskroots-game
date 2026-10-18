"""The rift veins in the detail panel's stone, and their mask for the one vein shader.

Approved on round 13 (user 2026-10-14): per column gutter a vein runs down the panel's face with a
few side rootlets, a texel wide with a texel of glowing wood to its right, and a pulse runs along it.
The geometry is seeded, so the mockups and the export draw the same veins. The panel's layout is
round 12's at the base size of 1440 x 900 (screen pixels below, two per texel).

The mask uses the root layer's format (`README.md`): R the segment (one per vein or rootlet, 1 and
up), G the progress along it, B 255 the vein and 128 the wood beside it, A 255 on both.
"""
from __future__ import annotations

import random

from PIL import Image

TX = 2                            # screen pixels per texel
PANEL_X = 20                      # the panel's left edge on the screen (round 12)
PANEL_SIZE = (1400, 614)          # the panel in screen pixels (round 12)
GUTTERS = (382, 902)              # screen x of the veins between the columns
FRAME_INSET = 8                   # texels of frame before the face begins
SEED = 13
VEIN_WANDER = 0.18                # chance per texel that a vein steps aside
VEIN_REACH = 3                    # texels a vein may wander from its line
ROOTLETS = 5                      # side rootlets per vein
ROOTLET_LEN = (5, 12)
VEIN, WOOD = 255, 128             # the mask's blue for the vein and the wood beside it


def vein_paths(height: int) -> list:
    """Per gutter a vein down the face and its side rootlets, as texel paths below the frame inset."""
    rng = random.Random(SEED)
    paths = []
    for gutter in GUTTERS:
        line = (gutter - PANEL_X) // TX
        x, trunk = line, []
        for y in range(height // TX - FRAME_INSET):
            if rng.random() < VEIN_WANDER:
                x = max(line - VEIN_REACH, min(line + VEIN_REACH, x + rng.choice((-1, 1))))
            trunk.append((x, y))
        paths.append(trunk)
        for _ in range(ROOTLETS):
            start = rng.randrange(len(trunk) // 6, len(trunk) - 4)
            side = rng.choice((-1, 1))
            sx, sy = trunk[start]
            rootlet = [(sx + side * (i + 1), sy + (i + 1) // 2) for i in range(rng.randint(*ROOTLET_LEN))]
            paths.append(rootlet)
    return paths


def mask() -> tuple:
    """The panel's vein mask at one texel per pixel and its segments' lengths in texels."""
    width, height = PANEL_SIZE[0] // TX, PANEL_SIZE[1] // TX
    out = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    segments = []
    paths = vein_paths(PANEL_SIZE[1])
    for segment, path in enumerate(paths, 1):
        last = max(len(path) - 1, 1)
        for i, (x, y) in enumerate(path):
            progress = round(255 * i / last)
            for place, kind in (((x + 1, y + FRAME_INSET), WOOD), ((x, y + FRAME_INSET), VEIN)):
                if not (0 <= place[0] < width and 0 <= place[1] < height):
                    continue
                if kind == WOOD and out.getpixel(place)[2] == VEIN:
                    continue            # a vein is never covered by another's wood
                out.putpixel(place, (segment, progress, kind, 255))
        segments.append({"id": segment, "texels": len(path)})
    return out, segments
