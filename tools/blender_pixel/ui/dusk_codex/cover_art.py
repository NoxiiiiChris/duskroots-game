"""Cover details of the Dämmerkodex (Pillow only, deterministic), used by textures.py.

User 2026-09-29: the cover more detailed in the Duskroot style, e.g. glowing
rift cracks charged with energy. Built here:
- rift cracks: a wandering, branching path with a bright energy core, a teal
  seam and a scorched leather rim; on the front cover they break out of the
  medallion ring, on the open book's margins short cracks run in from the
  edges (energy leaking out of the book). Crack pixels use the glow colours,
  so they breathe with the rune pulse and sit in the glow mask;
- tooled roots (the game's name) growing from the corners along the border,
  embossed: a groove with a light edge;
- a stitched seam along the free edges;
- the chapter tab atlas (one tab texture per chapter, codex.json "chapters").
textures.py writes the crack ends to cover_marks.json next to the textures: the
geometry puts crystal shards on the front cover's crack ends, the post lets
energy pixels rise from the margin cracks.
"""
from __future__ import annotations

import math

from PIL import Image

from texkit import COVER_H, COVER_W, L, PAL, SPEC, noise, put, stamp

CRACK_TURN = 16.0          # degrees a crack may wander per step
CRACK_HOLD = 0.35          # pull back toward the crack's heading per step (keeps it lightning-straight)
BRANCH_SHARE = 0.05        # chance per step to branch
BRANCH_SPREAD = (35.0, 60.0)
BRANCH_LENGTH = 0.45
CORE_SHARE = 0.65          # front share of a crack with a bright core and teal seam
# Front cover cracks: (angle deg, length px) out of the medallion ring (image
# space, 0 = right, 90 = down); three end in a crystal shard.
FRONT_CRACKS = [(-130, 54), (-40, 62), (20, 40), (100, 66), (160, 48)]
FRONT_SHARDS = 3
CRACK_RING = 38
# Margin cracks of the board top: (x, row, angle) starting on the free edge.
MARGIN_CRACKS = [(30, COVER_H - 1, -80), (104, COVER_H - 1, -100), (158, COVER_H - 1, -70),
                 (COVER_W - 1, 70, 180), (COVER_W - 1, 178, 170), (64, 0, 95)]
MARGIN_LENGTH = 11
ROOT_INSET = 15
ROOT_REACH = 60
ROOT_WAVE = 2.0
ROOTLET_EVERY = 9
STITCH_INSET = 2
STITCH = (2, 2)            # px on, px off
TAB_W = L["tab_root"] + L["tab_out"]   # from inside the board to the free end
ICON = 7                   # chapter icon size (codex.json "chapters" icons)
TAB_ICON_X = L["tab_root"] + (L["tab_out"] - ICON) // 2


def crack(img, x: float, y: float, angle: float, length: int, salt: str, depth: int = 0) -> list:
    """Draw one crack (and its branches); returns the end points of every branch."""
    path, ends = [], []
    heading = angle
    for step in range(length):
        n = noise(step, depth, salt)
        angle += (n - 0.5) * 2 * CRACK_TURN + (heading - angle) * CRACK_HOLD
        x += math.cos(math.radians(angle))
        y += math.sin(math.radians(angle))
        p = (round(x), round(y))
        if not (0 <= p[0] < img.width and 0 <= p[1] < img.height):
            break
        if not path or path[-1] != p:
            path.append(p)
        if depth < 1 and noise(step, depth + 7, salt) < BRANCH_SHARE and step > 3:
            side = 1 if noise(step, depth + 3, salt) < 0.5 else -1
            spread = BRANCH_SPREAD[0] + noise(step, depth + 5, salt) * (BRANCH_SPREAD[1] - BRANCH_SPREAD[0])
            ends += crack(img, x, y, angle + side * spread, int(length * BRANCH_LENGTH), f"{salt}b{step}", depth + 1)
    ends.append(path[-1] if path else (round(x), round(y)))
    # scorched rim, teal seam near the start, bright core
    for px, py in path:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                q = (px + dx, py + dy)
                if 0 <= q[0] < img.width and 0 <= q[1] < img.height and img.getpixel(q)[:3] not in (
                        PAL["rune"], PAL["rune_bright"]):
                    put(img, *q, "leather_burn")
    hot = int(len(path) * (CORE_SHARE if depth == 0 else CORE_SHARE / 2))
    for i, (px, py) in enumerate(path):
        if i < hot:
            for dx, dy in ((1, 0), (0, 1)):
                put(img, px + dx, py + dy, "rune")
    for i, (px, py) in enumerate(path):
        put(img, px, py, "rune_bright" if i < hot else "rune")
    return ends


def roots(img) -> None:
    """Tooled roots from each corner along the border (groove + light edge)."""
    w, h = img.size
    for corner, (cx, cy, sx, sy) in enumerate(((ROOT_INSET, ROOT_INSET, 1, 1), (w - 1 - ROOT_INSET, ROOT_INSET, -1, 1),
                                               (ROOT_INSET, h - 1 - ROOT_INSET, 1, -1),
                                               (w - 1 - ROOT_INSET, h - 1 - ROOT_INSET, -1, -1))):
        for along_x in (True, False):
            for t in range(ROOT_REACH):
                wave = round(ROOT_WAVE * math.sin(t / 7.0 + corner))
                x, y = (cx + sx * t, cy + sy * wave) if along_x else (cx + sx * wave, cy + sy * t)
                put(img, x, y, "leather_groove")
                put(img, x - sx if along_x else x + 1, y + 1 if along_x else y - sy, "leather_light")
                if t % ROOTLET_EVERY == ROOTLET_EVERY - 1 and t < ROOT_REACH - 6:
                    # a rootlet curling inward, away from the edge
                    for k in range(1, 4 + int(noise(t, corner, "root") * 3)):
                        dx, dy = (sx * (k // 2), sy * k) if along_x else (sx * k, sy * (k // 2))
                        put(img, x + dx, y + dy, "leather_groove")


def stitches(img) -> None:
    w, h = img.size
    on, off = STITCH
    for i in range(STITCH_INSET, w - STITCH_INSET):
        if i % (on + off) < on:
            put(img, i, STITCH_INSET, "stitch")
            put(img, i, h - 1 - STITCH_INSET, "stitch")
    for j in range(STITCH_INSET, h - STITCH_INSET):
        if j % (on + off) < on:
            put(img, w - 1 - STITCH_INSET, j, "stitch")


def front_cover(img) -> dict:
    """Roots, seam and the rift cracks out of the medallion ring; returns shard points."""
    roots(img)
    stitches(img)
    cx, cy = COVER_W // 2, COVER_H // 2
    shards = []
    for k, (angle, length) in enumerate(FRONT_CRACKS):
        a = math.radians(angle)
        ends = crack(img, cx + CRACK_RING * math.cos(a), cy + CRACK_RING * math.sin(a), angle, length, f"front{k}")
        if k < FRONT_SHARDS:
            shards.append(ends[-1])
    return {"front_shards": shards}


def margin(img) -> dict:
    stitches(img)
    starts = []
    for k, (x, y, angle) in enumerate(MARGIN_CRACKS):
        crack(img, x, y, angle, MARGIN_LENGTH, f"margin{k}", depth=2)
        starts.append((x, y))
    return {"margin_cracks": starts}


def tab_atlas():
    """One tab per chapter stacked top to bottom: leather in the chapter colour,
    a dark seam where it enters the pages, the chapter icon on the free end."""
    h = L["tab_h"]
    chapters = SPEC["chapters"]
    img = Image.new("RGBA", (TAB_W, h * len(chapters)), PAL["tab_seam"] + (255,))
    for i, chapter in enumerate(chapters):
        for y in range(i * h, (i + 1) * h):
            for x in range(1, TAB_W):
                put(img, x, y, f"tab_{i}")
        stamp(img, chapter["icon"], TAB_ICON_X, i * h + (h - ICON) // 2, {"X": "tab_mark"})
    return img
