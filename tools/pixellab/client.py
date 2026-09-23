from __future__ import annotations

import base64
import json
import os
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any


BASE_URL = "https://api.pixellab.ai/v2"


class PixelLabError(RuntimeError):
    def __init__(self, message: str, status: int | None = None) -> None:
        super().__init__(message)
        self.status = status


def base64_image(path: Path) -> dict[str, str]:
    suffix = path.suffix.lower().lstrip(".")
    if suffix == "jpg":
        suffix = "jpeg"
    if suffix not in {"png", "jpeg"}:
        raise PixelLabError("Reference images must be PNG or JPEG")
    return {
        "type": "base64",
        "base64": base64.b64encode(path.read_bytes()).decode("ascii"),
        "format": suffix,
    }


class PixelLabClient:
    def __init__(self, token: str | None = None, timeout: float = 45.0) -> None:
        self._token = token or os.environ.get("PIXELLAB_API_TOKEN", "")
        if not self._token:
            raise PixelLabError("PIXELLAB_API_TOKEN is not set")
        self.timeout = timeout

    def _request(
        self,
        method: str,
        path: str,
        payload: dict[str, Any] | None = None,
        expect_bytes: bool = False,
    ) -> Any:
        url = BASE_URL + path
        body = None if payload is None else json.dumps(payload).encode("utf-8")
        headers = {
            "Authorization": f"Bearer {self._token}",
            "Accept": "application/zip" if expect_bytes else "application/json",
        }
        if body is not None:
            headers["Content-Type"] = "application/json"
        request = urllib.request.Request(url, data=body, headers=headers, method=method)
        try:
            with urllib.request.urlopen(request, timeout=self.timeout) as response:
                data = response.read()
                if expect_bytes:
                    return data
                return json.loads(data.decode("utf-8")) if data else {}
        except urllib.error.HTTPError as error:
            detail = error.read(4096).decode("utf-8", errors="replace")
            try:
                parsed = json.loads(detail)
                detail = str(parsed.get("detail", parsed.get("message", "request failed")))
            except json.JSONDecodeError:
                detail = "request failed"
            raise PixelLabError(f"PixelLab HTTP {error.code}: {detail}", error.code) from error
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as error:
            raise PixelLabError(f"PixelLab request failed: {type(error).__name__}") from error

    def balance(self) -> dict[str, Any]:
        return self._request("GET", "/balance")

    def create_character(
        self,
        *,
        mode: str,
        name: str,
        description: str,
        size: int,
        seed: int | None,
        reference: Path | None,
        style_description: str,
        style_character_id: str | None = None,
    ) -> dict[str, Any]:
        common: dict[str, Any] = {
            "description": description,
            "image_size": {"width": size, "height": size},
            "view": "low top-down",
            "template_id": "mannequin",
            "seed": seed,
            "no_background": True,
        }
        if seed is None:
            common.pop("seed")
        if mode == "standard":
            common.update({
                "name": name,
                "outline": "single hard dark outline",
                "detail": "medium detail with crisp pixel clusters",
                "enhance_prompt": False,
            })
            if reference is not None:
                common["reference_image"] = base64_image(reference)
            return self._request("POST", "/create-character-v3", common)
        if mode == "pro":
            common.update({
                "method": "create_with_style",
                "style_description": style_description,
            })
            if style_character_id:
                common["style_character_id"] = style_character_id
            elif reference is not None:
                common["method"] = "create_from_concept"
                common["concept_image"] = base64_image(reference)
            return self._request("POST", "/create-character-pro", common)
        raise PixelLabError(f"Unsupported generation mode: {mode}")

    def create_character_variant(
        self,
        *,
        source_character_id: str,
        state_name: str,
        edit_description: str,
        seed: int | None,
    ) -> dict[str, Any]:
        payload: dict[str, Any] = {
            "character_id": source_character_id,
            "edit_description": edit_description,
            "state_name": state_name,
            "no_background": True,
            "use_color_palette_from_reference": True,
        }
        if seed is not None:
            payload["seed"] = seed
        return self._request("POST", "/create-character-state", payload)

    def animate_character(
        self,
        *,
        character_id: str,
        animation_name: str,
        description: str,
        directions: list[str],
        frame_count: int,
        mode: str = "v3",
    ) -> dict[str, Any]:
        payload: dict[str, Any] = {
            "character_id": character_id,
            "animation_name": animation_name,
            "action_description": description,
            "directions": directions,
            "mode": mode,
        }
        if mode == "v3":
            payload.update({
                "frame_count": frame_count,
                "keep_first_frame": False,
                "enhance_prompt": False,
            })
        elif mode != "pro":
            raise PixelLabError(f"Unsupported animation mode: {mode}")
        return self._request("POST", "/characters/animations", payload)

    def job(self, job_id: str) -> dict[str, Any]:
        return self._request("GET", f"/background-jobs/{job_id}")

    def wait_job(
        self,
        job_id: str,
        *,
        interval: float = 6.0,
        timeout: float = 900.0,
    ) -> dict[str, Any]:
        deadline = time.monotonic() + timeout
        delay = max(0.25, interval)
        while True:
            result = self.job(job_id)
            status = result.get("status")
            if status == "completed":
                return result
            if status == "failed":
                raise PixelLabError(f"PixelLab job failed: {job_id}")
            if status not in {"processing", "pending", "queued"}:
                raise PixelLabError(f"PixelLab job returned unknown status: {job_id}")
            if time.monotonic() >= deadline:
                raise PixelLabError(f"PixelLab job timed out: {job_id}")
            time.sleep(delay)
            delay = min(delay * 1.5, 30.0)

    def download_character_zip(self, character_id: str) -> bytes:
        return self._request("GET", f"/characters/{character_id}/zip", expect_bytes=True)
