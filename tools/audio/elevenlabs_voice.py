#!/usr/bin/env python3
"""Generate narrator lines with the ElevenLabs Text to Speech API (promo clips).

A narration script is JSON: {"lines": [{"id": "01", "en": "...", "de": "..."}, ...]}.
Every line becomes one take per language, <out>/<lang>/<id>.mp3, spoken with the
previous and next line as context so the takes join into one continuous read.
The voice comes from promo/tiktok/narrator.json (the channel's narrator, chosen by
the user) unless --voice overrides it; <out>/manifest.json records text, voice,
model, settings, date and sha256 per take as license proof.

Existing takes are skipped (interrupted runs resume). Credits: about one per
character with the multilingual model; --dry-run prints the count first.
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import sys
from pathlib import Path

from elevenlabs_api import DEFAULT_FORMAT, STOP_CODES, ApiError, read_key, request_audio, write_manifest

ROOT = Path(__file__).resolve().parents[2]
NARRATOR = ROOT / "promo" / "tiktok" / "narrator.json"
LANGS = ("en", "de")
# Multilingual v2 speaks German and English with the same voice.
MODEL_ID = "eleven_multilingual_v2"
# A calm storyteller read: steady, close to the voice, a little expression.
VOICE_SETTINGS = {"stability": 0.55, "similarity_boost": 0.75, "style": 0.15, "use_speaker_boost": True}


def narrator() -> dict:
    return json.loads(NARRATOR.read_text(encoding="utf-8")) if NARRATOR.exists() else {}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("script", type=Path, help="narration script JSON")
    parser.add_argument("--out", type=Path, required=True, help="output folder (takes in <out>/<lang>/)")
    parser.add_argument("--voice", help="voice id (default: promo/tiktok/narrator.json)")
    parser.add_argument("--lang", nargs="+", choices=LANGS, default=list(LANGS))
    parser.add_argument("--only", help="comma-separated line ids")
    parser.add_argument("--format", default=DEFAULT_FORMAT, help=f"API output_format (default {DEFAULT_FORMAT})")
    parser.add_argument("--dry-run", action="store_true", help="list what would be generated, call nothing")
    args = parser.parse_args()

    chosen = narrator()
    voice = args.voice or chosen.get("voice_id")
    if not voice:
        sys.exit(f"no voice: pass --voice or choose the narrator in {NARRATOR}")
    model = chosen.get("model_id", MODEL_ID) if not args.voice else MODEL_ID
    settings = chosen.get("voice_settings", VOICE_SETTINGS) if not args.voice else VOICE_SETTINGS
    lines = json.loads(args.script.read_text(encoding="utf-8"))["lines"]
    wanted = {token.strip() for token in args.only.split(",")} if args.only else None
    extension = args.format.split("_", 1)[0]
    todo = []
    for lang in args.lang:
        for index, line in enumerate(lines):
            if wanted and line["id"] not in wanted:
                continue
            target = args.out / lang / f"{line['id']}.{extension}"
            if not target.exists():
                before = lines[index - 1][lang] if index > 0 else ""
                after = lines[index + 1][lang] if index + 1 < len(lines) else ""
                todo.append((lang, line["id"], line[lang], before, after, target))

    characters = sum(len(text) for _, _, text, _, _, _ in todo)
    print(f"voice {voice}, {len(todo)} takes, {characters} characters (about {characters} credits)")
    if args.dry_run or not todo:
        for lang, line_id, text, _, _, _ in todo:
            print(f"  {lang}/{line_id}: {text}")
        return

    key = read_key()
    manifest_path = args.out / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.exists() else {}
    failures = 0
    for count, (lang, line_id, text, before, after, target) in enumerate(todo, 1):
        payload = {"text": text, "model_id": model, "voice_settings": settings}
        if before:
            payload["previous_text"] = before
        if after:
            payload["next_text"] = after
        try:
            audio = request_audio(key, f"/v1/text-to-speech/{voice}", payload, args.format)
        except ApiError as error:
            failures += 1
            print(f"[{count}/{len(todo)}] FAIL {lang}/{line_id}: {error}")
            if error.code in STOP_CODES or "quota" in str(error).lower():
                break
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        # Provenance first, then the take: a take never exists without its entry.
        manifest[f"{lang}/{target.name}"] = {
            "id": line_id,
            "lang": lang,
            "text": text,
            "voice_id": voice,
            "model_id": model,
            "voice_settings": settings,
            "output_format": args.format,
            "generated": dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds"),
            "sha256": hashlib.sha256(audio).hexdigest(),
            "source": "ElevenLabs Text to Speech API",
        }
        write_manifest(manifest_path, manifest)
        target.write_bytes(audio)
        print(f"[{count}/{len(todo)}] ok {target}")
    if failures:
        sys.exit(f"{failures} takes failed")


if __name__ == "__main__":
    main()
