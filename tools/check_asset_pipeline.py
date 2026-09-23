#!/usr/bin/env python3
"""Run the isolated Duskroots asset-pipeline checks without loading the main app."""

from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ENGINE = os.environ.get("GODOT_BIN", str(ROOT / ".tools" / "Godot.app" / "Contents" / "MacOS" / "Godot"))
COMMANDS = [
    ("pixellab-unit", [sys.executable, "-m", "unittest", "tools/pixellab/test_pipeline.py", "tools/pixellab/test_promotion.py"]),
    ("asset-pipeline-godot", [ENGINE, "--path", str(ROOT / "game"), "--headless", "--script", "res://tests/test_asset_pipeline.gd"]),
    ("asset-lab-smoke", [ENGINE, "--path", str(ROOT / "game"), "--headless", "res://scenes/asset_lab.tscn", "--", "--smoke-asset-lab"]),
]


def main() -> int:
    (ROOT / "artifacts").mkdir(exist_ok=True)
    for name, command in COMMANDS:
        print("RUN:", repr(command), flush=True)
        result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, timeout=120)
        output = result.stdout + result.stderr
        (ROOT / "artifacts" / f"{name}.log").write_text(output, encoding="utf-8")
        print(output)
        if result.returncode or "SCRIPT ERROR:" in output or "ERROR:" in output:
            return 1
    print("Duskroots asset pipeline checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
