"""A self-contained HTML preview of an elemental's posted clips (plain Python + Pillow).

    uv run --with pillow python tools/blender_pixel/elementals/preview.py <id> [<clip> ...] [--title "..."]

Writes artifacts/elementals/<id>_preview.html: every clip that has posted frames below
build/sprites/<id>/pixel/ (or only the named ones), in all rendered directions, with its hand layers
and its effects laid over it, as one strip per clip and direction embedded in the page. The page plays
them at the 100 ms beat at a whole-number scale beside the 1.75 m player bar, on a mid or a dark ground,
with pause and single steps. Clips of a group (start, loop, stop) can be played one after another.
"""
from __future__ import annotations

import argparse
import base64
import io
import json
from pathlib import Path

from PIL import Image

TOOLS = Path(__file__).resolve().parents[1]
REPO = TOOLS.parents[1]
OUT = REPO / "artifacts" / "elementals"
VIEWS = ("s", "se", "e", "ne", "n", "nw", "w", "sw")
PLAYER_M = 1.75
PAD = 4
PAGE = Path(__file__).with_name("preview_page.html")


def _layers(sprites: Path, clip: str) -> list[Path]:
    """A clip's layer folders in drawing order: the body, its hands, its effects."""
    folders = [sprites / "pixel/main" / clip, sprites / "pixel/main" / f"{clip}_hand_l", sprites / "pixel/main" / f"{clip}_hand_r",
               sprites / "pixel/fx" / clip]
    return [folder for folder in folders if folder.is_dir()]


def _poses(sprites: Path, clip: str, view: str, size: tuple[int, int]) -> list[Image.Image]:
    """The clip's poses in one direction on a canvas of `size`, all layers laid over each other."""
    out: list[Image.Image] = []
    for folder in _layers(sprites, clip):
        frames = [Image.open(path).convert("RGBA") for path in sorted((folder / view).glob("*.png"))]
        for index, frame in enumerate(frames):
            canvas = Image.new("RGBA", size, (0, 0, 0, 0))
            canvas.paste(frame, ((size[0] - frame.width) // 2, (size[1] - frame.height) // 2))
            if index == len(out):
                out.append(canvas)
            else:
                out[index] = Image.alpha_composite(out[index], canvas)
    return out


def _size(sprites: Path, clip: str) -> tuple[int, int]:
    """The largest frame of any layer of the clip."""
    return max(Image.open(next(iter(sorted((folder / VIEWS[0]).glob("*.png"))))).size for folder in _layers(sprites, clip))


def build(creature: str, wanted: list[str], title: str) -> Path:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    profile = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    sprites = REPO / "build" / "sprites" / creature
    clips = [name for name in char["animations"] if (not wanted or name in wanted) and _layers(sprites, name)]
    data = []
    for clip in clips:
        size = _size(sprites, clip)
        ground = profile["frame_anchor"][1] + (size[1] - profile["output_height"]) // 2
        views = {view: _poses(sprites, clip, view, size) for view in VIEWS if (_layers(sprites, clip)[0] / view).is_dir()}
        boxes = [frame.getbbox() for frames in views.values() for frame in frames]
        boxes = [box for box in boxes if box]
        box = (max(0, min(b[0] for b in boxes) - PAD), max(0, min(b[1] for b in boxes) - PAD),
               min(size[0], max(b[2] for b in boxes) + PAD), min(size[1], max(max(b[3] for b in boxes), ground) + PAD))
        width, height = box[2] - box[0], box[3] - box[1]
        strips = {}
        for view, frames in views.items():
            strip = Image.new("RGBA", (width * len(frames), height), (0, 0, 0, 0))
            for index, frame in enumerate(frames):
                strip.paste(frame.crop(box), (index * width, 0))
            raw = io.BytesIO()
            (strip.quantize(255, Image.Quantize.FASTOCTREE) if len(strip.getcolors(256) or []) else strip).save(raw, "PNG", optimize=True)
            strips[view] = "data:image/png;base64," + base64.b64encode(raw.getvalue()).decode()
        spec = char["animations"][clip]
        data.append({"name": clip, "note": spec.get("note", ""), "loop": bool(spec.get("loop")), "poses": len(next(iter(views.values()))),
                     "w": width, "h": height, "ground": ground - box[1], "centre": size[0] // 2 - box[0], "strips": strips})
    page = PAGE.read_text()
    page = page.replace("__TITLE__", title).replace("__BAR_PX__", str(round(PLAYER_M / char["source_model"]["game_pixel_size"])))
    page = page.replace("__DATA__", json.dumps(data))
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{creature}_preview.html"
    path.write_text(page)
    return path


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("clips", nargs="*")
    ap.add_argument("--title", default="")
    a = ap.parse_args()
    path = build(a.creature, a.clips, a.title or a.creature)
    print(path, f"{path.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
