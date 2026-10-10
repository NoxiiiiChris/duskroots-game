#!/usr/bin/env python3
"""Export an approved master version into the game, as a new version folder.

The runtime folder game/assets/runtime/ui/ability_icons/VERSION holds one
atlas and its index: a column per icon, a row per element's colour (rift
first). An icon that follows the player's element is painted in every row, an
element-bound one only in its own. The 48 px disc is baked into the alpha, so
the HUD draws a plain texture (Documentation/plan/ability-icons.md §2, §7).
The index names the sha256 of the atlas and of every source it was built
from.

  export.py [VERSION]          writes the runtime folder (never over an
                               existing one) and a dated backup of sources
                               and export outside game/
  export.py [VERSION] --check  the runtime folder matches the sources

Only a version the user approved (masters/VERSION/APPROVED) is exported; a
changed icon is the next version.
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import sys
import zipfile
from pathlib import Path

from PIL import Image

from repair import APPROVED, REPAIRS
from tone_slots import ELEMENTS, ICONS, MASTERS, PLAYER, RAMPS, family, load_icons, load_master, load_ramps, paint

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
RUNTIME = ROOT / "game/assets/runtime/ui/ability_icons"
ATLAS, INDEX = "ability_icons.png", "index.json"
SHIPPED = "v1"              # the version AbilityIcons loads (game/scripts/presentation/ability_icons.gd)
ARCHIVE = Path.home() / "Desktop/Duskroot_Archive"


def fail(message: str) -> None:
    print(f"ability icons: {message}", file=sys.stderr)
    sys.exit(1)


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sources(version: str, icons: dict) -> list[Path]:
    """Every file the export is built from."""
    return [ICONS, RAMPS, REPAIRS / f"{version}.json"] + [MASTERS / version / f"{icon['id']}.png" for icon in icons["icons"]]


def disc(picture: Image.Image) -> Image.Image:
    """`picture` with everything outside its inscribed disc made transparent."""
    size = picture.width
    cut = picture.convert("RGBA")
    put = cut.load()
    for y in range(size):
        for x in range(size):
            if ((x + 0.5 - size / 2) ** 2 + (y + 0.5 - size / 2) ** 2) ** 0.5 > size / 2: put[x, y] = (0, 0, 0, 0)
    return cut


def build(version: str) -> dict:
    """The atlas and the index of `version`, from its sources."""
    if not (MASTERS / version / APPROVED).exists(): fail(f"masters/{version} is not approved")
    if not version[1:].isdigit() or version[0] != "v": fail(f"a version is named v1, v2 ..., not {version!r}")
    icons, ramps = load_icons(), load_ramps()
    art = icons["art"]
    atlas = Image.new("RGBA", (art * len(icons["icons"]), art * len(ELEMENTS)), (0, 0, 0, 0))
    for column, icon in enumerate(icons["icons"]):
        master = load_master(MASTERS / version / f"{icon['id']}.png", art)
        for row, element in enumerate(ELEMENTS):
            if icon["colour"] in (PLAYER, element): atlas.paste(disc(paint(master, ramps[element])), (column * art, row * art))
    index = {"version": int(version[1:]), "size": art, "icons": [icon["id"] for icon in icons["icons"]], "colours": list(ELEMENTS),
             "bound": {icon["id"]: family(icon) for icon in icons["icons"] if icon["colour"] != PLAYER},
             "sources": {str(path.relative_to(HERE)): digest(path) for path in sources(version, icons)}}
    return {"atlas": atlas, "index": index}


def write(folder: Path, built: dict) -> None:
    folder.mkdir(parents=True)
    built["atlas"].save(folder / ATLAS)
    index = dict(built["index"], sha256={ATLAS: digest(folder / ATLAS)})
    (folder / INDEX).write_text(json.dumps(index, indent=1) + "\n", encoding="utf-8")


def check(version: str, built: dict) -> None:
    folder = RUNTIME / version
    if not (folder / INDEX).exists(): fail(f"{folder} is missing")
    stored = json.loads((folder / INDEX).read_text(encoding="utf-8"))
    if {key: stored.get(key) for key in built["index"]} != built["index"]: fail("the runtime index differs from the sources")
    current = Image.open(folder / ATLAS).convert("RGBA")
    if current.size != built["atlas"].size or current.tobytes() != built["atlas"].tobytes(): fail("the runtime atlas differs from the sources")
    if stored.get("sha256", {}).get(ATLAS) != digest(folder / ATLAS): fail("the runtime atlas hash differs from its index")
    print(f"ability icons: {version} matches the sources")


def backup(version: str, archive: Path) -> None:
    """Sources and export of `version` as one dated archive outside game/, read back after writing."""
    files = sources(version, load_icons()) + [MASTERS / version / APPROVED, RUNTIME / version / ATLAS, RUNTIME / version / INDEX]
    target = archive / f"{datetime.date.today().isoformat()}_ability_icons_{version}.zip"
    if target.exists(): fail(f"{target} exists")
    archive.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as packed:
        for path in files: packed.write(path, str(path.relative_to(ROOT)))
    with zipfile.ZipFile(target) as packed:
        if packed.testzip() is not None or any(hashlib.sha256(packed.read(str(path.relative_to(ROOT)))).hexdigest() != digest(path) for path in files):
            fail(f"{target} does not read back")
    print(f"ability icons: backup {target} ({len(files)} files, sha256 {digest(target)})")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("version", nargs="?", default=SHIPPED, help=f"the approved master version (default {SHIPPED}, the one the game loads)")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--archive", type=Path, default=ARCHIVE, help="folder of the dated backup, outside game/")
    arguments = parser.parse_args()
    built = build(arguments.version)
    if arguments.check:
        check(arguments.version, built)
        return
    folder = RUNTIME / arguments.version
    if folder.exists(): fail(f"{folder} exists; a changed icon is the next version")
    if ROOT / "game" in arguments.archive.resolve().parents: fail("the backup belongs outside game/")
    write(folder, built)
    print(f"ability icons: exported {folder}")
    backup(arguments.version, arguments.archive)


if __name__ == "__main__":
    main()
