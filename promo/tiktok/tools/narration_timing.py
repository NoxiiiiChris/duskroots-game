#!/usr/bin/env python3
"""Measures narration takes for the Remotion edit: length and speech pauses per line.

Usage: python3 promo/tiktok/tools/narration_timing.py public/narration/rifthollow
Reads <folder>/<lang>/<id>.mp3 and writes <folder>/timing.json:
{"en": {"01": {"seconds": 6.36, "pauses": [[start, end], ...]}, ...}, "de": {...}}
Pauses (silences inside a line) let the edit cut on words, e.g. the montage beats.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

# A pause is at least this long and this far below full scale.
PAUSE_SECONDS = 0.25
PAUSE_DB = -40


def seconds(path: Path) -> float:
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
                         capture_output=True, text=True, check=True).stdout
    return round(float(out.strip()), 3)


def pauses(path: Path, length: float) -> list[list[float]]:
    log = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af",
                          f"silencedetect=n={PAUSE_DB}dB:d={PAUSE_SECONDS}", "-f", "null", "-"],
                         capture_output=True, text=True).stderr
    starts = [float(v) for v in re.findall(r"silence_start: ([\d.]+)", log)]
    ends = [float(v) for v in re.findall(r"silence_end: ([\d.]+)", log)]
    spans = [[round(s, 3), round(e, 3)] for s, e in zip(starts, ends + [length] * (len(starts) - len(ends)))]
    # Leading and trailing silence are not pauses inside the line.
    return [span for span in spans if span[0] > 0.05 and span[1] < length - 0.05]


def main() -> None:
    folder = Path(sys.argv[1])
    timing = {}
    for lang_dir in sorted(p for p in folder.iterdir() if p.is_dir()):
        timing[lang_dir.name] = {}
        for take in sorted(lang_dir.glob("*.mp3")):
            length = seconds(take)
            timing[lang_dir.name][take.stem] = {"seconds": length, "pauses": pauses(take, length)}
    (folder / "timing.json").write_text(json.dumps(timing, indent=1), encoding="utf-8")
    print(f"{folder / 'timing.json'}: {', '.join(f'{k} {len(v)} lines' for k, v in timing.items())}")


if __name__ == "__main__":
    main()
