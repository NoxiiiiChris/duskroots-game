"""Pack a layered export of cropped strips (the Ancients, the Elementals) into pages, as a new export version
(creature package 7c; Documentation/plan/creature-architecture.md 13.2, 13.4 and the user's answers 13.5).

    python3 tools/blender_pixel/creature_sheets.py sylvaroth --under ancients --version v2 --layered-to v3
    python3 tools/blender_pixel/creature_sheets.py sylvaroth --under ancients --version v3 --check
    python3 tools/blender_pixel/creature_sheets.py sylvaroth --under ancients --version v3 --pin-import
    python3 tools/blender_pixel/creature_sheets.py sylvaroth --under ancients --version v3 --release GATE

The source version's folder (its library.json and its strips) stays exactly as it is and ships with the game
(the user, 2026-10-23): it is where the pages' pixels come from, and what the game reads where the pages are not
released or are switched off (the emergency stop). The new version's folder holds:

  library.json               the source's, with the new version and `strips`: the source folder (res://) its
                             poses' strips lie in
  sheets.json                the base unit's table: every cell of the body, of each layer and of the effects in
                             the default ground set (and of the clips that tear no ground)
  sheets_set_<ground>.json   a further ground set's unit: the effects in that set, the clips that tear no ground
                             copied in, so a set loads and goes on its own and names no page of another unit
  sheets/page_N.png, sheets/set_<ground>/page_N.png   the pages

A table maps each cell of a strip (its path below the strips folder and its x in the strip) to its region on a
page, its size and its place on the canvas as the strip had them: [page, x, y, w, h, frame_x, frame_y]. A cell
is copied whole, at the canvas's edge too; an empty pose has no cell. Cells with the same pixels are stored
once, each with MARGIN transparent texels round it on its page. The check rebuilds every cell from its page
against the strip itself.
"""
from __future__ import annotations

import datetime
import hashlib
import json
from pathlib import Path

from PIL import Image

from creature_export import GAME, REPO, _indexed, git_head, sha256

SCHEMA = 2
LAYOUT = "layered_strips"
# Transparent texels round every cell on its page (creature_sheets.MARGIN: the halo's reach).
MARGIN = 4
# The table of the base unit, and of a further ground set's unit.
BASE_TABLE = "sheets.json"
SET_PART = "set:"


def table_file(unit: str) -> str:
    """The file of a unit's table: the base's, or `sheets_set_<ground>.json`."""
    return BASE_TABLE if not unit else "sheets_" + unit.replace(":", "_") + ".json"


def page_folder(unit: str) -> str:
    return "sheets" if not unit else "sheets/" + unit.replace(":", "_")


def res_path(folder: Path) -> str:
    return f"res://{folder.relative_to(GAME).as_posix()}/"


def _fx_strips(library: dict, ground: str) -> list[tuple[str, list, list]]:
    """The effects' strips in `ground`: each clip's in that set, or in its own key where it tears none
    (LookContract._fx_channel), with the canvas they lie on."""
    strips = []
    fx = library["fx"]
    for clip, entry in fx["clips"].items():
        sets = entry.get("frames", {})
        if not sets:
            continue
        key = ground if ground in sets else next(iter(sets))
        for direction in library["directions"]:
            strips.append((f"fx/{clip}/{key}/{direction}.png", sets[key].get(direction) or [], fx["canvas_size"]))
    return strips


def unit_strips(library: dict, unit: str) -> list[tuple[str, list, list]]:
    """The strips a unit is drawn from, [(path below the strips folder, its cells, canvas)]: the base's body,
    layers and effects in the default ground set, or a further set's effects."""
    if unit:
        return _fx_strips(library, unit[len(SET_PART):])
    strips = []
    for clip, by_direction in library["body"].items():
        for direction in library["directions"]:
            strips.append((f"{clip}/{direction}.png", by_direction.get(direction) or [], library["frame_size"]))
    layers = library.get("layers") or {}
    for clip, by_layer in (layers.get("frames") or {}).items():
        for layer, by_direction in by_layer.items():
            for direction, cells in by_direction.items():
                strips.append((f"layers/{layer}/{clip}/{direction}.png", cells or [], library["frame_size"]))
    if library.get("fx"):
        strips += _fx_strips(library, str(library["fx"]["default_ground"]))
    return strips


def units(library: dict) -> list[str]:
    """The export's load units: the base, and one a further ground set."""
    fx = library.get("fx") or {}
    default = str(fx.get("default_ground", ""))
    return [""] + [SET_PART + str(ground) for ground in fx.get("grounds", []) if str(ground) != default]


def _cells(source: Path, strips: list) -> tuple[list, dict, hashlib._Hash, int]:
    """Every cell of the strips [(path, x, cell)], the unique cells {key: (footprint, region)}, the digest of
    the strips read and how many."""
    order, unique, seen = [], {}, set()
    digest = hashlib.sha256()
    count = 0
    for path, cells, canvas in strips:
        drawn = [cell for cell in cells if cell is not None]
        if not drawn:
            continue
        file = source / path
        digest.update(sha256(file).encode())
        count += 1
        strip = Image.open(file).convert("RGBA")
        for cell in drawn:
            x, at_x, at_y, w, h = (int(value) for value in cell)
            if (path, x) in seen:
                continue
            seen.add((path, x))
            if x + w > strip.width or h > strip.height or at_x + w > canvas[0] or at_y + h > canvas[1]:
                raise SystemExit(f"{file}: the cell {cell} leaves its strip or its canvas {canvas}")
            region = strip.crop((x, 0, x + w, h))
            if any(region.getchannel("A").histogram()[1:255]):
                raise SystemExit(f"{file}: alpha must be 0 or 255 (cell {cell})")
            footprint = Image.new("RGBA", (w + 2 * MARGIN, h + 2 * MARGIN))
            footprint.paste(region, (MARGIN, MARGIN))
            key = hashlib.sha1(region.tobytes() + repr(region.size).encode()).hexdigest()
            unique.setdefault(key, (footprint, (MARGIN, MARGIN, MARGIN + w, MARGIN + h)))
            order.append((path, x, (at_x, at_y), key))
    return order, unique, digest, count


def pack_unit(source: Path, out: Path, library: dict, unit: str) -> dict:
    """Packs one unit's cells into its pages and writes its table to `out`."""
    from creature_sheets import _pack
    order, unique, digest, strips = _cells(source, unit_strips(library, unit))
    pages, placed = _pack(unique)
    images = [Image.new("RGBA", size) for size in pages]
    for key, (footprint, _) in unique.items():
        index, x, y = placed[key]
        images[index].paste(footprint, (x, y))
    folder = out / page_folder(unit)
    folder.mkdir(parents=True, exist_ok=True)
    table = {"schema_version": SCHEMA, "layout": LAYOUT, "character": library["character"], "version": library["version"],
             "frame_size": library["frame_size"], "unit": unit, "margin": MARGIN, "pages": [], "cells": {}}
    for index, image in enumerate(images):
        png = folder / f"page_{index}.png"
        _indexed(image).save(png, optimize=True)
        table["pages"].append({"file": f"{page_folder(unit)}/{png.name}", "size": list(image.size), "sha256": sha256(png)})
    for path, x, at, key in order:
        index, page_x, page_y = placed[key]
        region = unique[key][1]
        table["cells"].setdefault(path, {})[str(x)] = [index, page_x + region[0], page_y + region[1], region[2] - region[0],
                                                       region[3] - region[1], at[0], at[1]]
    table["source"] = {"strips": res_path(source), "strip_files": strips, "cells": len(order), "unique_cells": len(unique),
                       "digest": digest.hexdigest(), "tool": "tools/blender_pixel/layered_sheets.py", "pipeline_commit": git_head()}
    faults = unit_faults(source, library, table, out)
    if faults:
        raise SystemExit(f"{out}: the packed unit {unit or 'base'} differs from its strips: {faults[:5]}")
    (out / table_file(unit)).write_text(json.dumps(table, separators=(",", ":")) + "\n")
    return table


def unit_faults(source: Path, library: dict, table: dict, out: Path) -> list[str]:
    """What a unit's pages show differently from its strips (empty when nothing): every cell rebuilt from its
    page against its strip, every cell of the unit's strips in the table, the pages as the table names them."""
    faults = []
    pages = [Image.open(out / page["file"]).convert("RGBA") for page in table["pages"]]
    for page, entry in zip(pages, table["pages"]):
        if list(page.size) != entry["size"] or max(page.size) > 2048:
            faults.append(f"{entry['file']}: size {page.size}")
        if sha256(out / entry["file"]) != entry["sha256"]:
            faults.append(f"{entry['file']}: sha256 differs from the table")
    # Nothing opaque within the margin of a cell's region on its page (the cells are copied whole).
    margin = int(table["margin"])
    alphas = [page.getchannel("A") for page in pages]
    regions = {tuple(entry[:5]) for by_x in table["cells"].values() for entry in by_x.values()}
    for index, x, y, w, h in regions:
        reach = (max(0, x - margin), max(0, y - margin), min(pages[index].width, x + w + margin), min(pages[index].height, y + h + margin))
        around = alphas[index].crop(reach)
        around.paste(0, (x - reach[0], y - reach[1], x + w - reach[0], y + h - reach[1]))
        if around.getbbox() is not None:
            faults.append(f"page {index} ({x}, {y}, {w}, {h}): another cell within {margin} texels")
    digest = hashlib.sha256()
    strips = 0
    count = 0
    for path, cells, _canvas in unit_strips(library, str(table.get("unit", ""))):
        drawn = [cell for cell in cells if cell is not None]
        if not drawn:
            continue
        digest.update(sha256(source / path).encode())
        strips += 1
        strip = Image.open(source / path).convert("RGBA")
        for cell in drawn:
            x, at_x, at_y, w, h = (int(value) for value in cell)
            entry = table["cells"].get(path, {}).get(str(x))
            if entry is None:
                faults.append(f"{path}@{x}: no cell in the table")
                continue
            index, page_x, page_y, cell_w, cell_h, frame_x, frame_y = entry
            if (cell_w, cell_h, frame_x, frame_y) != (w, h, at_x, at_y):
                faults.append(f"{path}@{x}: {entry} is not the strip's cell {cell}")
                continue
            count += 1
            rebuilt = pages[index].crop((page_x, page_y, page_x + w, page_y + h))
            if rebuilt.convert("RGBa").tobytes() != strip.crop((x, 0, x + w, h)).convert("RGBa").tobytes():
                faults.append(f"{path}@{x}: its page cell differs from the strip")
    if strips != table["source"]["strip_files"] or digest.hexdigest() != table["source"]["digest"]:
        faults.append("the strips are not the ones the unit was packed from")
    if count != sum(len(by_x) for by_x in table["cells"].values()):
        faults.append("the table holds cells of no strip of the unit")
    return faults


def source_of(root: Path, library: dict) -> Path:
    """The folder a packed version's strips lie in (its `strips`)."""
    strips = str(library.get("strips", ""))
    if not strips.startswith("res://") or not strips.endswith("/"):
        raise SystemExit(f"{root}: no strips folder in its library.json")
    return GAME / strips[len("res://"):]


def pack_layered(source: Path, version: str) -> Path:
    """Packs the layered export in `source` as the version `version` beside it; returns its folder."""
    library = json.loads((source / "library.json").read_text())
    if library.get("layout") != LAYOUT or "strips" in library:
        raise SystemExit(f"{source}: not a layered export of its own strips")
    out = source.parent / version
    if out.exists():
        raise SystemExit(f"{out}: exists already (a version is never overwritten)")
    out.mkdir()
    packed = dict(library)
    packed["version"] = version
    packed["strips"] = res_path(source)
    (out / "library.json").write_text(json.dumps(packed, indent="\t") + "\n")
    for unit in units(packed):
        table = pack_unit(source, out, packed, unit)
        print(f"{out.relative_to(REPO)} {unit or 'base'}: {table['source']['cells']} cells of {table['source']['strip_files']} strips, "
              f"{table['source']['unique_cells']} unique, pages {[page['size'] for page in table['pages']]}")
    return out


def check_layered(root: Path) -> list[str]:
    library = json.loads((root / "library.json").read_text())
    source = source_of(root, library)
    faults = []
    for unit in units(library):
        faults += [f"{unit or 'base'}: {fault}" for fault in unit_faults(source, library, json.loads((root / table_file(unit)).read_text()), root)]
    return faults


def page_files(root: Path) -> list[str]:
    library = json.loads((root / "library.json").read_text())
    return [page["file"] for unit in units(library) for page in json.loads((root / table_file(unit)).read_text())["pages"]]


def release_row(root: Path, gate: str) -> dict:
    """The release row of a packed version: every unit's table pinned, and its library.json."""
    faults = check_layered(root)
    if faults:
        raise SystemExit(f"{root.relative_to(REPO)}: not released, the pages differ from the strips: {faults[:5]}")
    library = json.loads((root / "library.json").read_text())
    tables = {unit: sha256(root / table_file(unit)) for unit in units(library)}
    return {"sheets_sha256": tables[""], "tables": tables, "library_sha256": sha256(root / "library.json"),
            "date": datetime.date.today().isoformat(), "gate": gate}
