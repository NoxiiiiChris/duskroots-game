#!/usr/bin/env python3
"""Cut a generated syllable sheet into single syllables (voice palette, Documentation/plan/voice-palette.md).

    python3 tools/audio/voice_slice.py <style> [<style> ...]

Reads audio_review/voice_v1/sfx_vox_sheet_<style>/sfx_vox_sheet_<style>_01.mp3 (Documentation/audio/voice-sheets.md;
decoded by ffmpeg, a dev tool),
finds the syllables on its loudness envelope (5 ms steps): sound above the take's peak minus FLOOR_DB, split at
pauses and at dips of at least DIP_DB between two syllable peaks, too short pieces dropped, too long ones cut at
their deepest dip or ended with a fade. Each syllable is levelled to PEAK_DBFS with short fades and written to
build/voices/<style>/syl_NN.wav (mono, 44.1 kHz, 16 bit) with build/voices/<style>/slices.json. Plain Python.
"""
from __future__ import annotations

import array
import hashlib
import json
import math
import subprocess
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHEETS = ROOT / "audio_review" / "voice_v1"
OUT = ROOT / "build" / "voices"
RATE = 44100
HOP_S = 0.005          # envelope step
SMOOTH = 6             # envelope frames averaged (30 ms)
FLOOR_DB = 32.0        # below the take's peak: no syllable
DIP_DB = 6.0           # a dip this deep between two peaks splits them
MIN_S = 0.06           # shorter pieces are clicks or breaths
MAX_S = 0.42           # a syllable longer than this is cut at its deepest dip, else faded out here
PAD_S = 0.012          # kept before a syllable's onset and after its end
FADE_S = 0.008
PEAK_DBFS = -3.0


def decode(path: Path) -> list[float]:
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"],
                         check=True, capture_output=True).stdout
    samples = array.array("h")
    samples.frombytes(raw)
    return [s / 32768.0 for s in samples]


def envelope(x: list[float]) -> list[float]:
    hop = int(RATE * HOP_S)
    db = []
    for i in range(0, len(x) - hop, hop):
        chunk = x[i:i + hop]
        db.append(10.0 * math.log10(sum(v * v for v in chunk) / hop + 1e-12))
    smooth = []
    for i in range(len(db)):
        window = db[max(0, i - SMOOTH // 2):i + SMOOTH // 2 + 1]
        smooth.append(sum(window) / len(window))
    return smooth


def regions(db: list[float]) -> list[tuple[int, int]]:
    """Frame ranges of sound, split at dips between peaks."""
    floor = max(db) - FLOOR_DB
    out, start = [], None
    for i, v in enumerate(db + [floor - 1]):
        if v > floor and start is None:
            start = i
        elif v <= floor and start is not None:
            out.extend(split_at_dips(db, start, i))
            start = None
    return out


def split_at_dips(db: list[float], a: int, b: int) -> list[tuple[int, int]]:
    peaks = [i for i in range(a + 1, b - 1) if db[i] >= db[i - 1] and db[i] > db[i + 1]]
    cuts = []
    for p, q in zip(peaks, peaks[1:]):
        valley = min(range(p, q + 1), key=lambda k: db[k])
        if min(db[p], db[q]) - db[valley] >= DIP_DB:
            cuts.append(valley)
    edges = [a] + cuts + [b]
    return [(s, e) for s, e in zip(edges, edges[1:])]


def cut(x: list[float], db: list[float], s: int, e: int) -> list[float] | None:
    hop = int(RATE * HOP_S)
    if (e - s) * HOP_S < MIN_S:
        return None
    if (e - s) * HOP_S > MAX_S:
        e = s + int(MAX_S / HOP_S)
    a = max(0, s * hop - int(PAD_S * RATE))
    b = min(len(x), e * hop + int(PAD_S * RATE))
    piece = x[a:b]
    peak = max(abs(v) for v in piece) or 1.0
    gain = 10 ** (PEAK_DBFS / 20.0) / peak
    fade = int(FADE_S * RATE)
    out = []
    for i, v in enumerate(piece):
        f = min(1.0, i / fade, (len(piece) - 1 - i) / fade) if fade else 1.0
        out.append(v * gain * f)
    return out


def write_wav(path: Path, x: list[float]) -> None:
    data = array.array("h", (max(-32767, min(32767, int(v * 32767))) for v in x))
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def slice_style(style: str) -> dict:
    sheet = SHEETS / f"sfx_vox_sheet_{style}" / f"sfx_vox_sheet_{style}_01.mp3"
    x = decode(sheet)
    db = envelope(x)
    folder = OUT / style
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.glob("syl_*.wav"):
        old.unlink()
    pieces = []
    for s, e in regions(db):
        piece = cut(x, db, s, e)
        if piece is None:
            continue
        name = f"syl_{len(pieces):02d}.wav"
        write_wav(folder / name, piece)
        pieces.append({"file": name, "at_s": round(s * HOP_S, 3), "seconds": round(len(piece) / RATE, 3)})
    record = {"style": style, "sheet": sheet.name, "sheet_sha256": hashlib.sha256(sheet.read_bytes()).hexdigest(),
              "syllables": pieces}
    (folder / "slices.json").write_text(json.dumps(record, indent=1))
    return record


def main() -> None:
    styles = sys.argv[1:]
    if not styles:
        sys.exit("usage: voice_slice.py <style> [<style> ...]")
    for style in styles:
        record = slice_style(style)
        lengths = [p["seconds"] for p in record["syllables"]]
        print(f"{style}: {len(lengths)} syllables" + (f", {min(lengths):.2f}-{max(lengths):.2f} s" if lengths else ""))


if __name__ == "__main__":
    main()
