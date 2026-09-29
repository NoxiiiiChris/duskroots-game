"""Bestiary book build: textures -> master -> render -> post -> cards -> review.

    python3 tools/blender_pixel/ui/bestiary_book/build.py                 # everything
    python3 tools/blender_pixel/ui/bestiary_book/build.py --post-only     # re-run the pixel post and the page
    python3 tools/blender_pixel/ui/bestiary_book/build.py --clips idle turn_fwd@sanft

Output (git-ignored): build/book/ (raw passes, frames, cards, review.html;
launch config `book-review`, port 8769).
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
BLENDER = os.environ.get("BLENDER", "/Applications/Blender.app/Contents/MacOS/Blender")
SPEC = json.loads((HERE / "book.json").read_text())


def run(cmd: list[str], marker: str | None = None) -> None:
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0 or (marker and marker not in proc.stdout):
        sys.stderr.write(proc.stdout[-3000:] + proc.stderr[-3000:])
        raise SystemExit(f"failed: {' '.join(cmd[:4])}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--clips", nargs="+", choices=list(SPEC["clips"]))
    ap.add_argument("--post-only", action="store_true")
    a = ap.parse_args()
    clips = a.clips or list(SPEC["clips"])
    if "static_open" not in clips:
        clips = ["static_open"] + clips   # the post measures the flat-page light on it
    py = sys.executable
    if not a.post_only:
        run([py, str(HERE / "textures.py")])
        run([BLENDER, "--background", "--factory-startup", "--python", str(HERE / "build_master.py"), "--", "--save"],
            "BOOK_MASTER")
        run([BLENDER, "--background", str(REPO / SPEC["blend"]), "--python", str(HERE / "render.py"), "--",
             "--out", str(REPO / "build/book/raw"), "--clips", *clips], "BOOK_CLIP")
    run([py, str(HERE / "post.py"), *clips])
    run([py, str(HERE / "cards.py")])
    run([py, str(HERE / "review.py")])
    print(f"done: {len(clips)} clips -> {REPO / 'build/book/review.html'}")


if __name__ == "__main__":
    main()
