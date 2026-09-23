#!/usr/bin/env python3
"""Check every image-sequence frame the manifest declares.

sprite_animation_system.gd validates a character's whole animations dict as one
unit, so a single missing or mis-sized frame silently empties that character's
SpriteFrames - idle and walk included. Run this before trusting a manifest edit.
"""
import json
import sys
from pathlib import Path

from PIL import Image

TOOLS_DIR = Path(__file__).resolve().parent
GAME_ROOT = TOOLS_DIR.parent.parents[4]
ASSET_ROOT = GAME_ROOT / "art/2d"
MANIFEST = ASSET_ROOT / "duskroot_asset_manifest.json"


def clip_paths(sequence_root: Path, clip: dict) -> list[Path]:
    if "path" in clip:
        return [sequence_root / clip["path"]]
    if "pathPattern" in clip:
        return [sequence_root / (clip["pathPattern"] % index) for index in range(int(clip["frameCount"]))]
    return []


def main() -> int:
    manifest = json.loads(MANIFEST.read_text())
    failures: list[str] = []
    checked = 0
    for category, collection in manifest.items():
        if not isinstance(collection, dict):
            continue
        for asset_id, asset in collection.items():
            if not isinstance(asset, dict) or asset.get("format") != "image_sequences":
                continue
            sequence_root = ASSET_ROOT / asset["sequenceRoot"]
            frame = asset.get("frame", manifest.get("frame", {}))
            expected = (int(frame.get("width", 64)), int(frame.get("height", 64)))
            for name, clip in asset.get("animations", {}).items():
                for path in clip_paths(sequence_root, clip):
                    checked += 1
                    if not path.exists():
                        failures.append(f"{category}/{asset_id} {name}: missing {path}")
                        continue
                    size = Image.open(path).size
                    if size != expected:
                        failures.append(f"{category}/{asset_id} {name}: {path.name} is {size}, expected {expected}")
    for failure in failures:
        print(f"FAIL {failure}")
    print(f"{'FAIL' if failures else 'PASS'}: {checked} frames checked, {len(failures)} problems")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
