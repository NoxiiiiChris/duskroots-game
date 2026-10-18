"""Reproducible build of the spell effects: every clip rendered in Blender and posted to pixel frames, Documentation/
plan/spells.md §5.

    python3 tools/blender_pixel/spells/build.py [library ...] [--clips fly,hit] [--variant chunky] [--jobs 4]

One Blender process per clip (render.py), then post.py; output under build/spells/<library>/<variant>/<clip>/
(git-ignored). Fails when a render fails or a clip's parts reach its frame's edge.
"""
from __future__ import annotations

import argparse
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
sys.path.insert(0, str(HERE))
import effects  # noqa: E402
import post  # noqa: E402

BLENDER = os.environ.get("BLENDER", "/Applications/Blender.app/Contents/MacOS/Blender")
OUT = REPO / "build" / "spells"


def build_clip(library: str, clip: str, variant: str, out_root: Path) -> str:
    folder = out_root / library / variant / clip
    cmd = [BLENDER, "--background", "--factory-startup", "--python", str(HERE / "render.py"), "--",
           "--effect", library, "--clip", clip, "--variant", variant, "--out", str(folder)]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0 or "SPELL_MANIFEST" not in proc.stdout:
        raise RuntimeError(f"{library}/{clip}: render failed\n{proc.stdout[-2000:]}{proc.stderr[-2000:]}")
    post.post(folder)
    return f"{library}/{clip}"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("libraries", nargs="*")
    ap.add_argument("--clips", default="")
    ap.add_argument("--variant", default=effects.DEFAULT_VARIANT)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--out", type=Path, default=OUT)
    a = ap.parse_args()
    libraries = a.libraries or list(effects.EFFECTS)
    wanted = [c for c in a.clips.split(",") if c]
    tasks = [(lib, clip) for lib in libraries for clip in effects.EFFECTS[lib]["clips"] if not wanted or clip in wanted]
    with ThreadPoolExecutor(max_workers=a.jobs) as pool:
        for done in pool.map(lambda t: build_clip(t[0], t[1], a.variant, a.out), tasks):
            print("built", done, flush=True)


if __name__ == "__main__":
    main()
