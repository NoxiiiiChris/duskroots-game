"""Write a character's locomotion clips from its gaits.py into its character.json.

    python3 tools/blender_pixel/gait_specs.py moosling [--check]

characters/<id>/gaits.py plans every clip in which the figure moves (creature_gait.py: planted feet by
construction) and is the source of their lengths, semantics and of the gait table the game walks by. This
writes its specs() into character.json "animations" (clips with "travel": true are owned by gaits.py: stale
ones are removed, an effect declaration on a planned clip is kept; other clips are left alone) and its runtime() into "runtime". It refuses to write while
gaits.check() reports a fault (a planted foot that slides, clips that do not meet, a stop off the rest
spots). --check only reports.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import sys
from pathlib import Path

FX_KEYS = ("fx", "fx_ground", "ground_mask")   # a clip's effect declaration (creature_fx.py)

TOOLS = Path(__file__).resolve().parent
JSON_STYLES = [(indent, ascii_) for indent in (1, 2) for ascii_ in (True, False)]


def load_gaits(character: str):
    path = TOOLS / "characters" / character / "gaits.py"
    spec = importlib.util.spec_from_file_location(f"{character}_gaits", path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module          # dataclasses resolve their module by name
    spec.loader.exec_module(module)
    return module


def dump(char: dict, like: str) -> str:
    """character.json text in the style the file already has (indent, ASCII escapes)."""
    for indent, ascii_ in JSON_STYLES:
        if json.dumps(json.loads(like), indent=indent, ensure_ascii=ascii_) + "\n" == like:
            return json.dumps(char, indent=indent, ensure_ascii=ascii_) + "\n"
    raise SystemExit("character.json is not in a known JSON style; rewrite it with json.dumps(indent=1) first")


def write(character: str, check_only: bool = False) -> dict:
    gaits = load_gaits(character)
    faults = gaits.check()
    if faults:
        raise SystemExit("gaits.check() found faults, nothing written:\n" + "\n".join(faults))
    path = TOOLS / "characters" / character / "character.json"
    text = path.read_text()
    char = json.loads(text)
    specs = gaits.specs()
    for name, spec in specs.items():   # a planned clip's effects (character.json "fx", the Firnhauer's charge hits)
        spec.update({k: v for k, v in char["animations"].get(name, {}).items() if k in FX_KEYS})
    kept = {name: spec for name, spec in char["animations"].items() if name not in specs and not spec.get("travel")}
    stale = sorted(set(char["animations"]) - set(kept) - set(specs))
    char["animations"] = {**kept, **specs}
    char["runtime"] = {**char.get("runtime", {}), **gaits.runtime()}
    if not check_only:
        path.write_text(dump(char, text))
    return {"clips": len(specs), "poses": sum(len(s["frame_durations_ms"]) for s in specs.values()),
            "removed": stale, "written": not check_only}


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description="Write a character's planned locomotion clips into its character.json")
    ap.add_argument("character", help="folder name under tools/blender_pixel/characters/")
    ap.add_argument("--check", action="store_true", help="run gaits.check() and report, write nothing")
    a = ap.parse_args()
    print(json.dumps(write(a.character, a.check), indent=1))
