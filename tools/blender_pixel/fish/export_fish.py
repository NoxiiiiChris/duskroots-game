"""Fish runtime export (stage 1 "living water", F1; user answers 2026-10-24): the approved review exports of
`review_clips.py` (build/fish/export/<kind>/<morph>/) become the game's creature libraries.

    python3 tools/blender_pixel/fish/export_fish.py [<kind>...] [--source DIR] [--version v1] [--out DIR]

Per kind one library, its morphs as forms (the Slime's pattern): the first morph of `morphs.MORPHS[kind]` is
the plain export game/assets/runtime/creatures/fish_<kind>/<version>/, every other one the form folder
<version>_<morph>/ beside it; the plain library's `forms` names them all. Each folder holds the frames
(<clip>/<direction>/frame_NN.png, copied as they are), library.json (schema 2), provenance.json (sha256 of
every frame and of the review library it came from) and its 6s sheets (creature_sheets.pack: sheets.json and
sheets/page_N.png). Nothing is released for the game to read from the sheets: that comes with F2 after the
window comparison (user 2026-10-24).
- The pivot is the body's middle (user 2026-10-24): the review frames stand on the fish's lowest point (the
  profile's anchor); the body's axis lies `anatomy.Model.axis_z` over it, drawn cos(camera elevation) of
  that high on the screen.
- `runtime.swim`: the length, the paces in m/s (the clips' body lengths a second times the length), the
  turns in degrees, which clips loop, a jumper's phases and whether a bottom fish rests.
- A glowing morph (flame, frost, sun, moon, star) names its glow colour; the strength and reach of its real
  light are decided with the depth look (F5).
An export folder that exists is never written over (approved assets stay as they are): a new version is.
`--out DIR` is a trial: the folders go to DIR/fish_<kind>/... (the provenance still names their game paths).
"""
from __future__ import annotations

import argparse
import json
import math
import re
import shutil
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
sys.path.insert(0, str(HERE))
import anatomy  # noqa: E402
import creature_sheets  # noqa: E402
import duskroot  # noqa: E402
import morphs  # noqa: E402
from creature_export import GAME, REPO, git_head, sha256  # noqa: E402

SOURCE = REPO / "build" / "fish" / "export"
RUNTIME = GAME / "assets" / "runtime" / "creatures"
REVIEW_SCHEMA = "fish-review-1"
SCHEMA = 2
# The clips a fish holds in a loop (review_clips.py marks the loops; these are the ones the swim body reads).
LOOPS = ("swim", "sprint", "hover", "rest")
CAMERA_ELEVATION_DEG = 25.0      # the creature profiles' camera (profiles/duskroot_pixel_creature_*.json)
VERSION = re.compile(r"v[0-9]+")  # an export version: v1, v2, ...


def folder(kind: str, version: str, morph: str | None, under: Path = RUNTIME) -> Path:
    """The export folder of a kind's plain morph (morph None) or of one of its forms."""
    return under / f"fish_{kind}" / (version if morph is None else f"{version}_{morph}")


def source_label(path: Path) -> str:
    """Where a review export came from, for the provenance: relative to the repository when it lies in it,
    else absolute (Codex 2026-10-25: never a fixed count of parent folders)."""
    resolved = path.resolve()
    return str(resolved.relative_to(REPO)) if resolved.is_relative_to(REPO) else str(resolved)


def pivot(kind: duskroot.Kind, review: dict) -> list[int]:
    """The body's middle in the frame: the review's anchor (the fish's lowest point) raised by the body's axis
    height as the camera sees it."""
    model = anatomy.build(kind.anatomy)
    lift_px = round(model.axis_z * math.cos(math.radians(CAMERA_ELEVATION_DEG)) / float(review["pixel_size"]))
    return [int(review["pivot"][0]), int(review["pivot"][1]) - lift_px]


def swim_table(kind: duskroot.Kind, review: dict) -> dict:
    length = kind.anatomy.length_m
    table = {"length_m": length,
             "paces_m_s": {clip: round(float(bl) * length, 4) for clip, bl in review["pace_bl_s"].items() if float(bl) > 0.0},
             "turn_deg": dict(review.get("turn_deg", {})),
             "loops": [clip for clip in LOOPS if review["loop"].get(clip)],
             "rests": "rest" in review["timing_ms"]}
    if "jump" in review.get("phases", {}):
        table["jump"] = dict(review["phases"]["jump"])
    return table


def glow_of(morph) -> list[int] | None:
    return list(morph.colours["glow"]) if "glow" in morph.glow else None


def library(kind: duskroot.Kind, morph, review: dict, version: str, plain: bool, forms: dict) -> dict:
    lib = {"schema_version": SCHEMA, "character": f"fish_{kind.name}", "version": version,
           "source": "tools/blender_pixel/fish (self-modelled fish palette, review export of review_clips.py)",
           "label": f"{kind.label} {morph.label}", "element": kind.element, "profile": review["profile"],
           "frame_size": review["frame_size"], "pivot": pivot(kind, review), "directions": review["directions"],
           "pixel_size": review["pixel_size"], "loop": review["loop"], "timing_ms": review["timing_ms"],
           "events": {}, "frame_semantics": {}, "runtime": {"swim": swim_table(kind, review)}}
    if review.get("phases"):
        lib["phases"] = review["phases"]
    glow = glow_of(morph)
    if glow is not None:
        lib["glow"] = glow
    if plain:
        lib["forms"] = forms
    else:
        lib["variant"] = morph.name
    return lib


def forms_table(kind: duskroot.Kind, found: list) -> dict:
    """Every morph of the kind, the first the plain one (the Slime's `forms` shape)."""
    table = {}
    for index, morph in enumerate(found):
        row = {"label": morph.label, "element": kind.element, "plain": index == 0}
        glow = glow_of(morph)
        if glow is not None:
            row["glow"] = glow
        table[morph.name] = row
    return table


def export_morph(kind: duskroot.Kind, morph, source: Path, version: str, plain: bool, forms: dict,
                 under: Path = RUNTIME) -> Path:
    src = source / kind.name / morph.name
    review_path = src / "library.json"
    review = json.loads(review_path.read_text())
    if review.get("schema_version") != REVIEW_SCHEMA or review.get("character") != f"fish_{kind.name}":
        raise SystemExit(f"{review_path}: not a review export of fish_{kind.name}")
    if not VERSION.fullmatch(version):
        raise SystemExit(f"{version!r} is no export version (v1, v2, ...)")
    final = folder(kind.name, version, None if plain else morph.name, under)
    game_dst = folder(kind.name, version, None if plain else morph.name)
    if final.exists():
        raise SystemExit(f"{final} exists: an export is never written over, export a new version")
    # Everything is written into a folder of its own made here (a unique hidden name beside the export) and
    # moved in place at the end; a failed export removes only that folder, never one it did not make
    # (Codex 2026-10-25).
    final.parent.mkdir(parents=True, exist_ok=True)
    dst = Path(tempfile.mkdtemp(prefix=f".{final.name}.", dir=final.parent))
    try:
        _write_export(kind, morph, review, review_path, src, version, plain, forms, dst, game_dst)
        dst.rename(final)
    except BaseException:
        shutil.rmtree(dst, ignore_errors=True)
        raise
    return final


def _write_export(kind: duskroot.Kind, morph, review: dict, review_path: Path, src: Path, version: str, plain: bool,
                  forms: dict, dst: Path, game_dst: Path) -> None:
    files = {}
    for clip, timing in review["timing_ms"].items():
        for direction in review["directions"]:
            for index in range(len(timing)):
                frame = src / clip / direction / f"frame_{index:02d}.png"
                if not frame.is_file():
                    raise SystemExit(f"{frame}: missing")
                target = dst / clip / direction / frame.name
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(frame, target)
                files["res://" + str((game_dst / clip / direction / frame.name).relative_to(GAME))] = sha256(target)
    lib = library(kind, morph, review, version, plain, forms)
    (dst / "library.json").write_text(json.dumps(lib, indent=1) + "\n")
    provenance = {"provider": "duskroot_fish_pipeline", "creature": f"fish_{kind.name}", "version": version,
                  "variant": None if plain else morph.name, "morph": morph.name, "morph_source": morph.source,
                  "review_export": source_label(src),
                  "review_library_sha256": sha256(review_path), "pipeline_commit": git_head(),
                  "build": f"python3 tools/blender_pixel/fish/export_fish.py {kind.name} --version {version}",
                  "files": files}
    (dst / "provenance.json").write_text(json.dumps(provenance, indent=1) + "\n")
    table = creature_sheets.pack(dst, dst)
    print(f"{game_dst.name} of fish_{kind.name}: {len(files)} frames, {table['source']['unique_cells']} cells, "
          f"{len(table['pages'])} page(s)")


def export_kind(name: str, source: Path, version: str, under: Path = RUNTIME) -> list[Path]:
    kind = duskroot.KINDS[name]
    found = morphs.MORPHS[name]()
    forms = forms_table(kind, found)
    return [export_morph(kind, morph, source, version, index == 0, forms, under) for index, morph in enumerate(found)]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("kinds", nargs="*", help="kinds to export (all without)")
    parser.add_argument("--source", type=Path, default=SOURCE, help="the review exports (build/fish/export)")
    parser.add_argument("--version", default="v1")
    parser.add_argument("--out", type=Path, help="a trial: write the folders under this directory instead of the game")
    args = parser.parse_args()
    names = args.kinds or list(duskroot.KINDS)
    unknown = sorted(set(names) - set(duskroot.KINDS))
    if unknown:
        raise SystemExit(f"unknown kinds: {unknown}")
    under = args.out.resolve() if args.out else RUNTIME
    written = [path for name in names for path in export_kind(name, args.source, args.version, under)]
    print(f"{len(written)} export folders written")


if __name__ == "__main__":
    main()
