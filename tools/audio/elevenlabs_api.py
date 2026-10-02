"""Shared ElevenLabs access for the Duskroots audio tools (sound effects, narrator voice).

The API key is read from ELEVENLABS_API_KEY or ~/.config/duskroot/elevenlabs.key and is
never printed. Requests retry on rate limits and server errors.
"""

from __future__ import annotations

import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

KEY_FILE = Path.home() / ".config" / "duskroot" / "elevenlabs.key"
API_BASE = "https://api.elevenlabs.io"
DEFAULT_FORMAT = "mp3_44100_128"
MAX_RETRIES = 3
RETRY_BACKOFF_S = 5.0
REQUEST_TIMEOUT_S = 120
# Auth, quota and permission errors: stop the run instead of retrying.
STOP_CODES = {401, 402, 403}


class ApiError(RuntimeError):
    def __init__(self, message: str, code: int | None = None):
        super().__init__(message)
        self.code = code


def read_key() -> str:
    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if not key and KEY_FILE.exists():
        key = KEY_FILE.read_text(encoding="utf-8").strip()
    if not key:
        sys.exit(f"no API key: set ELEVENLABS_API_KEY or create {KEY_FILE}")
    return key


def request_audio(key: str, path: str, payload: dict, output_format: str = DEFAULT_FORMAT) -> bytes:
    """POSTs `payload` as JSON to `path` (e.g. /v1/sound-generation) and returns the audio bytes."""
    request = urllib.request.Request(
        f"{API_BASE}{path}?output_format={output_format}",
        data=json.dumps(payload).encode("utf-8"),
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


def write_manifest(path: Path, manifest: dict) -> None:
    temp = path.with_suffix(".json.tmp")
    temp.write_text(json.dumps(manifest, indent=2, sort_keys=True, ensure_ascii=False), encoding="utf-8")
    temp.replace(path)
