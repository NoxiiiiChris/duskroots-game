# /// script
# dependencies = ["numpy"]
# ///
"""Regression test: crystals are found in a deep snapped to a few tones (2026-10-15).

The bed is snapped per layer to a few flat tones, so the deep's crystal tone is itself the
percentile; a strict ">" found none and the approved sample had no twinkling crystals.
Run: uv run tools/riftweave/test_bed_life.py
"""
import random
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bed_life  # noqa: E402

LINES = [40, 80, 120]
HEIGHT, WIDTH = 200, 200
DARK, CRYSTAL = 10.0, 30.0
CRYSTALS = ((140, 20), (150, 90), (170, 160))   # top left of a 3 x 3 crystal in the deep
BAND_ROWS = 2


def deep_with_crystals() -> np.ndarray:
    bed = np.full((HEIGHT, WIDTH, 3), DARK, dtype=np.float32)
    for y, x in CRYSTALS:
        bed[y:y + 3, x:x + 3] = CRYSTAL
    # a band of the crystal tone too large to be a crystal, so the percentile lands on that tone
    bed[HEIGHT - BAND_ROWS:, :] = CRYSTAL
    return bed


def main() -> None:
    _, crystals = bed_life.stones_and_crystals(deep_with_crystals(), LINES, random.Random(1))
    found = sorted((min(y for y, _ in cells), min(x for _, x in cells)) for cells in crystals)
    missing = [place for place in CRYSTALS if place not in found]
    if missing:
        print(f"FAIL: crystals not found at {missing} (found {found})")
        sys.exit(1)
    print(f"PASS: {len(CRYSTALS)} crystals found in a deep of two tones")


if __name__ == "__main__":
    main()
