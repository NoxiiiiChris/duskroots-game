"""Render a creature's clips in the three pose-style levels for the user's choice (plain Python driver).

    python3 tools/blender_pixel/style_variants.py <creature> <clip> [<clip> ...] [--styles deutlich,stark]

- neutral: the master itself (build_master.py --save; clips without a chosen pose_style are neutral),
  rendered to build/sprites/<creature>/ together with the static rest frame;
- every other level: a variant master with that pose_style on every clip (--save-copy), rendered to
  build/sprites/<creature>_<level>/.
Labels go to build/variants/<creature>_variants.json for the comparison page
(python3 tools/blender_pixel/compare.py --creature <creature>).
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
BLENDER = os.environ.get("BLENDER", "/Applications/Blender.app/Contents/MacOS/Blender")
# Pose-style levels (Rifthollow/Fadenfuchs 2026-09-25/26: "deutlich" = body 1.3, squash 1.3, stride 1.4).
STYLES = {
    "deutlich": {"body": 1.3, "squash": 1.3, "stride": 1.4},
    "stark": {"body": 1.6, "squash": 1.6, "stride": 1.8},
}
LABELS = {"": {"label": "neutral", "note": "Posen wie modelliert"},
          "deutlich": {"label": "deutlich", "note": "Winkel und Körper x1.3, Schritt x1.4"},
          "stark": {"label": "stark", "note": "Winkel und Körper x1.6, Schritt x1.8"}}


def _run(cmd: list[str]) -> None:
    proc = subprocess.run(cmd, capture_output=True, text=True, cwd=REPO)
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout[-3000:] + proc.stderr[-3000:])
        raise SystemExit(f"failed: {' '.join(cmd[:4])} ...")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("clips", nargs="+")
    ap.add_argument("--styles", default=",".join(STYLES))
    a = ap.parse_args()
    master = TOOLS / "characters" / a.creature / "build_master.py"
    _run([BLENDER, "--background", "--factory-startup", "--python", str(master), "--", "--save"])
    _run([sys.executable, str(TOOLS / "build.py"), a.creature, "static", *a.clips])
    for level in a.styles.split(","):
        blend = REPO / "build" / "variants" / f"{a.creature}_{level}.blend"
        _run([BLENDER, "--background", "--factory-startup", "--python", str(master), "--",
              f"--save-copy={blend}", f"--style={json.dumps(STYLES[level])}"])
        _run([sys.executable, str(TOOLS / "build.py"), a.creature, *a.clips, "--blend", str(blend),
              "--out", str(REPO / "build" / "sprites" / f"{a.creature}_{level}")])
    labels = REPO / "build" / "variants" / f"{a.creature}_variants.json"
    labels.parent.mkdir(parents=True, exist_ok=True)
    labels.write_text(json.dumps({k: v for k, v in LABELS.items() if k == "" or k in a.styles.split(",")},
                                 indent=1, ensure_ascii=False) + "\n")
    print("STYLE_VARIANTS", a.creature, a.styles)


if __name__ == "__main__":
    main()
