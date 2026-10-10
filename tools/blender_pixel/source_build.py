"""Build a self-modelled creature from its source model up to the model gate.

    python3 tools/blender_pixel/source_build.py <creature> [--no-source] [--gate] [--clay-ortho 3.2] [--clay-centre 0.5]

Steps (docs/pipeline/README.md "Self-modelled creatures"):
1. `characters/<id>/source_model.py` in Blender: the GLB (skipped with --no-source).
2. The GLB's sha256 into character.json `source_model.sha256` (the creature kit checks it).
3. `ramp_palette.py <id> --write`: the closure check of the ramps and the palette.
4. `characters/<id>/build_master.py -- --save`: the master scene (rig and actions when character.json has them).
With --gate also the model gate: `build.py <id> static`, the clay turnaround (`clay_poses.py`, framed by
--clay-ortho and --clay-centre in master metres) and `model_gate.py <id>`.

A source build is deterministic: an unchanged source_model.py gives the same sha256.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
BLENDER = "/Applications/Blender.app/Contents/MacOS/Blender"
CLAY_ANGLES = "0,45,90,135,180,225,270,315"
CLAY_SIZE = "256"
# Lines of a step's output worth showing.
KEEP = ("SOURCE_MODEL", "CREATURE_BUILD", "palette:", "Error", "Traceback", "File \"", "snaps", "model_gate")


def run(args: list[str]) -> None:
    done = subprocess.run(args, capture_output=True, text=True, cwd=REPO)
    shown = [line[:400] for line in (done.stdout + done.stderr).splitlines() if any(key in line for key in KEEP)]
    print("$", " ".join(args[-3:]), "->", done.returncode)
    if shown:
        print("\n".join(shown[-12:]))
    if done.returncode:
        raise SystemExit(done.returncode)


def stamp(char_path: Path) -> str:
    """The source GLB's sha256 into character.json (the one value replaced in the file's own text)."""
    text = char_path.read_text()
    source = json.loads(text)["source_model"]
    sha = hashlib.sha256((REPO / source["file"]).read_bytes()).hexdigest()
    old = f'"sha256": "{source["sha256"]}"'
    if text.count(old) != 1:
        raise SystemExit(f"{char_path}: source_model.sha256 not found exactly once")
    char_path.write_text(text.replace(old, f'"sha256": "{sha}"', 1))
    return sha


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("--no-source", action="store_true", help="keep the GLB as it is")
    ap.add_argument("--gate", action="store_true", help="also render the model gate")
    ap.add_argument("--clay-ortho", default="3.2", help="the clay camera's ortho scale (master m)")
    ap.add_argument("--clay-centre", default="0.5", help="the height the clay camera looks at (master m)")
    a = ap.parse_args()
    char_dir = TOOLS / "characters" / a.creature
    char_path = char_dir / "character.json"
    blender = [BLENDER, "--background", "--factory-startup", "--python"]
    if not a.no_source:
        run([*blender, str(char_dir / "source_model.py")])
    print("sha256", stamp(char_path))
    run([sys.executable, str(TOOLS / "ramp_palette.py"), a.creature, "--write"])
    run([*blender, str(char_dir / "build_master.py"), "--", "--save"])
    if a.gate:
        char = json.loads(char_path.read_text())
        run([sys.executable, str(TOOLS / "build.py"), a.creature, "static"])
        run([BLENDER, "--background", str(REPO / char["blend"]), "--python", str(TOOLS / "clay_poses.py"), "--",
             "--character", a.creature, "--animation", "static", "--out", f"build/sprites/{a.creature}/clay_static.png",
             "--angles", CLAY_ANGLES, "--size", CLAY_SIZE, "--ortho", a.clay_ortho, "--centre-z", a.clay_centre])
        run([sys.executable, str(TOOLS / "model_gate.py"), a.creature])


if __name__ == "__main__":
    main()
