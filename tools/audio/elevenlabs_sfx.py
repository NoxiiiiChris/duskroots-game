#!/usr/bin/env python3
"""Generate Duskroots SFX with the ElevenLabs Sound Effects API.

The catalogue lives in Documentation/audio/sfx-master-plan.md; every table row
whose first cell is a backticked `sfx_...` id is one event. Output goes to
audio_review/sfx_v1/<id>/<id>_NN.<ext> (outside game/) plus manifest.json with
prompt, parameters, date and sha256 per take as license proof.

The API key is read from ELEVENLABS_API_KEY or ~/.config/duskroot/elevenlabs.key.
Existing takes are skipped, so interrupted runs resume safely.
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLAN = ROOT / "Documentation" / "audio" / "sfx-master-plan.md"
OUT_DIR = ROOT / "audio_review" / "sfx_v1"
KEY_FILE = Path.home() / ".config" / "duskroot" / "elevenlabs.key"

API_URL = "https://api.elevenlabs.io/v1/sound-generation"
MODEL_ID = "eleven_text_to_sound_v2"
DEFAULT_FORMAT = "mp3_44100_128"
MIN_SECONDS = 0.5
MAX_SECONDS = 30.0
MAX_RETRIES = 3
RETRY_BACKOFF_S = 5.0
REQUEST_TIMEOUT_S = 120

ROW = re.compile(r"^\|\s*`(sfx_[a-z0-9_]+)`\s*\|(.+)\|\s*$")
COLUMNS = ("trigger", "var", "sec", "loop", "infl", "bus", "prio", "prompt")
LOOP_VALUES = {"yes": True, "no": False}
PRIOS = {"P", "L"}
BUSES = {"Ambience", "SFX", "UI"}
STOP_CODES = {401, 402, 403}


class ApiError(RuntimeError):
    def __init__(self, message: str, code: int | None = None):
        super().__init__(message)
        self.code = code


def parse_plan(path: Path) -> list[dict]:
    events = []
    for line_no, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        match = ROW.match(line)
        if not match:
            continue
        cells = [c.strip() for c in match.group(2).split("|")]
        if len(cells) != len(COLUMNS):
            sys.exit(f"{path.name}:{line_no}: expected {len(COLUMNS) + 1} columns, got {len(cells) + 1}")
        row = dict(zip(COLUMNS, cells))
        where = f"{path.name}:{line_no}"
        if row["loop"] not in LOOP_VALUES or row["prio"] not in PRIOS or row["bus"] not in BUSES:
            sys.exit(f"{where}: loop must be yes/no, prio P/L, bus one of {sorted(BUSES)}")
        try:
            variations, seconds, influence = int(row["var"]), float(row["sec"]), float(row["infl"])
        except ValueError:
            sys.exit(f"{where}: Var, Sec and Infl must be numbers")
        events.append({
            "id": match.group(1),
            "trigger": row["trigger"],
            "variations": variations,
            "seconds": min(max(seconds, MIN_SECONDS), MAX_SECONDS),
            "loop": LOOP_VALUES[row["loop"]],
            "prompt_influence": influence,
            "bus": row["bus"],
            "prio": row["prio"],
            "prompt": row["prompt"],
        })
    ids = [e["id"] for e in events]
    duplicates = {i for i in ids if ids.count(i) > 1}
    if duplicates:
        sys.exit(f"duplicate ids in plan: {sorted(duplicates)}")
    return events


def read_key() -> str:
    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if not key and KEY_FILE.exists():
        key = KEY_FILE.read_text(encoding="utf-8").strip()
    if not key:
        sys.exit(f"no API key: set ELEVENLABS_API_KEY or create {KEY_FILE}")
    return key


def generate(key: str, event: dict, output_format: str) -> bytes:
    body = json.dumps({
        "text": event["prompt"],
        "model_id": MODEL_ID,
        "duration_seconds": event["seconds"],
        "prompt_influence": event["prompt_influence"],
        "loop": event["loop"],
    }).encode("utf-8")
    request = urllib.request.Request(
        f"{API_URL}?output_format={output_format}",
        data=body,
        headers={"xi-api-key": key, "Content-Type": "application/json", "Accept": "audio/*"},
        method="POST",
    )
    for attempt in range(1, MAX_RETRIES + 1):
        try:
            with urllib.request.urlopen(request, timeout=REQUEST_TIMEOUT_S) as response:
                return response.read()
        except urllib.error.HTTPError as error:
            detail = error.read().decode("utf-8", "replace")[:300]
            retryable = error.code == 429 or error.code >= 500
            if not retryable or attempt == MAX_RETRIES:
                raise ApiError(f"HTTP {error.code}: {detail}", error.code) from None
        except urllib.error.URLError as error:
            if attempt == MAX_RETRIES:
                raise ApiError(f"network error: {error.reason}") from None
        time.sleep(RETRY_BACKOFF_S * attempt)
    raise AssertionError("unreachable")


def read_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}


def write_manifest(path: Path, manifest: dict) -> None:
    temp = path.with_suffix(".json.tmp")
    temp.write_text(json.dumps(manifest, indent=2, sort_keys=True), encoding="utf-8")
    temp.replace(path)


def select(events: list[dict], args: argparse.Namespace) -> list[dict]:
    chosen = events
    if args.only:
        wanted = [token.strip() for token in args.only.split(",") if token.strip()]
        chosen = [e for e in chosen if any(e["id"].startswith(w) for w in wanted)]
    if args.prio:
        chosen = [e for e in chosen if e["prio"] == args.prio]
    return chosen


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", help="comma-separated ids or id prefixes (e.g. sfx_step_,sfx_ui_click)")
    parser.add_argument("--prio", choices=("P", "L"), help="only this priority")
    parser.add_argument("--max-takes", type=int, help="cap variations per event (pilot runs)")
    parser.add_argument("--format", default=DEFAULT_FORMAT, help=f"API output_format (default {DEFAULT_FORMAT})")
    parser.add_argument("--dry-run", action="store_true", help="list what would be generated, call nothing")
    args = parser.parse_args()

    events = select(parse_plan(PLAN), args)
    extension = args.format.split("_", 1)[0]
    todo = []
    for event in events:
        takes = event["variations"] if args.max_takes is None else min(event["variations"], args.max_takes)
        for n in range(1, takes + 1):
            target = OUT_DIR / event["id"] / f"{event['id']}_{n:02d}.{extension}"
            if not target.exists():
                todo.append((event, target))

    seconds = sum(event["seconds"] for event, _ in todo)
    print(f"{len(events)} events selected, {len(todo)} takes to generate, {seconds:.1f} s of audio")
    if args.dry_run or not todo:
        for event, target in todo:
            print(f"  {target.relative_to(ROOT)}  ({event['seconds']} s, loop={event['loop']})")
        return

    key = read_key()
    manifest_path = OUT_DIR / "manifest.json"
    manifest = read_json(manifest_path)
    failures = 0
    for index, (event, target) in enumerate(todo, 1):
        try:
            audio = generate(key, event, args.format)
        except ApiError as error:
            failures += 1
            print(f"[{index}/{len(todo)}] FAIL {target.name}: {error}")
            if error.code in STOP_CODES or "quota" in str(error).lower():
                break
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        # Provenance first, then the take: a take never exists without its entry.
        manifest[str(target.relative_to(OUT_DIR))] = {
            "id": event["id"],
            "prompt": event["prompt"],
            "model_id": MODEL_ID,
            "duration_seconds": event["seconds"],
            "prompt_influence": event["prompt_influence"],
            "loop": event["loop"],
            "output_format": args.format,
            "generated": dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds"),
            "sha256": hashlib.sha256(audio).hexdigest(),
            "source": "ElevenLabs Sound Effects API",
        }
        write_manifest(manifest_path, manifest)
        target.write_bytes(audio)
        print(f"[{index}/{len(todo)}] ok {target.relative_to(ROOT)}")
    if failures:
        sys.exit(f"{failures} takes failed")


if __name__ == "__main__":
    main()
