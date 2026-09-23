#!/usr/bin/env python3
"""Derive the unauthored sleep_<direction> frame sets from the authored ones.

South-east and west are authored and are left exactly as
import_reference_frames.sh produced them. The remaining six directions are 2D
rotations of whichever authored direction is closest, so no frame is turned by
more than 90 degrees. They are rotations of a low top-down render, not
re-renders, and lack the foreshortening a real shoot would show; replace one as
soon as it is authored, and this script will stop deriving it.
"""
from pathlib import Path

from PIL import Image

TOOLS_DIR = Path(__file__).resolve().parent
CHARACTER_ROOT = TOOLS_DIR.parent
SLEEP_ROOT = CHARACTER_ROOT / "variants/default/sleep"
FRAME_COUNT = 9
FLOOR_LINE = 196

# Compass angles run clockwise from north; PIL rotates counter-clockwise.
COMPASS = {
    "north": 0,
    "north-east": 45,
    "east": 90,
    "south-east": 135,
    "south": 180,
    "south-west": 225,
    "west": 270,
    "north-west": 315,
}
AUTHORED = ["south-east", "west"]


def signed_delta(from_angle: int, to_angle: int) -> int:
    return (from_angle - to_angle + 180) % 360 - 180


def nearest_authored(direction: str) -> str:
    return min(AUTHORED, key=lambda source: abs(signed_delta(COMPASS[source], COMPASS[direction])))


def rotate(source: Image.Image, angle: int) -> Image.Image:
    # Nearest keeps alpha hard at 0 or 255, which the sprite contract requires
    # and the nearest-filtered renderer expects. Rotating about the image centre
    # rather than the anchor is what keeps the silhouette inside the canvas.
    return source.rotate(angle, resample=Image.NEAREST, expand=False, fillcolor=(0, 0, 0, 0))


def floor_overshoot(frame: Image.Image) -> int:
    rows = [index // frame.width for index, alpha in enumerate(frame.getchannel("A").tobytes()) if alpha > 0]
    return max(0, max(rows) - FLOOR_LINE) if rows else 0


def lift(frame: Image.Image, pixels: int) -> Image.Image:
    if pixels == 0:
        return frame
    lifted = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    lifted.paste(frame, (0, -pixels))
    return lifted


def main() -> None:
    names = [f"frame_{index:03d}.png" for index in range(FRAME_COUNT)]
    derived = 0
    for direction in COMPASS:
        if direction in AUTHORED:
            continue
        source_direction = nearest_authored(direction)
        angle = signed_delta(COMPASS[source_direction], COMPASS[direction])
        source_dir = SLEEP_ROOT / source_direction
        dest_dir = SLEEP_ROOT / direction
        dest_dir.mkdir(parents=True, exist_ok=True)
        rotated = [rotate(Image.open(source_dir / name).convert("RGBA"), angle) for name in names]
        # One lift for the whole direction: a per-frame correction would make the
        # loop jitter vertically.
        overshoot = max(floor_overshoot(frame) for frame in rotated)
        for name, frame in zip(names, rotated):
            lift(frame, overshoot).save(dest_dir / name)
        derived += 1
        print(f"{direction:11} <- {source_direction} rotated {angle:+d} deg, lifted {overshoot}px")
    print(f"Derived {derived} directions; {', '.join(AUTHORED)} stay authored.")


if __name__ == "__main__":
    main()
