"""Hand anchors for the game: measure on the master, check against the frames, write hands.json (spells v1).

    python3 tools/blender_pixel/hand_anchor_data.py rifthollow [--blend <master>] [--exports <dir>]

measure() runs hand_anchors.py inside Blender on the character's master (or a mock copy) and returns
{clip: {direction: [{hand: [x, y, depth, front]}]}} (see hand_anchors.py for the fields). check() holds them
against the exported frames (build/sprites/<character>/exports): exactly the clips character.json names, each
rendered from the action and sample frames the master is measured at (the build's metadata), every pose with
every hand of "points", every anchor inside its frame, and a hand the camera sees (front 1) on the figure: an
opaque pixel within REACH_PX of it (the point is the middle of the round hand, which the outline and a
neighbour's arm may shift by a pixel). The frames carry no hash of the master they came from: render after
the master is built (like every exported frame). document() is the
<version>/hands.json the game reads (registry "hand_anchors"): per clip, direction name and runtime frame
{"left": [x, y, depth, front], "right": [...]}. The command line measures and checks without exporting.
"""
from __future__ import annotations

import argparse
import fnmatch
import json
import math
import re
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
SCHEMA = 1
REACH_PX = 1.5           # a seen hand's anchor lies at most this far from an opaque pixel of its frame
DIR_NAMES = {"N": "north", "NE": "north-east", "E": "east", "SE": "south-east",
             "S": "south", "SW": "south-west", "W": "west", "NW": "north-west"}


def anchored_clips(char: dict) -> list[str]:
    """The clips character.json hand_anchors names (fnmatch patterns), in the order of its animations."""
    patterns = char.get("hand_anchors", {}).get("clips", [])
    return [clip for clip in char["animations"] if any(fnmatch.fnmatchcase(clip, p) for p in patterns)]


def measure(character: str, blend: Path | None = None) -> dict:
    """hand_anchors.py on the master: {clip: {direction: [{hand: [x, y, depth, front]}]}}."""
    from build import BLENDER
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    cmd = [BLENDER, "--background", str(blend or REPO / char["blend"]), "--python", str(TOOLS / "hand_anchors.py"),
           "--", "--character", character]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    line = next((ln for ln in proc.stdout.splitlines() if ln.startswith("HAND_ANCHORS ")), None)
    if proc.returncode != 0 or line is None:
        raise SystemExit(f"hand_anchors.py failed for {character}:\n{(proc.stdout + proc.stderr)[-3000:]}")
    return json.loads(line.split(" ", 1)[1])


def _opaque_near(img, x: float, y: float, reach: float) -> bool:
    alpha = img.getchannel("A")
    w, h = img.size
    for py in range(max(0, math.floor(y - reach)), min(h, math.ceil(y + reach) + 1)):
        for px in range(max(0, math.floor(x - reach)), min(w, math.ceil(x + reach) + 1)):
            # distance from the anchor to the pixel's square
            dx = max(px - x, 0.0, x - (px + 1))
            dy = max(py - y, 0.0, y - (py + 1))
            if dx * dx + dy * dy <= reach * reach and alpha.getpixel((px, py)) == 255:
                return True
    return False


def check(character: str, anchors: dict, exports: Path) -> list[str]:
    """Faults of measured anchors against the exported frames: a clip, direction or pose count that does not
    match the frames, an anchor outside the frame, a seen hand off the figure."""
    from PIL import Image
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    hands = sorted(char["hand_anchors"]["points"])
    wanted = anchored_clips(char)
    faults = [] if wanted else ["character.json hand_anchors names no clip"]
    faults += [f"{clip}: no anchors measured" for clip in wanted if clip not in anchors]
    faults += [f"{clip}: anchored but not named in character.json hand_anchors" for clip in anchors if clip not in wanted]
    for clip, directions in anchors.items():
        if clip not in wanted:
            continue
        meta = json.loads((exports / "metadata" / f"{character}_{clip}.json").read_text())
        spec = char["animations"][clip]
        if meta["action"] != spec["action"] or meta["sample_frames"] != spec["sample_frames"]:
            faults.append(f"{clip}: the frames were rendered from {meta['action']} {meta['sample_frames']}, the "
                          f"master is measured at {spec['action']} {spec['sample_frames']}: render it anew")
            continue
        if sorted(directions) != sorted(meta["directions"]):
            faults.append(f"{clip}: anchors for {sorted(directions)}, frames for {sorted(meta['directions'])}")
            continue
        for d, poses in directions.items():
            if len(poses) != meta["frames_per_direction"]:
                faults.append(f"{clip} {d}: {len(poses)} anchored poses, {meta['frames_per_direction']} frames")
                continue
            tok = prof["direction_file_tokens"][d]
            for i, pose in enumerate(poses):
                if sorted(pose) != hands or any(len(v) != 4 or v[3] not in (0, 1) for v in pose.values()):
                    faults.append(f"{clip} {d} pose {i}: hands {sorted(pose)} with {list(pose.values())}, "
                                  f"wanted {hands} as [x, y, depth, front]")
                    continue
                img = Image.open(exports / "frames" / clip / tok / f"{character}_{clip}_{tok}_{i:03d}.png").convert("RGBA")
                for hand, (x, y, _depth, front) in pose.items():
                    if not (0.0 <= x < img.width and 0.0 <= y < img.height):
                        faults.append(f"{clip} {d} pose {i}: the {hand} hand ({x}, {y}) lies outside the frame")
                    elif front and not _opaque_near(img, x, y, REACH_PX):
                        faults.append(f"{clip} {d} pose {i}: the {hand} hand ({x}, {y}) is seen but lies off the figure")
    return faults


def document(character: str, version: str, anchors: dict) -> dict:
    """hands.json: the anchors keyed by the game's direction names."""
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    return {"schema_version": SCHEMA, "character": character, "version": version,
            "frame_size": [prof["output_width"], prof["output_height"]], "pivot": prof["frame_anchor"],
            "pixel_size": char["game_frame_metres"] / prof["output_height"],
            "point": "the hand bone's tail: the middle of the round hand",
            "fields": ["x px from the frame's left", "y px from the frame's top", "depth px toward the camera from "
                       "the pivot's plane", "front: 1 seen by the camera, 0 covered by the body"],
            "hands": list(char["hand_anchors"]["points"]),
            "clips": {clip: {DIR_NAMES[d]: poses for d, poses in directions.items()} for clip, directions in anchors.items()}}


def dumps(doc: dict) -> str:
    """JSON with one line per hand and pose (indent 1 elsewhere, like motion.json)."""
    text = json.dumps(doc, indent=1)
    return re.sub(r"\[\s+(-?[0-9.]+),\s+(-?[0-9.]+),\s+(-?[0-9.]+),\s+([01])\s+\]", r"[\1, \2, \3, \4]", text) + "\n"


if __name__ == "__main__":
    sys.path.insert(0, str(TOOLS))
    ap = argparse.ArgumentParser(description="Measure a character's hand anchors and check them against its frames")
    ap.add_argument("character")
    ap.add_argument("--blend", type=Path, default=None, help="a mock master instead of character.json blend")
    ap.add_argument("--exports", type=Path, default=None, help="frames to check (default build/sprites/<id>/exports)")
    ap.add_argument("--write", type=Path, default=None, help="also write the measured anchors to this JSON file")
    a = ap.parse_args()
    measured = measure(a.character, a.blend)
    if a.write:
        a.write.write_text(json.dumps(measured) + "\n")
    found = check(a.character, measured, a.exports or REPO / "build" / "sprites" / a.character / "exports")
    poses = sum(len(p) for d in measured.values() for p in d.values())
    print(json.dumps({"clips": len(measured), "poses": poses, "faults": found}, indent=1))
    sys.exit(1 if found else 0)
