"""Pack a creature's runtime frames into sheets of cropped frames (performance package 6s, 2026-10-11).

    python3 tools/blender_pixel/creature_sheets.py slime --version v4 --forms
    python3 tools/blender_pixel/creature_sheets.py slime --version v4 --variant sprout
    python3 tools/blender_pixel/creature_sheets.py slime --version v4 --forms --check
    python3 tools/blender_pixel/creature_sheets.py slime --version v4 --forms --pin-import

Every frame of an export is a texture of its own in the game (a Slime form: 1,320 textures of 96x96, of which
the figure fills a quarter). This reads game/assets/runtime/creatures/<creature>/<folder>/ (library.json and
the frames it names: the approved export, which stays exactly as it is) and writes beside them:

  sheets/page_N.png   every frame cropped to its figure with MARGIN transparent texels round it, packed in
                      shelves; cells with the same pixels are stored once
  sheets.json         the table the game reads (CreatureSheets): the pages and, per clip and direction, one
                      cell per pose [page, x, y, w, h, frame_x, frame_y]: the region of the page and where it
                      lies in the frame, so the game restores the frame's canvas (pivot unchanged)

The pixels are the frames' own: after packing, every frame is rebuilt from its cell and compared with its
source, and every cell is checked to have nothing opaque within MARGIN texels of its region but its own
figure, so a shader that reads up to MARGIN texels beside a texel (the glow halo) sees what it saw in the
single frame. `--check` runs both checks on the sheets that exist and writes nothing.

A page is imported lossless and without mipmaps (Godot's defaults for a new PNG). After Godot's first import
of new pages, `--pin-import` switches off the editor's 3D detection in their .import files
(detect_3d/compress_to=0): it would reimport a texture it sees in a 3D material with VRAM compression and
mipmaps. The game's test refuses a page imported otherwise.

`--forms` packs the plain export and every form folder beside it (library.json "forms"). Every export may be
packed (user 2026-10-17); the game reads an export's sheets only once it is released (sheet system S1, user
2026-10-21): `--release GATE` checks the sheets as `--check` does and writes the export's row in
game/data/creatures/sheet_release.json, pinning the sha256 of its sheets.json and library.json, with GATE (the
window comparison that passed: what ran and its counts). A re-pack, or a library changed after the release,
leaves the row unheld and the game reads the single frames until it is released again. Run it only after the
export's window A/B (game/tests/capture_sheet_compare.gd) was identical in every pass.

    python3 tools/blender_pixel/creature_sheets.py slime --version v4 --forms --release "capture_sheet_compare 2026-10-21: 0 of 72 differ"

A layered export of cropped strips (the Ancients, the Elementals) is packed into a new export version beside it,
its units (the base and each further ground set) each with a table and pages of its own, the strips left where
they are as the pixels' source (layered_sheets.py; creature package 7c):

    python3 tools/blender_pixel/creature_sheets.py sylvaroth --under ancients --version v2 --layered-to v3
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
from pathlib import Path

from PIL import Image

from creature_export import GAME, REPO, _indexed, git_head, sha256
import layered_sheets

SCHEMA = 1
# Transparent texels kept round every figure. The halo pass (dr_creature_crack_halo, halo_radius up to 4)
# draws that far outside the figure and reads that far beside a texel: with this margin on every cell no halo
# is clipped and none reads the neighbouring cell. The game's test holds the shader's limit against it.
MARGIN = 4
# The widest and tallest a page gets: the size every GLES3 / WebGL2 device takes.
PAGE = 2048
# The folders under game/assets/runtime/ that hold exports of this format.
KINDS_UNDER = ("creatures", "ancients", "spells")
# The releases the game reads (CreatureSheets.RELEASE_FILE) and their schema.
RELEASE_FILE = GAME / "data" / "creatures" / "sheet_release.json"
RELEASE_SCHEMA = 1
# The layout of the Ancients' and Elementals' exports of cropped strips (LookContract.LAYERED_STRIPS).
LAYERED_STRIPS = "layered_strips"


def _cells(root: Path, library: dict) -> tuple[list, dict]:
    """The export's frames as cells: the table's order [(clip, direction, pose, key, frame_xy)] and the unique
    cells {key: (footprint image, region box in the footprint)}. A footprint is the figure's box grown by
    MARGIN; its region is the part of it inside the frame."""
    size = tuple(library["frame_size"])
    order, unique = [], {}
    for clip, durations in library["timing_ms"].items():
        for direction in library["directions"]:
            for pose in range(len(durations)):
                path = root / clip / direction / f"frame_{pose:02d}.png"
                img = Image.open(path).convert("RGBA")
                if img.size != size:
                    raise SystemExit(f"{path}: {img.size}, expected {size}")
                alpha = img.getchannel("A")
                if any(alpha.histogram()[1:255]):
                    raise SystemExit(f"{path}: alpha must be 0 or 255")
                box = alpha.getbbox()
                if box is None:
                    raise SystemExit(f"{path}: an empty frame")
                if box[0] == 0 or box[1] == 0 or box[2] == size[0] or box[3] == size[1]:
                    raise SystemExit(f"{path}: the figure touches the frame's edge {box}")
                grown = (box[0] - MARGIN, box[1] - MARGIN, box[2] + MARGIN, box[3] + MARGIN)
                inside = (max(0, grown[0]), max(0, grown[1]), min(size[0], grown[2]), min(size[1], grown[3]))
                footprint = Image.new("RGBA", (grown[2] - grown[0], grown[3] - grown[1]))
                at = (inside[0] - grown[0], inside[1] - grown[1])
                footprint.paste(img.crop(inside), at)
                region = (at[0], at[1], at[0] + inside[2] - inside[0], at[1] + inside[3] - inside[1])
                key = hashlib.sha1(footprint.tobytes() + repr((footprint.size, region)).encode()).hexdigest()
                unique.setdefault(key, (footprint, region))
                order.append((clip, direction, pose, key, (inside[0], inside[1])))
    return order, unique


def _pack(unique: dict) -> tuple[list, dict]:
    """Shelf packing, tallest first: the pages' sizes and {key: (page, x, y)}."""
    keys = sorted(unique, key=lambda k: (-unique[k][0].height, -unique[k][0].width, k))
    pages, placed = [], {}
    x = y = shelf = width = 0
    for key in keys:
        w, h = unique[key][0].size
        if w > PAGE or h > PAGE:
            raise SystemExit(f"a cell of {w}x{h} does not fit a page of {PAGE}")
        if x + w > PAGE:
            x, y, shelf = 0, y + shelf, 0
        if y + h > PAGE:
            pages.append((width, y))
            x = y = shelf = width = 0
        placed[key] = (len(pages), x, y)
        x += w
        shelf = max(shelf, h)
        width = max(width, x)
    pages.append((width, y + shelf))
    return pages, placed


def _premultiplied(img) -> bytes:
    """The pixels with the colour under alpha 0 dropped (the alpha is 0 or 255, so nothing else changes)."""
    return img.convert("RGBa").tobytes()


def _faults(root: Path, library: dict, table: dict, out: Path) -> list[str]:
    """What the sheets in `out` show differently from the frames of `root` (the list is empty when nothing)."""
    faults = []
    size = tuple(library["frame_size"])
    margin = int(table["margin"])
    pages = [Image.open(out / page["file"]).convert("RGBA") for page in table["pages"]]
    for page, entry in zip(pages, table["pages"]):
        if list(page.size) != entry["size"] or max(page.size) > PAGE:
            faults.append(f"{entry['file']}: size {page.size}")
        if sha256(out / entry["file"]) != entry["sha256"]:
            faults.append(f"{entry['file']}: sha256 differs from the table")
    alphas = [page.getchannel("A") for page in pages]
    seen = set()
    digest = hashlib.sha256()
    count = 0
    for clip, durations in library["timing_ms"].items():
        for direction in library["directions"]:
            cells = table["frames"].get(clip, {}).get(direction, [])
            if len(cells) != len(durations):
                faults.append(f"{clip}/{direction}: {len(cells)} cells for {len(durations)} poses")
                continue
            for pose, cell in enumerate(cells):
                path = root / clip / direction / f"frame_{pose:02d}.png"
                digest.update(sha256(path).encode())
                count += 1
                index, x, y, w, h, frame_x, frame_y = cell
                source = Image.open(path).convert("RGBA")
                rebuilt = Image.new("RGBA", size)
                rebuilt.paste(pages[index].crop((x, y, x + w, y + h)), (frame_x, frame_y))
                if frame_x < 0 or frame_y < 0 or frame_x + w > size[0] or frame_y + h > size[1]:
                    faults.append(f"{path.relative_to(root)}: its cell leaves the frame")
                elif _premultiplied(rebuilt) != _premultiplied(source):
                    faults.append(f"{path.relative_to(root)}: differs from its cell")
                if (index, x, y, w, h) in seen:
                    continue
                seen.add((index, x, y, w, h))
                # Nothing opaque within `margin` texels of the region but the figure itself.
                box = source.getchannel("A").getbbox()
                figure = (x + box[0] - frame_x, y + box[1] - frame_y, x + box[2] - frame_x, y + box[3] - frame_y)
                reach = (max(0, x - margin), max(0, y - margin), min(pages[index].width, x + w + margin),
                         min(pages[index].height, y + h + margin))
                around = alphas[index].crop(reach)
                around.paste(0, (figure[0] - reach[0], figure[1] - reach[1], figure[2] - reach[0], figure[3] - reach[1]))
                if around.getbbox() is not None:
                    faults.append(f"{path.relative_to(root)}: another figure within {margin} texels of its cell")
    if count != table["source"]["frames"] or digest.hexdigest() != table["source"]["digest"]:
        faults.append("the frames are not the ones the sheets were packed from")
    return faults


def pack(root: Path, out: Path) -> dict:
    """Packs the export in `root` and writes its sheets and sheets.json to `out`."""
    library = json.loads((root / "library.json").read_text())
    order, unique = _cells(root, library)
    pages, placed = _pack(unique)
    images = [Image.new("RGBA", size) for size in pages]
    for key, (footprint, _) in unique.items():
        index, x, y = placed[key]
        images[index].paste(footprint, (x, y))
    sheets = out / "sheets"
    sheets.mkdir(parents=True, exist_ok=True)
    table = {"schema_version": SCHEMA, "character": library["character"], "version": library["version"],
             "frame_size": library["frame_size"], "margin": MARGIN, "pages": [], "frames": {}}
    if "variant" in library:
        table["variant"] = library["variant"]
    for index, image in enumerate(images):
        png = sheets / f"page_{index}.png"
        _indexed(image).save(png, optimize=True)
        table["pages"].append({"file": f"sheets/{png.name}", "size": list(image.size), "sha256": sha256(png)})
    digest = hashlib.sha256()
    for clip, direction, pose, key, frame_xy in order:
        index, x, y = placed[key]
        region = unique[key][1]
        table["frames"].setdefault(clip, {}).setdefault(direction, []).append(
            [index, x + region[0], y + region[1], region[2] - region[0], region[3] - region[1], frame_xy[0], frame_xy[1]])
        digest.update(sha256(root / clip / direction / f"frame_{pose:02d}.png").encode())
    table["source"] = {"frames": len(order), "unique_cells": len(unique), "digest": digest.hexdigest(),
                       "tool": "tools/blender_pixel/creature_sheets.py", "pipeline_commit": git_head()}
    faults = _faults(root, library, table, out)
    if faults:
        raise SystemExit(f"{root}: the packed sheets differ from the frames: {faults[:5]}")
    (out / "sheets.json").write_text(json.dumps(table, separators=(",", ":")) + "\n")
    return table


IMPORT_PIN = ("detect_3d/compress_to=1", "detect_3d/compress_to=0")


def pin_import(root: Path) -> int:
    """Switches the editor's 3D detection off in the pages' .import files; returns how many it changed."""
    changed = 0
    library = json.loads((root / "library.json").read_text())
    if library.get("layout") == LAYERED_STRIPS:
        files = layered_sheets.page_files(root)
    else:
        files = [page["file"] for page in json.loads((root / "sheets.json").read_text())["pages"]]
    for file in files:
        path = root / (file + ".import")
        if not path.exists():
            raise SystemExit(f"{path}: not imported yet (run Godot's import first)")
        text = path.read_text()
        if IMPORT_PIN[1] in text:
            continue
        if text.count(IMPORT_PIN[0]) != 1:
            raise SystemExit(f"{path}: no line {IMPORT_PIN[0]}")
        path.write_text(text.replace(IMPORT_PIN[0], IMPORT_PIN[1]))
        changed += 1
    return changed


def release(root: Path, gate: str) -> str:
    """Writes the release row of the export in `root` (its sheets checked first); returns its key. A packed
    layered version's row pins every unit's table (layered_sheets.release_row)."""
    library = json.loads((root / "library.json").read_text())
    if library.get("layout") == LAYERED_STRIPS:
        row = layered_sheets.release_row(root, gate)
    else:
        faults = _faults(root, library, json.loads((root / "sheets.json").read_text()), root)
        if faults:
            raise SystemExit(f"{root.relative_to(REPO)}: not released, the sheets differ from the frames: {faults[:5]}")
        row = {"sheets_sha256": sha256(root / "sheets.json"), "library_sha256": sha256(root / "library.json"),
               "date": datetime.date.today().isoformat(), "gate": gate}
    releases = json.loads(RELEASE_FILE.read_text()) if RELEASE_FILE.exists() else {"schema_version": RELEASE_SCHEMA, "released": {}}
    if releases.get("schema_version") != RELEASE_SCHEMA or not isinstance(releases.get("released"), dict):
        raise SystemExit(f"{RELEASE_FILE.relative_to(REPO)}: not schema {RELEASE_SCHEMA}")
    key = f"res://{root.relative_to(GAME).as_posix()}/"
    releases["released"][key] = row
    releases["released"] = dict(sorted(releases["released"].items()))
    RELEASE_FILE.write_text(json.dumps(releases, indent="\t") + "\n")
    return key


def _roots(creature: str, version: str, variant: str | None, forms: bool, under: str = "creatures") -> list[Path]:
    base = GAME / "assets" / "runtime" / under / creature
    if variant:
        return [base / f"{version}_{variant}"]
    roots = [base / version]
    if forms:
        library = json.loads((roots[0] / "library.json").read_text())
        roots += [base / f"{version}_{form}" for form in library.get("forms", {})
                  if (base / f"{version}_{form}" / "library.json").exists()]
    return roots


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("creature")
    parser.add_argument("--version", required=True)
    parser.add_argument("--variant")
    parser.add_argument("--forms", action="store_true", help="the plain export and every form folder beside it")
    parser.add_argument("--check", action="store_true", help="compare the existing sheets with the frames, write nothing")
    parser.add_argument("--pin-import", action="store_true", help="after Godot's first import: 3D detection off in the pages' .import files")
    parser.add_argument("--out", type=Path, help="a trial: write <out>/<folder>/ in place of the export's folder")
    parser.add_argument("--under", choices=KINDS_UNDER, default="creatures", help="the runtime folder the export lies in")
    parser.add_argument("--release", metavar="GATE", help="check the sheets, then release them to the game with the passed window comparison GATE")
    parser.add_argument("--layered-to", metavar="VERSION", help="a layered export of strips: pack it as the new version VERSION beside it")
    args = parser.parse_args()
    failed = False
    for root in _roots(args.creature, args.version, args.variant, args.forms, args.under):
        library = json.loads((root / "library.json").read_text())
        if library.get("layout") == LAYERED_STRIPS:
            if args.layered_to:
                layered_sheets.pack_layered(root, args.layered_to)
                continue
            if "strips" not in library:
                raise SystemExit(f"{root.relative_to(REPO)}: a layered export of its own strips; pack it with --layered-to")
            if args.release is not None:
                if not args.release.strip():
                    raise SystemExit("--release takes the window comparison that passed")
                print(f"{root.relative_to(REPO)}: released as {release(root, args.release.strip())}")
            elif args.pin_import:
                print(f"{root.relative_to(REPO)}: {pin_import(root)} .import files changed")
            else:
                faults = layered_sheets.check_layered(root)
                failed = failed or bool(faults)
                print(f"{root.relative_to(REPO)}: {'OK' if not faults else faults[:5]}")
            continue
        if args.layered_to or "timing_ms" not in library:
            raise SystemExit(f"{root.relative_to(REPO)}: not a layered export of strips")
        out = args.out / root.name if args.out else root
        if args.release is not None:
            if args.out or not args.release.strip():
                raise SystemExit("--release takes the export's own folder and the window comparison that passed")
            print(f"{root.relative_to(REPO)}: released as {release(root, args.release.strip())}")
            continue
        if args.pin_import:
            print(f"{root.relative_to(REPO)}: {pin_import(root)} .import files changed")
            continue
        if args.check:
            table = json.loads((out / "sheets.json").read_text())
            faults = _faults(root, json.loads((root / "library.json").read_text()), table, out)
            failed = failed or bool(faults)
            print(f"{root.relative_to(REPO)}: {'OK' if not faults else faults[:5]}")
            continue
        table = pack(root, out)
        area = sum(page["size"][0] * page["size"][1] for page in table["pages"])
        full = table["source"]["frames"] * table["frame_size"][0] * table["frame_size"][1]
        print(f"{root.relative_to(REPO)}: {table['source']['frames']} frames, {table['source']['unique_cells']} cells, "
              f"pages {[page['size'] for page in table['pages']]}, {100.0 * area / full:.1f} % of the frames' texels")
    if failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
