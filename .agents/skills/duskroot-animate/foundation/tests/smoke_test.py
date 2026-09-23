#!/usr/bin/env python3
"""Simple self-contained raster QA smoke test."""

from __future__ import annotations

import json
import subprocess
import sys
import tempfile
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MEASURE = ROOT / "scripts" / "measure_sprite.py"


def run_measure(path: Path, expected_scale: int):
    out = path.with_suffix(".json")
    proc = subprocess.run(
        [sys.executable, str(MEASURE), str(path), "--expected-scale", str(expected_scale), "--output", str(out)],
        text=True,
        capture_output=True,
    )
    data = json.loads(out.read_text(encoding="utf-8"))
    return proc.returncode, data


def main() -> int:
    with tempfile.TemporaryDirectory() as td:
        td = Path(td)
        logical = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
        px = logical.load()
        for y in range(2, 7):
            for x in range(2, 6):
                px[x, y] = (20, 20, 20, 255)
        px[3, 2] = (255, 255, 255, 255)

        good = logical.resize((64, 64), Image.Resampling.NEAREST)
        good_path = td / "good.png"
        good.save(good_path)
        code, data = run_measure(good_path, 8)
        assert code == 0, data
        assert data["raster"]["inferred_integer_scale"] == 8, data
        assert data["raster"]["block_purity"] == 1.0, data

        bad = good.copy()
        bad.putpixel((17, 17), (20, 20, 20, 128))
        bad_path = td / "bad_alpha.png"
        bad.save(bad_path)
        code, data = run_measure(bad_path, 8)
        assert code != 0, data
        assert any(x["code"] == "ALPHA_NON_BINARY" for x in data["hard_failures"]), data

    print("PASS: smoke test")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
