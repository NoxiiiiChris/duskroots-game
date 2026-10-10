"""Renders and posts an elemental's clips (plain Python driver).

    uv run --with pillow python tools/blender_pixel/elementals/build.py <id> [<clip> ...] [--jobs N] [--post-only]

Without clips: every clip of character.json. Each clip is rendered by its own Blender process
(build.render_raw: the figure without its hands, each hand as a layer, the FX layer, each with its data
pass) and posted in look C+ (creature_layers.post_character) into build/sprites/<id>/pixel/. Fails when a
pose touches the frame's edge.
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

TOOLS = Path(__file__).resolve().parents[1]
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import build as sprite_build  # noqa: E402
import creature_layers  # noqa: E402

STATIC = "static"


def edge_faults(creature: str, clips: list[str]) -> list[str]:
    """Every posted frame of `clips` whose picture reaches the frame's edge."""
    faults = []
    pixel = creature_layers.SPRITES / creature / "pixel" / creature_layers.MAIN_LOOK
    for folder in sorted(pixel.iterdir()):
        if not any(folder.name == clip or folder.name.startswith(clip + "_") for clip in clips):
            continue
        for path in sorted(folder.glob("*/*.png")):
            img = Image.open(path)
            box = img.getchannel("A").getbbox()
            if box and (box[0] == 0 or box[1] == 0 or box[2] == img.width or box[3] == img.height):
                faults.append(f"{folder.name}/{path.parent.name}/{path.name}: reaches the frame's edge {box}")
    return faults


def run(creature: str, clips: list[str], jobs: int, post_only: bool) -> list[str]:
    char, profile = sprite_build.load(creature)
    clips = clips or list(char["animations"])
    raw = creature_layers.SPRITES / creature / "renders" / "raw"
    if not post_only:
        for clip in clips:   # a layer's frames of an earlier render (build.render_raw clears the others)
            for layer in char.get("layers", {}):
                for tail in ("", "_data"):
                    shutil.rmtree(raw / f"{clip}_{layer}{tail}", ignore_errors=True)
        with ThreadPoolExecutor(max_workers=jobs) as pool:
            list(pool.map(lambda clip: sprite_build.render_raw(creature, clip, raw), clips))
    creature_layers.post_character(creature, char, profile, clips)
    return edge_faults(creature, clips)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("clips", nargs="*")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--post-only", action="store_true")
    a = ap.parse_args()
    faults = run(a.creature, a.clips, a.jobs, a.post_only)
    print("ELEMENTAL_BUILD", json.dumps({"creature": a.creature, "clips": a.clips or "all", "faults": faults[:20]}))
    sys.exit(1 if faults else 0)


if __name__ == "__main__":
    main()
