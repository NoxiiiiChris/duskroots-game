"""Export a checked mob/animal build into the game as a library.json package.

    python3 tools/blender_pixel/creature_export.py slime --version v3

Reads build/sprites/<creature>/exports (QA must pass for every exported clip)
and writes game/assets/runtime/creatures/<creature>/<version>/:
  <clip>/<direction>/frame_NN.png   frames (direction names as OctantFacing)
  library.json                      the runtime contract read by the mob scripts
  provenance.json                   sha256 per frame, source blend, pipeline commit
Clips are every character.json animation with a "game" block (rig tests and
static renders are skipped). Gameplay data (height_px, movement_weights, events)
is single-sourced in that "game" block. Optional (additive, schema 2): "ground_cycle_m"
per clip (character.json animation "ground_cycle_m") and "pivot_by_direction" when
character.json "game_pivot_by_direction" is "static" (x = game pivot x, y = the row
below the lowest opaque pixel of the static rest frame per direction, so the feet stand
on the ground in every direction) and "phases" per clip (character.json animation "phases").

Size variants (e.g. the Fadenfuchs juvenile, a uniformly smaller render of the same master):

    python3 tools/blender_pixel/creature_export.py fadenfuchs --version v1 --variant juvenile

reads build/sprites/<creature>_<variant>/exports and writes <version>_<variant>/; height_px
and ground_cycle_m scale by source_model.targets.<variant>.height_px / source_model.target.height_px.
Nothing outside the version folder is touched.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
GAME = REPO / "game"
DIR_NAMES = {"N": "north", "NE": "north-east", "E": "east", "SE": "south-east",
             "S": "south", "SW": "south-west", "W": "west", "NW": "north-west"}
GAME_DIRECTION_ORDER = ["S", "SW", "W", "NW", "N", "NE", "E", "SE"]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git_head() -> str:
    return subprocess.run(["git", "rev-parse", "HEAD"], cwd=REPO, capture_output=True, text=True).stdout.strip()


def export(creature: str, version: str, variant: str | None = None) -> dict:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    src = REPO / "build" / "sprites" / (f"{creature}_{variant}" if variant else creature) / "exports"
    folder = f"{version}_{variant}" if variant else version
    scale = 1.0
    if variant:
        sm = char["source_model"]
        scale = sm["targets"][variant]["height_px"] / sm["target"]["height_px"]
    rel_root = f"assets/runtime/creatures/{creature}/{folder}"
    dst_root = GAME / rel_root
    # PNGs are overwritten in place and stale frames removed individually, so the
    # Godot .import files (and their UIDs) of surviving frames stay stable.
    existing = set(dst_root.rglob("*.png")) if dst_root.exists() else set()
    written: set[Path] = set()
    clips = [a for a, spec in char["animations"].items() if isinstance(spec.get("game"), dict)]
    library = {"schema_version": 2, "character": creature, "version": version,
               "source": "duskroot_blender_pixel_pipeline", "profile": prof["profile"],
               "frame_size": [prof["output_width"], prof["output_height"]],
               "pivot": prof.get("game_pivot", prof["frame_anchor"]),
               "directions": [DIR_NAMES[d] for d in GAME_DIRECTION_ORDER],
               "loop": {}, "timing_ms": {}, "height_px": {}, "movement_weights": {}, "events": {},
               "frame_semantics": {}, "pose_style": {}}
    if variant:
        library["variant"] = variant
        library["variant_scale"] = round(scale, 4)
    if "palette_ramp" in char:
        library["palette_ramp"] = char["palette_ramp"]
    if char.get("game_pivot_by_direction") == "static":
        from PIL import Image
        px = library["pivot"][0]
        library["pivot_by_direction"] = {}
        for d in GAME_DIRECTION_ORDER:
            tok = prof["direction_file_tokens"][d]
            frame = src / "frames" / "static" / tok / f"{creature}_static_{tok}_000.png"
            bbox = Image.open(frame).getchannel("A").getbbox()
            library["pivot_by_direction"][DIR_NAMES[d]] = [px, bbox[3]]
    cycles = {a: round(spec["ground_cycle_m"] * scale, 4) for a, spec in char["animations"].items()
              if isinstance(spec.get("game"), dict) and "ground_cycle_m" in spec}
    if cycles:
        library["ground_cycle_m"] = cycles
    files = {}
    for clip in clips:
        spec = char["animations"][clip]
        meta = json.loads((src / "metadata" / f"{creature}_{clip}.json").read_text())
        qa = json.loads((src / "metadata" / f"{creature}_{clip}_qa.json").read_text())
        if not qa["ok"]:
            raise SystemExit(f"QA failed for {clip}: {qa['errors'][:3]}")
        n = meta["frames_per_direction"]
        durations = spec["frame_durations_ms"]
        game = spec["game"]
        if len(durations) != n or any(len(game[k]) != n for k in ("height_px", "movement_weights")):
            raise SystemExit(f"{clip}: durations/height_px/movement_weights must have {n} entries")
        if any(d % 100 for d in durations):
            raise SystemExit(f"{clip}: durations must sit on the 10 fps grid (multiples of 100 ms)")
        library["loop"][clip] = bool(spec["loop"])
        library["timing_ms"][clip] = durations
        library["height_px"][clip] = [round(h * scale) for h in game["height_px"]]
        library["movement_weights"][clip] = game["movement_weights"]
        if game.get("events"):
            library["events"][clip] = game["events"]
        library["frame_semantics"][clip] = spec.get("frame_semantics")
        library["pose_style"][clip] = spec.get("pose_style_level", "neutral")
        if spec.get("phases"):
            library.setdefault("phases", {})[clip] = spec["phases"]
        for d in GAME_DIRECTION_ORDER:
            tok = prof["direction_file_tokens"][d]
            for i in range(n):
                s = src / "frames" / clip / tok / f"{creature}_{clip}_{tok}_{i:03d}.png"
                t = dst_root / clip / DIR_NAMES[d] / f"frame_{i:02d}.png"
                t.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(s, t)
                written.add(t)
                files[f"res://{rel_root}/{clip}/{DIR_NAMES[d]}/frame_{i:02d}.png"] = sha256(t)
    for stale in sorted(existing - written):
        stale.unlink()
        imp = stale.with_name(stale.name + ".import")
        if imp.exists():
            imp.unlink()
    (dst_root / "library.json").write_text(json.dumps(library, indent=1) + "\n")
    provenance = {
        "provider": "duskroot_blender_pixel_pipeline",
        "creature": creature,
        "version": version,
        "variant": variant,
        "source_blend": char["blend"],
        "source_blend_sha256": sha256(REPO / char["blend"]),
        "source_model": char.get("source_model", {}).get("file"),
        "source_model_sha256": char.get("source_model", {}).get("sha256"),
        "profile": prof["profile"],
        "pipeline_commit": git_head(),
        "canonical_reference": char["canonical_reference"],
        "canonical_reference_sha256": char["canonical_reference_sha256"],
        "build": (f"python3 tools/blender_pixel/build.py {creature} {' '.join(clips)}" if not variant else
                  f"blender --background --factory-startup --python tools/blender_pixel/characters/{creature}/build_master.py"
                  f" -- --save-copy=build/variants/{creature}_{variant}.blend --target={variant}; python3 tools/blender_pixel/build.py"
                  f" {creature} static {' '.join(clips)} --blend build/variants/{creature}_{variant}.blend --out build/sprites/{creature}_{variant}"),
        "files": files,
    }
    (dst_root / "provenance.json").write_text(json.dumps(provenance, indent=1) + "\n")
    return {"root": str(dst_root.relative_to(REPO)), "clips": clips, "frames": len(files)}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("--version", required=True)
    ap.add_argument("--variant", help="size variant rendered to build/sprites/<creature>_<variant>")
    a = ap.parse_args()
    print(json.dumps(export(a.creature, a.version, a.variant), indent=1))
    sys.exit(0)
