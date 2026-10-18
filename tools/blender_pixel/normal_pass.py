"""Normal pass of a Blender-pipeline figure (the look probe, visual-finish.md §16.11, "Figures' light").

    python3 tools/blender_pixel/normal_pass.py rifthollow idle [walk ...] [--post-only]

Renders each clip once more, its colour frames and their normal pass (blender_entry.py --normals), into
build/sprites/<character>_normals/ (git-ignored), posts the colour frames exactly as build.py does, and reduces
every raw normal render to the colour frame's texels: the mean normal of the opaque raw pixels of the texel's
supersample block (the nearest opaque ones where the block has none), z turned toward the viewer (the sprite
convention of world_prop_wind.gdshader), RGB = n * 0.5 + 0.5, alpha = the colour frame's alpha. It writes
nothing below game/ and swaps no active art (art-and-creatures.md, integration gates).

Gates written to exports/normals/qa.json (fail closed):
  * the active runtime frames come from the asset registry (game/assets/registry/assets.json clips); every
    colour frame is byte-identical to its active frame and to the sha256 its provenance.json records, so the
    normals belong to exactly the texels the game draws and the palettes are untouched (the compare.py check);
  * the normal manifest holds every direction and frame of the colour manifest;
  * every opaque colour texel has a unit normal taken from the render (none filled in), no rendered normal lies
    outside the colour frame's alpha, and every normal frame's alpha is its colour frame's alpha.
Figures rendered in layers, with a data pass or with FX are refused: the one emission override would not keep
their coverage; a material that cuts its own coverage (shader transparency, holdouts) shows as rendered normals
outside the colour alpha or as missing ones, and fails the QA.
Review evidence for the user: exports/normals/review_<clip>.png (per direction: the colour frame, the normal
map, side light from the left and from the right; nearest neighbour x4) and the normal frames at original size.
Output frames: exports/normals/<clip>/<direction>/frame_NN_n.png (the runtime's naming).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import subprocess
import sys
from pathlib import Path

from PIL import Image

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import build  # noqa: E402
from godot_export import DIR_NAMES  # noqa: E402

BLENDER = os.environ.get("BLENDER", "/Applications/Blender.app/Contents/MacOS/Blender")
NORMAL_SUFFIX = "_normal"  # blender_render_rig.NORMAL_SUFFIX
# Raw pixels round an empty block searched for the nearest opaque normals.
SEARCH = 2
# Review sheet: magnification, the side light's colour and its share over the frame.
REVIEW_SCALE = 4
REVIEW_LIGHT = (255, 196, 128)
REVIEW_SHARE = 0.75
# How far a written normal's length may stray from 1 (8-bit rounding stays well inside).
UNIT_TOLERANCE = 0.02


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def render(character: str, clip: str, raw_root: Path) -> Path:
    char, _ = build.load(character)
    for suffix in (*build.RAW_LAYERS, NORMAL_SUFFIX):
        build._clear_generated(raw_root / f"{clip}{suffix}")
    cmd = [BLENDER, "--background", str(REPO / char["blend"]), "--python", str(TOOLS / "blender_entry.py"), "--",
           "--character", character, "--animation", clip, "--out", str(raw_root), "--normals"]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0 or "DUSKROOT_MANIFEST" not in proc.stdout:
        sys.stderr.write(proc.stdout[-4000:] + proc.stderr[-4000:])
        raise RuntimeError(f"Blender normal pass failed for {character}/{clip}")
    return raw_root / clip / "manifest.json"


def decode(px: tuple) -> tuple[float, float, float]:
    """A raw normal pixel back to the sprite convention (x right, y up, z toward the viewer)."""
    return (px[0] / 127.5 - 1.0, px[1] / 127.5 - 1.0, -(px[2] / 127.5 - 1.0))


def reduce(raw: Image.Image, colour: Image.Image, factor: int, threshold: int) -> tuple[Image.Image, list, int]:
    """The normal frame of the logical `colour` frame from its raw normal render; returns it, the opaque texels
    with no rendered normal near (filled with a camera-facing normal, a QA failure) and the blocks the
    normal render covers at least half though the colour frame leaves them transparent."""
    raw = raw.convert("RGBA")
    src = raw.load()
    rw, rh = raw.size
    col = colour.convert("RGBA").load()
    w, h = colour.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dst = out.load()
    missing = []
    outside = 0
    for y in range(h):
        for x in range(w):
            alpha = col[x, y][3]
            if alpha == 0:
                # The colour post keeps a texel whose block is at least half opaque (pixelpost.pixelize):
                # a block the colour frame left out though it was, is coverage the normals do not share.
                opaque = sum(1 for yy in range(y * factor, min(y * factor + factor, rh))
                             for xx in range(x * factor, min(x * factor + factor, rw)) if src[xx, yy][3] >= threshold)
                if opaque * 2 >= factor * factor:
                    outside += 1
                continue
            found = []
            for reach in range(SEARCH + 1):
                x0, y0 = max(x * factor - reach, 0), max(y * factor - reach, 0)
                x1, y1 = min(x * factor + factor + reach, rw), min(y * factor + factor + reach, rh)
                found = [decode(src[xx, yy]) for yy in range(y0, y1) for xx in range(x0, x1) if src[xx, yy][3] >= threshold]
                if found:
                    break
            if found:
                n = [sum(v[i] for v in found) for i in range(3)]
            else:
                n = [0.0, 0.0, 1.0]
                missing.append((x, y))
            length = math.sqrt(sum(c * c for c in n)) or 1.0
            dst[x, y] = tuple(int(round((c / length * 0.5 + 0.5) * 255)) for c in n) + (alpha,)
    return out, missing, outside


def lit(colour: Image.Image, normal: Image.Image, light: tuple[float, float, float]) -> Image.Image:
    """The frame with a warm side light from `light` added by its normals (review only)."""
    c = colour.convert("RGBA").load()
    n = normal.load()
    w, h = colour.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    o = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = c[x, y]
            if a == 0:
                continue
            v = decode((n[x, y][0], n[x, y][1], 255 - n[x, y][2]))
            k = max(0.0, sum(v[i] * light[i] for i in range(3))) ** 2 * REVIEW_SHARE
            o[x, y] = tuple(min(255, int(ch + k * lc)) for ch, lc in zip((r, g, b), REVIEW_LIGHT)) + (a,)
    return out


def review(rows: list[tuple[str, list[Image.Image]]], path: Path) -> None:
    w, h = rows[0][1][0].size
    s = REVIEW_SCALE
    sheet = Image.new("RGBA", (w * s * len(rows[0][1]), h * s * len(rows)), (40, 44, 52, 255))
    for r, (_, images) in enumerate(rows):
        for c, image in enumerate(images):
            sheet.alpha_composite(image.resize((w * s, h * s), Image.NEAREST), (c * w * s, r * h * s))
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)


def active_frames(character: str) -> tuple[dict, dict]:
    """The registry's active clips of `character` ({"idle_south": [res paths]}) and its provenance file map."""
    registry = json.loads((REPO / "game" / "assets" / "registry" / "assets.json").read_text())
    entry = registry["assets"][f"characters:{character}"]
    clips = {name: clip["frames"] for name, clip in entry["clips"].items()}
    version_root = Path(entry["motion"].removeprefix("res://")).parent
    provenance = json.loads((REPO / "game" / version_root / "provenance.json").read_text())
    return clips, provenance.get("files", {})


def refuse_unsupported(char: dict) -> None:
    if char.get("layers") or char.get("data_pass"):
        raise SystemExit(f"{char['character']}: layered or data-pass figures need their own normal handling")


def normal_pass(character: str, clips: list[str], post_only: bool = False) -> dict:
    char, prof = build.load(character)
    refuse_unsupported(char)
    out_root = REPO / "build" / "sprites" / f"{character}_normals"
    raw_root = out_root / "renders" / "raw"
    active, recorded = active_frames(character)
    tok = prof["direction_file_tokens"]
    factor = int(prof.get("supersample", 1))
    scale = int(prof.get("integer_scale", 1))
    report: dict = {"character": character, "clips": {}, "ok": True}
    for clip in clips:
        if char["animations"].get(clip, {}).get("fx"):
            raise SystemExit(f"{clip}: clips with FX need their own normal handling")
        if not post_only:
            render(character, clip, raw_root)
        manifest = json.loads((raw_root / clip / "manifest.json").read_text())
        if "normals" not in manifest:
            raise SystemExit(f"{clip}: the raw render has no normal pass (render without --post-only)")
        build.export_animation(character, clip, out_root, raw_root)
        entry = {"frames": 0, "identical": 0, "differs": [], "missing_texels": 0, "outside_texels": 0,
                 "alpha_mismatch": [], "not_unit": [], "incomplete": []}
        for d, frames in manifest["frames"].items():
            normals = manifest["normals"].get(d, [])
            if len(normals) != len(frames):
                entry["incomplete"].append(f"{d}: {len(normals)} normal frames for {len(frames)} colour frames")
            if len(active.get(f"{clip}_{DIR_NAMES[d]}", [])) != len(frames):
                entry["incomplete"].append(f"{d}: the registry's clip has another frame count")
        clip_dir = out_root / "exports" / "normals" / clip
        build._clear_generated(clip_dir)
        rows = []
        for d in [d for d in prof["direction_order"] if d in manifest["frames"]]:
            row = []
            frames = active.get(f"{clip}_{DIR_NAMES[d]}", [])
            for i, raw_path in enumerate(manifest["normals"].get(d, [])):
                name = f"{character}_{clip}_{tok[d]}_{i:03d}.png"
                built = out_root / "exports" / "frames" / clip / tok[d] / name
                logical = out_root / "renders" / "logical" / clip / tok[d] / name
                res = frames[i] if i < len(frames) else ""
                active_path = REPO / "game" / res.removeprefix("res://") if res else None
                entry["frames"] += 1
                built_hash = sha256(built)
                same = (active_path is not None and active_path.exists() and built_hash == sha256(active_path)
                        and recorded.get(res, {}).get("sha256") == built_hash)
                if same:
                    entry["identical"] += 1
                else:
                    entry["differs"].append(res or f"{clip}/{d}/{i}")
                colour = Image.open(logical).convert("RGBA")
                normal, missing, outside = reduce(Image.open(raw_path), colour, factor, int(prof["alpha_threshold"]))
                entry["missing_texels"] += len(missing)
                entry["outside_texels"] += outside
                if normal.getchannel("A").tobytes() != colour.getchannel("A").tobytes():
                    entry["alpha_mismatch"].append(res)
                for px in normal.convert("RGBA").get_flattened_data():
                    if px[3] and abs(math.sqrt(sum((c / 127.5 - 1.0) ** 2 for c in px[:3])) - 1.0) > UNIT_TOLERANCE:
                        entry["not_unit"].append(res)
                        break
                final = normal.resize((normal.width * scale, normal.height * scale), Image.NEAREST) if scale > 1 else normal
                target = clip_dir / DIR_NAMES[d] / f"frame_{i:02d}_n.png"
                target.parent.mkdir(parents=True, exist_ok=True)
                final.save(target)
                if i == 0:
                    shown = Image.open(built).convert("RGBA")
                    row = [shown, final, lit(shown, final, (-0.8, 0.25, 0.55)), lit(shown, final, (0.8, 0.25, 0.55))]
            rows.append((d, row))
        review(rows, out_root / "exports" / "normals" / f"review_{clip}.png")
        entry["ok"] = (entry["frames"] > 0 and entry["identical"] == entry["frames"] and not entry["incomplete"]
                       and not entry["alpha_mismatch"] and not entry["not_unit"] and entry["missing_texels"] == 0
                       and entry["outside_texels"] == 0)
        report["clips"][clip] = entry
        report["ok"] = report["ok"] and entry["ok"]
    qa = out_root / "exports" / "normals" / "qa.json"
    qa.parent.mkdir(parents=True, exist_ok=True)
    qa.write_text(json.dumps(report, indent=2))
    return report


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("character")
    ap.add_argument("clips", nargs="+")
    ap.add_argument("--post-only", action="store_true", help="reuse the raw renders of an earlier run")
    a = ap.parse_args()
    report = normal_pass(a.character, a.clips, a.post_only)
    print(json.dumps({clip: {k: v for k, v in e.items() if k in ("ok", "frames", "identical", "missing_texels",
                                                               "outside_texels", "incomplete")}
                      for clip, e in report["clips"].items()}, indent=2))
    sys.exit(0 if report["ok"] else 1)


if __name__ == "__main__":
    main()
