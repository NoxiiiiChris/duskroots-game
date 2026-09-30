#!/usr/bin/env python3
"""Import reviewed ElevenLabs takes into the game (A8).

Reads the catalogue from Documentation/audio/sfx-master-plan.md (through the
generator's parser) and the takes plus provenance from audio_review/sfx_v1/.
Per take:
- one-shots: leading/trailing silence trimmed, 5 ms fades, mono, peak
  normalised to PEAK_DBFS;
- loops: untouched length (seamless), stereo, loudness normalised to
  LOOP_LUFS with the peak kept at or below PEAK_DBFS.
Encoded as OGG Vorbis (oggenc) to game/assets/runtime/audio/sfx/<id>/.
Writes game/data/audio/sfx_catalogue.json (runtime catalogue) and
Documentation/audio/sfx-provenance.json (license register: prompt, model,
date and hashes of source and game file).

Needs ffmpeg and oggenc (brew install vorbis-tools). Unchanged takes are
skipped unless --force.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from elevenlabs_sfx import OUT_DIR as REVIEW_DIR, PLAN, ROOT, parse_plan  # noqa: E402

GAME_DIR = ROOT / "game"
SFX_DIR = GAME_DIR / "assets" / "runtime" / "audio" / "sfx"
CATALOGUE = GAME_DIR / "data" / "audio" / "sfx_catalogue.json"
PROVENANCE = ROOT / "Documentation" / "audio" / "sfx-provenance.json"

SAMPLE_RATE = 44100
PEAK_DBFS = -1.0
LOOP_LUFS = -24.0
SILENCE_DB = -50
FADE_S = 0.005
OGG_QUALITY = "6"
## Id prefix -> low-pass cutoff (Hz): the menu sounds stay warm and never
## sharp (user 2026-09-30).
LOWPASS_HZ = {"sfx_ui_": 5000}


def run(cmd: list[str]) -> str:
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        sys.exit(f"command failed: {' '.join(cmd[:3])} …\n{result.stderr[-800:]}")
    return result.stderr


def measure(path: Path) -> tuple[float, float]:
    """Returns (integrated LUFS, true-ish peak dBFS) of a decoded file."""
    log = run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128=peak=sample,volumedetect", "-f", "null", "-"])
    lufs = re.findall(r"^\s+I:\s+(-?[\d.]+|-inf) LUFS", log, re.M)
    peak = re.findall(r"max_volume: (-?[\d.]+|-inf) dB", log)
    as_float = lambda v: -120.0 if v == "-inf" else float(v)  # noqa: E731
    return as_float(lufs[-1]) if lufs else -120.0, as_float(peak[-1]) if peak else -120.0


def lowpass_for(event_id: str) -> str:
    for prefix, cutoff in LOWPASS_HZ.items():
        if event_id.startswith(prefix):
            return f"lowpass=f={cutoff}:p=2,"
    return ""


def process(source: Path, target: Path, loop: bool, event_id: str) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        stage = Path(tmp) / "stage.wav"
        if loop:
            run(["ffmpeg", "-y", "-hide_banner", "-i", str(source), "-ac", "2", "-ar", str(SAMPLE_RATE), str(stage)])
            lufs, peak = measure(stage)
            gain = min(LOOP_LUFS - lufs, PEAK_DBFS - peak)
        else:
            trim = (lowpass_for(event_id) + f"silenceremove=start_periods=1:start_threshold={SILENCE_DB}dB,areverse,"
                    f"silenceremove=start_periods=1:start_threshold={SILENCE_DB}dB,"
                    f"afade=t=in:d={FADE_S},areverse,afade=t=in:d={FADE_S}")
            run(["ffmpeg", "-y", "-hide_banner", "-i", str(source), "-af", trim, "-ac", "1", "-ar", str(SAMPLE_RATE), str(stage)])
            _, peak = measure(stage)
            gain = PEAK_DBFS - peak
        final = Path(tmp) / "final.wav"
        run(["ffmpeg", "-y", "-hide_banner", "-i", str(stage), "-af", f"volume={gain:.2f}dB", "-c:a", "pcm_s16le", str(final)])
        target.parent.mkdir(parents=True, exist_ok=True)
        encoded = subprocess.run(["oggenc", "-Q", "-q", OGG_QUALITY, "-o", str(target), str(final)], capture_output=True, text=True)
        if encoded.returncode != 0:
            sys.exit(f"oggenc failed for {source.name}: {encoded.stderr[-400:]}")


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--force", action="store_true", help="re-encode takes that already exist")
    args = parser.parse_args()

    manifest = json.loads((REVIEW_DIR / "manifest.json").read_text(encoding="utf-8"))
    events = parse_plan(PLAN)
    catalogue: dict[str, dict] = {}
    provenance: dict[str, dict] = {}
    missing: list[str] = []
    encoded = 0
    for event in events:
        takes = sorted(k for k in manifest if k.startswith(event["id"] + "/"))
        takes = [k for k in takes if (REVIEW_DIR / k).exists()]
        if not takes:
            missing.append(event["id"])
            continue
        files = []
        for key in takes:
            source = REVIEW_DIR / key
            target = SFX_DIR / event["id"] / (Path(key).stem + ".ogg")
            if args.force or not target.exists() or target.stat().st_mtime < source.stat().st_mtime:
                process(source, target, event["loop"], event["id"])
                encoded += 1
            res_path = "res://" + target.relative_to(GAME_DIR).as_posix()
            files.append(res_path)
            record = dict(manifest[key])
            record["source_sha256"] = record.pop("sha256")
            record["game_file"] = res_path
            record["game_sha256"] = sha256(target)
            provenance[res_path] = record
        catalogue[event["id"]] = {"bus": event["bus"], "loop": event["loop"], "prio": event["prio"], "files": files}

    CATALOGUE.parent.mkdir(parents=True, exist_ok=True)
    CATALOGUE.write_text(json.dumps(catalogue, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    PROVENANCE.write_text(json.dumps(provenance, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    print(f"{len(catalogue)} events, {sum(len(e['files']) for e in catalogue.values())} files, {encoded} encoded")
    if missing:
        print(f"no reviewed takes (not in the catalogue): {', '.join(missing)}")


if __name__ == "__main__":
    main()
