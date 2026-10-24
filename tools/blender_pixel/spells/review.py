"""Review pictures of spell effects for the user's art gate (pure: Pillow), Documentation/plan/spells.md §5.

    python3 tools/blender_pixel/spells/review.py <out.png> <label>=<build dir> [...] [--scale 4] [--gif <out.gif>]

A sheet per call: for each labelled build (post.py output) the eight directions as rows and the poses as
columns, at a whole-number scale on a grass, a cave and a snow ground; `--gif` also writes the loops side by
side (100 ms a pose). `--player` adds the Rifthollow beside each build at the game's relative size (its frames
are 3.4 m per 192 px, the creature exports 0.0079 m a texel).
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
GROUNDS = {"grass": (78, 112, 56), "cave": (30, 28, 38), "snow": (214, 222, 230)}
ROWS = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
LABEL_H = 14
GAP = 6
TEXT = (235, 235, 235)
PLAYER = REPO / "game/assets/runtime/characters/rifthollow/v6/animations/idle/south/frame_00.png"
PLAYER_M_PER_PX = 3.4 / 192.0
CREATURE_M_PER_PX = 0.0079


def frames_of(folder: Path) -> dict[str, list[Image.Image]]:
    table = json.loads((folder / "pixel" / "frames.json").read_text())
    return {d: [Image.open(p).convert("RGBA") for p in paths] for d, paths in table.items()}


def _grid(frames: dict, ground: tuple, scale: int) -> Image.Image:
    w, h = next(iter(frames.values()))[0].size
    n = max(len(v) for v in frames.values())
    img = Image.new("RGBA", (n * w * scale, len(ROWS) * h * scale), (*ground, 255))
    for r, d in enumerate(ROWS):
        for c, f in enumerate(frames.get(d, [])):
            img.alpha_composite(f.resize((w * scale, h * scale), Image.NEAREST), (c * w * scale, r * h * scale))
    return img


def _player(scale: int) -> Image.Image | None:
    if not PLAYER.exists():
        return None
    p = Image.open(PLAYER).convert("RGBA")
    k = PLAYER_M_PER_PX / CREATURE_M_PER_PX * scale
    return p.resize((round(p.width * k), round(p.height * k)), Image.NEAREST)


def sheet(builds: list[tuple[str, Path]], scale: int, with_player: bool) -> Image.Image:
    blocks = []
    for label, folder in builds:
        frames = frames_of(folder)
        row = [_grid(frames, g, scale) for g in GROUNDS.values()]
        if with_player and (p := _player(scale)) is not None:
            pad = Image.new("RGBA", (p.width, row[0].height), (*GROUNDS["grass"], 255))
            pad.alpha_composite(p, (0, max(0, row[0].height // 2 - p.height // 2)))
            row.append(pad)
        width = sum(b.width for b in row) + GAP * (len(row) - 1)
        block = Image.new("RGBA", (width, row[0].height + LABEL_H), (16, 16, 20, 255))
        ImageDraw.Draw(block).text((2, 1), label, fill=TEXT)
        x = 0
        for b in row:
            block.alpha_composite(b, (x, LABEL_H))
            x += b.width + GAP
        blocks.append(block)
    out = Image.new("RGBA", (max(b.width for b in blocks), sum(b.height + GAP for b in blocks)), (16, 16, 20, 255))
    y = 0
    for b in blocks:
        out.alpha_composite(b, (0, y))
        y += b.height + GAP
    return out


def compact(builds: list[tuple[str, Path]], scale: int, ground: tuple = GROUNDS["cave"],
            loop_dir: str = "e", stills=("s", "se", "n", "sw")) -> Image.Image:
    """One row per build: the loop in one direction, then the first pose in other directions."""
    rows = []
    for label, folder in builds:
        frames = frames_of(folder)
        cells = list(frames[loop_dir]) + [frames[d][0] for d in stills]
        w, h = cells[0].size
        row = Image.new("RGBA", (len(cells) * w * scale, h * scale + LABEL_H), (*ground, 255))
        ImageDraw.Draw(row).text((2, 1), label, fill=TEXT)
        for i, f in enumerate(cells):
            row.alpha_composite(f.resize((w * scale, h * scale), Image.NEAREST), (i * w * scale, LABEL_H))
        rows.append(row)
    out = Image.new("RGBA", (max(r.width for r in rows), sum(r.height for r in rows)), (*ground, 255))
    y = 0
    for r in rows:
        out.alpha_composite(r, (0, y))
        y += r.height
    return out


def gif(builds: list[tuple[str, Path]], scale: int, path: Path, rows=("e", "s", "n", "se")) -> None:
    sets = [frames_of(f) for _, f in builds]
    w, h = next(iter(sets[0].values()))[0].size
    n = max(len(v) for s in sets for v in s.values())
    pictures = []
    for i in range(n):
        img = Image.new("RGB", (len(sets) * w * scale, len(rows) * h * scale), GROUNDS["cave"])
        for c, s in enumerate(sets):
            for r, d in enumerate(rows):
                seq = s.get(d, [])
                if seq:
                    f = seq[i % len(seq)].resize((w * scale, h * scale), Image.NEAREST)
                    img.paste(f, (c * w * scale, r * h * scale), f)
        pictures.append(img)
    pictures[0].save(path, save_all=True, append_images=pictures[1:], duration=100, loop=0, disposal=2)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("builds", nargs="+")
    ap.add_argument("--scale", type=int, default=4)
    ap.add_argument("--gif", type=Path)
    ap.add_argument("--player", action="store_true")
    ap.add_argument("--compact", action="store_true", help="one row per build (loop east, stills of four sides)")
    ap.add_argument("--crop", type=int, default=0, help="crop this many texels off every side (compact)")
    a = ap.parse_args()
    pairs = [(b.split("=", 1)[0], Path(b.split("=", 1)[1])) for b in a.builds]
    a.out.parent.mkdir(parents=True, exist_ok=True)
    (compact(pairs, a.scale) if a.compact else sheet(pairs, a.scale, a.player)).save(a.out)
    if a.gif:
        gif(pairs, a.scale, a.gif)
    print(a.out)
