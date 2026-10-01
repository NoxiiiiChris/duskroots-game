"""Export a checked pipeline build into the game: runtime frames, provenance, registry entry.

    python3 tools/blender_pixel/godot_export.py rifthollow --version v1 [--activate]

Reads build/sprites/<character>/exports (QA must pass for every exported
animation), copies frames to game/assets/runtime/characters/<character>/<version>/
animations/<state>/<direction>/frame_NN.png, writes provenance.json with sha256
per file and registers the character in game/assets/registry/assets.json
(--activate also makes it the active player asset). Nothing else is touched.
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
REGISTRY = GAME / "assets" / "registry" / "assets.json"
DIR_NAMES = {"N": "north", "NE": "north-east", "E": "east", "SE": "south-east",
             "S": "south", "SW": "south-west", "W": "west", "NW": "north-west"}
# Turn, transitions, strike combo, idle variants, gestures and sits (user
# request 2026-09-30; styles picked per clip in the clip review page).
CLIPS_2026_09_30 = ["turn", "run_turn", "walk_start", "walk_stop", "run_start", "run_stop", "run_to_walk",
                    "strike_right", "strike_left", "idle_look", "idle_stretch", "idle_yawn", "idle_hand", "idle_shiver", "idle_wipe", "idle_shake",
                    "channel", "hurt", "interact", "wave", "sit_down", "sit", "sit_up", "rest_down", "rest",
                    "sit_edge_down", "sit_edge", "sit_edge_up", "sit_chair_down", "sit_chair", "sit_chair_up"]
# Second batch (user style picks 2026-10-01): gaits, status, death/respawn, swimming.
CLIPS_2026_10_01_BODY = ["wade", "wade_idle", "trudge", "stagger", "knockback", "death", "respawn",
                         "swim", "swim_idle"]
EXPORT_ANIMATIONS = ["idle", "walk", "run", "jump", "sprint_jump", "fall",
                     # A4.5 (user pose approval 2026-09-28, review round 5): four directions each
                     "climb", "climb_exit", "lie_down", "sleep", "get_up", *CLIPS_2026_09_30,
                     *CLIPS_2026_10_01_BODY]
CLIP_APPROVALS = {name: "User pose approval 2026-09-28 (A4.5 review round 5, style neutral)"
                  for name in ("climb", "climb_exit", "lie_down", "sleep", "get_up")}
# Style per clip picked by the user in the clip review pages; the level is
# recorded in character.json.
_SPECS = json.loads((TOOLS / "characters" / "rifthollow" / "character.json").read_text())["animations"]
for _date, _clips in (("2026-09-30", CLIPS_2026_09_30), ("2026-10-01", CLIPS_2026_10_01_BODY)):
    CLIP_APPROVALS.update({name: f"User style pick {_date} (clip review page, style "
                                 f"{_SPECS[name]['pose_style_level'].split()[0].rstrip(',')})" for name in _clips})
# Game world height of one frame (player.gd VISUAL_LOGICAL_HEIGHT) vs the
# pipeline camera's world height of one frame (profile ortho_scale). 3.4 m
# since the size check of 2026-09-29 (was 4.2: the player read as 2.2 m).
GAME_FRAME_METRES = 3.4
GAME_SPEEDS = {"walkSpeed": 1.9, "runSpeed": 3.9, "walkAnimationRate": 1.0}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git_head() -> str:
    return subprocess.run(["git", "rev-parse", "HEAD"], cwd=REPO, capture_output=True, text=True).stdout.strip()


def export(character: str, version: str, activate: bool) -> dict:
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    src = REPO / "build" / "sprites" / character / "exports"
    rel_root = f"assets/runtime/characters/{character}/{version}/animations"
    dst_root = GAME / rel_root
    # PNGs are overwritten in place and stale frames removed individually, so the
    # Godot .import files (and their UIDs) of surviving frames stay stable.
    existing = {p for p in dst_root.rglob("*.png")} if dst_root.exists() else set()
    written: set[Path] = set()
    world_scale = GAME_FRAME_METRES / prof["ortho_scale"]
    clips, animations, phases, files = {}, {}, {}, {}
    frame_size = None
    for anim in EXPORT_ANIMATIONS:
        meta = json.loads((src / "metadata" / f"{character}_{anim}.json").read_text())
        qa = json.loads((src / "metadata" / f"{character}_{anim}_qa.json").read_text())
        if not qa["ok"]:
            raise SystemExit(f"QA failed for {anim}: {qa['errors'][:3]}")
        frame_size = meta["frame_size"]
        n = meta["frames_per_direction"]
        durations = meta.get("frame_durations_ms") or [round(1000 / meta["fps"])] * n
        for d in meta["directions"]:
            dname = DIR_NAMES[d]
            tok = prof["direction_file_tokens"][d]
            paths = []
            for i in range(n):
                s = src / "frames" / anim / tok / f"{character}_{anim}_{tok}_{i:03d}.png"
                t = dst_root / anim / dname / f"frame_{i:02d}.png"
                t.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(s, t)
                written.add(t)
                res = f"res://{rel_root}/{anim}/{dname}/frame_{i:02d}.png"
                paths.append(res)
                files[res] = {"sha256": sha256(t), "source": str(s.relative_to(REPO))}
            name = f"{anim}_{dname}"
            clips[name] = {"fps": meta["fps"], "loop": bool(meta["loop"]), "frames": paths,
                           "frame_durations_ms": durations}
            animations[name] = {"fps": meta["fps"], "loop": bool(meta["loop"]), "frameCount": n,
                                "frame_durations_ms": durations}
        # phases are single-sourced in character.json (they may change without a re-render)
        spec_phases = char["animations"][anim].get("phases")
        if spec_phases:
            phases[anim] = spec_phases
    for stale in sorted(existing - written):
        stale.unlink()
        imp = stale.with_name(stale.name + ".import")
        if imp.exists():
            imp.unlink()
    # ground cycles scale with the stride of each clip's pose style
    def cycle(anim: str) -> float:
        spec = char["animations"][anim]
        return spec["ground_cycle_m"] * float(spec.get("pose_style", {}).get("stride", 1.0)) * world_scale
    walk, run = cycle("walk"), cycle("run")
    # Every other looping gait with a ground cycle (wade, trudge) as <name>CycleMetres.
    gait_cycles = {f"{anim}CycleMetres": round(cycle(anim), 3) for anim in EXPORT_ANIMATIONS
                   if anim not in ("walk", "run") and char["animations"][anim].get("ground_cycle_m")}
    blend = REPO / char["blend"]
    provenance = {
        "provider": "duskroot_blender_pixel_pipeline",
        "character": character,
        "version": version,
        "source_blend": char["blend"],
        "source_blend_sha256": sha256(blend),
        "profile": prof["profile"],
        "pipeline_commit": git_head(),
        "canonical_reference": char["canonical_reference"],
        "canonical_reference_sha256": char["canonical_reference_sha256"],
        "build": "python3 tools/blender_pixel/build.py rifthollow static " + " ".join(EXPORT_ANIMATIONS),
        "clip_approvals": CLIP_APPROVALS,
        "activation_authorization": "Explicit user request 2026-09-24: Rifthollow is the binding player character; everything old is archived",
        "files": files,
    }
    prov_path = GAME / "assets" / "runtime" / "characters" / character / version / "provenance.json"
    prov_path.write_text(json.dumps(provenance, indent=1) + "\n")
    w, h = frame_size
    entry = {
        "id": character, "category": "characters", "domain": "player", "status": "approved",
        "style_profile": "duskroots_rifthollow_v1", "runtime_compatible": True, "format": "image_sequences",
        "frame": {"width": w, "height": h, "anchor": [round(prof["frame_anchor"][0]), round(prof["frame_anchor"][1])]},
        "directions": [DIR_NAMES[d] for d in prof["direction_order"]],
        "locomotion": {**GAME_SPEEDS, "walkCycleMetres": round(walk, 3), "runCycleMetres": round(run, 3), **gait_cycles},
        "clips": clips,
        "animations": animations,
        "clip_phases": phases,
        "sequenceRoot": rel_root,
        "provenance": {"provider": provenance["provider"], "manifest": f"res://assets/runtime/characters/{character}/{version}/provenance.json",
                       "source_blend": char["blend"], "pipeline_commit": provenance["pipeline_commit"]},
        "sheet": clips["idle_south"]["frames"][0],
        "motion_revision": f"{character}_{version}",
    }
    reg = json.loads(REGISTRY.read_text())
    reg["assets"][f"characters:{character}"] = entry
    if activate:
        reg["active_assets"]["player"] = character
    REGISTRY.write_text(json.dumps(reg, indent=2, ensure_ascii=False) + "\n")
    return {"frames": len(files), "clips": len(clips), "walkCycleMetres": entry["locomotion"]["walkCycleMetres"],
            "runCycleMetres": entry["locomotion"]["runCycleMetres"], "frame": entry["frame"], "active": activate}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("character")
    ap.add_argument("--version", default="v1")
    ap.add_argument("--activate", action="store_true")
    a = ap.parse_args()
    print(json.dumps(export(a.character, a.version, a.activate), indent=1))
    sys.exit(0)
