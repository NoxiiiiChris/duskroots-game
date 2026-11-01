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
on the ground in every direction) and "phases" per clip (character.json animation "phases"). A creature
whose clips carry "travel": true (planned locomotion, creature_gait.py) also gets its motion data: "feet_m"
(each foot per pose), "travel_m" / "travel_side_m" (the body's way per pose), "pixel_size",
"ground_anchor" (the frame pixel of the figure's ground centre, which the feet are measured from),
"camera_elevation_deg" and the character.json "runtime" block (the gait table), see _motion_data; its
rig_setup.markers (spots the game needs per pose: a thread's end, a jaw's tip) come as "markers_m".

Size variants (e.g. the Fadenfuchs juvenile, a uniformly smaller render of the same master):

    python3 tools/blender_pixel/creature_export.py fadenfuchs --version v1 --variant juvenile

reads build/sprites/<creature>_<variant>/exports and writes <version>_<variant>/; height_px
and ground_cycle_m scale by source_model.targets.<variant>.height_px / source_model.target.height_px.
Nothing outside the version folder is touched.

Forms (the Slime's looks by its element: another body, material or attachment on the same rig and clips, at
the same size; character.json "forms"):

    python3 tools/blender_pixel/creature_export.py slime --version v4 --variant sprout

reads build/sprites/<creature>_<form>/exports and writes <version>_<form>/ unscaled.

Layered builds (the Ancients: body look + FX layer per ground set from creature_layers.py):

    python3 tools/blender_pixel/creature_export.py sylvaroth --version v2 --layers

writes game/assets/runtime/ancients/<creature>/<version>/ as strips of cropped frames (schema 3, see
export_layers); the frames are exported exactly as posted (the reviewed pixel frames).

A figure with render layers of its own (character.json "layers": the elementals' free hands) exports the
same way; its folder is runtime/<character.json "runtime_group">/ and each layer comes as strips of its
own with the data the game leads a layer by (see _layer_data).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path

import creature_gait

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


def _source_provenance(char: dict, prof: dict) -> dict:
    """The provenance fields every export shares: source blend and model with hashes, profile, commit."""
    return {"source_blend": char["blend"], "source_blend_sha256": sha256(REPO / char["blend"]),
            "source_model": char.get("source_model", {}).get("file"),
            "source_model_sha256": char.get("source_model", {}).get("sha256"),
            "profile": prof["profile"], "pipeline_commit": git_head()}


def _write_export(dst_root: Path, existing: set[Path], written: set[Path], library: dict, provenance: dict) -> None:
    """Removes stale PNGs one by one (with their .import, so surviving frames keep their UIDs) and writes
    library.json and provenance.json. Sheets packed from the frames before (creature_sheets.py) no longer
    hold: their pages go with the stale PNGs and their table with them; pack them again."""
    for stale in sorted(existing - written):
        stale.unlink()
        imp = stale.with_name(stale.name + ".import")
        if imp.exists():
            imp.unlink()
    table = dst_root / "sheets.json"
    if table.exists():
        table.unlink()
        print(f"{dst_root.relative_to(REPO)}: its sheets were removed with this export; run creature_sheets.py again")
    (dst_root / "library.json").write_text(json.dumps(library, indent=1) + "\n")
    (dst_root / "provenance.json").write_text(json.dumps(provenance, indent=1) + "\n")


def _motion(creature: str, char: dict) -> dict:
    """creature_motion.py on the creature's master: {clip: {"feet": {control: [[left, forward, up]]}, "travel"}}."""
    from build import BLENDER
    cmd = [BLENDER, "--background", str(REPO / char["blend"]), "--python", str(TOOLS / "creature_motion.py"), "--",
           "--character", creature]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    line = next((ln for ln in proc.stdout.splitlines() if ln.startswith("CREATURE_MOTION ")), None)
    if proc.returncode != 0 or line is None:
        raise SystemExit(f"creature_motion.py failed for {creature}:\n{(proc.stdout + proc.stderr)[-3000:]}")
    return json.loads(line.split(" ", 1)[1])


def _motion_data(library: dict, clip: str, spec: dict, motion: dict, count: int, scale: float) -> None:
    """A clip's motion in game metres (creature_motion.py measures master metres): each foot per pose
    [left, forward, up] ("feet_m") and, for clips with "travel", the body's way at each pose change that
    keeps the planted foot in place: forward ("travel_m") and, where a clip curves, to its right
    ("travel_side_m"). A clip a marker names (rig_setup.markers) carries that spot per pose [left, forward,
    above the ground] ("markers_m": {marker: {clip: [...]}})."""
    library["feet_m"][clip] = [[[round(v * scale, 4) for v in foot[i]] for foot in motion[clip]["feet"].values()]
                               for i in range(count)]
    for name, spots in motion[clip].get("markers", {}).items():
        library.setdefault("markers_m", {}).setdefault(name, {})[clip] = [[round(v * scale, 4) for v in spot]
                                                                         for spot in spots[:count]]
    if not spec.get("travel"):
        return
    steps = [step if isinstance(step, list) else [step, 0.0] for step in motion[clip]["travel"]]
    library["travel_m"][clip] = [round(forward * scale, 4) for forward, _ in steps]
    if any(side for _, side in steps):
        library.setdefault("travel_side_m", {})[clip] = [round(side * scale, 4) for _, side in steps]


def _scaled_runtime(runtime: dict, scale: float) -> dict:
    """The runtime block of a size variant: the same clips rendered `scale` times the size walk that share of
    the way per pose, so the gaits' paces and the feet's radius shrink with it."""
    if scale == 1.0:
        return runtime
    out = json.loads(json.dumps(runtime))
    for gait in out.get("gaits", {}).values():
        gait["speed_mps"] = round(gait["speed_mps"] * scale, 4)
    if "foot_radius_m" in out:
        out["foot_radius_m"] = round(out["foot_radius_m"] * scale, 4)
    return out


def _forms(char: dict) -> dict:
    """The table of a creature's forms for the game (library.json "forms" of its plain export): per form its
    element, whether it wears the plain frames, its body's width against the plain body's (from its render
    width) and what the game dresses it with (character.json forms.<id>.game: glow, halo, light)."""
    plain_width = char["source_model"]["target_width_px"]
    table = {}
    for form_id, form in char["forms"].items():
        if not isinstance(form, dict):
            continue
        row = {"element": form["element"], **form.get("game", {})}
        if form.get("plain"):
            row["plain"] = True
        if "target_width_px" in form:
            row["radius"] = round(form["target_width_px"] / plain_width, 4)
        table[form_id] = row
    return table


def export(creature: str, version: str, variant: str | None = None) -> dict:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    src = REPO / "build" / "sprites" / (f"{creature}_{variant}" if variant else creature) / "exports"
    folder = f"{version}_{variant}" if variant else version
    scale = 1.0
    is_form = bool(variant) and variant in char.get("forms", {})
    if variant and not is_form:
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
    if "forms" in char and not variant:
        library["forms"] = _forms(char)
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
    # planned locomotion: the feet and the body's travel per pose, and the gait table the game walks by
    motion = _motion(creature, char) if any(char["animations"][a].get("travel") for a in clips) else None
    if motion is not None:
        library.update({"pixel_size": char["source_model"]["game_pixel_size"], "ground_anchor": prof["frame_anchor"],
                        "camera_elevation_deg": prof["camera_elevation_deg"],
                        "runtime": _scaled_runtime(char.get("runtime", {}), scale), "feet_m": {}, "travel_m": {}})
    elif char.get("rig_setup", {}).get("markers"):
        raise SystemExit(f"{creature}: rig_setup.markers are measured with the motion data, which needs a clip "
                         "with \"travel\"; a figure without one cannot export markers yet")
    elif "runtime" in char:
        # a flier that never walks (the Glimmfalter): no feet to measure, but its flight table and pixel size
        library.update({"pixel_size": char["source_model"]["game_pixel_size"], "ground_anchor": prof["frame_anchor"],
                        "camera_elevation_deg": prof["camera_elevation_deg"],
                        "runtime": _scaled_runtime(char["runtime"], scale)})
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
        if motion is not None:
            _motion_data(library, clip, spec, motion, n, creature_gait.game_per_master(char, prof) * scale)
        for d in GAME_DIRECTION_ORDER:
            tok = prof["direction_file_tokens"][d]
            for i in range(n):
                s = src / "frames" / clip / tok / f"{creature}_{clip}_{tok}_{i:03d}.png"
                t = dst_root / clip / DIR_NAMES[d] / f"frame_{i:02d}.png"
                t.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(s, t)
                written.add(t)
                files[f"res://{rel_root}/{clip}/{DIR_NAMES[d]}/frame_{i:02d}.png"] = sha256(t)
    provenance = {
        "provider": "duskroot_blender_pixel_pipeline",
        "creature": creature,
        "version": version,
        "variant": variant,
        **_source_provenance(char, prof),
        "canonical_reference": char["canonical_reference"],
        "canonical_reference_sha256": char["canonical_reference_sha256"],
        "build": (f"python3 tools/blender_pixel/build.py {creature} {' '.join(clips)}" if not variant else
                  f"blender --background --factory-startup --python tools/blender_pixel/characters/{creature}/build_master.py"
                  f" -- --form={variant} --save-copy=build/variants/{creature}_{variant}.blend; python3 tools/blender_pixel/build.py"
                  f" {creature} static {' '.join(clips)} --blend build/variants/{creature}_{variant}.blend --out build/sprites/{creature}_{variant}"
                  if is_form else
                  f"blender --background --factory-startup --python tools/blender_pixel/characters/{creature}/build_master.py"
                  f" -- --save-copy=build/variants/{creature}_{variant}.blend --target={variant}; python3 tools/blender_pixel/build.py"
                  f" {creature} static {' '.join(clips)} --blend build/variants/{creature}_{variant}.blend --out build/sprites/{creature}_{variant}"),
        "files": files,
    }
    _write_export(dst_root, existing, written, library, provenance)
    return {"root": str(dst_root.relative_to(REPO)), "clips": clips, "frames": len(files)}


# ---------------------------------------------------------------- layered builds (Ancients)
LAYERED_GROUP = "ancients"   # runtime folder of the layered (creature_layers) exports (character.json "runtime_group" names another)
LAYER_FOLDER = "layers"      # a figure's own render layers: layers/<layer>/<clip>/<direction>.png
# what a clip's spec tells the game about a figure with layers: library key -> character.json animation key
LAYER_CLIP_DATA = {"hands_m": "hands_m", "free_hand": "free_hand", "phases": "phases", "clip_phase": "phase",
                   "turn_deg": "turn_deg", "only_layer": "only_layer"}
LAYERED_SCHEMA = 3
# Transparent texels kept round every cropped frame: the glow halo (radius up to 2 texels) draws there.
CROP_MARGIN = 3
# Transparent texels between two frames of a strip, so the halo never samples the neighbouring frame.
STRIP_GAP = 3
PALETTE_SIZE = 256   # colours a palette PNG holds
FX_OWN = "own"   # the FX strips of a clip without ground-torn parts
GAME_CLIP_DATA = {"events": "events", "rider": "rider"}   # library key -> a clip's character.json "game" entry


def _crop_box(img, size: tuple[int, int]) -> tuple[tuple, tuple] | None:
    """The frame's opaque bounding box grown by CROP_MARGIN (clamped to the canvas); None when it is empty."""
    box = img.getchannel("A").getbbox()
    if box is None:
        return None
    return (max(0, box[0] - CROP_MARGIN), max(0, box[1] - CROP_MARGIN),
            min(size[0], box[2] + CROP_MARGIN), min(size[1], box[3] + CROP_MARGIN)), box


def _depth_rgba(path: Path):
    """A depth image (mount_depth.py: L, EMPTY where the frame is transparent) as RGBA of the same values."""
    from PIL import Image
    import mount_depth
    grey = Image.open(path).convert("L")
    return Image.merge("RGBA", (grey, grey, grey, grey.point(lambda v: 255 if v != mount_depth.EMPTY else 0)))


def _pack_strip(paths: list[Path], size: tuple[int, int], out: Path, load=None) -> tuple[list, list[int | None]]:
    """The frames of one layer in one direction as a strip of cropped frames (left to right, top aligned).
    Returns the per-frame entries [strip_x, crop_x, crop_y, w, h] (None for an empty frame) and the top row
    of each frame's opaque pixels (None when empty). `load` reads a frame as RGBA where it is no plain picture."""
    from PIL import Image
    entries, tops, crops, x = [], [], [], 0
    for path in paths:
        img = load(path) if load else Image.open(path).convert("RGBA")
        if img.size != size:
            raise SystemExit(f"{path}: {img.size}, expected {size}")
        alphas = set(img.getchannel("A").getdata())
        if not alphas <= {0, 255}:
            raise SystemExit(f"{path}: alpha must be 0 or 255 (found {sorted(alphas)[:6]})")
        found = _crop_box(img, size)
        if found is None:
            entries.append(None)
            tops.append(None)
            continue
        box, tight = found
        w, h = box[2] - box[0], box[3] - box[1]
        crops.append((img.crop(box), x))
        entries.append([x, box[0], box[1], w, h])
        tops.append(tight[1])
        x += w + STRIP_GAP
    if crops:
        strip = Image.new("RGBA", (x - STRIP_GAP, max(c.height for c, _ in crops)))
        for crop, at in crops:
            strip.paste(crop, (at, 0))
        out.parent.mkdir(parents=True, exist_ok=True)
        _indexed(strip).save(out, optimize=True)
    return entries, tops


def _indexed(strip):
    """The strip as a palette PNG with the same pixels (a quarter of the bytes for a big figure); a strip
    with more colours than a palette holds stays RGBA."""
    from PIL import Image
    pixels = memoryview(strip.tobytes()).cast("I")
    colours = sorted(set(pixels))
    if len(colours) > PALETTE_SIZE:
        return strip
    index = {colour: i for i, colour in enumerate(colours)}
    out = Image.frombytes("P", strip.size, bytes(map(index.__getitem__, pixels)))
    out.putpalette(b"".join(colour.to_bytes(4, sys.byteorder) for colour in colours), "RGBA")
    if out.convert("RGBA").tobytes() != strip.tobytes():
        raise SystemExit("an indexed strip differs from its frames")
    return out


def _frame_paths(folder: Path, count: int, what: str) -> list[Path]:
    paths = sorted(folder.glob("*.png"))
    if len(paths) != count:
        raise SystemExit(f"{what}: {len(paths)} frames in {folder}, expected {count} (frame_durations_ms)")
    return paths


def _digest(paths: list[Path]) -> str:
    """sha256 over the sha256 of every source frame (in order): the frames the strip was packed from."""
    return hashlib.sha256("".join(sha256(p) for p in paths).encode()).hexdigest()


def _layer_data(library: dict, clip: str, spec: dict) -> None:
    """What the game leads a figure's own layers by, per clip: each hand's spot per pose in real metres
    [to its left, forward, up] ("hands_m"), the hand a clip hands over to the game or takes back
    ("free_hand"), the clip's phases (pose ranges), which stance it shows ("clip_phase"), a turn clip's
    angle ("turn_deg"), a clip that shows one layer alone ("only_layer") and the clips that show an
    effect alone ("only_fx")."""
    for key, source in LAYER_CLIP_DATA.items():
        if source in spec:
            library.setdefault(key, {})[clip] = spec[source]
    if spec.get("only_fx"):
        library.setdefault("only_fx", []).append(clip)


def export_layers(creature: str, version: str, strips_to: Path | None = None) -> dict:
    """Export a layered build (creature_layers.post_character: body look "main" + FX layer per ground set,
    build/sprites/<creature>/pixel/) to game/assets/runtime/ancients/<creature>/<version>/ (schema 3):
      <clip>/<direction>.png                 body strip (cropped frames side by side)
      fx/<clip>/<ground|own>/<direction>.png FX strip on the FX canvas (per ground set when it has ground parts)
      library.json                           timing, semantics, crop entries, cues, blows, feet and travel per pose, glow
      provenance.json                        sha256 per strip and of its source frames, source blend, commit
      layers/<layer>/<clip>/<direction>.png  a render layer of its own (character.json "layers"), framed as the body
      glow_id/<clip>/<direction>.png         a body lit from inside: its crystal numbers (creature_cplus.glow_id_image)
      depth/<clip>/<direction>.png           a mount: its depth images (mount_depth.py), the values in RGB
    strips_to: write them to <strips_to>/<creature>/<version>/ instead, a source for coded_sheets.py outside the game.
    Every clip but the rig gate (and a clip marked "game": false) is exported; frame counts must match
    frame_durations_ms (10 fps grid). A clip marked "only_layer" or "only_fx" has no body strips."""
    import mount_depth
    from creature_layers import GLOW_ID_DIR, MAIN_LOOK
    from seat_anchor_data import mounted_clips
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    pixel = REPO / "build" / "sprites" / creature / "pixel"
    own_layers = list(char.get("layers", {}))
    # a floating figure plans no strides: nothing to measure on its master
    measured = not own_layers or any(spec.get("travel") for spec in char["animations"].values())
    motion = _motion(creature, char) if measured else None
    game_per_master = creature_gait.game_per_master(char, prof)
    rel_root = f"assets/runtime/{char.get('runtime_group', LAYERED_GROUP)}/{creature}/{version}"
    dst_root = strips_to / creature / version if strips_to else GAME / rel_root
    existing = set(dst_root.rglob("*.png")) if dst_root.exists() else set()
    written: set[Path] = set()
    size = (prof["output_width"], prof["output_height"])
    fx_scale = int(char.get("fx_canvas_scale", 1))
    fx_size = (size[0] * fx_scale, size[1] * fx_scale)
    fx_offset = [(fx_size[0] - size[0]) // 2, (fx_size[1] - size[1]) // 2]
    grounds = char.get("fx_ground", {}).get("preview_sets", [])
    default_ground = char.get("fx_ground", {}).get("default")
    pivot = prof.get("game_pivot", prof["frame_anchor"])
    tokens = {DIR_NAMES[d]: prof["direction_file_tokens"][d] for d in GAME_DIRECTION_ORDER}
    clips = [a for a, spec in char["animations"].items() if a != "rig_stress" and spec.get("game") is not False]
    library = {"schema_version": LAYERED_SCHEMA, "layout": "layered_strips", "character": creature,
               "version": version, "source": "duskroot_blender_pixel_pipeline", "profile": prof["profile"],
               "frame_size": list(size), "pivot": pivot, "ground_anchor": prof["frame_anchor"], "pixel_size": char["source_model"]["game_pixel_size"],
               "directions": list(tokens), "glow_colour": char["bands"][char["style"]["energy_band"]],
               "crop_margin": CROP_MARGIN, "runtime": char.get("runtime", {}), "loop": {}, "timing_ms": {},
               "frame_semantics": {},
               "camera_elevation_deg": prof["camera_elevation_deg"], "travel_m": {}, "feet_m": {},
               "cues": {}, "abilities": {}, "body": {}, "visible_px": {},
               "fx": {"canvas_size": list(fx_size), "offset": fx_offset, "default_ground": default_ground,
                      "grounds": grounds, "clips": {}}}
    files, sources = {}, {}
    # data per body frame: the crystal numbers of a body lit from inside, a mount's depth images
    channels = {}
    if char.get("cplus", {}).get("inner_glow"):
        channels["glow_id"] = (GLOW_ID_DIR, None, set(clips))
    if char.get("mount"):
        channels["depth"] = (mount_depth.DEPTH_DIR, _depth_rgba, set(mounted_clips(char)))

    def strip(paths: list[Path], rel: str, canvas: tuple[int, int], load=None) -> tuple[list, list[int | None]]:
        entries, tops = _pack_strip(paths, canvas, dst_root / rel, load)
        if any(entries):
            written.add(dst_root / rel)
            files[f"res://{rel_root}/{rel}"] = sha256(dst_root / rel)
        sources[rel] = _digest(paths)
        return entries, tops

    unknown_clips = sorted({k for k, v in char.get("abilities", {}).items() if isinstance(v, list)} - set(clips))
    if unknown_clips:
        raise SystemExit(f"abilities name unknown clips {unknown_clips}")
    for clip in clips:
        spec = char["animations"][clip]
        durations = spec["frame_durations_ms"]
        n = len(durations)
        if any(d % 100 for d in durations):
            raise SystemExit(f"{clip}: durations must sit on the 10 fps grid (multiples of 100 ms)")
        semantics = spec.get("frame_semantics") or []
        library["loop"][clip] = bool(spec["loop"])
        library["timing_ms"][clip] = durations
        library["frame_semantics"][clip] = semantics
        if motion is not None:
            _motion_data(library, clip, spec, motion, n, game_per_master)
        if own_layers or spec.get("only_fx"):
            _layer_data(library, clip, spec)
        for key, source in GAME_CLIP_DATA.items():
            if (spec.get("game") or {}).get(source):
                library.setdefault(key, {})[clip] = spec["game"][source]
        if spec.get("cues"):
            unknown = [s for s in spec["cues"] if s not in semantics]
            if unknown:
                raise SystemExit(f"{clip}: cues name unknown frame semantics {unknown}")
            library["cues"][clip] = {str(semantics.index(s)): ids for s, ids in spec["cues"].items()}
        # the clip's blows per pose (character.json "abilities": what the clip does to the world)
        for blow in char.get("abilities", {}).get(clip, []):
            if blow["pose"] not in semantics:
                raise SystemExit(f"{clip}: abilities name the unknown frame semantic {blow['pose']}")
            if not isinstance(blow.get("reach_m"), (int, float)) or blow["reach_m"] <= 0:
                raise SystemExit(f"{clip}: the blow at {blow['pose']} needs a positive reach_m")
            if "arc_deg" in blow and not 0 < blow["arc_deg"] <= 360:
                raise SystemExit(f"{clip}: the blow at {blow['pose']} has an arc_deg outside 0..360")
            dent = blow.get("dent")
            if dent is not None and not (isinstance(dent, dict) and dent.get("radius_m", 0) > 0
                                         and isinstance(dent.get("steps"), int) and dent["steps"] >= 1):
                raise SystemExit(f"{clip}: the dent at {blow['pose']} needs a positive radius_m and whole steps")
            library["abilities"].setdefault(clip, {}).setdefault(str(semantics.index(blow["pose"])), []).append(
                {k: v for k, v in blow.items() if k != "pose"})
        alone = spec.get("only_layer") or spec.get("only_fx")
        body, visible = {}, {}
        for direction, tok in ({} if alone else tokens).items():
            paths = _frame_paths(pixel / MAIN_LOOK / clip / tok, n, f"{clip}/{direction}")
            body[direction], tops = strip(paths, f"{clip}/{direction}.png", size)
            visible[direction] = [pivot[1] - t if t is not None else 0 for t in tops]
        if not alone:
            library["body"][clip] = body
            library["visible_px"][clip] = visible
            for channel, (folder, load, wanted) in channels.items():
                if clip in wanted:
                    library.setdefault(channel, {})[clip] = {
                        direction: strip(_frame_paths(pixel / folder / clip / tok, n, f"{channel} {clip}/{direction}"),
                                         f"{channel}/{clip}/{direction}.png", size, load)[0]
                        for direction, tok in tokens.items()}
        for layer in ([] if spec.get("only_fx") else [spec["only_layer"]] if spec.get("only_layer") else own_layers):
            cells = {}
            for direction, tok in tokens.items():
                paths = _frame_paths(pixel / MAIN_LOOK / f"{clip}_{layer}" / tok, n, f"{clip} {layer}/{direction}")
                cells[direction], _ = strip(paths, f"{LAYER_FOLDER}/{layer}/{clip}/{direction}.png", size)
            library.setdefault("layers", {"names": own_layers, "frames": {}})["frames"].setdefault(clip, {})[layer] = cells
        if not spec.get("fx"):
            continue
        sets = {g: f"{clip}_ground_{g}" if g != default_ground else clip for g in grounds} \
            if spec.get("fx_ground") else {FX_OWN: clip}
        layers = {}
        for key, layer in sets.items():
            layers[key] = {}
            for direction, tok in tokens.items():
                paths = _frame_paths(pixel / "fx" / layer / tok, n, f"fx {layer}/{direction}")
                layers[key][direction], _ = strip(paths, f"fx/{clip}/{key}/{direction}.png", fx_size)
        library["fx"]["clips"][clip] = {"ground": bool(spec.get("fx_ground")), "frames": layers}
    provenance = {
        "provider": "duskroot_blender_pixel_pipeline",
        "creature": creature,
        "version": version,
        "layout": "layered_strips",
        **_source_provenance(char, prof),
        "build": f"{char.get('build_command', f'python3 tools/blender_pixel/ancients_preview.py --render --only {creature}')}; "
                 f"python3 tools/blender_pixel/creature_export.py {creature} --version {version} --layers",
        "files": files,
        "source_frames_sha256": sources,
    }
    _write_export(dst_root, existing, written, library, provenance)
    root = dst_root.relative_to(REPO) if dst_root.is_relative_to(REPO) else dst_root
    return {"root": str(root), "clips": clips, "strips": len(files)}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("--version", required=True)
    ap.add_argument("--variant", help="size variant rendered to build/sprites/<creature>_<variant>")
    ap.add_argument("--layers", action="store_true",
                    help="a layered build (body look + FX layer, creature_layers.py) -> runtime/ancients/")
    ap.add_argument("--strips-to", type=Path, default=None,
                    help="a layered build's strips go here, a source for coded_sheets.py outside the game")
    a = ap.parse_args()
    result = export_layers(a.creature, a.version, a.strips_to) if a.layers else export(a.creature, a.version, a.variant)
    print(json.dumps(result, indent=1))
    sys.exit(0)
