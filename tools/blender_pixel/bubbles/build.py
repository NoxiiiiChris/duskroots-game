"""Build the bubbles: Blender render -> pixel post -> review sheet (everything under build/bubbles/).

    python3 tools/blender_pixel/bubbles/build.py [--only alert heart] [--no-render]

Nothing here writes into game/: approved art is copied to game/assets/runtime/ui/bubbles/v1/ by hand
after the user's review (Documentation/plan/speech-bubbles.md §3).
"""
from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
sys.path.insert(0, str(HERE.parent))   # before this script's own folder: `build` is the sprite build
from build import BLENDER  # noqa: E402  (tools/blender_pixel/build.py: the one Blender path)
import post  # noqa: E402  (this folder, sys.path[1] when run as a script)
import review  # noqa: E402


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", nargs="*", default=[])
    parser.add_argument("--no-render", action="store_true")
    args = parser.parse_args()
    if not args.no_render:
        cmd = [BLENDER, "--background", "--factory-startup", "--python", str(HERE / "render.py"), "--",
               "--out", str(post.RAW)]
        if args.only:
            cmd += ["--only", *args.only]
        subprocess.run(cmd, check=True, cwd=REPO, stdout=subprocess.DEVNULL)
    post.main()
    review.main()


if __name__ == "__main__":
    main()
