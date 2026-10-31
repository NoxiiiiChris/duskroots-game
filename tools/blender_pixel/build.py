"""Reproducible sprite build: Blender master -> 8-direction pixel frames -> strips -> sheets -> metadata -> QA.

    python3 tools/blender_pixel/build.py rifthollow idle walk
    python3 tools/blender_pixel/build.py rifthollow static            # static 8-direction foundation
    python3 tools/blender_pixel/build.py rifthollow idle --post-only  # reuse existing raw renders
    python3 tools/blender_pixel/build.py glutkaefer static --style-variant b  # look variant from the raw renders

Python API:  build_character_sprites("rifthollow", ["idle", "walk"])
Output (generated, git-ignored): build/sprites/<character>/
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import contact  # noqa: E402
import pixelpost  # noqa: E402
import preview  # noqa: E402
import qa  # noqa: E402
import sheets  # noqa: E402

BLENDER = os.environ.get("BLENDER", "/Applications/Blender.app/Contents/MacOS/Blender")
# raw folders of one render (blender_render_rig.render_character): frames, FX layer, their data passes,
# the swim clips' frames with the water surface
RAW_LAYERS = ("", "_fx", "_data", "_fx_data", "_above_water", "_glowid")


PROFILE_OVERRIDE: str | None = None  # set by --profile (e.g. duskroot_pixel_256 alternative)
BLEND_OVERRIDE: Path | None = None    # set by --blend (variant masters, e.g. face-offset candidates)
STYLE_VARIANT: str | None = None      # set by --style-variant (character.json "style_variants", post only)


def load(character: str) -> tuple[dict, dict]:
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    name = PROFILE_OVERRIDE or char["profile"]
    prof = json.loads((TOOLS / "profiles" / f"{name}.json").read_text())
    return char, prof


def _clear_generated(path: Path) -> None:
    """Remove stale generated output of one animation (only below build/sprites or an explicit --out)."""
    if path.exists():
        shutil.rmtree(path)


def render_raw(character: str, animation: str, raw_root: Path, fx_ground: str | None = None) -> Path:
    """Raw frames of one animation; fx_ground re-renders only its FX layer in that terrain set
    ("<animation>_ground_<set>")."""
    char, _ = load(character)
    out_name = f"{animation}_ground_{fx_ground}" if fx_ground else animation
    for suffix in RAW_LAYERS:  # frames, FX layer and data passes of an earlier render
        _clear_generated(raw_root / f"{out_name}{suffix}")
    blend = BLEND_OVERRIDE or REPO / char["blend"]
    cmd = [BLENDER, "--background", str(blend), "--python", str(TOOLS / "blender_entry.py"), "--",
           "--character", character, "--animation", animation, "--out", str(raw_root)]
    if PROFILE_OVERRIDE:
        cmd += ["--profile", PROFILE_OVERRIDE]
    if fx_ground:
        cmd += ["--fx-ground", fx_ground]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0 or "DUSKROOT_MANIFEST" not in proc.stdout:
        sys.stderr.write(proc.stdout[-4000:] + proc.stderr[-4000:])
        raise RuntimeError(f"Blender render failed for {character}/{animation}")
    return raw_root / out_name / "manifest.json"


def export_animation(character: str, animation: str, out_root: Path, raw_root: Path | None = None) -> dict:
    char, prof = load(character)
    raw_root = raw_root or out_root / "renders" / "raw"
    manifest = json.loads((raw_root / animation / "manifest.json").read_text())
    order = [d for d in prof["direction_order"] if d in manifest["frames"]]
    raw_paths = [Path(p) for d in order for p in manifest["frames"][d]]
    style = {**char["style"], "bands": char["bands"]}
    if style.get("post", "pixelpost") != "pixelpost":
        raise SystemExit(f"{character}: the {style['post']} look posts through creature_layers.py, not the sheets")
    if STYLE_VARIANT:
        variants = char.get("style_variants", {})
        if STYLE_VARIANT not in variants:
            raise SystemExit(f"unknown style variant {STYLE_VARIANT!r}; available: {sorted(variants)}")
        if variants[STYLE_VARIANT].get("post", "pixelpost") != "pixelpost":
            raise SystemExit(f"style variant {STYLE_VARIANT!r} posts through creature_layers.py, not the sheets")
        style.update(variants[STYLE_VARIANT]["style"])
    logical, final, palette = pixelpost.process_frames(raw_paths, prof, char.get("palette"), style)
    # Swim clips (spec "submerged"): the body under the water surface gets its
    # underwater look from the frames rendered with the surface.
    if "above_water" in manifest:
        look = manifest["spec"].get("submerged")
        if not look:
            raise SystemExit(f"{animation}: a water_level extra needs a \"submerged\" look in character.json")
        above_paths = [Path(p) for d in order for p in manifest["above_water"][d]]
        above, _, _ = pixelpost.process_frames(above_paths, prof, char.get("palette"), style)
        logical = [pixelpost.submerge(f, a, look) for f, a in zip(logical, above)]
        final = [pixelpost.upscale(f, prof["integer_scale"]) for f in logical]
        palette = palette + [c for c in pixelpost.submerged_colours(palette, look) if c not in palette]
    n = len(manifest["frames"][order[0]])
    tok = prof["direction_file_tokens"]
    _clear_generated(out_root / "renders" / "logical" / animation)
    _clear_generated(out_root / "exports" / "frames" / animation)
    per_dir: dict[str, list[Image.Image]] = {}
    for di, d in enumerate(order):
        per_dir[d] = final[di * n:(di + 1) * n]
        for i in range(n):
            name = f"{character}_{animation}_{tok[d]}_{i:03d}.png"
            lp = out_root / "renders" / "logical" / animation / tok[d] / name
            fp = out_root / "exports" / "frames" / animation / tok[d] / name
            lp.parent.mkdir(parents=True, exist_ok=True)
            fp.parent.mkdir(parents=True, exist_ok=True)
            logical[di * n + i].save(lp)
            per_dir[d][i].save(fp)
        sp = out_root / "exports" / "strips" / f"{character}_{animation}_{tok[d]}_strip.png"
        sp.parent.mkdir(parents=True, exist_ok=True)
        sheets.build_strip(per_dir[d]).save(sp)
    sheet_path = out_root / "exports" / "sheets" / f"{character}_{animation}_sheet.png"
    sheet_path.parent.mkdir(parents=True, exist_ok=True)
    sheets.build_sprite_sheet(per_dir, order, prof["sheet_layout"]).save(sheet_path)
    energy = tuple(char["bands"][char["style"]["energy_band"]])
    glow_path = out_root / "exports" / "sheets" / f"{character}_{animation}_glow_sheet.png"
    sheets.build_sprite_sheet({d: [sheets.colour_mask(f, energy) for f in per_dir[d]] for d in order},
                              order, prof["sheet_layout"]).save(glow_path)
    meta = sheets.sheet_metadata(character, animation, manifest["spec"], prof, order, n, palette, sheet_path,
                                 char["blend"])
    meta["glow_sheet"] = glow_path.name
    meta["glow_note"] = "white = energy-line pixels (same layout as sheet) for the Godot glow shader"
    if STYLE_VARIANT:
        meta["style_variant"] = STYLE_VARIANT
    sheets.write_json(out_root / "exports" / "metadata" / f"{character}_{animation}.json", meta)
    ref = Image.open(REPO / char["canonical_reference"]).convert("RGBA")
    contact.contact_sheet([(d, per_dir[d]) for d in order],
                          out_root / "exports" / "contact_sheets" / f"{character}_{animation}_contact.png",
                          reference=ref)
    report = qa.validate_export(out_root / "exports", character, animation)
    sheets.write_json(out_root / "exports" / "metadata" / f"{character}_{animation}_qa.json", report)
    return {"animation": animation, "sheet": str(sheet_path), "qa": report}


def build_character_sprites(character: str, animations: list[str], post_only: bool = False,
                            out_root: Path | None = None) -> list[dict]:
    suffix = "" if not PROFILE_OVERRIDE else "_" + PROFILE_OVERRIDE.removeprefix("duskroot_pixel_")
    base_root = REPO / "build" / "sprites" / f"{character}{suffix}"
    raw_root = None
    if STYLE_VARIANT:  # a look variant re-posts the main build's raw renders into its own folder
        out_root = out_root or base_root.with_name(f"{base_root.name}_{STYLE_VARIANT}")
        raw_root = base_root / "renders" / "raw"
        post_only = True
    out_root = out_root or base_root
    results = []
    for anim in animations:
        if not post_only:
            render_raw(character, anim, out_root / "renders" / "raw")
        results.append(export_animation(character, anim, out_root, raw_root))
    preview.build_preview(character, out_root)
    return results


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("character")
    ap.add_argument("animations", nargs="+")
    ap.add_argument("--post-only", action="store_true")
    ap.add_argument("--out", type=Path)
    ap.add_argument("--profile", help="override character.json profile (alternative proposals)")
    ap.add_argument("--blend", type=Path, help="render from a variant master instead of character.json blend")
    ap.add_argument("--style-variant", help="character.json style_variants entry: re-post the main build's raw "
                                            "renders with that style into build/sprites/<character>_<variant>/")
    a = ap.parse_args()
    global PROFILE_OVERRIDE, BLEND_OVERRIDE, STYLE_VARIANT
    PROFILE_OVERRIDE = a.profile
    BLEND_OVERRIDE = a.blend
    STYLE_VARIANT = a.style_variant
    res = build_character_sprites(a.character, a.animations, a.post_only, a.out)
    print(json.dumps([{k: (v if k != "qa" else {"ok": v["ok"], "errors": v["errors"][:5], **v["stats"]})
                       for k, v in r.items()} for r in res], indent=2))
    sys.exit(0 if all(r["qa"]["ok"] for r in res) else 1)


if __name__ == "__main__":
    main()
