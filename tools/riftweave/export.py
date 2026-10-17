# /// script
# dependencies = ["numpy", "pillow"]
# ///
"""The Riftweave screen's art as ONE runtime version (package 3b, user 2026-10-15).

Usage:
  uv run tools/riftweave/export.py stage <dir>   build everything into <dir> for review (nothing in game/)
  uv run tools/riftweave/export.py write         build and write game/assets/runtime/ui/riftweave/v1 with a
                                                 dated backup in ~/Desktop/Duskroot_Archive/
  uv run tools/riftweave/export.py check         rebuild and compare with the written version

Every piece is rebuilt from the approved pictures in the inspiration folder (SOURCES) by the tools of
this folder, so the version can be checked against them. The screen draws from six textures:

| File | What it is |
|---|---|
| roots.png, roots_mask.png, roots.json | the root layer, its vein mask (format in README.md) and its sockets, segments and roots |
| bed.png, bed.json | the soil bed and its layer lines |
| slate.png | the panel's slate face, tiles in both directions |
| panel_veins_mask.png, panel_veins.json | the veins in the panel's stone (same mask format) and their segments |
| parts.png, parts.json | every small sprite packed: sockets, core ring, stage gems, lens, root pieces, the seals' glimmer, soil life, breathing stones, light discs, rune glyphs, the panel's frames (compact nine-slice sources, their corners and the card's crest) |
| life.json | where the breathing stones, the crystals, beetle, worm and spores are on the bed |

A version folder is never written twice: a changed piece is the next version.
"""
from __future__ import annotations

import datetime
import hashlib
import json
import random
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/ability_icons"))
sys.path.insert(0, str(ROOT / "tools/blender_pixel/ui/dusk_codex"))
import bed_life  # noqa: E402
import panel_veins  # noqa: E402
import parts_export  # noqa: E402
import pixelfont  # noqa: E402

INSPO = Path.home() / "Downloads/Inspo/skill_tree"
ARCHIVE = Path.home() / "Desktop/Duskroot_Archive"
VERSION = "v1"
TARGET = ROOT / "game/assets/runtime/ui/riftweave" / VERSION
LABEL = "riftweave"
INDEX = "index.json"
# The approved pictures (user 2026-10-12 to 2026-10-14; plan progression.md section 6.2).
SOURCES = {
    "roots": "2026-10-13_codex_tree_roots_R2_r1.png",
    "bed": "2026-10-13_codex_tree_bed_D2_r1.png",
    "parts": "2026-10-12_codex_tree_parts_T1_r1.png",
    "life": "2026-10-13_codex_tree_life_L1_r1.png",
    "panel": "2026-10-12_codex_tree_detail_parts_P3_r1.png",
    "slate": "2026-10-14_chatgpt_tree_panel_face_S1_r1.png",
}
SLATE_ART = (240, 160)
SLATE_TONES = 8
# The parts each cut gives to the atlas (the full-size frames of P3 stay out: the screen uses their nine-slice sources).
T1_PARTS = ("seam", "keystone", "sealed", "sealed_glimmer_1", "sealed_glimmer_2", "core_ring", "gem_empty", "gem_full",
            "lens", "root", "root_vein")
L1_PARTS = ("beetle_1", "beetle_2", "worm_1", "worm_2", "glint_1", "glint_2", "spore_1", "spore_2")
P3_PARTS = ("seal", "clasp_closed", "clasp_open", "card_crest", "slab_nine", "plaque_nine", "tablet_nine", "card_nine")
# Drawn light, added: radius in texels and the share of the light's colour (bed_sample.py, panel_face_r13.py).
LIGHTS = {
    "light_node": ((26, 0.07), (18, 0.07), (11, 0.08)),
    "light_core": ((34, 0.07), (26, 0.07), (19, 0.08)),      # the core's discs reach 8 texels further
    "light_panel": ((44, 0.05), (32, 0.05), (21, 0.06)),
}
LIFE_SEED = 7                     # the animation sample's seed, so the same stones breathe
ATLAS_WIDTH = 512
ATLAS_GAP = 1                     # clear texels between two sprites
REVIEW_ZOOM = 4


def fail(message: str) -> None:
    print(f"riftweave export: {message}", file=sys.stderr)
    sys.exit(1)


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(*args: object) -> None:
    result = subprocess.run([sys.executable, *map(str, args)], cwd=ROOT, capture_output=True, text=True)
    if result.returncode:
        fail(f"{Path(str(args[0])).name} failed:\n{result.stdout[-600:]}{result.stderr[-600:]}")


def sources() -> dict:
    found = {key: INSPO / name for key, name in SOURCES.items()}
    missing = [str(path) for path in found.values() if not path.exists()]
    if missing:
        fail("approved pictures missing: " + ", ".join(missing))
    return found


def cut(work: Path, picture: dict) -> None:
    """The existing tools, in their order (README.md), into `work`."""
    run(ROOT / "tools/ui_concepts/riftweave/root_guide.py", ROOT, work, work / "guide.png")
    run(HERE / "root_mask.py", picture["roots"], work / "guide.json", work / "roots")
    run(HERE / "bed_guide.py", work / "roots/roots.json", work / "bed_guide.png")
    run(HERE / "bed_fit.py", picture["bed"], work / "bed_guide.json", work / "bed")
    for sheet, key in (("T1", "parts"), ("L1", "life"), ("P3", "panel")):
        run(HERE / "parts_cut.py", sheet, picture[key], work / sheet.lower())


def lights() -> dict:
    """White stepped discs whose alpha is the share of the light's colour added there."""
    discs = {}
    for name, steps in LIGHTS.items():
        reach = max(radius for radius, _ in steps)
        disc = Image.new("RGBA", (2 * reach + 1, 2 * reach + 1), (0, 0, 0, 0))
        for y in range(-reach, reach + 1):
            for x in range(-reach, reach + 1):
                share = sum(part for radius, part in steps if x * x + y * y < radius * radius)
                if share:
                    disc.putpixel((x + reach, y + reach), (255, 255, 255, round(255 * share)))
        discs[name] = disc
    return discs


def runes() -> dict:
    """The codex's rune glyphs, white, one texel per glyph pixel (a letter maps to RUNES[code % count])."""
    glyphs = {}
    for i, rows in enumerate(pixelfont.RUNES):
        glyph = Image.new("RGBA", (len(rows[0]), len(rows)), (0, 0, 0, 0))
        for y, row in enumerate(rows):
            for x, mark in enumerate(row):
                if mark == "X":
                    glyph.putpixel((x, y), (255, 255, 255, 255))
        glyphs[f"rune_{i}"] = glyph
    return glyphs


def soil_life(work: Path) -> tuple:
    """The breathing stones as sprites of their lit tone, and life.json."""
    bed_image = Image.open(work / "bed/bed.png").convert("RGB")
    bed = np.array(bed_image).astype(np.float32)
    lines = json.loads((work / "bed/bed.json").read_text())["lines"]
    found = bed_life.stones_and_crystals(bed, lines, random.Random(LIFE_SEED))
    stones, crystals = ([[(int(y), int(x)) for y, x in cells] for cells in group] for group in found)
    sprites, placed = {}, []
    for i, cells in enumerate(stones):
        ys, xs = zip(*cells)
        left, top = min(xs), min(ys)
        sprite = Image.new("RGBA", (max(xs) - left + 1, max(ys) - top + 1), (0, 0, 0, 0))
        for y, x in cells:
            lit = tuple(min(255, round(value * bed_life.STONE_GAIN)) for value in bed[y, x])
            sprite.putpixel((x - left, y - top), lit + (255,))
        sprites[f"stone_{i}"] = sprite
        placed.append({"sprite": f"stone_{i}", "at": [left, top]})
    width = bed_image.width
    life = {"texels": [width, bed_image.height], "lines": lines, "stones": placed,
            "crystals": [[sum(xs) // len(xs), sum(ys) // len(ys)] for ys, xs in (zip(*cells) for cells in crystals)],
            "beetle": list(bed_life.BEETLE_AT), "worm": list(bed_life.WORM_AT),
            "spores": {"left": bed_life.SPORE_MARGIN, "right": width - bed_life.SPORE_MARGIN,
                       "top": bed_life.SPORE_TOP, "bottom": lines[1]}}
    return sprites, life


def packed(sprites: dict) -> tuple:
    """Shelf packing, tallest first; the atlas and every sprite's rect [x, y, w, h]."""
    order = sorted(sprites, key=lambda name: (-sprites[name].height, -sprites[name].width, name))
    rects, x, y, shelf = {}, ATLAS_GAP, ATLAS_GAP, 0
    for name in order:
        sprite = sprites[name]
        if sprite.width + 2 * ATLAS_GAP > ATLAS_WIDTH:
            fail(f"{name} is wider than the atlas")
        if x + sprite.width + ATLAS_GAP > ATLAS_WIDTH:
            x, y, shelf = ATLAS_GAP, y + shelf + ATLAS_GAP, 0
        rects[name] = [x, y, sprite.width, sprite.height]
        x += sprite.width + ATLAS_GAP
        shelf = max(shelf, sprite.height)
    height = y + shelf + ATLAS_GAP
    atlas = Image.new("RGBA", (ATLAS_WIDTH, height), (0, 0, 0, 0))
    for name, (left, top, _, _) in rects.items():
        atlas.paste(sprites[name], (left, top))
    return atlas, dict(sorted(rects.items()))


def build(out: Path, picture: dict) -> None:
    """Every file of the version into `out`."""
    with tempfile.TemporaryDirectory() as scratch:
        work = Path(scratch)
        cut(work, picture)
        for name in ("roots.png", "roots_mask.png", "roots.json"):
            shutil.copyfile(work / "roots" / name, out / name)
        for name in ("bed.png", "bed.json"):
            shutil.copyfile(work / "bed" / name, out / name)
        parts_export.snapped(Image.open(picture["slate"]).convert("RGB"), SLATE_ART, SLATE_TONES).save(out / "slate.png")
        mask, segments = panel_veins.mask()
        mask.save(out / "panel_veins_mask.png")
        layout = {"texels": list(mask.size), "screen_pixels_per_texel": panel_veins.TX,
                  "panel_screen": {"x": panel_veins.PANEL_X, "size": list(panel_veins.PANEL_SIZE)}, "segments": segments}
        (out / "panel_veins.json").write_text(json.dumps(layout, indent=1) + "\n")
        sprites = {}
        for folder, names in (("t1", T1_PARTS), ("l1", L1_PARTS), ("p3", P3_PARTS)):
            for name in names:
                sprites[name] = Image.open(work / folder / f"{name}.png").convert("RGBA")
        stones, life = soil_life(work)
        sprites.update(stones)
        sprites.update(lights())
        sprites.update(runes())
        atlas, rects = packed(sprites)
        atlas.save(out / "parts.png")
        frames = json.loads((work / "p3/frames.json").read_text())
        (out / "parts.json").write_text(json.dumps({"size": list(atlas.size), "sprites": rects, "frames": frames,
                                                    "rune_count": len(pixelfont.RUNES)}, indent=1) + "\n")
        (out / "life.json").write_text(json.dumps(life, indent=1) + "\n")


def index(out: Path, picture: dict) -> dict:
    files = sorted(path.name for path in out.iterdir() if path.name != INDEX)
    return {"version": int(VERSION[1:]),
            "sources": {key: {"file": path.name, "sha256": digest(path)} for key, path in picture.items()},
            "sha256": {name: digest(out / name) for name in files}}


def review(out: Path) -> None:
    """The atlas enlarged, for the review (stage only)."""
    atlas = Image.open(out / "parts.png")
    back = Image.new("RGBA", atlas.size, (40, 44, 56, 255))
    back.alpha_composite(atlas)
    back.resize((atlas.width * REVIEW_ZOOM, atlas.height * REVIEW_ZOOM), Image.NEAREST).save(out.parent / f"{out.name}_parts_{REVIEW_ZOOM}x.png")


def write(picture: dict) -> None:
    if TARGET.exists():
        fail(f"{TARGET} exists; a changed piece is the next version")
    if ROOT / "game" in ARCHIVE.resolve().parents:
        fail("the backup belongs outside game/")
    TARGET.mkdir(parents=True)
    build(TARGET, picture)
    (TARGET / INDEX).write_text(json.dumps(index(TARGET, picture), indent=1) + "\n")
    files = sorted(TARGET.iterdir())
    backup = ARCHIVE / f"{datetime.date.today().isoformat()}_{LABEL}_{VERSION}.zip"
    if backup.exists():
        fail(f"{backup} exists")
    ARCHIVE.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(backup, "w", zipfile.ZIP_DEFLATED) as packed_zip:
        for path in picture.values():
            packed_zip.write(path, f"sources/{path.name}")
        for path in files:
            packed_zip.write(path, str(path.relative_to(ROOT)))
    with zipfile.ZipFile(backup) as packed_zip:
        if packed_zip.testzip() is not None or any(
                hashlib.sha256(packed_zip.read(str(path.relative_to(ROOT)))).hexdigest() != digest(path) for path in files):
            fail(f"{backup} does not read back")
    print(f"riftweave export: wrote {TARGET}; backup {backup} (sha256 {digest(backup)})")


def check(picture: dict) -> None:
    if not (TARGET / INDEX).exists():
        fail(f"{TARGET} is missing")
    stored = json.loads((TARGET / INDEX).read_text())
    with tempfile.TemporaryDirectory() as scratch:
        fresh = Path(scratch)
        build(fresh, picture)
        expected = index(fresh, picture)
    if stored != expected:
        changed = sorted(name for name in set(stored["sha256"]) | set(expected["sha256"])
                         if stored["sha256"].get(name) != expected["sha256"].get(name))
        fail("the written version differs from a rebuild: " + (", ".join(changed) or "sources"))
    for name, value in stored["sha256"].items():
        if digest(TARGET / name) != value:
            fail(f"{name} differs from its index")
    print(f"riftweave export: {TARGET} matches the approved pictures")


def main() -> None:
    if len(sys.argv) < 2 or sys.argv[1] not in ("stage", "write", "check") or (sys.argv[1] == "stage") != (len(sys.argv) == 3):
        fail(__doc__.split("\n\n")[1])
    picture = sources()
    if sys.argv[1] == "stage":
        out = Path(sys.argv[2])
        if out.exists():
            fail(f"{out} exists")
        out.mkdir(parents=True)
        build(out, picture)
        (out / INDEX).write_text(json.dumps(index(out, picture), indent=1) + "\n")
        review(out)
        print(f"riftweave export: staged {out}")
    elif sys.argv[1] == "write":
        write(picture)
    else:
        check(picture)


if __name__ == "__main__":
    main()
