"""Dämmerkodex build: textures -> master -> render -> post -> cards -> review.

    python3 tools/blender_pixel/ui/dusk_codex/build.py                 # everything
    python3 tools/blender_pixel/ui/dusk_codex/build.py --post-only     # re-run the pixel post and the page
    python3 tools/blender_pixel/ui/dusk_codex/build.py --clips idle turn_fwd
    python3 tools/blender_pixel/ui/dusk_codex/build.py --variant menu  # codex.json "variants"

Output (git-ignored): build/codex/ (raw passes, frames, cards, review.html;
launch config `codex-review`, port 8769). A variant builds its own master and
frames below its "out" folder and leaves the tracked master and textures
alone; it has no cards and no review page.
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
SPEC = json.loads((HERE / "codex.json").read_text())


def run(cmd: list[str], marker: str | None = None) -> None:
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0 or (marker and marker not in proc.stdout):
        sys.stderr.write(proc.stdout[-3000:] + proc.stderr[-3000:])
        raise SystemExit(f"failed: {' '.join(cmd[:4])}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--clips", nargs="+", choices=list(SPEC["clips"]))
    ap.add_argument("--post-only", action="store_true")
    ap.add_argument("--variant", choices=[n for n, v in SPEC.get("variants", {}).items() if isinstance(v, dict)])
    a = ap.parse_args()
    if a.variant:
        os.environ["DUSK_CODEX_VARIANT"] = a.variant   # read by every stage through variant.py
    sys.path.insert(0, str(HERE))
    import variant
    clips = a.clips or list(variant.CLIPS)
    if "static_open" not in clips:
        clips = ["static_open"] + clips   # the post measures the flat-page light on it
    py = sys.executable
    if not a.post_only:
        if not a.variant:
            run([py, str(HERE / "textures.py")])   # a variant uses the tracked textures as they are
        run([BLENDER, "--background", "--factory-startup", "--python", str(HERE / "build_master.py"), "--", "--save"],
            "BOOK_MASTER")
        run([BLENDER, "--background", str(variant.BLEND), "--python", str(HERE / "render.py"), "--",
             "--out", str(variant.OUT / "raw"), "--clips", *clips], "BOOK_CLIP")
    run([py, str(HERE / "post.py"), *clips])
    if a.variant:
        print(f"done: {len(clips)} clips -> {variant.OUT / 'frames'}")
        return
    run([py, str(HERE / "cards.py")])
    run([py, str(HERE / "review.py")])
    print(f"done: {len(clips)} clips -> {REPO / 'build/codex/review.html'}")


if __name__ == "__main__":
    main()
