"""Review sheet of a clip's key poses in every direction (rows = poses, columns = directions).

    python3 tools/blender_pixel/pose_sheet.py <creature> <clip> [--scale 4] [--ground mid|dark] [--labels a,b,c]
    -> build/sprites/<creature>/pose_sheet_<clip>.png

Reads the frames `build.py <creature> <clip>` exported, crops every pose to one common box and scales
by a whole number (review sheets are never resampled otherwise). `static` shows the rest mesh. For a
figure that must be judged in its postures (a small flier, user 2026-10-09: the Glimmfalter) this is
the sheet for the gate.
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
ORDER = ("s", "se", "e", "ne", "n", "nw", "w", "sw")
HEADS = ("S", "SO", "O", "NO", "N", "NW", "W", "SW")     # the review's captions are German
GROUNDS = {"mid": (86, 74, 58), "dark": (20, 18, 28)}
BACK, TEXT = (40, 34, 30), (238, 230, 214)
PAD = 3                     # px of ground round the common box
LABEL_W, HEAD_H = 110, 18   # the label column and the heading row (after scaling)


def build(creature: str, clip: str, scale: int, ground: str, labels: list[str]) -> Path:
    root = REPO / "build" / "sprites" / creature
    frames = {d: [Image.open(p).convert("RGBA") for p in sorted((root / "exports" / "frames" / clip / d).glob("*.png"))]
              for d in ORDER}
    count = len(frames[ORDER[0]])
    boxes = [frame.getbbox() for d in ORDER for frame in frames[d] if frame.getbbox()]
    box = (min(b[0] for b in boxes) - PAD, min(b[1] for b in boxes) - PAD,
           max(b[2] for b in boxes) + PAD, max(b[3] for b in boxes) + PAD)
    w, h = box[2] - box[0], box[3] - box[1]
    poses = Image.new("RGB", (w * len(ORDER), h * count), GROUNDS[ground])
    for row in range(count):
        for col, d in enumerate(ORDER):
            tile = frames[d][row].crop(box)
            poses.paste(tile, (col * w, row * h), tile)
    poses = poses.resize((poses.width * scale, poses.height * scale), Image.Resampling.NEAREST)
    left = LABEL_W if labels else 0
    sheet = Image.new("RGB", (poses.width + left, poses.height + HEAD_H), BACK)
    sheet.paste(poses, (left, HEAD_H))
    draw = ImageDraw.Draw(sheet)
    for col, head in enumerate(HEADS):
        draw.text((left + col * w * scale + 6, 4), head, fill=TEXT)
    for row, label in enumerate(labels[:count]):
        draw.text((6, HEAD_H + row * h * scale + 6), label, fill=TEXT)
    out = root / f"pose_sheet_{clip}.png"
    sheet.save(out)
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("clip")
    ap.add_argument("--scale", type=int, default=4)
    ap.add_argument("--ground", choices=sorted(GROUNDS), default="mid")
    ap.add_argument("--labels", default="", help="one caption per pose, comma separated")
    a = ap.parse_args()
    print(build(a.creature, a.clip, a.scale, a.ground, [label for label in a.labels.split(",") if label]))


if __name__ == "__main__":
    main()
