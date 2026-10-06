#!/usr/bin/env python3
"""Listening page and level check for generated SFX takes (A8).

Scans audio_review/sfx_v1/ (the generator's output), measures every take with
ffmpeg and writes audio_review/sfx_v1/index.html: one section per event with
its prompt and players for all takes. Takes are flagged when they are nearly
silent (peak below SILENT_PEAK_DB) or bright/sharp (energy above
BRIGHT_CUTOFF_HZ within BRIGHT_REL_DB of the whole signal; UI sounds must stay
warm). The same flags are printed, so a batch can be checked without a
browser. Use --only to limit the page and the check to some ids/prefixes.
"""

from __future__ import annotations

import argparse
import html
import json
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from elevenlabs_sfx import OUT_DIR  # noqa: E402

SILENT_PEAK_DB = -35.0
BRIGHT_CUTOFF_HZ = 5000
BRIGHT_REL_DB = -12.0


def volume(path: Path, filters: str = "") -> tuple[float, float]:
    """(mean dB, max dB) of `path`, optionally after an ffmpeg filter chain."""
    chain = (filters + "," if filters else "") + "volumedetect"
    log = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", chain, "-f", "null", "-"],
                         capture_output=True, text=True).stderr
    mean = re.findall(r"mean_volume: (-?[\d.]+|-inf) dB", log)
    peak = re.findall(r"max_volume: (-?[\d.]+|-inf) dB", log)
    as_float = lambda v: -120.0 if v == "-inf" else float(v)  # noqa: E731
    return (as_float(mean[-1]) if mean else -120.0, as_float(peak[-1]) if peak else -120.0)


def flags_for(path: Path) -> tuple[list[str], float]:
    mean, peak = volume(path)
    flags = []
    if peak < SILENT_PEAK_DB:
        flags.append("silent")
    high_mean, _ = volume(path, f"highpass=f={BRIGHT_CUTOFF_HZ}")
    if high_mean - mean > BRIGHT_REL_DB:
        flags.append("bright")
    return flags, peak


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", help="comma-separated ids or id prefixes")
    parser.add_argument("--out", type=Path, default=OUT_DIR, help="take folder (default audio_review/sfx_v1)")
    args = parser.parse_args()
    out_dir = args.out.resolve()
    wanted = [w.strip() for w in (args.only or "").split(",") if w.strip()]

    manifest = json.loads((out_dir / "manifest.json").read_text(encoding="utf-8"))
    groups: dict[str, list[tuple[str, dict]]] = {}
    for key, entry in sorted(manifest.items()):
        if not (out_dir / key).exists():
            continue
        if wanted and not any(entry["id"].startswith(w) for w in wanted):
            continue
        groups.setdefault(entry["id"], []).append((key, entry))

    sections = []
    flagged = 0
    for event_id, takes in groups.items():
        prompt = takes[-1][1]["prompt"]
        loop = takes[-1][1]["loop"]
        rows = []
        for key, _ in takes:
            flags, peak = flags_for(out_dir / key)
            if flags:
                flagged += 1
                print(f"{key}: {', '.join(flags)} (peak {peak} dB)")
            badge = "".join(f' <span class="w">{f}</span>' for f in flags)
            rows.append(f'<div><audio controls preload="none" src="{html.escape(key)}"{" loop" if loop else ""}></audio>'
                        f'<small>{html.escape(Path(key).stem.rsplit("_", 1)[-1])} · max {peak} dB{badge}</small></div>')
        sections.append(f'<section><h3>{event_id}</h3><p>{html.escape(prompt)}</p>{"".join(rows)}</section>')

    style = ("body{font:14px system-ui;background:#16141a;color:#e8e2d6;max-width:900px;margin:24px auto;padding:0 16px}"
             "section{border-bottom:1px solid #333;padding:8px 0}h3{margin:4px 0;font-size:14px;color:#d9b36c}"
             "p{color:#a99f8f;margin:2px 0 6px}audio{height:28px;vertical-align:middle;margin-right:8px}"
             "small{color:#8a8278}.w{color:#e06c5a}")
    page = out_dir / "index.html"
    page.write_text(f'<!doctype html><meta charset="utf-8"><title>Duskroots SFX</title><style>{style}</style>'
                    f'<h1>Duskroots SFX</h1>{"".join(sections)}', encoding="utf-8")
    print(f"{len(groups)} events, {sum(len(t) for t in groups.values())} takes, {flagged} flagged -> {page}")


if __name__ == "__main__":
    main()
