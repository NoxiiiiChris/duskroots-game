#!/usr/bin/env python3
"""Ship the approved syllable voices into the game (voice palette, Documentation/plan/voice-palette.md).

    python3 tools/audio/voice_ship.py --version 1

Reads the cut syllables of each approved voice from build/voices/<style>/ (voice_slice.py) and the sheets'
records from audio_review/voice_v1/manifest.json (both local to a checkout), encodes every syllable as mono
OGG Vorbis to game/assets/runtime/audio/voices/v<N>/<voice>/syl_NN.ogg, cuts a voice's soft bed from its bed
sheet, and writes game/data/audio/voices.json (the runtime palette) and Documentation/audio/voice-provenance.json
(license register: sheet, prompt, model, date, where the syllable sat in the sheet and the hashes).

Approved voices are never overwritten in place: a version folder that exists already fails closed, a change is a
new version. Needs ffmpeg and oggenc (brew install vorbis-tools).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SLICES = ROOT / "build" / "voices"
SHEETS = ROOT / "audio_review" / "voice_v1"
GAME = ROOT / "game"
VOICES_DIR = GAME / "assets" / "runtime" / "audio" / "voices"
PALETTE = GAME / "data" / "audio" / "voices.json"
PROVENANCE = ROOT / "Documentation" / "audio" / "voice-provenance.json"
OGG_QUALITY = "6"
RATE = 44100
# game voice -> its kind and the sheet style it was cut from (user 2026-10-26: the cute pilot is the bright voice)
VOICES = {"bright": ("base", "cute"), "soft": ("base", "soft"), "low": ("base", "low"), "raspy": ("base", "raspy"),
          "narrator": ("narrator", "narrator")}
# a voice's soft bed under its speech: the narrator speaks over the mystic pilot's hum, its full first seconds
BEDS = {"narrator": ("mystic", 0.3, 6.3)}
BED_FADE_OUT_S = 0.5
BED_FADE_IN_S = 0.01


def run(cmd: list[str]) -> None:
    done = subprocess.run(cmd, capture_output=True, text=True)
    if done.returncode != 0:
        sys.exit(f"{cmd[0]} failed: {done.stderr[-400:]}")


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def res(path: Path) -> str:
    return "res://" + path.relative_to(GAME).as_posix()


def encode(wav: Path, target: Path) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    run(["oggenc", "-Q", "-q", OGG_QUALITY, "-o", str(target), str(wav)])


def cut_bed(sheet: Path, start_s: float, end_s: float, target: Path) -> None:
    length = end_s - start_s
    trim = (f"atrim={start_s}:{end_s},asetpts=PTS-STARTPTS,afade=t=in:d={BED_FADE_IN_S},"
            f"afade=t=out:st={length - BED_FADE_OUT_S:.3f}:d={BED_FADE_OUT_S}")
    with tempfile.TemporaryDirectory() as tmp:
        stage = Path(tmp) / "bed.wav"
        run(["ffmpeg", "-y", "-hide_banner", "-i", str(sheet), "-af", trim, "-ac", "1", "-ar", str(RATE),
             "-c:a", "pcm_s16le", str(stage)])
        encode(stage, target)


def sheet_record(manifest: dict, style: str) -> tuple[Path, dict]:
    key = f"sfx_vox_sheet_{style}/sfx_vox_sheet_{style}_01.mp3"
    if key not in manifest:
        sys.exit(f"{SHEETS.name}/manifest.json has no record for {key}")
    record = {k: manifest[key][k] for k in ("id", "prompt", "model_id", "prompt_influence", "generated", "source")}
    record["sheet_sha256"] = manifest[key]["sha256"]
    return SHEETS / key, record


def ship(version: int) -> tuple[dict, dict]:
    folder = VOICES_DIR / f"v{version}"
    if folder.exists():
        sys.exit(f"{folder} exists: approved voices are never overwritten, ship a new version")
    manifest = json.loads((SHEETS / "manifest.json").read_text())
    voices: dict[str, dict] = {}
    provenance: dict[str, dict] = json.loads(PROVENANCE.read_text()) if PROVENANCE.exists() else {}
    for voice, (kind, style) in VOICES.items():
        cut = json.loads((SLICES / style / "slices.json").read_text())
        sheet, record = sheet_record(manifest, style)
        if cut["sheet_sha256"] != record["sheet_sha256"] or sha256(sheet) != record["sheet_sha256"]:
            sys.exit(f"{style}: the cut syllables are not from the recorded sheet (run voice_slice.py {style} again)")
        files = []
        for piece in cut["syllables"]:
            target = folder / voice / (Path(piece["file"]).stem + ".ogg")
            encode(SLICES / style / piece["file"], target)
            files.append(res(target))
            provenance[res(target)] = dict(record, voice=voice, at_s=piece["at_s"], game_sha256=sha256(target))
        voices[voice] = {"kind": kind, "syllables": files}
        if voice in BEDS:
            bed_style, start_s, end_s = BEDS[voice]
            bed_sheet, bed_record = sheet_record(manifest, bed_style)
            target = folder / voice / "bed.ogg"
            cut_bed(bed_sheet, start_s, end_s, target)
            voices[voice]["bed"] = res(target)
            provenance[res(target)] = dict(bed_record, voice=voice, at_s=start_s, until_s=end_s,
                                           game_sha256=sha256(target))
    return {"version": version, "voices": voices}, provenance


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--version", type=int, required=True, help="the new voices version (a folder that must not exist)")
    args = parser.parse_args()
    palette, provenance = ship(args.version)
    PALETTE.parent.mkdir(parents=True, exist_ok=True)
    PALETTE.write_text(json.dumps(palette, indent=1) + "\n", encoding="utf-8")
    PROVENANCE.write_text(json.dumps(provenance, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    for voice, entry in palette["voices"].items():
        print(f"{voice}: {len(entry['syllables'])} syllables" + (" + bed" if "bed" in entry else ""))


if __name__ == "__main__":
    main()
