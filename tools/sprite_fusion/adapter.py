"""Small Sprite Fusion development adapter. Planning is the default and is offline.

The only provider write path is the documented POST /generate. This module never
touches the Godot registry, runtime assets, or the legacy eight-view importer.
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import sys
from urllib.error import HTTPError, URLError
from urllib.parse import urlparse
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
from importer import safe_id, write_json_atomic  # noqa: E402 - shared local boundaries
from validator import ValidationFailure, png_contract  # noqa: E402


BASE_URL = "https://www.spritefusion.com/api/v1"
STAGING_ROOT = ROOT / "artifacts" / "sprite-fusion" / "candidates"
MAX_INLINE_IMAGE = 1_000_000
MAX_REQUEST = 4_000_000
OPERATIONS = {"generate", "edit", "style-reference", "direction-set", "animate"}
INPUT_COUNTS = {"generate": (0, 0), "edit": (1, 9), "style-reference": (1, 20),
                "direction-set": (1, 1), "animate": (1, 1)}
RUNTIME_DIRECTIONS = ("north", "south", "east", "west")


class AdapterError(ValueError):
    pass


def _source(path_text: str) -> tuple[dict, dict]:
    path = Path(path_text).resolve(strict=True)
    if not path.is_file() or path.suffix.lower() != ".png":
        raise AdapterError("Inputs must be existing PNG files")
    data = path.read_bytes()
    if len(data) > MAX_INLINE_IMAGE:
        raise AdapterError("Input exceeds the documented 1 MB inline limit; upload flow is not enabled")
    try:
        png_contract(path)
    except (OSError, ValidationFailure) as error:
        raise AdapterError(f"Input fails the shared PNG contract: {path.name}: {error}") from error
    digest = hashlib.sha256(data).hexdigest()
    return ({"data_url": "data:image/png;base64," + base64.b64encode(data).decode("ascii")},
            {"path": str(path), "sha256": digest, "size_bytes": len(data)})


def build_request(args: argparse.Namespace) -> tuple[dict, dict]:
    operation = args.operation
    if operation not in OPERATIONS:
        raise AdapterError("Unsupported operation")
    if not INPUT_COUNTS[operation][0] <= len(args.input) <= INPUT_COUNTS[operation][1]:
        raise AdapterError(f"Wrong input count for {operation}")
    if operation == "generate" and args.size not in (16, 32, 64):
        raise AdapterError("Generate requires size 16, 32, or 64")
    if operation in ("edit", "style-reference", "direction-set") and args.size is not None and args.size not in (16, 32, 64):
        raise AdapterError("Image size must be 16, 32, or 64")
    if operation == "animate" and args.size is not None:
        raise AdapterError("Animate has no documented size field")
    if operation == "animate":
        if args.frames is None or args.frames not in range(2, 17, 2):
            raise AdapterError("Animation frames must be an even number from 2 to 16")
        if args.colors is not None and not 2 <= args.colors <= 256:
            raise AdapterError("Animation colors must be 2–256")
    elif args.frames is not None or args.colors is not None:
        raise AdapterError("Frame and color fields belong only to animate")
    if operation == "direction-set":
        if args.prompt is not None:
            raise AdapterError("The documented direction-set payload has no prompt field")
    else:
        if not args.prompt or not args.prompt.strip():
            raise AdapterError("A nonempty prompt is required")
        if len(args.prompt) > (2000 if operation == "animate" else 10000):
            raise AdapterError("Prompt exceeds the documented operation limit")
    if args.facing and (operation != "edit" or args.facing not in ("north", "south", "east", "west")):
        raise AdapterError("Facing labels apply only to a cardinal edit request")
    if args.facing and args.facing not in args.prompt.lower():
        raise AdapterError("A facing edit must state its direction in the prompt")

    inputs, sources = [], []
    for item in args.input:
        descriptor, source = _source(item)
        inputs.append(descriptor)
        sources.append(source)
    body = {"operation": operation}
    if args.prompt is not None:
        body["prompt"] = args.prompt.strip()
    if inputs:
        body["inputs"] = inputs
    if args.size is not None:
        body["size"] = args.size
    if operation == "animate":
        body["output_frames"] = args.frames
        if args.colors is not None:
            body["colors"] = args.colors
    if len(json.dumps(body, separators=(",", ":")).encode("utf-8")) > MAX_REQUEST:
        raise AdapterError("Request exceeds the documented 4 MB JSON limit")
    manifest = {
        "schema_version": 1,
        "provider": "sprite-fusion",
        "endpoint": "POST /generate",
        "operation": operation,
        "prompt": body.get("prompt"),
        "size": args.size,
        "facing": args.facing,
        "output_frames": args.frames,
        "colors": args.colors,
        "inputs": sources,
        "provider_outputs_expected": 8 if operation == "direction-set" else None,
        "runtime_directions": list(RUNTIME_DIRECTIONS) if operation == "direction-set" else None,
        "direction_mapping_status": "UNVERIFIED" if operation == "direction-set" else None,
        "integration_selection": "NOT_AUTHORIZED" if operation == "direction-set" else None,
        "request_sha256": hashlib.sha256(json.dumps(body, sort_keys=True).encode("utf-8")).hexdigest(),
        "status": "planned",
        "review": "UNVERIFIED",
        "promotion": "NOT_AUTHORIZED",
    }
    return body, manifest


def _read_sse(stream) -> tuple[str, list[dict], dict | None]:
    request_id = ""
    outputs: list[dict] = []
    completed = None
    for raw in stream:
        line = raw.decode("utf-8").strip()
        if not line.startswith("data:"):
            continue
        event = json.loads(line[5:].lstrip())
        kind = event.get("type")
        if kind == "started":
            request_id = event.get("request_id", "")
        elif kind == "output":
            outputs.append({"index": event["index"], "asset": event["asset"]})
        elif kind == "completed":
            completed = event
    return request_id, outputs, completed


def _download(url: str, target: Path) -> dict:
    parsed = urlparse(url)
    if parsed.scheme != "https" or not parsed.hostname or not (
        parsed.hostname == "spritefusion.com" or parsed.hostname.endswith(".spritefusion.com")
    ):
        raise AdapterError("Output URL is outside the Sprite Fusion HTTPS domain")
    with urlopen(Request(url, headers={"User-Agent": "Duskroots-SpriteFusion-Adapter/1"}), timeout=30) as stream:
        data = stream.read(20_000_001)
        content_type = stream.headers.get_content_type()
    if len(data) > 20_000_000:
        raise AdapterError("Provider output exceeds the staging limit")
    suffix = {"image/png": ".png", "image/webp": ".webp", "image/gif": ".gif"}.get(content_type)
    if suffix is None:
        raise AdapterError(f"Unsupported output content type: {content_type}")
    path = target.with_suffix(suffix)
    path.write_bytes(data)
    record = {"path": str(path), "sha256": hashlib.sha256(data).hexdigest(), "content_type": content_type}
    if suffix == ".png":
        try:
            record["png_contract"] = png_contract(path)
        except (OSError, ValidationFailure) as error:
            record["png_validation_error"] = str(error)
    return record


def execute(body: dict, manifest: dict, request_name: str) -> dict:
    key = os.environ.get("SPRITE_FUSION_API_KEY")
    if not key:
        raise AdapterError("SPRITE_FUSION_API_KEY is absent; item 9 owns access configuration")
    destination = STAGING_ROOT / safe_id(request_name, "request name")
    if destination.exists():
        raise AdapterError("Staging destination already exists; existing evidence is never overwritten")
    destination.mkdir(parents=True, exist_ok=False)
    manifest["status"] = "submitted_outcome_unknown"
    write_json_atomic(destination / "request.json", manifest)
    payload = json.dumps(body).encode("utf-8")
    request = Request(BASE_URL + "/generate", data=payload, method="POST", headers={
        "Authorization": "Bearer " + key,
        "Content-Type": "application/json",
        "Accept": "text/event-stream",
    })
    try:
        with urlopen(request, timeout=120) as stream:
            if stream.headers.get_content_type() != "text/event-stream":
                raise AdapterError("Provider response is not the documented SSE format")
            request_id, outputs, completed = _read_sse(stream)
    except HTTPError as error:
        manifest.update({"status": "prestream_error", "http_status": error.code,
                         "retry_after": error.headers.get("Retry-After")})
        write_json_atomic(destination / "request.json", manifest)
        raise AdapterError(f"Provider HTTP {error.code}; see {destination / 'request.json'}") from error
    except URLError as error:
        raise AdapterError(f"Provider connection failed; outcome unknown, do not auto-retry; see {destination / 'request.json'}") from error
    except (AdapterError, UnicodeError, json.JSONDecodeError) as error:
        raise AdapterError(f"Provider stream could not be verified; outcome unknown, do not auto-retry; see {destination / 'request.json'}") from error
    complete = completed is not None and completed.get("status") == "succeeded" and completed.get("output_count") == len(outputs)
    if body["operation"] == "direction-set" and len(outputs) != 8:
        complete = False
    manifest.update({"status": "staged" if complete else "review_provider_history",
                     "request_id": request_id, "completion": completed, "outputs": []})
    for output in outputs:
        asset = output["asset"]
        record = {"index": output["index"], "asset_id": asset.get("id"), "type": asset.get("type"),
                  "asset_url": asset.get("assetUrl")}
        if body["operation"] == "direction-set":
            record["direction"] = "UNVERIFIED"
            record["integration"] = "NOT_AUTHORIZED"
        try:
            record["download"] = _download(asset["assetUrl"], destination / f"output_{output['index']:03d}")
        except (AdapterError, OSError, URLError) as error:
            record["download_error"] = str(error)
        manifest["outputs"].append(record)
    write_json_atomic(destination / "request.json", manifest)
    return {"status": manifest["status"], "request_id": request_id, "output_count": len(outputs),
            "record": str(destination / "request.json")}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("request_name", help="Unique local staging label")
    parser.add_argument("--operation", required=True, choices=sorted(OPERATIONS))
    parser.add_argument("--prompt")
    parser.add_argument("--input", action="append", default=[], metavar="PNG")
    parser.add_argument("--size", type=int)
    parser.add_argument("--facing", choices=("north", "south", "east", "west"))
    parser.add_argument("--frames", type=int)
    parser.add_argument("--colors", type=int)
    parser.add_argument("--execute", action="store_true", help="Explicitly permit a charged provider request")
    args = parser.parse_args()
    try:
        safe_id(args.request_name, "request name")
        body, manifest = build_request(args)
        result = execute(body, manifest, args.request_name) if args.execute else manifest
    except (AdapterError, OSError, ValueError) as error:
        parser.error(str(error))
    print(json.dumps(result, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
