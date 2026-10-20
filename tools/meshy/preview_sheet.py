#!/usr/bin/env python3
"""Review sheet of raw models: six Blender views per GLB on one contact sheet.

Each GLB is first read as data (glb_info) and rejected when malformed or still being
written; then Blender renders it headless in its own process (preview_render.py). Output
goes to the given folder only (never game/). A heavy batch: read the coord board's locks
first, as for every Blender run.

    python3 tools/meshy/preview_sheet.py --out ~/Desktop/Duskroot_Archive/source_models/<folder>/preview \
        ~/Downloads/*.glb
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

from contact_sheet import build_sheet
from glb_info import GlbError, info_from_file
from preview_views import VIEW_NAMES

TOOLS = Path(__file__).resolve().parent
BLENDER = os.environ.get("BLENDER", "/Applications/Blender.app/Contents/MacOS/Blender")
RENDER_TIMEOUT_S = 15 * 60
SAFE_STEM = re.compile(r"[^A-Za-z0-9_.-]+")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("files", nargs="+", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--name", default="preview", help="sheet file name stem")
    args = parser.parse_args(argv)
    out = args.out.expanduser()

    rows, failures = [], 0
    for path in (p.expanduser() for p in args.files):
        try:
            info = info_from_file(path)
        except (GlbError, OSError) as error:
            print(f"SKIP {path.name}: {error}")
            failures += 1
            continue
        stem = SAFE_STEM.sub("_", path.stem)[:80]
        views_dir = out / stem
        if not all((views_dir / f"{v}.png").exists() for v in VIEW_NAMES):
            command = [BLENDER, "--background", "--factory-startup", "--python", str(TOOLS / "preview_render.py"),
                       "--", str(path), str(views_dir)]
            try:
                result = subprocess.run(command, capture_output=True, text=True, timeout=RENDER_TIMEOUT_S)
            except subprocess.TimeoutExpired:
                print(f"FAIL {path.name}: Blender took longer than {RENDER_TIMEOUT_S} s")
                failures += 1
                continue
            if result.returncode != 0 or not all((views_dir / f"{v}.png").exists() for v in VIEW_NAMES):
                print(f"FAIL {path.name}: Blender exit {result.returncode}\n{result.stderr[-600:]}")
                failures += 1
                continue
        rig = f"skin {info.joints} joints" if info.skins else "no rig"
        label = f"{path.stem[:34]}\n{info.triangles:,} triangles\n{rig}\nsize {info.size}"
        rows.append((label, [views_dir / f"{v}.png" for v in VIEW_NAMES]))
        print(f"ok {path.name}")
    if rows:
        print(f"sheet: {build_sheet(rows, out / f'{args.name}.png')}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
