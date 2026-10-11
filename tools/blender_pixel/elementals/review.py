"""Review pictures of an elemental for the user's gates (plain Python + Pillow).

    uv run --with pillow python tools/blender_pixel/elementals/review.py <id> <name> <row> [<row> ...]
        [--views s,se,e,ne] [--scale 2] [--title "..."] [--still N]

A row is `<label>=<folder>`: a folder of logical frames below build/sprites/<id>/ that holds one
sub-folder per direction (`pixel/main/<clip>`); folders joined by "+" are layers laid over each other, and
`clip:<name>` is a clip with its hand layers and its effects (the FX canvas holds the frame in its middle);
`clip:a,b*3,c` plays clips one after another. Every row is shown on a mid
and on a dark ground beside the 1.75 m player bar, at a whole-number scale. Clips with more than one
pose become `artifacts/elementals/<name>.gif` (one picture per 100 ms pose); `--still N` writes pose N
as `<name>.png` instead. A row with fewer poses than the longest holds its last one.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw

TOOLS = Path(__file__).resolve().parents[1]
REPO = TOOLS.parents[1]
OUT = REPO / "artifacts" / "elementals"
GROUNDS = ((88, 76, 58), (20, 20, 34))      # a mid and a dark ground
TEXT, BAR = (236, 232, 220), (236, 232, 220)
PLAYER_M = 1.75
LABEL_H, BAR_W, PAD = 22, 46, 6
BEAT_MS = 100


def _folders(sprites: Path, row: str) -> list[str]:
    """A row's layer folders: `clip:<name>` is the clip with its hands and its effects."""
    if not row.startswith("clip:"):
        return row.split("+")
    name = row.removeprefix("clip:")
    layers = [f"pixel/main/{name}", f"pixel/main/{name}_hand_l", f"pixel/main/{name}_hand_r", f"pixel/fx/{name}"]
    return [layer for layer in layers if (sprites / layer).is_dir()]


def _centred(frame: Image.Image, size: tuple[int, int]) -> Image.Image:
    """The frame in the middle of a canvas of `size` (the FX canvas holds the figure's frame in its middle)."""
    if frame.size == size:
        return frame
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    canvas.paste(frame, ((size[0] - frame.width) // 2, (size[1] - frame.height) // 2))
    return canvas


def _stacked(sprites: Path, row: str, view: str, size: tuple[int, int]) -> list[Image.Image]:
    """The poses of one view on a canvas of `size`, the row's layers laid over each other in their order."""
    stacks = [[_centred(Image.open(path).convert("RGBA"), size) for path in sorted((sprites / folder / view).glob("*.png"))]
              for folder in _folders(sprites, row)]
    frames = stacks[0]
    for stack in stacks[1:]:
        frames = [Image.alpha_composite(under, over) for under, over in zip(frames, stack, strict=True)]
    return frames


def _frames(sprites: Path, row: str, view: str, size: tuple[int, int]) -> list[Image.Image]:
    """A row's poses: `clip:a,b*3,c` plays clips one after another (`*N`: N times)."""
    if not row.startswith("clip:"):
        return _stacked(sprites, row, view, size)
    frames = []
    for entry in row.removeprefix("clip:").split(","):
        name, _, times = entry.partition("*")
        frames += _stacked(sprites, f"clip:{name}", view, size) * int(times or 1)
    return frames


def _rows(rows: list[tuple[str, str]]) -> list[str]:
    """Every single clip or folder row the rows name."""
    out = []
    for _, row in rows:
        out += [f"clip:{entry.partition('*')[0]}" for entry in row.removeprefix("clip:").split(",")] if row.startswith("clip:") else [row]
    return out


def _canvas(sprites: Path, rows: list[tuple[str, str]], view: str) -> tuple[int, int]:
    """The largest frame of any layer of any row."""
    sizes = [Image.open(next(iter(sorted((sprites / folder / view).glob("*.png"))))).size
             for row in _rows(rows) for folder in _folders(sprites, row)]
    return max(sizes)


def _crop(rows: list[dict]) -> tuple[int, int, int, int]:
    """The box all poses of all rows and views fit in."""
    boxes = [frame.getbbox() for row in rows for frames in row.values() for frame in frames]
    boxes = [box for box in boxes if box]
    return (min(b[0] for b in boxes) - PAD, min(b[1] for b in boxes) - PAD,
            max(b[2] for b in boxes) + PAD, max(b[3] for b in boxes) + PAD)


def build(creature: str, name: str, rows: list[tuple[str, str]], views: list[str], scale: int, title: str,
          still: int | None) -> Path:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    profile = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    bar_px = round(PLAYER_M / char["source_model"]["game_pixel_size"])
    sprites = REPO / "build" / "sprites" / creature
    size = _canvas(sprites, rows, views[0])
    ground_row = profile["frame_anchor"][1] + (size[1] - profile["output_height"]) // 2
    loaded = [{view: _frames(sprites, folder, view, size) for view in views} for _, folder in rows]
    box = _crop(loaded)
    box = (box[0], min(box[1], ground_row - bar_px - PAD), box[2], max(box[3], ground_row + PAD))
    cell_w, cell_h = (box[2] - box[0]) * scale, (box[3] - box[1]) * scale
    block_h = LABEL_H + cell_h
    width = BAR_W + cell_w * len(views)
    height = LABEL_H + block_h * len(rows) * len(GROUNDS)
    count = max(len(frames) for row in loaded for frames in row.values())
    pictures = []
    for pose in ([still] if still is not None else range(count)):
        sheet = Image.new("RGB", (width, height), (34, 30, 28))
        draw = ImageDraw.Draw(sheet)
        draw.text((6, 4), title, fill=TEXT)
        y = LABEL_H
        for ground in GROUNDS:
            for (label, _), row in zip(rows, loaded):
                draw.rectangle([0, y + LABEL_H, width, y + block_h], fill=ground)
                draw.text((6, y + 4), label, fill=TEXT)
                foot = y + LABEL_H + (ground_row - box[1]) * scale
                top = foot - bar_px * scale
                draw.line([(BAR_W // 2, top), (BAR_W // 2, foot)], fill=BAR, width=2)
                draw.line([(BAR_W // 2, top), (BAR_W - 8, top)], fill=BAR, width=2)
                draw.text((4, top - 14), "1,75 m", fill=TEXT)
                for column, view in enumerate(views):
                    frames = row[view]
                    frame = frames[min(pose, len(frames) - 1)].crop(box)
                    frame = frame.resize((cell_w, cell_h), Image.NEAREST)
                    sheet.paste(frame, (BAR_W + column * cell_w, y + LABEL_H), frame)
                    draw.text((BAR_W + column * cell_w + cell_w - 26, y + 4), view.upper(), fill=TEXT)
                y += block_h
        pictures.append(sheet)
    OUT.mkdir(parents=True, exist_ok=True)
    if len(pictures) == 1:
        path = OUT / f"{name}.png"
        pictures[0].save(path)
    else:
        path = OUT / f"{name}.gif"
        pictures[0].save(path, save_all=True, append_images=pictures[1:], duration=BEAT_MS, loop=0)
    return path


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("name")
    ap.add_argument("rows", nargs="+", help="<label>=<folder below build/sprites/<id>/>")
    ap.add_argument("--views", default="s,se,e,ne")
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--title", default="")
    ap.add_argument("--still", type=int)
    a = ap.parse_args()
    rows = [tuple(row.split("=", 1)) for row in a.rows]
    print(build(a.creature, a.name, rows, a.views.split(","), a.scale, a.title or a.name, a.still))


if __name__ == "__main__":
    main()
