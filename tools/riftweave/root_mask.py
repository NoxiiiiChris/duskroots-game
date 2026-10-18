"""The Riftweave's drawn root system as game art plus the vein mask one canvas shader fills.

Usage: root_mask.py <root drawing> <guide json> <out dir>

The drawing is Codex's picture over the guide of `tools/ui_concepts/riftweave/root_guide.py`
(magenta background, a cyan disc per socket, roots with a pale channel). Codex paints it soft
and moves the guide's places, so everything is read from the drawing:

- the picture is reduced to the texel grid (720 x 480, one texel per two screen pixels) in a
  few flat tones;
- the sockets are the cyan discs, told apart by the guide's rows;
- every root's vein is traced anew as one path a texel wide, from the socket it grows from to
  the socket it feeds, along the drawn channel where there is one. The drawn channel is then
  painted over and the traced one takes its place, so art and mask agree texel for texel.

Where several roots share a piece of vein (the trunk at the core, a fork below a socket) the
piece is its own segment: it is lit as far as any of its roots is. Two roots that grow from
different sockets must not share a texel; the tool names such a merge and fails.

Writes into <out dir>:
  roots.png        the art; vein texels carry the unlit groove tone
  roots_mask.png   R = segment id (1..), G = progress along the segment (0 at its start),
                   B = 255 on a vein texel and 128 on the wood beside it (it glows with the
                   vein), A = 255 on both; B = 64 with A = 255 on a side rootlet's part that
                   sways (wood far from every vein; R and G zero); all else zero
  roots.json       sockets (texels), segments, and per root its segments in growing order
  preview.png      x2, every segment in its own colour;  zoom_*.png  x8 crops
"""
import heapq
import json
import math
import sys
from pathlib import Path

from PIL import Image

TEXELS = (720, 480)
SCALE = 2                       # screen pixels per texel
TONES = 6
OUTLINE = (28, 16, 12)
GROOVE = (80, 32, 24)           # an unlit vein
MIN_SOCKET_TEXELS = 150
VEIN_COST, WOOD_COST = 1.0, 9.0
DIAGONAL = math.sqrt(2.0)
PROGRESS_MAX = 255
VEIN, RIM = 255, 128            # the mask's B: the vein itself, the wood beside it that glows with it
SWAY = 64                       # the mask's B on a side rootlet's part that sways
THIN_REACH, THIN_MOST = 3, 24  # a rootlet has at most this much wood in the 7 x 7 texels round a texel
ROOTLET_LEAST = 6               # texels a swaying piece has at least
ROOTLET_FROM = 8              # texels of wood between a vein and where a rootlet starts to sway
PREVIEW_HUES = (110, 190, 290, 150, 220, 320, 80, 250)   # none of them near the wood's browns
ZOOM = 8
ZOOM_SIZE = (150, 100)          # texels of a zoom crop


def is_cyan(c) -> bool:
    return c[1] > 170 and c[2] > 170 and c[0] < 120


def is_magenta(c) -> bool:
    return c[0] > 170 and c[2] > 170 and c[1] < 120


def components(mask: list, width: int, height: int) -> list:
    seen = [False] * (width * height)
    found = []
    for start in range(width * height):
        if not mask[start] or seen[start]:
            continue
        seen[start] = True
        stack, cells = [start], []
        while stack:
            cell = stack.pop()
            x, y = cell % width, cell // width
            cells.append((x, y))
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < width and 0 <= ny < height:
                        other = ny * width + nx
                        if mask[other] and not seen[other]:
                            seen[other] = True
                            stack.append(other)
        found.append(cells)
    return found


def reduce_drawing(raw: Image.Image) -> tuple:
    """(colour per texel, is wood or vein, is drawn vein, socket blobs) on the texel grid."""
    width, height = TEXELS
    data = list(raw.get_flattened_data())
    key = Image.new("L", raw.size)
    key.putdata([255 if (is_cyan(c) or is_magenta(c)) else 0 for c in data])
    cyan = Image.new("L", raw.size)
    cyan.putdata([255 if is_cyan(c) else 0 for c in data])
    body = Image.new("RGB", raw.size)
    body.putdata([OUTLINE if (is_cyan(c) or is_magenta(c)) else c for c in data])

    small = body.resize(TEXELS, Image.BOX)
    opaque = [value < 110 for value in key.resize(TEXELS, Image.BOX).get_flattened_data()]
    colours = list(small.get_flattened_data())
    strip = Image.new("RGB", (max(1, sum(opaque)), 1))
    strip.putdata([c for c, keep in zip(colours, opaque) if keep])
    palette = strip.quantize(TONES, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    mapped = list(small.quantize(palette=palette, dither=Image.Dither.NONE).convert("RGB").get_flattened_data())
    tones = sorted(set(c for c, keep in zip(mapped, opaque) if keep), key=sum)
    pale = tones[-1]
    drawn_vein = [keep and c == pale for c, keep in zip(mapped, opaque)]
    blobs = [cells for cells in components([v > 127 for v in cyan.resize(TEXELS, Image.BOX).get_flattened_data()], width, height)
             if len(cells) > MIN_SOCKET_TEXELS]
    return mapped, opaque, drawn_vein, blobs, tones


def name_sockets(blobs: list, guide: dict) -> dict:
    """The drawing's blobs by the guide's keys: same rows from the top, same order in a row."""
    rows = {}
    for key, (x, y, _) in guide["sockets"].items():
        rows.setdefault(y, []).append((x, key))
    if len(blobs) != len(guide["sockets"]):
        raise SystemExit(f"the drawing has {len(blobs)} sockets, the guide {len(guide['sockets'])}")
    centred = sorted(((sum(y for _, y in cells) / len(cells), sum(x for x, _ in cells) / len(cells), cells) for cells in blobs),
                     key=lambda b: b[0])
    named, start = {}, 0
    for y in sorted(rows):
        keys = [key for _, key in sorted(rows[y])]
        row = sorted(centred[start:start + len(keys)], key=lambda b: b[1])
        start += len(keys)
        for key, (cy, cx, cells) in zip(keys, row):
            named[key] = {"key": key, "at": (round(cx), round(cy)), "cells": cells}
    return named


def trace(parent: dict, children: dict, cost: list, width: int, height: int) -> dict:
    """Cheapest paths from one socket to each socket it feeds: {child key: [texel index, ...]}.

    One search per parent, so the paths to its children share their first piece exactly.
    """
    walk = list(cost)
    target = {}
    for x, y in parent["cells"]:
        walk[y * width + x] = 0.0
    for key, child in children.items():
        for x, y in child["cells"]:
            walk[y * width + x] = VEIN_COST
            target[y * width + x] = key
    best = {y * width + x: 0.0 for x, y in parent["cells"]}
    came = {}
    heap = [(0.0, cell) for cell in best]
    heapq.heapify(heap)
    reached = {}
    while heap and len(reached) < len(children):
        distance, cell = heapq.heappop(heap)
        if distance > best.get(cell, math.inf):
            continue
        key = target.get(cell)
        if key is not None:
            reached.setdefault(key, cell)
            continue            # a path ends at the first texel of the socket it feeds
        x, y = cell % width, cell // width
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                nx, ny = x + dx, y + dy
                if (dx or dy) and 0 <= nx < width and 0 <= ny < height:
                    other = ny * width + nx
                    step = walk[other]
                    if step is None:
                        continue
                    far = distance + step * (DIAGONAL if dx and dy else 1.0)
                    if far < best.get(other, math.inf):
                        best[other] = far
                        came[other] = cell
                        heapq.heappush(heap, (far, other))
    inside = {y * width + x for x, y in parent["cells"]}
    paths = {}
    for key in children:
        if key not in reached:
            raise SystemExit(f"no unbroken root is drawn from {parent['key']} to {key}")
        path, cell = [], came[reached[key]]
        while cell not in inside:
            path.append(cell)
            cell = came[cell]
        paths[key] = path[::-1]
    return paths


def main() -> None:
    raw_path, guide_path, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    guide = json.loads(guide_path.read_text())
    width, height = TEXELS
    mapped, opaque, drawn_vein, blobs, tones = reduce_drawing(Image.open(raw_path).convert("RGB"))
    sockets = name_sockets(blobs, guide)

    cost = [None] * (width * height)
    for i, keep in enumerate(opaque):
        if keep:
            cost[i] = VEIN_COST if drawn_vein[i] else WOOD_COST
    feeds = {}
    for root in guide["roots"]:
        feeds.setdefault(root["from"], []).append(root["to"])
    paths = {}                   # (parent, child) -> texels in growing order
    for parent, kids in feeds.items():
        for child, path in trace(sockets[parent], {k: sockets[k] for k in kids}, cost, width, height).items():
            paths[(parent, child)] = path

    users = {}                   # texel -> the roots whose vein runs over it
    for root, path in paths.items():
        for cell in path:
            users.setdefault(cell, set()).add(root)
    merged = sorted({" + ".join(sorted(f"{a}>{b}" for a, b in group)) for group in users.values()
                     if len({parent for parent, _ in group}) > 1})
    segment_ids, segments, roots = {}, [], []
    mask = Image.new("RGBA", TEXELS, (0, 0, 0, 0))
    mask_px = mask.load()
    for (parent, child), path in paths.items():
        runs = []
        for cell in path:
            group = frozenset(users[cell])
            if not runs or runs[-1][0] != group:
                runs.append((group, []))
            runs[-1][1].append(cell)
        order = []
        for group, cells in runs:
            if group not in segment_ids:
                segment_ids[group] = len(segments) + 1
                segments.append({"id": len(segments) + 1, "texels": len(cells),
                                 "roots": sorted(f"{a}>{b}" for a, b in group)})
                for i, cell in enumerate(cells):
                    progress = round(PROGRESS_MAX * i / max(1, len(cells) - 1))
                    mask_px[cell % width, cell // width] = (segment_ids[group], progress, VEIN, 255)
            order.append(segment_ids[group])
        roots.append({"from": parent, "to": child, "segments": order, "texels": len(path)})
    for cell in list(users):     # the wood right beside a vein glows with it
        x, y = cell % width, cell // width
        segment, progress, _, _ = mask_px[x, y]
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < width and 0 <= ny < height and opaque[ny * width + nx] and not mask_px[nx, ny][3]:
                mask_px[nx, ny] = (segment, progress, RIM, 255)

    # A side rootlet's far part sways: wood at least ROOTLET_FROM texels of wood away from any vein.
    away = {cell: 0 for cell in users}
    frontier = list(users)
    while frontier:
        following = []
        for cell in frontier:
            x, y = cell % width, cell // width
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                other = ny * width + nx
                if 0 <= nx < width and 0 <= ny < height and opaque[other] and other not in away:
                    away[other] = away[cell] + 1
                    following.append(other)
        frontier = following
    thin = [False] * (width * height)
    for i, keep in enumerate(opaque):
        if keep and away.get(i, ROOTLET_FROM) >= ROOTLET_FROM:
            x, y = i % width, i // width
            wood_near = sum(opaque[ny * width + nx] for ny in range(max(0, y - THIN_REACH), min(height, y + THIN_REACH + 1))
                            for nx in range(max(0, x - THIN_REACH), min(width, x + THIN_REACH + 1)))
            thin[i] = wood_near <= THIN_MOST    # a thin rootlet, not the far edge of a thick root
    swaying = 0
    for cells in components(thin, width, height):
        if len(cells) >= ROOTLET_LEAST:         # a stray texel on a main root's edge would make it flicker
            swaying += len(cells)
            for x, y in cells:
                mask_px[x, y] = (0, 0, SWAY, 255)

    art = Image.new("RGBA", TEXELS, (0, 0, 0, 0))
    art_px = art.load()
    wood = [c for c in tones[:-1]]
    for i, keep in enumerate(opaque):
        if not keep:
            continue
        x, y = i % width, i // width
        colour = mapped[i]
        if drawn_vein[i]:        # the drawn channel goes: Codex paints it two to three texels wide
            colour = wood[len(wood) // 2]
        art_px[x, y] = colour + (255,)
    for cell in users:
        art_px[cell % width, cell // width] = GROOVE + (255,)

    art.save(out / "roots.png")
    mask.save(out / "roots_mask.png")
    (out / "roots.json").write_text(json.dumps({
        "texels": TEXELS, "screen_pixels_per_texel": SCALE,
        "sockets": {key: socket["at"] for key, socket in sockets.items()},
        "segments": segments, "roots": roots}, indent=1))
    previews(art, mask, sockets, out)
    print("sockets", len(sockets), "roots", len(roots), "segments", len(segments), "vein texels", len(users), "swaying texels", swaying)
    if merged:
        print("MERGED veins of roots from different sockets:")
        for line in merged:
            print("  ", line)
        raise SystemExit(1)


def previews(art: Image.Image, mask: Image.Image, sockets: dict, out: Path) -> None:
    """The art with every segment in a colour of its own, x2, and crops enlarged for judging the pixels."""
    lit = art.copy()
    lit_px, mask_px = lit.load(), mask.load()
    for y in range(art.height):
        for x in range(art.width):
            segment, progress, kind, alpha = mask_px[x, y]
            if alpha and kind == VEIN:
                hue = PREVIEW_HUES[segment % len(PREVIEW_HUES)]
                shade = 0.6 + 0.4 * progress / PROGRESS_MAX
                r, g, b = Image.new("HSV", (1, 1), (round(hue * 255 / 360), 170, round(255 * shade))).convert("RGB").getpixel((0, 0))
                lit_px[x, y] = (r, g, b, 255)
    backdrop = (40, 30, 34, 255)
    for name, picture in (("preview", lit), ("preview_plain", art)):
        stage = Image.new("RGBA", (art.width * SCALE, art.height * SCALE), backdrop)
        stage.alpha_composite(picture.resize(stage.size, Image.NEAREST))
        stage.convert("RGB").save(out / f"{name}.png")
    crops = {"core": sockets["core"]["at"]}
    twin = next((key for key in sockets if key.endswith(".bridge")), None)
    if twin:
        crops["keystone"] = sockets[twin]["at"]
    for name, (cx, cy) in crops.items():
        left = min(max(0, cx - ZOOM_SIZE[0] // 2), art.width - ZOOM_SIZE[0])
        top = min(max(0, cy - ZOOM_SIZE[1] + 20), art.height - ZOOM_SIZE[1])
        for tag, picture in (("", lit), ("_plain", art)):
            crop = picture.crop((left, top, left + ZOOM_SIZE[0], top + ZOOM_SIZE[1]))
            zoom = Image.new("RGBA", (crop.width * ZOOM, crop.height * ZOOM), backdrop)
            zoom.alpha_composite(crop.resize(zoom.size, Image.NEAREST))
            zoom.convert("RGB").save(out / f"zoom_{name}{tag}.png")


if __name__ == "__main__":
    main()
