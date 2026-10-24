"""Shared Meshy access for the Duskroots raw-model tools (image to 3D, retexture, rigging).

The API key is read from MESHY_API_KEY or ~/.config/duskroot/meshy.key and is never printed.
Everything fails closed: a create request is never retried after it may have reached the
server (a lost answer could have spent credits), downloads come only from Meshy hosts over
https and under a size cap, and an image is sent only from an allowed local folder.
"""

from __future__ import annotations

import base64
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Protocol

KEY_FILE = Path.home() / ".config" / "duskroot" / "meshy.key"
KEY_ENV = "MESHY_API_KEY"
API_BASE = "https://api.meshy.ai"
BALANCE_PATH = "/openapi/v1/balance"

REQUEST_TIMEOUT_S = 120
DOWNLOAD_TIMEOUT_S = 600
MAX_RETRIES = 4
RETRY_BACKOFF_S = 5.0
POLL_START_S = 5.0
POLL_GROWTH = 1.5
POLL_MAX_S = 30.0
POLL_TIMEOUT_S = 45 * 60

# Input errors, auth, credits, permission, missing task, failed pose estimation: stop the run.
STOP_CODES = {400, 401, 402, 403, 404, 422}
RETRY_GET_CODES = {429, 500, 502, 503, 504}
# A rejected create (rate limit) spent nothing, so only 429 is retried for POST.
RETRY_POST_CODES = {429}

# Downloads (models, thumbnails) only from these hosts and their subdomains.
ASSET_HOST_SUFFIXES = ("meshy.ai",)
MAX_MODEL_BYTES = 400 * 1024 * 1024
MAX_THUMBNAIL_BYTES = 20 * 1024 * 1024

IMAGE_TYPES = {".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".webp": "image/webp"}
MAX_IMAGE_BYTES = 20 * 1024 * 1024

TERMINAL_OK = "SUCCEEDED"
TERMINAL_BAD = {"FAILED", "CANCELED"}


class ApiError(RuntimeError):
    def __init__(self, message: str, code: int | None = None):
        super().__init__(message)
        self.code = code


class TaskEnded(ApiError):
    """The task ended FAILED or CANCELED (Meshy refunds it); a rerun creates a new one."""


@dataclass
class Response:
    status: int
    body: bytes


class Transport(Protocol):
    def send(self, method: str, url: str, headers: dict[str, str], body: bytes | None,
             timeout: float) -> Response: ...


class _AllowlistRedirect(urllib.request.HTTPRedirectHandler):
    """Follows a redirect only to another allowed Meshy host."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):  # noqa: ANN001, ANN201 (urllib API)
        check_asset_url(newurl)
        return super().redirect_request(req, fp, code, msg, headers, newurl)


class UrllibTransport:
    """The real network. Raises ConnectionError when no HTTP status came back."""

    def __init__(self) -> None:
        self._opener = urllib.request.build_opener(_AllowlistRedirect())

    def send(self, method: str, url: str, headers: dict[str, str], body: bytes | None,
             timeout: float) -> Response:
        request = urllib.request.Request(url, data=body, headers=headers, method=method)
        try:
            with self._opener.open(request, timeout=timeout) as response:
                data = response.read(MAX_MODEL_BYTES + 1)
                return Response(response.status, data)
        except urllib.error.HTTPError as error:
            return Response(error.code, error.read(MAX_THUMBNAIL_BYTES))
        except (urllib.error.URLError, TimeoutError, OSError) as error:
            raise ConnectionError(str(getattr(error, "reason", error))) from None


def read_key() -> str:
    key = os.environ.get(KEY_ENV, "").strip()
    if not key and KEY_FILE.exists():
        key = KEY_FILE.read_text(encoding="utf-8").strip()
    if not key:
        sys.exit(f"no API key: set {KEY_ENV} or create {KEY_FILE}")
    return key


def check_asset_url(url: str) -> None:
    """Fails closed unless `url` is https on a Meshy host."""
    parts = urllib.parse.urlsplit(url)
    host = (parts.hostname or "").lower()
    allowed = any(host == s or host.endswith("." + s) for s in ASSET_HOST_SUFFIXES)
    if parts.scheme != "https" or not allowed:
        raise ApiError(f"refused download from {parts.scheme}://{host} (only https on {ASSET_HOST_SUFFIXES})")


def image_data_uri(path: Path, allowed_roots: list[Path]) -> tuple[str, bytes]:
    """Returns (data URI, raw bytes) of a local image inside one of `allowed_roots`."""
    real = path.resolve(strict=True)
    if not any(real.is_relative_to(root.resolve()) for root in allowed_roots):
        raise ApiError(f"image outside the allowed folders: {real}")
    mime = IMAGE_TYPES.get(real.suffix.lower())
    if mime is None:
        raise ApiError(f"image type not allowed: {real.name}")
    data = real.read_bytes()
    if len(data) > MAX_IMAGE_BYTES:
        raise ApiError(f"image larger than {MAX_IMAGE_BYTES} bytes: {real.name}")
    return f"data:{mime};base64,{base64.b64encode(data).decode('ascii')}", data


class MeshyClient:
    def __init__(self, key: str, transport: Transport | None = None,
                 sleep: Callable[[float], None] = time.sleep, clock: Callable[[], float] = time.monotonic):
        self._key = key
        self._transport = transport or UrllibTransport()
        self._sleep = sleep
        self._clock = clock

    def _headers(self, json_body: bool) -> dict[str, str]:
        headers = {"Authorization": f"Bearer {self._key}", "Accept": "application/json"}
        if json_body:
            headers["Content-Type"] = "application/json"
        return headers

    def request(self, method: str, path: str, payload: dict | None = None) -> dict:
        body = json.dumps(payload).encode("utf-8") if payload is not None else None
        retry_codes = RETRY_POST_CODES if method == "POST" else RETRY_GET_CODES
        for attempt in range(1, MAX_RETRIES + 1):
            try:
                response = self._transport.send(method, API_BASE + path, self._headers(body is not None),
                                                body, REQUEST_TIMEOUT_S)
            except ConnectionError as error:
                # A create whose answer was lost may have started a paid task: never resend it.
                if method == "POST" or attempt == MAX_RETRIES:
                    raise ApiError(f"network error on {method} {path}: {error}") from None
                self._sleep(RETRY_BACKOFF_S * attempt)
                continue
            if 200 <= response.status < 300:
                try:
                    return json.loads(response.body.decode("utf-8"))
                except ValueError:
                    raise ApiError(f"{method} {path}: answer is not JSON", response.status) from None
            detail = response.body.decode("utf-8", "replace")[:300]
            if response.status in retry_codes and attempt < MAX_RETRIES:
                self._sleep(RETRY_BACKOFF_S * attempt)
                continue
            raise ApiError(f"HTTP {response.status} on {method} {path}: {detail}", response.status)
        raise AssertionError("unreachable")

    def balance(self) -> int:
        answer = self.request("GET", BALANCE_PATH)
        value = answer.get("balance")
        if not isinstance(value, int):
            raise ApiError("balance answer without an integer 'balance'")
        return value

    def create_task(self, endpoint: str, payload: dict) -> str:
        answer = self.request("POST", endpoint, payload)
        task_id = answer.get("result")
        if not isinstance(task_id, str) or not task_id:
            raise ApiError(f"create on {endpoint} returned no task id")
        return task_id

    def get_task(self, endpoint: str, task_id: str) -> dict:
        return self.request("GET", f"{endpoint}/{urllib.parse.quote(task_id, safe='')}")

    def wait_task(self, endpoint: str, task_id: str, report: Callable[[dict], None] | None = None) -> dict:
        """Polls until the task ends; returns the SUCCEEDED task, raises on FAILED/CANCELED/timeout."""
        start = self._clock()
        delay = POLL_START_S
        while True:
            task = self.get_task(endpoint, task_id)
            status = task.get("status")
            if report is not None:
                report(task)
            if status == TERMINAL_OK:
                return task
            if status in TERMINAL_BAD:
                error = (task.get("task_error") or {}).get("message", "")
                raise TaskEnded(f"task {task_id} {status}: {error}")
            if self._clock() - start > POLL_TIMEOUT_S:
                raise ApiError(f"task {task_id} still {status} after {POLL_TIMEOUT_S} s (resume later)")
            self._sleep(delay)
            delay = min(delay * POLL_GROWTH, POLL_MAX_S)

    def download(self, url: str, max_bytes: int) -> bytes:
        check_asset_url(url)
        for attempt in range(1, MAX_RETRIES + 1):
            try:
                response = self._transport.send("GET", url, {}, None, DOWNLOAD_TIMEOUT_S)
            except ConnectionError as error:
                if attempt == MAX_RETRIES:
                    raise ApiError(f"download failed: {error}") from None
                self._sleep(RETRY_BACKOFF_S * attempt)
                continue
            if response.status == 200:
                if len(response.body) > max_bytes:
                    raise ApiError(f"download larger than {max_bytes} bytes")
                return response.body
            if response.status in RETRY_GET_CODES and attempt < MAX_RETRIES:
                self._sleep(RETRY_BACKOFF_S * attempt)
                continue
            raise ApiError(f"download HTTP {response.status}", response.status)
        raise AssertionError("unreachable")


def write_json_atomic(path: Path, data: dict) -> None:
    temp = path.with_suffix(path.suffix + ".tmp")
    temp.write_text(json.dumps(data, indent=2, sort_keys=True, ensure_ascii=False), encoding="utf-8")
    temp.replace(path)
