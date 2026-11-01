"""Export the built spell effects into the game, Documentation/plan/spells.md §5.

    python3 tools/blender_pixel/spells/export.py [library ...] --version v2
    python3 tools/blender_pixel/spells/export.py [library ...] --version v2 --pin-import   # after Godot's import

Reads build/spells/<library>/<variant>/<clip>/pixel (build.py) and writes game/assets/runtime/spells/<library>/
<version>/ in the format of the creature exports' projectiles, which Creature.library_of loads (the bolt's
ProjectileSpec element_bolt names bolt_<element>/v1/ so): <clip>/<direction>/frame_NN.png, library.json (schema 2: frame size, pivot = the
frame anchor, directions, loop and timing per clip, plus the spells' own keys below) and provenance.json (sha256
per frame, the concept sheets, the build line, the commit). PNGs are overwritten in place and stale ones removed
one by one with their .import (creature_export._write_export), so surviving frames keep their UIDs.

Sprite sheets (binding for every animation, user 2026-10-17: the graphics memory is not to be flooded): every
library is then packed by the Slime 6s packer (creature_sheets.pack: sheets.json and sheets/page_N.png beside the
frames, cells cropped to the figure with its margin, identical cells once, pages of at most 2048 px), which
proves every frame equal to its cell. The game reads a library's sheets only once it is released (a row in
game/data/creatures/sheet_release.json, written by creature_sheets.py --under spells --release after its window
A/B; CreatureSheets), through the frame reader of each SpellSprites sprite; the single frames stay beside the
pages as their source. A clip's last poses that are empty in every direction (an effect
already gone) are not exported: the packer takes no empty frame and the clip simply ends there.

library.json additions: "kind" (bolt, impact, spikes, breath, smoke, dust), "element", "pixel_size" (0.0079,
the creature exports' scale), "texel" (2: every texel is 2 x 2 frame pixels), "phases" per clip (a pose list per
phase name, as the elementals' column), "runtime" (what the game plays it by, the composing proposals the user saw
on the review page: the bolt's spark clips and their spacing, its aura clip and the aura's drawing, its launch
clip; an impact's flash height and mark clip; Erdstoß's mark clip; Glutatem's tongue and fire balls and how they
stream out along the cone; where the smoke and the dust bursts are set; a fire's heat colours).
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
REPO = HERE.parents[2]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(TOOLS))
import creature_export as ce  # noqa: E402
import creature_sheets  # noqa: E402
import effects  # noqa: E402
import impacts  # noqa: E402
import thrust  # noqa: E402

GAME = REPO / "game"
BUILD = REPO / "build" / "spells"
GROUP = "spells"
CONCEPTS = ("2026-10-16_codex_spells_A_r1_c2.png", "2026-10-16_codex_spells_B_r1_c1.png")
CONCEPT_DIR = Path.home() / "Downloads" / "Inspo" / "spells"
# the user's references of the feel pass 2 (2026-10-18): Rappenem's pixel flame and spell sheets, a projectile trail
# sheet, painted fire, splash and rock
REFERENCES = ("4b4e5e95992d5d5514909f386e303c6e.jpg", "930cf1b77eded5bfdeda39a5c52a7aa2.jpg",
              "c8fbce3a833b10ce8c3cfa20118564d0.jpg", "719d112fb39ca49ec5261557410b0f33.jpg",
              "8154cdd11c318a85a71e81da179a21ec.jpg")
REFERENCE_DIR = Path.home() / "Downloads"
AURA_ALPHA = 0.5             # the aura is drawn half transparent, just behind the core (user 2026-10-17)
HIT_PHASES = {"flash": [0], "rise": [1, 2], "stand": [3, 4, 5], "crumble": [6, 7]}
# the composing the user approved on the review page (compose.py, 2026-10-18), proposed to the game
SPARK_STEP_M = (0.3, 0.7)    # a loose spark every 0.3 to 0.7 m of the bolt's way (a fixed sequence, a and b in turn)
SPARK_SIDE_M = 0.12          # set up to this far beside the path
BREATH = {"balls_per_beat": 2, "travel_s": 0.7, "start_m": 0.25, "reach_m": 2.6, "spread_deg": 25.0,
          "ease": "start_m + (reach_m - start_m) * (1 - (1 - min(age / travel_s, 1)) ** 1.6)"}
BREAK_BURSTS = 20            # dust bursts round Bruchwelle's 3 m rim


def _runtime(library: str, spec: dict) -> dict:
    heats = effects.fire_heats(spec["element"])
    out: dict = {"fire_heats": heats} if heats else {}
    kind = spec["kind"]
    if kind == "bolt":
        out.update({"spark_clips": [c for c in spec["clips"] if c.startswith("spark_")],
                    "spark_step_m": list(SPARK_STEP_M), "spark_side_m": SPARK_SIDE_M, "aura_clip": "aura",
                    "aura_alpha": AURA_ALPHA, "launch_clip": "launch",
                    "note": "fly: the core with its comet tail (ElementBolt; the pivot is the core's middle); aura: a "
                            "sprite just behind it, drawn half transparent; spark_a/b: loose sparks set down in turn "
                            "every spark_step_m (a fixed sequence within the range) up to spark_side_m beside the "
                            "path, each played once where it was left; launch: once at the hand as the bolt leaves "
                            "it"})
    elif kind == "impact":
        out.update({"hit_height_m": round(impacts.HIT_Z / impacts.G, 3), "mark_clip": "mark",
                    "note": "hit: once at the ground point under the break (its flash at hit_height_m, the bolt's "
                            "height); mark: once on the ground there (its first pose may be held longer)"})
    elif kind == "spikes":
        out.update({"spike_clips": [c for c in spec["clips"] if c.startswith("spike_")], "mark_clip": "cracks",
                    "note": "spike_a/b/c: clusters the game sets over Erdstoss's area (the review: five, the middle "
                            "first, the outer ones a beat later), each on its cracks mark drawn below it; the blow "
                            "lands at the first pose of the rise phase; the stand phase may be held"})
    elif kind == "breath":
        out.update({"tongue_clip": "tongue", "ball_clips": [c for c in spec["clips"] if c.startswith("ball_")],
                    **BREATH,
                    "note": "tongue: loops at the hands (the midpoint of cast_charge_hold's two hands) while the "
                            "breath is held, drawn in the aim's direction; ball_a/b/c: balls_per_beat set at the "
                            "hands every 100 ms beat, the variants in turn, each heading off the aim by a fixed "
                            "sequence within spread_deg and moved out along the ground by `ease` at the hands' "
                            "height, drawn in the direction nearest its own heading, played once; sorted by their "
                            "ground point, the newer on top"})
    elif kind == "smoke":
        out.update({"note": "burst: once at the ground point where the Rissentladung's line strikes, drawn in the "
                            "strike's direction; its last three poses linger (timing_ms)"})
    elif kind == "dust":
        out.update({"burst_clips": list(spec["clips"]), "rim_bursts": BREAK_BURSTS,
                    "note": "burst_a/b: in turn round Bruchwelle's rim where the ground breaks, each drawn in the "
                            "direction pointing out of the circle, started within one beat of the blow"})
    return out


def _semantics(clip: str, count: int, phases: dict) -> list[str]:
    names = [f"pose_{i}" for i in range(count)]
    for phase, poses in phases.items():
        for k, i in enumerate(poses):
            names[i] = phase if len(poses) == 1 else f"{phase}_{k}"
    return names


def _shown(table: dict) -> int:
    """How many poses of a clip show anything in some direction (its trailing empty poses cut off)."""
    count = max(len(paths) for paths in table.values())
    while count > 1 and all(Image.open(paths[count - 1]).getchannel("A").getbbox() is None
                            for paths in table.values()):
        count -= 1
    return count


def export(library: str, version: str, variant: str, build: Path = BUILD) -> dict:
    spec = effects.EFFECTS[library]
    rel_root = f"assets/runtime/{GROUP}/{library}/{version}"
    dst_root = GAME / rel_root
    existing = set(dst_root.rglob("*.png")) if dst_root.exists() else set()
    written: set[Path] = set()
    files = {}
    tokens = {ce.DIR_NAMES[d]: d.lower() for d in ce.GAME_DIRECTION_ORDER}
    w, h = spec["frame"]
    library_json = {"schema_version": 2, "character": library, "version": version,
                    "source": "duskroot_blender_pixel_pipeline", "profile": spec["profile"],
                    "kind": spec["kind"], "element": spec["element"], "frame_size": [w, h],
                    "pivot": list(spec["anchor"]), "pixel_size": 0.0079, "texel": spec["variants"][variant]["texel"],
                    "directions": list(tokens), "loop": {}, "timing_ms": {}, "height_px": {}, "movement_weights": {},
                    "events": {}, "frame_semantics": {}, "pose_style": {}, "phases": {},
                    "runtime": _runtime(library, spec)}
    for clip, clip_spec in spec["clips"].items():
        table = json.loads((build / library / variant / clip / "pixel" / "frames.json").read_text())
        durations = effects.durations(library, clip)
        if any(d % effects.BEAT_MS for d in durations) or len(durations) != clip_spec["poses"]:
            raise SystemExit(f"{library}/{clip}: {clip_spec['poses']} poses need as many durations on the 100 ms beat")
        n = _shown(table)
        durations = durations[:n]
        phases = HIT_PHASES if clip == "hit" else thrust.PHASES if clip.startswith("spike_") else {}
        phases = {name: [i for i in poses if i < n] for name, poses in phases.items()}
        phases = {name: poses for name, poses in phases.items() if poses}
        library_json["loop"][clip] = bool(clip_spec["loop"])
        library_json["timing_ms"][clip] = durations
        library_json["height_px"][clip] = [0] * n
        library_json["movement_weights"][clip] = [1] * n
        library_json["frame_semantics"][clip] = _semantics(clip, n, phases)
        library_json["pose_style"][clip] = "neutral"
        if phases:
            library_json["phases"][clip] = phases
        for direction, tok in tokens.items():
            frames = table[tok]
            if len(frames) != clip_spec["poses"]:
                raise SystemExit(f"{library}/{clip}/{direction}: {len(frames)} frames, {clip_spec['poses']} poses")
            for i, src in enumerate(frames[:n]):
                dst = dst_root / clip / direction / f"frame_{i:02d}.png"
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(src, dst)
                written.add(dst)
                files[f"res://{rel_root}/{clip}/{direction}/frame_{i:02d}.png"] = ce.sha256(dst)
    provenance = {
        "provider": "duskroot_blender_pixel_pipeline",
        "library": library,
        "version": version,
        "kit": "tools/blender_pixel/spells",
        "concepts": {name: ce.sha256(CONCEPT_DIR / name) for name in CONCEPTS if (CONCEPT_DIR / name).exists()},
        # the feel pass 2 references belong to every library but package 3's impacts
        "references": {name: ce.sha256(REFERENCE_DIR / name) for name in REFERENCES
                       if spec["kind"] != "impact" and (REFERENCE_DIR / name).exists()},
        "pipeline_commit": ce.git_head(),
        "build": f"python3 tools/blender_pixel/spells/build.py {library} --variant {variant}; "
                 f"python3 tools/blender_pixel/spells/export.py {library} --version {version}",
        "files": files,
    }
    ce._write_export(dst_root, existing, written, library_json, provenance)
    sheets = creature_sheets.pack(dst_root, dst_root)
    pages = [page["size"] for page in sheets["pages"]]
    return {"root": rel_root, "clips": {c: len(library_json["timing_ms"][c]) for c in spec["clips"]},
            "frames": len(files), "unique_cells": sheets["source"]["unique_cells"], "pages": pages}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("libraries", nargs="*")
    ap.add_argument("--version", required=True)
    ap.add_argument("--variant", default=effects.DEFAULT_VARIANT)
    ap.add_argument("--build-root", type=Path, default=BUILD, help="where build.py wrote the clips (its --out)")
    ap.add_argument("--pin-import", action="store_true",
                    help="after Godot's first import: 3D detection off in the pages' .import files (creature_sheets)")
    a = ap.parse_args()
    for library in a.libraries or list(effects.EFFECTS):
        if a.pin_import:
            root = GAME / "assets" / "runtime" / GROUP / library / a.version
            print(f"{library}: {creature_sheets.pin_import(root)} .import files changed")
            continue
        print(json.dumps(export(library, a.version, a.variant, a.build_root)))
