"""Export a checked pipeline build into the game: runtime frames, motion data, provenance, registry entry.

    python3 tools/blender_pixel/godot_export.py rifthollow --version v2 [--activate]

Reads build/sprites/<character>/exports (QA must pass for every exported
animation), copies frames to game/assets/runtime/characters/<character>/<version>/
animations/<state>/<direction>/frame_NN.png, writes provenance.json with sha256
per file and registers the character in game/assets/registry/assets.json
(--activate also makes it the active player asset). The planned locomotion
(characters/<character>/gaits.py, clips with "travel") brings its motion data
as <version>/motion.json (registry "motion"): each foot and the body's way per
pose and the gait table the game walks by, see _motion. The clips character.json
"hand_anchors" names bring each hand's pixel per direction and frame as
<version>/hands.json (registry "hand_anchors", hand_anchor_data.py; checked
against the exported frames). Nothing else is touched.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path

import creature_export
import gait_specs
import hand_anchor_data

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
GAME = REPO / "game"
REGISTRY = GAME / "assets" / "registry" / "assets.json"
DIR_NAMES = {"N": "north", "NE": "north-east", "E": "east", "SE": "south-east",
             "S": "south", "SW": "south-west", "W": "west", "NW": "north-west"}
# Turn, transitions, strike combo, idle variants, gestures and sits (user
# request 2026-09-30; styles picked per clip in the clip review page).
CLIPS_2026_09_30 = ["run_turn", "run_stop", "strike_right", "strike_left", "idle_look", "idle_stretch", "idle_yawn", "idle_hand", "idle_shiver", "idle_wipe", "idle_shake",
                    "channel", "hurt", "interact", "wave", "sit_down", "sit", "sit_up", "rest_down", "rest",
                    "sit_edge_down", "sit_edge", "sit_edge_up", "sit_chair_down", "sit_chair", "sit_chair_up"]
# Second batch (user style picks 2026-10-01): gaits, status, death/respawn, swimming.
CLIPS_2026_10_01_BODY = ["wade_idle", "stagger", "knockback", "death", "respawn", "swim", "swim_idle"]
# Stepping through a rift (A4.8 caves; user pose approval 2026-10-10): drawn in, thrown out.
CLIPS_2026_10_10_RIFT = ["rift_pull", "rift_throw"]
# Spells v1 cast clips (user decisions 2026-10-16); the hold walk is planned (gaits.py "cast_hold_walk").
CLIPS_2026_10_16_CAST = ["cast_flick_right", "cast_flick_left", "cast_charge_in", "cast_charge_hold",
                         "cast_charge_release", "cast_slam"]
# Movement package II (user approval 2026-10-24, review 2): the ledge pull-ups in the four wall diagonals and
# both glide variants' pose sets (one goes once the user picks the effect).
CLIPS_2026_10_24_CLIMB = ["pullup_low", "pullup_high", "glide_threads_in", "glide_threads", "glide_wings_in", "glide_wings"]
# Movement package III (user pose approval 2026-10-29, test sheet r1): the rift wings' flight, eight directions.
CLIPS_2026_10_29_FLY = ["fly_beat", "fly_hold", "fly_dive", "fly_land"]
# The keyed clips (approved pose by pose); the planned locomotion comes from gaits.py (PLANNED).
KEYED_ANIMATIONS = ["idle", "jump", "sprint_jump", "fall",
                    # A4.5 (user pose approval 2026-09-28, review round 5): four directions each
                    "climb", "climb_exit", "lie_down", "sleep", "get_up", *CLIPS_2026_09_30,
                    *CLIPS_2026_10_01_BODY, *CLIPS_2026_10_10_RIFT, *CLIPS_2026_10_16_CAST, *CLIPS_2026_10_24_CLIMB,
                    *CLIPS_2026_10_29_FLY]
GAITS = gait_specs.load_gaits("rifthollow")
PLANNED = list(GAITS.CLIPS)
# The physics' paces the registry hands to player.gd: the ones the gaits are planned for.
GAME_SPEEDS = {"walkSpeed": GAITS.WALK_SPEED, "runSpeed": GAITS.RUN_SPEED}
EXPORT_ANIMATIONS = [*KEYED_ANIMATIONS, *PLANNED]
PLANNED_APPROVAL = ("User picks and approval 2026-10-03/04 (planned locomotion, gaits.py: walk, run and trudge with 6 "
                    "poses, the figure moves on with the body, a hop for wide turns, turns out of every pose, "
                    "gait-change clips)")
MOTION_SCHEMA = 1
# A planted foot of the exported motion data may drift this far with the body's travel applied (game m:
# the data is rounded to 0.1 mm of the master).
PLANTED_DRIFT_M = 0.0005
CLIP_APPROVALS = {name: "User pose approval 2026-09-28 (A4.5 review round 5, style neutral)"
                  for name in ("climb", "climb_exit", "lie_down", "sleep", "get_up")}
# Style per clip picked by the user in the clip review pages; the level is
# recorded in character.json.
_SPECS = json.loads((TOOLS / "characters" / "rifthollow" / "character.json").read_text())["animations"]
for _date, _clips in (("2026-09-30", CLIPS_2026_09_30), ("2026-10-01", CLIPS_2026_10_01_BODY)):
    CLIP_APPROVALS.update({name: f"User style pick {_date} (clip review page, style "
                                 f"{_SPECS[name]['pose_style_level'].split()[0].rstrip(',')})" for name in _clips})
CLIP_APPROVALS.update({name: "User pose approval 2026-10-10 (genie drawn into its lamp, eight directions, style neutral)"
                       for name in CLIPS_2026_10_10_RIFT})
CLIP_APPROVALS.update({name: PLANNED_APPROVAL for name in PLANNED})
CLIP_APPROVALS.update({name: "User pose approval 2026-10-16 (spells v1 cast clips, review round 1, eight directions, "
                             "style deutlich)" for name in CLIPS_2026_10_16_CAST})
CLIP_APPROVALS.update({name: "User pose approval 2026-10-24 (movement package II, review 2: pull-ups in the four wall "
                             "diagonals, both glide pose sets, style neutral)" for name in CLIPS_2026_10_24_CLIMB})
CLIP_APPROVALS.update({name: "User approval 2026-10-29 (after the play test: the pull-up at the 100 ms beat, in-betweens "
                             "mixed from the approved poses, reviewed on a mock render and in the game; runtime v8)"
                       for name in ["pullup_low", "pullup_high"]})
CLIP_APPROVALS.update({name: "User pose approval 2026-10-29 (movement package III, flight poses test sheet r1: beat, hold, "
                             "dive, landing, style neutral; added to runtime v8, nothing approved changed)"
                       for name in CLIPS_2026_10_29_FLY})
# The hold walk's planned clips (its loop, start, stops and turns, the changes with the walk, the held step turns).
HOLD_WALK_CLIPS = [name for name, clip in GAITS.CLIPS.items() if "cast_hold_walk" in (clip.gait, clip.into) or clip.held]
CLIP_APPROVALS.update({name: "User approval 2026-10-16 (spells v1 hold walk: planned at 1.0 m/s, the hold pose's arms, "
                             "changes with the walk only, review round 2)" for name in HOLD_WALK_CLIPS})


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git_head() -> str:
    return subprocess.run(["git", "rev-parse", "HEAD"], cwd=REPO, capture_output=True, text=True).stdout.strip()


def _motion(character: str, version: str, char: dict, prof: dict) -> dict:
    """The planned locomotion's motion data in game metres, as GaitMotion reads it (the mobs' library.json
    fields): "feet_m" (each foot per pose: to its left, forward, up, from the frame's anchor on the ground),
    "travel_m" / "travel_side_m" (the body's way from each pose to the next), "lead_m" (its way from the
    pose a one-shot comes out of to the clip's first pose), "beat_m" (a start: the way the body covers while
    each pose is shown), "timing_ms", "loop", "frame_semantics" and
    "runtime" (the gait table of gaits.py plus the character.json "runtime" presentation values and the
    feet of the stance, runtime rest_clip's first pose). Measured on the master (creature_motion.py); refuses data in which a planted foot
    drifts."""
    scale = GAITS.GAME_PER_MASTER
    measured = creature_export._motion(character, char)
    motion = {"schema_version": MOTION_SCHEMA, "character": character, "version": version,
              "frame_size": [prof["output_width"], prof["output_height"]], "pivot": prof["frame_anchor"],
              "ground_anchor": prof["frame_anchor"], "pixel_size": char["game_frame_metres"] / prof["output_height"],
              "camera_elevation_deg": prof["camera_elevation_deg"],
              "directions": [DIR_NAMES[d] for d in prof["direction_order"]],
              "runtime": dict(char["runtime"]), "timing_ms": {}, "loop": {}, "frame_semantics": {},
              "feet_m": {}, "travel_m": {}, "lead_m": {}, "beat_m": {}}
    planted = motion["runtime"]["foot_planted_m"]
    for clip in PLANNED:
        spec = char["animations"][clip]
        count = len(spec["frame_durations_ms"])
        motion["timing_ms"][clip] = spec["frame_durations_ms"]
        motion["loop"][clip] = bool(spec["loop"])
        motion["frame_semantics"][clip] = spec["frame_semantics"]
        creature_export._motion_data(motion, clip, spec, measured, count, scale)
        if not spec.get("travel"):
            continue
        motion["lead_m"][clip] = [round(v * scale, 4) for v in GAITS.lead(clip)]
        if GAITS.beats(clip) is not None:
            motion["beat_m"][clip] = [round(v * scale, 4) for v in GAITS.beats(clip)]
        drift = _planted_drift(motion, clip, planted)
        if drift > PLANTED_DRIFT_M:
            raise SystemExit(f"{clip}: a planted foot drifts {drift * 1000:.2f} mm in the exported motion data")
    motion["runtime"]["rest_feet_m"] = [[round(v * scale, 4) for v in foot[0]] for foot in measured[motion["runtime"]["rest_clip"]]["feet"].values()]
    return motion


def _planted_drift(motion: dict, clip: str, planted: float) -> float:
    """The farthest a foot standing in two poses in a row moves on the ground with the body's travel applied."""
    forward = motion["travel_m"][clip]
    side = motion.get("travel_side_m", {}).get(clip, [0.0] * len(forward))
    worst = 0.0
    for pose in range(len(forward) - 1):
        for a, b in zip(motion["feet_m"][clip][pose], motion["feet_m"][clip][pose + 1]):
            if abs(a[2]) <= planted and abs(b[2]) <= planted:
                # feet: [left, forward, up] from the body; the body moved [forward, right] meanwhile
                worst = max(worst, ((b[0] - side[pose] - a[0]) ** 2 + (b[1] + forward[pose] - a[1]) ** 2) ** 0.5)
    return worst


def export(character: str, version: str, activate: bool) -> dict:
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    src = REPO / "build" / "sprites" / character / "exports"
    rel_root = f"assets/runtime/characters/{character}/{version}/animations"
    dst_root = GAME / rel_root
    # Everything that can refuse runs before a file of the version is touched: render QA, the motion data's
    # planted-foot drift (measured on the master) and the hand anchors against the built frames.
    for anim in EXPORT_ANIMATIONS:
        qa = json.loads((src / "metadata" / f"{character}_{anim}_qa.json").read_text())
        if not qa["ok"]:
            raise SystemExit(f"QA failed for {anim}: {qa['errors'][:3]}")
    motion = _motion(character, version, char, prof)
    anchors = hand_anchor_data.measure(character)
    faults = hand_anchor_data.check(character, anchors, src)
    if faults:
        raise SystemExit("hand anchors do not fit the frames:\n" + "\n".join(faults[:20]))
    # PNGs are overwritten in place and stale frames removed individually, so the
    # Godot .import files (and their UIDs) of surviving frames stay stable.
    existing = {p for p in dst_root.rglob("*.png")} if dst_root.exists() else set()
    written: set[Path] = set()
    clips, animations, phases, files = {}, {}, {}, {}
    frame_size = None
    for anim in EXPORT_ANIMATIONS:
        meta = json.loads((src / "metadata" / f"{character}_{anim}.json").read_text())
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
    motion_path = GAME / "assets" / "runtime" / "characters" / character / version / "motion.json"
    motion_path.write_text(json.dumps(motion, indent=1) + "\n")
    hands_path = GAME / "assets" / "runtime" / "characters" / character / version / "hands.json"
    hands_path.write_text(hand_anchor_data.dumps(hand_anchor_data.document(character, version, anchors)))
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
        "build": "python3 tools/blender_pixel/gait_specs.py rifthollow; python3 tools/blender_pixel/build.py rifthollow "
                 "static " + " ".join(EXPORT_ANIMATIONS),
        "motion_sha256": sha256(motion_path),
        "hands_sha256": sha256(hands_path),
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
        "locomotion": GAME_SPEEDS,
        "motion": f"res://assets/runtime/characters/{character}/{version}/motion.json",
        "clips": clips,
        "animations": animations,
        "clip_phases": phases,
        "hand_anchors": f"res://assets/runtime/characters/{character}/{version}/hands.json",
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
    return {"frames": len(files), "clips": len(clips), "planned": len(PLANNED), "frame": entry["frame"],
            "active": activate}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("character")
    ap.add_argument("--version", default="v1")
    ap.add_argument("--activate", action="store_true")
    a = ap.parse_args()
    print(json.dumps(export(a.character, a.version, a.activate), indent=1))
    sys.exit(0)
