#!/usr/bin/env python3
"""Cut the loading bar and the HUD's experience bar out of their generated sheets, as a new version folder.

Two Codex sheets on flat magenta (user 2026-10-14: Codex draws these two;
briefing prompts/hud_bars_v1.md, made by panel_sheet.py): L1, the loading
bar in two variants (rows: A empty, A full, B empty, B full; then four small
pieces: crystal A, crystal B, phase mark dull, phase mark lit), and X1, the
experience bar in three variants (rows A, B, C; left empty, right full, its
fill a neutral silver the game tints with the player's element). Every
picture is snapped at its sheet's own pixel pitch, magenta keyed out. A bar
becomes its frame (the empty picture) and its fill (the full picture inside
the track, whose columns the game reveals as the value grows).

  bar_parts.py L1 X1 --preview OUT.png        every variant enlarged, nothing written
  bar_parts.py L1 X1 --load A --xp B [VERSION]  writes game/assets/runtime/ui/bars/VERSION
                                              (never over an existing one) and a dated
                                              backup of sheets and export outside game/
  bar_parts.py L1 X1 --load A --xp B [VERSION] --check   the runtime folder matches the sheets
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image

import parts_export

RUNTIME = parts_export.ROOT / "game/assets/runtime/ui/bars"
SHIPPED = "v1"              # the version BarParts loads
LOAD_PITCH, XP_PITCH = 6.83, 5.47       # sheet pixels per texel, measured on the sheets
BAND_GAP = 12               # sheet pixels of key colour that still belong to one picture
LOAD_VARIANTS, XP_VARIANTS = ("A", "B"), ("A", "B", "C")
LOAD_PIECES = ("crystal_a", "crystal_b", "mark_dull", "mark_lit")
# The track: one flat tone round the empty bar's centre, at least this share of its width.
TRACK_SHARE = 0.5
ALIGN_REACH = 2             # texels the full bar may lie shifted against the empty one
DARK_SUM = 120              # a fill pixel whose channels sum below this is a seam of the frame
PREVIEW_SCALE, PREVIEW_GAP, PREVIEW_GROUND = 4, 6, (11, 14, 30, 255)

Box = tuple[int, int, int, int]


def runs(flags: list[bool]) -> list[tuple[int, int]]:
    """Ranges of True, joined over gaps shorter than BAND_GAP."""
    found: list[tuple[int, int]] = []
    start, last = None, -BAND_GAP
    for index, flag in enumerate(flags):
        if not flag: continue
        if start is None: start = index
        elif index - last > BAND_GAP:
            found.append((start, last + 1))
            start = index
        last = index
    if start is not None: found.append((start, last + 1))
    return found


def pieces(sheet: Image.Image) -> list[list[Box]]:
    """The sheet's pictures, row by row, each as its bounding box."""
    pixels = sheet.load()
    art = [[not parts_export.magenta(pixels[x, y]) for x in range(sheet.width)] for y in range(sheet.height)]
    result = []
    for top, bottom in runs([any(row) for row in art]):
        columns = [any(art[y][x] for y in range(top, bottom)) for x in range(sheet.width)]
        boxes = []
        for left, right in runs(columns):
            rows = [y for y in range(top, bottom) if any(art[y][left:right])]
            boxes.append((left, rows[0], right, rows[-1] + 1))
        result.append(boxes)
    return result


def snap(sheet: Image.Image, box: Box, pitch: float) -> Image.Image:
    picture = sheet.crop(box)
    art = (max(1, round(picture.width / pitch)), max(1, round(picture.height / pitch)))
    # Magenta is the only key: the fill and the crystals are cyan and teal.
    return parts_export.snapped(picture, art, key=parts_export.magenta)


def track(empty: Image.Image) -> Box:
    """The empty bar's track: the region of its middle row's commonest tone round the bar's centre."""
    pixels = empty.load()
    middle = empty.height // 2
    centre = [pixels[x, middle] for x in range(empty.width // 4, empty.width * 3 // 4)]
    tone = max(set(centre), key=centre.count)
    seen, todo = set(), [(empty.width // 2, middle)]
    while todo:
        x, y = todo.pop()
        if (x, y) in seen or not (0 <= x < empty.width and 0 <= y < empty.height) or pixels[x, y] != tone: continue
        seen.add((x, y))
        todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    if len(seen) < TRACK_SHARE * empty.width: parts_export.fail("no track found in the empty bar")
    xs, ys = [x for x, _ in seen], [y for _, y in seen]
    return (min(xs), min(ys), max(xs) + 1, max(ys) + 1)


def aligned(empty: Image.Image, full: Image.Image, inside: Box) -> tuple[int, int]:
    """The shift of the full bar (drawn apart by the model) that best matches its frame to the empty one's."""
    a, b = empty.load(), full.load()
    def matches(dx: int, dy: int) -> int:
        count = 0
        for y in range(empty.height):
            for x in range(empty.width):
                if inside[0] <= x < inside[2] and inside[1] <= y < inside[3]: continue
                if 0 <= x + dx < full.width and 0 <= y + dy < full.height and a[x, y] == b[x + dx, y + dy]: count += 1
        return count
    return max(((dx, dy) for dx in range(-ALIGN_REACH, ALIGN_REACH + 1) for dy in range(-ALIGN_REACH, ALIGN_REACH + 1)),
               key=lambda shift: matches(*shift))


def cleaned(fill: Image.Image) -> Image.Image:
    """The fill without the dark seam pixels the model's frame left in it: each takes the
    tone above it, or on the top row the tone of its neighbour towards the middle."""
    out = fill.copy()
    pixels = out.load()
    def dark(colour: tuple[int, ...]) -> bool: return sum(colour[:3]) < DARK_SUM or colour[3] == 0
    for y in range(out.height):
        for x in range(out.width):
            if not dark(pixels[x, y]): continue
            above = next((pixels[x, row] for row in range(y - 1, -1, -1) if not dark(pixels[x, row])), None)
            step = 1 if x < out.width // 2 else -1
            beside = next((pixels[column, y] for column in range(x, -1 if step < 0 else out.width, step) if not dark(pixels[column, y])), None)
            if above or beside: pixels[x, y] = above or beside
    return out


def bar(empty: Image.Image, full: Image.Image) -> dict[str, Image.Image]:
    inside = track(empty)
    dx, dy = aligned(empty, full, inside)
    fill = cleaned(full.crop((inside[0] + dx, inside[1] + dy, inside[2] + dx, inside[3] + dy)))
    return {"frame": empty, "fill": fill, "track": Image.new("RGBA", (inside[0], inside[1]))}


def build(load_sheet: Path, xp_sheet: Path) -> dict[str, dict[str, Image.Image]]:
    """Every variant's parts: {"load_A": {...}, "xp_B": {...}, "load_pieces": {...}}."""
    load = Image.open(load_sheet).convert("RGB")
    rows = pieces(load)
    if len(rows) != 5 or any(len(row) != 1 for row in rows[:4]) or len(rows[4]) != len(LOAD_PIECES):
        parts_export.fail(f"L1: expected four bars and a row of {len(LOAD_PIECES)} pieces, found {[len(row) for row in rows]}")
    result = {}
    for index, variant in enumerate(LOAD_VARIANTS):
        result[f"load_{variant}"] = bar(snap(load, rows[index * 2][0], LOAD_PITCH), snap(load, rows[index * 2 + 1][0], LOAD_PITCH))
    result["load_pieces"] = {name: snap(load, box, LOAD_PITCH) for name, box in zip(LOAD_PIECES, rows[4])}
    xp = Image.open(xp_sheet).convert("RGB")
    rows = pieces(xp)
    if len(rows) != len(XP_VARIANTS) or any(len(row) != 2 for row in rows):
        parts_export.fail(f"X1: expected {len(XP_VARIANTS)} rows of two bars, found {[len(row) for row in rows]}")
    for variant, row in zip(XP_VARIANTS, rows):
        result[f"xp_{variant}"] = bar(snap(xp, row[0], XP_PITCH), snap(xp, row[1], XP_PITCH))
    return result


def shipped(built: dict[str, dict[str, Image.Image]], load: str, xp: str) -> dict[str, Image.Image]:
    """The parts of the chosen variants under their runtime names."""
    crystal = "crystal_a" if load == "A" else "crystal_b"
    pieces_of = built["load_pieces"]
    chosen_load, chosen_xp = built[f"load_{load}"], built[f"xp_{xp}"]
    return {"load_frame": chosen_load["frame"], "load_fill": chosen_load["fill"], "load_crystal": pieces_of[crystal],
            "load_mark_dull": pieces_of["mark_dull"], "load_mark_lit": pieces_of["mark_lit"],
            "xp_frame": chosen_xp["frame"], "xp_fill": chosen_xp["fill"]}


def track_of(built: dict[str, dict[str, Image.Image]], name: str) -> list[int]:
    """Where the fill sits in its frame (texels), for the index."""
    fill, offset = built[name]["fill"], built[name]["track"].size
    return [offset[0], offset[1], fill.width, fill.height]


def preview(built: dict[str, dict[str, Image.Image]], out: Path) -> None:
    """Every variant as frame, frame with a half fill and frame with the whole fill, enlarged."""
    rows: list[list[Image.Image]] = []
    for name, parts in built.items():
        if name == "load_pieces":
            rows.append(list(parts.values()))
            continue
        frame, fill = parts["frame"], parts["fill"]
        left, top = parts["track"].size
        shown = []
        for share in (0.0, 0.5, 1.0):
            picture = frame.copy()
            columns = round(fill.width * share)
            if columns: picture.alpha_composite(fill.crop((0, 0, columns, fill.height)), (left, top))
            shown.append(picture)
        rows.append(shown)
    width = max(sum(p.width for p in row) + PREVIEW_GAP * (len(row) + 1) for row in rows)
    height = sum(max(p.height for p in row) + PREVIEW_GAP for row in rows) + PREVIEW_GAP
    sheet = Image.new("RGBA", (width, height), PREVIEW_GROUND)
    y = PREVIEW_GAP
    for row in rows:
        x = PREVIEW_GAP
        for picture in row:
            sheet.alpha_composite(picture, (x, y))
            x += picture.width + PREVIEW_GAP
        y += max(p.height for p in row) + PREVIEW_GAP
    sheet.resize((width * PREVIEW_SCALE, height * PREVIEW_SCALE), Image.Resampling.NEAREST).save(out)
    print(out)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("load_sheet", type=Path, help="L1, the loading bar")
    parser.add_argument("xp_sheet", type=Path, help="X1, the experience bar")
    parser.add_argument("version", nargs="?", default=SHIPPED)
    parser.add_argument("--load", choices=LOAD_VARIANTS, help="the loading bar's variant the user chose")
    parser.add_argument("--xp", choices=XP_VARIANTS, help="the experience bar's variant the user chose")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--preview", type=Path, help="write every variant enlarged and stop")
    parser.add_argument("--archive", type=Path, default=parts_export.ARCHIVE, help="folder of the dated backup, outside game/")
    arguments = parser.parse_args()
    built = build(arguments.load_sheet, arguments.xp_sheet)
    if arguments.preview:
        preview(built, arguments.preview)
        return
    if not arguments.load or not arguments.xp: parts_export.fail("--load and --xp name the approved variants")
    parts, folder = shipped(built, arguments.load, arguments.xp), RUNTIME / arguments.version
    if arguments.check:
        parts_export.check(folder, arguments.load_sheet, parts, (arguments.xp_sheet,))
        return
    extra = {"tracks": {"load": track_of(built, f"load_{arguments.load}"), "xp": track_of(built, f"xp_{arguments.xp}")},
             "variants": {"load": arguments.load, "xp": arguments.xp}}
    parts_export.write(folder, arguments.load_sheet, parts, arguments.archive, "hud_bars", (arguments.xp_sheet,), extra)


if __name__ == "__main__":
    main()
