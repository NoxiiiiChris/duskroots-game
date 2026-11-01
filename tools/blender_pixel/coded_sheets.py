# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "pillow"]
# ///
"""Pack a big layered export into coded pages of one byte a texel, in load groups (the Firnhauer, user 2026-10-31:
6.58 GiB of RGBA8 if all its poses were loaded; the same pixels in a quarter of that, the rarely needed clips
loaded on their own, nothing but the pages in the game).

    uv run tools/blender_pixel/coded_sheets.py firnhauer --strips <folder> --version v1 [--seat <anchors.json>]
    uv run tools/blender_pixel/coded_sheets.py firnhauer --strips <folder> --version v1 --check
    uv run tools/blender_pixel/coded_sheets.py firnhauer --version v1 --refresh-runtime   (the unreleased export's runtime block)
    uv run tools/blender_pixel/coded_sheets.py firnhauer --version v1 --pin-import        (after Godot's import: no 3D detection)
    uv run tools/blender_pixel/coded_sheets.py firnhauer --strips <folder> --version v1 --release "<gate>"   (check, then the row)

--strips is a layered export (creature_export.py --layers --strips-to) with its library.json; the strips stay out
of the game as the pages' source and archive. game/assets/runtime/<group>/<creature>/<version>/ holds:

  library.json              the strips' library with "layout": "coded_pages", "pages_only" and "load_units"
  sheets.json               the base unit's table; sheets_<unit>.json a further unit's (see units())
  sheets/page_N.png, sheets/<unit>/page_N.png    the pages: greyscale, one code a texel
  seat.json, provenance.json

A table maps each cell of a strip (its path below the strips folder and its x in the strip) to its region on a page
and its place on the canvas, as layered_sheets.py does: [page, x, y, w, h, frame_x, frame_y]. A page names its
"palette" (code -> RGBA, code 0 is transparent). On a "lit" page (the figure's; a page without the key is one) the codes from GLOW_FIRST up are a
pixel lit from inside, an effect's page uses every code for plain colours:
GLOW_FIRST + GROUP_STEP * group + tone, the tone an index into the table's "glow" "ramp" and the group the crystal's
(its number from the glow_id strips, modulo GLOW_GROUPS): one byte holds the colour and which step of the flicker
it follows, where a map of its own would double the memory. The depth unit's pages are the depth images' own values
(mount_depth.py; "coding": "raw"). After packing every cell is rebuilt from its page against its strip.
"""
from __future__ import annotations

import argparse
import datetime
import fnmatch
import functools
import hashlib
import json
import sys
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import build  # noqa: E402
from creature_export import GAME, REPO, _source_provenance, git_head, sha256  # noqa: E402
from creature_sheets import IMPORT_PIN, RELEASE_FILE, _pack  # noqa: E402
from layered_sheets import MARGIN, SET_PART  # noqa: E402

SCHEMA = 1
LAYOUT = "coded_pages"
BASE_UNIT = ""
GROUP_PART = "group:"
DEPTH_UNIT = "depth"
GLOW_FIRST = 128     # codes below are plain colours of the page's palette, from here on lit pixels
GLOW_GROUPS = 16     # flicker groups a page's codes hold (a crystal's number modulo this)
GROUP_STEP = 8       # tones a group holds
STRIP_CACHE = 16     # strips kept open while a page is painted
FX_PATH = "fx/"      # the strips of the effects


@dataclass(frozen=True)
class Sized:
    """A cell's footprint on its page, as creature_sheets._pack reads it."""
    width: int
    height: int

    @property
    def size(self) -> tuple[int, int]:
        return self.width, self.height


@dataclass(frozen=True)
class Cell:
    """One cell of a strip: where it lies, and the cell of the glow numbers over the same frame."""
    path: str
    x: int
    at: tuple[int, int]
    size: tuple[int, int]
    glow_path: str = ""
    glow: tuple = ()      # [x, at_x, at_y, w, h] of the numbers' cell (empty: no lit pixel in this frame)


def table_file(unit: str) -> str:
    return "sheets.json" if not unit else "sheets_" + unit.replace(":", "_") + ".json"


def page_folder(unit: str) -> str:
    return "sheets" if not unit else "sheets/" + unit.replace(":", "_")


def unit_of_clip(char: dict, clips: list[str]) -> dict[str, str]:
    """Each clip's load unit: its group in character.json "load_groups" ({group: fnmatch patterns}), else the base."""
    groups = char.get("load_groups", {})
    for group, patterns in groups.items():
        if group == "note":
            continue
        for pattern in patterns:
            if not fnmatch.filter(clips, pattern):
                raise SystemExit(f"load_groups {group}: {pattern} names no clip")
    out = {}
    for clip in clips:
        hit = [g for g, patterns in groups.items() if g != "note" and any(fnmatch.fnmatchcase(clip, p) for p in patterns)]
        if len(hit) > 1:
            raise SystemExit(f"{clip}: in two load groups {hit}")
        out[clip] = GROUP_PART + hit[0] if hit else BASE_UNIT
    return out


def _cells(path: str, cells: list, glow_path: str = "", glow: list | None = None) -> list[Cell]:
    out = []
    for pose, cell in enumerate(cells or []):
        if cell is None:
            continue
        x, at_x, at_y, w, h = (int(v) for v in cell)
        lit = tuple(int(v) for v in glow[pose]) if glow and glow[pose] is not None else ()
        out.append(Cell(path, x, (at_x, at_y), (w, h), glow_path if lit else "", lit))
    return out


def units(library: dict, unit_of: dict[str, str]) -> dict[str, list[Cell]]:
    """The export's load units and their cells: the base and the groups (the bodies of their clips and these clips'
    effects in the default ground set), a further ground set's effects ("set:<ground>"), the depth images."""
    out: dict[str, list[Cell]] = {}
    numbers = library.get("glow_id", {})
    for clip, by_direction in library["body"].items():
        for direction in library["directions"]:
            out.setdefault(unit_of[clip], []).extend(_cells(
                f"{clip}/{direction}.png", by_direction.get(direction), f"glow_id/{clip}/{direction}.png",
                numbers.get(clip, {}).get(direction)))
    fx = library.get("fx") or {}
    default = str(fx.get("default_ground", ""))
    for clip, entry in fx.get("clips", {}).items():
        for key, by_direction in entry.get("frames", {}).items():
            unit = unit_of[clip] if key == default or not entry.get("ground") else SET_PART + key
            for direction in library["directions"]:
                out.setdefault(unit, []).extend(_cells(f"fx/{clip}/{key}/{direction}.png", by_direction.get(direction)))
    for clip, by_direction in library.get("depth", {}).items():
        for direction in library["directions"]:
            out.setdefault(DEPTH_UNIT, []).extend(_cells(f"depth/{clip}/{direction}.png", by_direction.get(direction)))
    return out


def _reader(strips: Path):
    @functools.lru_cache(maxsize=STRIP_CACHE)
    def read(path: str) -> np.ndarray:
        return np.asarray(Image.open(strips / path).convert("RGBA"))
    return read


def _region(read, cell: Cell) -> np.ndarray:
    w, h = cell.size
    return read(cell.path)[0:h, cell.x:cell.x + w]


def _numbers(read, cell: Cell) -> np.ndarray | None:
    """The crystal number per pixel of a cell (0: none), None without a lit pixel."""
    if not cell.glow:
        return None
    x, at_x, at_y, w, h = cell.glow
    numbers = read(cell.glow_path)[0:h, x:x + w]
    out = np.zeros((cell.size[1], cell.size[0]), dtype=np.int32)
    dx, dy = at_x - cell.at[0], at_y - cell.at[1]
    y0, x0 = max(dy, 0), max(dx, 0)
    y1, x1 = min(dy + h, cell.size[1]), min(dx + w, cell.size[0])
    if y1 > y0 and x1 > x0:
        part = numbers[y0 - dy:y1 - dy, x0 - dx:x1 - dx]
        out[y0:y1, x0:x1] = np.where(part[..., 3] > 0, part[..., 0].astype(np.int32) + 256 * part[..., 1].astype(np.int32), 0)
    return out


def _key(region: np.ndarray, numbers: np.ndarray | None) -> str:
    """Cells with the same pixels and the same crystals' flicker groups are stored once; alpha 0 hides its colour."""
    digest = hashlib.sha1(repr(region.shape).encode())
    digest.update((region * (region[..., 3:] > 0)).tobytes())
    if numbers is not None:
        digest.update(np.where(numbers > 0, (numbers - 1) % GLOW_GROUPS + 1, 0).astype(np.uint8).tobytes())
    return digest.hexdigest()


def _rgba32(a: np.ndarray) -> np.ndarray:
    return a[..., 0].astype(np.uint32) | a[..., 1].astype(np.uint32) << 8 | a[..., 2].astype(np.uint32) << 16 \
        | a[..., 3].astype(np.uint32) << 24


def _unpacked(colour: int) -> list[int]:
    return [colour & 255, colour >> 8 & 255, colour >> 16 & 255, colour >> 24 & 255]


def _code_cell(region: np.ndarray, numbers: np.ndarray | None, ramp32: np.ndarray, palette: dict[int, int],
               limit: int) -> np.ndarray:
    """A cell's codes; new colours join the page's palette (code by first use), more than `limit` fail."""
    colours = _rgba32(region)
    opaque = region[..., 3] > 0
    lit = np.zeros(colours.shape, dtype=bool)
    code = np.zeros(colours.shape, dtype=np.uint8)
    if numbers is not None and len(ramp32):
        order = np.argsort(ramp32)
        tone = np.clip(np.searchsorted(ramp32[order], colours), 0, len(ramp32) - 1)
        lit = opaque & (numbers > 0) & (ramp32[order][tone] == colours)
        code = np.where(lit, GLOW_FIRST + GROUP_STEP * ((numbers - 1) % GLOW_GROUPS) + order[tone], code).astype(np.uint8)
    plain = opaque & ~lit
    for colour in np.unique(colours[plain]).tolist():
        if colour not in palette:
            palette[colour] = len(palette) + 1
            if palette[colour] >= limit:
                raise SystemExit(f"a page holds more than {limit - 1} colours")
    if plain.any():
        keys = np.array(sorted(palette), dtype=np.uint32)
        values = np.array([palette[int(k)] for k in keys], dtype=np.uint8)
        code[plain] = values[np.searchsorted(keys, colours[plain])]
    return code


def _strips_digest(strips: Path, cells: list[Cell]) -> str:
    """The strips (and crystal numbers) a unit is drawn from."""
    digest = hashlib.sha256()
    for path in sorted({c.path for c in cells} | {c.glow_path for c in cells if c.glow_path}):
        digest.update(sha256(strips / path).encode())
    return digest.hexdigest()


def pack_unit(strips: Path, out: Path, library: dict, unit: str, cells: list[Cell], ramp: list) -> dict:
    """One unit's cells onto its pages, its table written to `out`; every cell then rebuilt against its strip."""
    read = _reader(strips)
    raw = unit == DEPTH_UNIT
    digest = _strips_digest(strips, cells)
    folder = out / page_folder(unit)
    folder.mkdir(parents=True, exist_ok=True)
    ramp32 = _rgba32(np.array([[*c, 255] for c in ramp], dtype=np.uint8)) if ramp and not raw else np.array([], dtype=np.uint32)
    table = {"schema_version": SCHEMA, "layout": LAYOUT, "character": library["character"], "version": library["version"],
             "frame_size": library["frame_size"], "unit": unit, "margin": MARGIN, "coding": "raw" if raw else "palette",
             "pages": [], "cells": {}}
    if len(ramp32):
        table["glow"] = {"first_code": GLOW_FIRST, "group_step": GROUP_STEP, "groups": GLOW_GROUPS, "ramp": ramp}
    keyed: dict[Cell, str] = {}
    placed: dict[str, tuple] = {}
    # the figure's cells and the effects' on pages of their own: an effect has no lit pixels and wears many colours
    # (the ground's texels), so its pages use every code for plain colours
    for lit, subset in ((True, [c for c in cells if not c.path.startswith(FX_PATH)]),
                        (False, [c for c in cells if c.path.startswith(FX_PATH)])):
        if not subset:
            continue
        unique: dict[str, tuple] = {}
        first: dict[str, Cell] = {}
        for cell in subset:
            key = _key(_region(read, cell), _numbers(read, cell))
            keyed[cell] = key
            w, h = cell.size
            unique.setdefault(key, (Sized(w + 2 * MARGIN, h + 2 * MARGIN), None))
            first.setdefault(key, cell)
        sizes, spots = _pack(unique)
        by_page: dict[int, list[str]] = {}
        base = len(table["pages"])
        for key, (index, x, y) in spots.items():
            by_page.setdefault(index, []).append(key)
            placed[key] = (base + index, x, y)
        coded = lit and len(ramp32)
        for index, size in enumerate(sizes):
            page = np.zeros((size[1], size[0]), dtype=np.uint8)
            palette: dict[int, int] = {}
            for key in sorted(by_page.get(index, []), key=lambda k: first[k].path):
                cell = first[key]
                _, px, py = spots[key]
                region = _region(read, cell)
                w, h = cell.size
                code = (region[..., 0] * (region[..., 3] > 0)).astype(np.uint8) if raw else \
                    _code_cell(region, _numbers(read, cell), ramp32 if coded else ramp32[:0], palette,
                               GLOW_FIRST if coded else 256)
                page[py + MARGIN:py + MARGIN + h, px + MARGIN:px + MARGIN + w] = code
            png = folder / f"page_{base + index}.png"
            Image.fromarray(page, "L").save(png, optimize=True)
            entry = {"file": f"{page_folder(unit)}/{png.name}", "size": list(size), "sha256": sha256(png), "lit": bool(coded)}
            if not raw:
                entry["palette"] = [[0, 0, 0, 0]] + [_unpacked(c) for c, _ in sorted(palette.items(), key=lambda kv: kv[1])]
            table["pages"].append(entry)
    for cell in cells:
        index, px, py = placed[keyed[cell]]
        table["cells"].setdefault(cell.path, {})[str(cell.x)] = [index, px + MARGIN, py + MARGIN, cell.size[0], cell.size[1],
                                                                 cell.at[0], cell.at[1]]
    table["source"] = {"cells": len(cells), "unique_cells": len(placed), "digest": digest,
                       "tool": "tools/blender_pixel/coded_sheets.py", "pipeline_commit": git_head()}
    faults = unit_faults(strips, out, table, cells)
    if faults:
        raise SystemExit(f"{out}: the packed unit {unit or 'base'} differs from its strips: {faults[:5]}")
    (out / table_file(unit)).write_text(json.dumps(table, separators=(",", ":")) + "\n")
    return table


def decoded(page: np.ndarray, entry: dict, table: dict) -> np.ndarray:
    """A coded page as RGBA (the game's shader does the same per texel, the lit codes at full colour)."""
    lut = np.zeros((256, 4), dtype=np.uint8)
    palette = np.array(entry.get("palette", [[0, 0, 0, 0]]), dtype=np.uint8)
    lut[:len(palette)] = palette
    glow = table.get("glow")
    if glow and entry.get("lit", True):
        ramp = np.array(glow["ramp"], dtype=np.uint8)
        for code in range(glow["first_code"], 256):
            tone = (code - glow["first_code"]) % glow["group_step"]
            if tone < len(ramp):
                lut[code] = [*ramp[tone], 255]
    return lut[page]


def unit_faults(strips: Path, out: Path, table: dict, cells: list[Cell]) -> list[str]:
    """What a unit's pages show differently from its strips (empty when nothing): pixels, flicker groups and the
    margin round every cell."""
    faults = []
    read = _reader(strips)
    pages = [np.asarray(Image.open(out / entry["file"]).convert("L")) for entry in table["pages"]]
    shown = [decoded(page, entry, table) if table["coding"] == "palette" else page
             for page, entry in zip(pages, table["pages"])]
    for page, entry in zip(pages, table["pages"]):
        if list(page.shape[::-1]) != entry["size"] or max(page.shape) > 2048:
            faults.append(f"{entry['file']}: size {page.shape}")
    regions = set()
    for cell in cells:
        entry = table["cells"].get(cell.path, {}).get(str(cell.x))
        if entry is None:
            faults.append(f"{cell.path}@{cell.x}: no cell in the table")
            continue
        index, x, y, w, h, frame_x, frame_y = entry
        regions.add((index, x, y, w, h))
        if (w, h) != cell.size or (frame_x, frame_y) != cell.at:
            faults.append(f"{cell.path}@{cell.x}: {entry} is not the strip's cell")
            continue
        region = _region(read, cell)
        if table["coding"] == "raw":
            want = region[..., 0] * (region[..., 3] > 0)
            if not np.array_equal(shown[index][y:y + h, x:x + w], want):
                faults.append(f"{cell.path}@{cell.x}: its values differ from the strip")
            continue
        rebuilt = shown[index][y:y + h, x:x + w]
        if not np.array_equal(rebuilt * (rebuilt[..., 3:] > 0), region * (region[..., 3:] > 0)):
            faults.append(f"{cell.path}@{cell.x}: its page cell differs from the strip")
        numbers = _numbers(read, cell)
        code = pages[index][y:y + h, x:x + w].astype(np.int32)
        groups = np.where(code >= GLOW_FIRST, (code - GLOW_FIRST) // GROUP_STEP + 1, 0)
        if table.get("glow") and table["pages"][index].get("lit", True):
            want = np.where(numbers > 0, (numbers - 1) % GLOW_GROUPS + 1, 0) if numbers is not None else np.zeros(code.shape)
            if not np.array_equal(groups, want):
                faults.append(f"{cell.path}@{cell.x}: its flicker groups differ from the numbers")
    for index, x, y, w, h in regions:
        page = pages[index]
        y0, y1, x0, x1 = max(0, y - MARGIN), min(page.shape[0], y + h + MARGIN), max(0, x - MARGIN), min(page.shape[1], x + w + MARGIN)
        around = page[y0:y1, x0:x1].copy()
        around[y - y0:y - y0 + h, x - x0:x - x0 + w] = 0
        if around.any():
            faults.append(f"page {index} ({x}, {y}, {w}, {h}): another cell within {MARGIN} texels")
    return faults


def _library(source: dict, version: str, unit_of: dict, plan: dict) -> dict:
    out = {**source, "version": version, "layout": LAYOUT, "pages_only": True,
           "load_units": {"clips": unit_of, "units": sorted(plan), "tables": {u: table_file(u) for u in sorted(plan)}}}
    return out


def _paths(char: dict, version: str) -> Path:
    group = char.get("runtime_group")
    if not group:
        raise SystemExit(f"{char['character']}: character.json names no runtime_group")
    return GAME / "assets" / "runtime" / group / char["character"] / version


def pack(creature: str, strips: Path, version: str, seat: Path | None) -> Path:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    prof = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    source = json.loads((strips / "library.json").read_text())
    out = _paths(char, version)
    if out.exists():
        raise SystemExit(f"{out}: exists already (a version is never overwritten)")
    out.mkdir(parents=True)
    unit_of = unit_of_clip(char, sorted({*source["body"], *source.get("fx", {}).get("clips", {})}))
    plan = units(source, unit_of)
    ramp = char["cplus"].get("inner_glow", {}).get("ramp", [])
    library = _library(source, version, unit_of, plan)
    files = {}
    for unit in sorted(plan):
        table = pack_unit(strips, out, library, unit, plan[unit], ramp)
        bytes_ = sum(p["size"][0] * p["size"][1] for p in table["pages"])
        print(f"{out.relative_to(REPO)} {unit or 'base'}: {table['source']['cells']} cells, {table['source']['unique_cells']} "
              f"unique, {len(table['pages'])} pages, {bytes_ / 2 ** 30:.2f} GiB loaded", flush=True)
        files[table_file(unit)] = sha256(out / table_file(unit))
        files.update({p["file"]: p["sha256"] for p in table["pages"]})
    (out / "library.json").write_text(json.dumps(library, indent="\t") + "\n")
    if seat:
        import seat_anchor_data
        doc = seat_anchor_data.document(creature, version, json.loads(seat.read_text()))
        (out / "seat.json").write_text(seat_anchor_data.dumps(doc))
    provenance = {"provider": "duskroot_blender_pixel_pipeline", "creature": creature, "version": version, "layout": LAYOUT,
                  **_source_provenance(char, prof),
                  "strips": {"folder": str(strips), "library_sha256": sha256(strips / "library.json")},
                  "build": f"uv run tools/blender_pixel/coded_sheets.py {creature} --strips <folder> --version {version}",
                  "files": files}
    (out / "provenance.json").write_text(json.dumps(provenance, indent="\t") + "\n")
    return out


def check(creature: str, strips: Path, version: str) -> list[str]:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    out = _paths(char, version)
    library = json.loads((out / "library.json").read_text())
    plan = units(library, library["load_units"]["clips"])
    faults = []
    for unit, cells in plan.items():
        table = json.loads((out / table_file(unit)).read_text())
        for page in table["pages"]:
            if sha256(out / page["file"]) != page["sha256"]:
                faults.append(f"{page['file']}: sha256 differs from the table")
        faults += unit_faults(strips, out, table, cells)
    return faults


def refresh_runtime(creature: str, version: str) -> Path:
    """The character's runtime block and ground anchor (what the game reads, no pixels) into an export not released yet."""
    char, prof = build.load(creature)
    out = _paths(char, version)
    key = f"res://{out.relative_to(GAME).as_posix()}/"
    if key in json.loads(RELEASE_FILE.read_text())["released"]:
        raise SystemExit(f"{key} is released: an approved export is never changed in place (a new version is)")
    library = json.loads((out / "library.json").read_text())
    library["runtime"] = char["runtime"]
    library["ground_anchor"] = prof["frame_anchor"]
    (out / "library.json").write_text(json.dumps(library, indent="\t") + "\n")
    return out


def _tables(out: Path) -> dict[str, dict]:
    library = json.loads((out / "library.json").read_text())
    return {unit: json.loads((out / table_file(unit)).read_text()) for unit in library["load_units"]["units"]}


def pin_import(creature: str, version: str) -> int:
    """Switches the editor's 3D detection off in every page's .import file; returns how many it changed."""
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    out = _paths(char, version)
    changed = 0
    for table in _tables(out).values():
        for page in table["pages"]:
            path = out / (page["file"] + ".import")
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


def release(creature: str, strips: Path, version: str, gate: str) -> str:
    """Writes the export's release row (every unit's table and its library pinned), its pages checked first."""
    found = check(creature, strips, version)
    if found:
        raise SystemExit(f"{creature}: not released, the pages differ from the strips: {found[:5]}")
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    out = _paths(char, version)
    tables = {unit: sha256(out / table_file(unit)) for unit in _tables(out)}
    row = {"sheets_sha256": tables[""], "tables": tables, "library_sha256": sha256(out / "library.json"),
           "date": datetime.date.today().isoformat(), "gate": gate}
    releases = json.loads(RELEASE_FILE.read_text())
    key = f"res://{out.relative_to(GAME).as_posix()}/"
    releases["released"][key] = row
    releases["released"] = dict(sorted(releases["released"].items()))
    RELEASE_FILE.write_text(json.dumps(releases, indent="\t") + "\n")
    return key


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description="Pack a layered export into coded pages in load groups")
    ap.add_argument("creature")
    ap.add_argument("--strips", type=Path, default=None)
    ap.add_argument("--version", required=True)
    ap.add_argument("--seat", type=Path, default=None, help="seat anchors of seat_anchor_data.py --write")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--refresh-runtime", action="store_true", help="character.json runtime into the unreleased export")
    ap.add_argument("--pin-import", action="store_true", help="the pages' .import files: no 3D detection")
    ap.add_argument("--release", metavar="GATE", default=None, help="check, then write the release row with this gate")
    a = ap.parse_args()
    if a.refresh_runtime:
        print("REFRESHED", refresh_runtime(a.creature, a.version))
        sys.exit(0)
    if a.pin_import:
        print("PINNED", pin_import(a.creature, a.version))
        sys.exit(0)
    if a.strips is None:
        ap.error("--strips is needed to pack, check or release")
    if a.release is not None:
        print("RELEASED", release(a.creature, a.strips, a.version, a.release))
        sys.exit(0)
    if a.check:
        found = check(a.creature, a.strips, a.version)
        print(json.dumps({"faults": found[:20], "count": len(found)}, indent=1))
        sys.exit(1 if found else 0)
    print("PACKED", pack(a.creature, a.strips, a.version, a.seat))
