"""Seat anchors of a mount: measure on the master, check against the frames, write seat.json (mount readiness,
user 2026-10-27; docs/pipeline/README.md "Mount readiness").

    python3 tools/blender_pixel/seat_anchor_data.py <id> [--blend <master>] [--clips <clip> ...] [--write <json>]

measure() runs seat_anchors.py inside Blender on the master (or a mock copy) and returns its {"clips", "tilt",
"fit_rms_m"} (see seat_anchors.py for the fields). check() holds them against the posted frames
(build/sprites/<id>/pixel/main/<clip>/<dir token>/, the depth images beside them in pixel/depth/): exactly the
clips character.json "mount" names, every direction and pose of a posted clip, the skin under the seat moving
rigidly enough to carry it (FIT_RMS_M), every seat inside its frame and on the figure (an opaque pixel within
REACH_PX: the seat lies on the body's top), and every posted frame with its depth image. document() is the
<version>/seat.json the game reads: per clip its tilt per pose and, per direction name, [x, y, depth] per
runtime frame, and the further "points" (the trunk scoop) per clip and direction name. The command line measures
and checks the clips that are posted.
"""
from __future__ import annotations

import argparse
import fnmatch
import json
import re
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
from hand_anchor_data import DIR_NAMES, _opaque_near  # noqa: E402

SCHEMA = 1
REACH_PX = 6.0           # a seat lies at most this far from an opaque pixel (it sits on the crest's spikes)
FIT_RMS_M = 0.07         # the skin under the seat may bend this much (master m RMS) round its rigid fit
                         # (the Firnhauer's ice spikes 6.2 cm with the neck seat; about 4 px in the game)
MAIN_LOOK = "main"


def mounted_clips(char: dict) -> list[str]:
    """The clips character.json "mount" names ("clips": fnmatch patterns, "except": review clips that are never
    exported), in the order of its animations."""
    mount = char.get("mount", {})
    patterns, skipped = mount.get("clips", []), set(mount.get("except", []))
    return [clip for clip in char["animations"]
            if clip not in skipped and any(fnmatch.fnmatchcase(clip, p) for p in patterns)]


def _load(character: str) -> tuple[dict, dict]:
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    return char, prof


def measure(character: str, blend: Path | None = None) -> dict:
    """seat_anchors.py on the master: {"clips", "tilt", "fit_rms_m"}."""
    from build import BLENDER
    char, _ = _load(character)
    cmd = [BLENDER, "--background", str(blend or REPO / char["blend"]), "--python", str(TOOLS / "seat_anchors.py"),
           "--", "--character", character]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    line = next((ln for ln in proc.stdout.splitlines() if ln.startswith("SEAT_ANCHORS ")), None)
    if proc.returncode != 0 or line is None:
        raise SystemExit(f"seat_anchors.py failed for {character}:\n{(proc.stdout + proc.stderr)[-3000:]}")
    return json.loads(line.split(" ", 1)[1])


def check(character: str, anchors: dict, pixel: Path, clips: list[str] | None = None) -> list[str]:
    """Faults of measured anchors against the posted frames under `pixel` (build/sprites/<id>/pixel) of the
    listed clips (default: every mounted clip)."""
    from PIL import Image
    import mount_depth   # Pillow: not inside Blender, where seat_anchors.py imports this module
    char, prof = _load(character)
    wanted = mounted_clips(char)
    faults = [] if wanted else ["character.json mount names no clip"]
    faults += [f"{clip}: no seat measured" for clip in wanted if clip not in anchors["clips"]]
    faults += [f"{clip}: measured but not named in character.json mount" for clip in anchors["clips"] if clip not in wanted]
    for clip in clips or wanted:
        if clip not in anchors["clips"]:
            continue
        spec = char["animations"][clip]
        poses = len(spec["sample_frames"])
        if anchors["fit_rms_m"][clip] > FIT_RMS_M:
            faults.append(f"{clip}: the skin under the seat bends {anchors['fit_rms_m'][clip]} m round its rigid "
                          f"fit (at most {FIT_RMS_M}): a smaller radius or another seat")
        if len(anchors["tilt"][clip]) != poses:
            faults.append(f"{clip}: {len(anchors['tilt'][clip])} tilts, {poses} poses")
        directions = anchors["clips"][clip]
        if sorted(directions) != sorted(spec.get("directions") or prof["direction_order"]):
            faults.append(f"{clip}: seats for {sorted(directions)}")
            continue
        for d, seats in directions.items():
            tok = prof["direction_file_tokens"][d]
            files = sorted((pixel / MAIN_LOOK / clip / tok).glob("*.png"))
            if len(files) != poses or len(seats) != poses:
                faults.append(f"{clip} {d}: {len(seats)} seats, {len(files)} posted frames, {poses} poses")
                continue
            for i, (f, (x, y, _depth)) in enumerate(zip(files, seats)):
                img = Image.open(f).convert("RGBA")
                if not (0.0 <= x < img.width and 0.0 <= y < img.height):
                    faults.append(f"{clip} {d} pose {i}: the seat ({x}, {y}) lies outside the frame")
                elif not _opaque_near(img, x, y, REACH_PX):
                    faults.append(f"{clip} {d} pose {i}: the seat ({x}, {y}) lies off the figure")
                if not (pixel / mount_depth.DEPTH_DIR / clip / tok / f.name).exists():
                    faults.append(f"{clip} {d} pose {i}: no depth image")
    for name, point in char.get("mount", {}).get("points", {}).items():
        measured = anchors.get("points", {}).get(name, {})
        for clip in point["clips"]:
            if clip not in measured:
                faults.append(f"{name}: {clip} not measured")
                continue
            spec = char["animations"][clip]
            wanted_dirs = sorted(spec.get("directions") or prof["direction_order"])
            if sorted(measured[clip]) != wanted_dirs:
                faults.append(f"{name} {clip}: points for {sorted(measured[clip])}, wanted {wanted_dirs}")
                continue
            short = [d for d, spots in measured[clip].items() if len(spots) != len(spec["sample_frames"])]
            if short:
                faults.append(f"{name} {clip} {short}: not one point per pose ({len(spec['sample_frames'])})")
                continue
            if clips is not None and clip not in clips:
                continue
            for d, spots in measured[clip].items():
                files = sorted((pixel / MAIN_LOOK / clip / prof["direction_file_tokens"][d]).glob("*.png"))
                if len(files) != len(spots):
                    faults.append(f"{name} {clip} {d}: {len(spots)} points, {len(files)} posted frames")
                    continue
                for i, (f, (x, y, _depth)) in enumerate(zip(files, spots)):
                    img = Image.open(f).convert("RGBA")
                    if not (0.0 <= x < img.width and 0.0 <= y < img.height) or not _opaque_near(img, x, y, REACH_PX):
                        faults.append(f"{name} {clip} {d} pose {i}: ({x}, {y}) lies off the figure")
    return faults


def document(character: str, version: str, anchors: dict) -> dict:
    """seat.json: the seats keyed by the game's direction names, each clip's tilts beside them."""
    char, prof = _load(character)
    setup = char["mount"]
    rest = anchors["tilt"].get(setup["rest_clip"], [[0.0, 0.0]])[0]
    return {"schema_version": SCHEMA, "character": character, "version": version,
            "frame_size": [prof["output_width"], prof["output_height"]], "pivot": prof["frame_anchor"],
            "pixel_size": char["source_model"]["game_pixel_size"],
            "seat": setup["seat"]["note"], "depth_step_px": setup["depth_step_px"],
            "fields": ["x px from the frame's left", "y px from the frame's top",
                       "depth px toward the camera from the pivot's plane"],
            "tilt_fields": ["pitch: degrees the seat's forward axis rises", "roll: degrees its right side rises"],
            "rest_tilt": rest,
            "clips": {clip: {"tilt": anchors["tilt"][clip],
                             **{DIR_NAMES[d]: seats for d, seats in directions.items()}}
                      for clip, directions in anchors["clips"].items()},
            "points": {name: {clip: {DIR_NAMES[d]: spots for d, spots in directions.items()}
                              for clip, directions in clips.items()}
                       for name, clips in anchors.get("points", {}).items()}}


def dumps(doc: dict) -> str:
    """JSON with one line per seat and tilt (indent 1 elsewhere, like hands.json)."""
    text = json.dumps(doc, indent=1)
    text = re.sub(r"\[\s+(-?[0-9.]+),\s+(-?[0-9.]+),\s+(-?[0-9.]+)\s+\]", r"[\1, \2, \3]", text)
    return re.sub(r"\[\s+(-?[0-9.]+),\s+(-?[0-9.]+)\s+\]", r"[\1, \2]", text) + "\n"


def posted(character: str, pixel: Path) -> list[str]:
    """The mounted clips that have posted frames."""
    char, _ = _load(character)
    return [clip for clip in mounted_clips(char) if (pixel / MAIN_LOOK / clip).is_dir()]


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description="Measure a mount's seat anchors and check them against its frames")
    ap.add_argument("character")
    ap.add_argument("--blend", type=Path, default=None, help="a mock master instead of character.json blend")
    ap.add_argument("--clips", nargs="*", default=None, help="clips to check (default: every posted one)")
    ap.add_argument("--write", type=Path, default=None, help="also write the measured anchors to this JSON file")
    a = ap.parse_args()
    measured = measure(a.character, a.blend)
    if a.write:
        a.write.parent.mkdir(parents=True, exist_ok=True)
        a.write.write_text(json.dumps(measured) + "\n")
    pixel_root = REPO / "build" / "sprites" / a.character / "pixel"
    found = check(a.character, measured, pixel_root, a.clips or posted(a.character, pixel_root))
    poses = sum(len(t) for t in measured["tilt"].values())
    print(json.dumps({"clips": len(measured["clips"]), "poses": poses, "faults": found}, indent=1))
    sys.exit(1 if found else 0)
