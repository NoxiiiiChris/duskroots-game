#!/usr/bin/env python3
"""Shared by the tools that cut HUD parts out of a generated sheet.

A sheet is snapped to its art grid in a few flat tones of its own, the key
colours cut out; the parts go into a runtime version folder with an index
(sizes, the sheet's and every part's sha256) and a dated backup of sheet and
export outside game/. A version folder is never written twice: a changed part
is the next version.
"""
from __future__ import annotations

import datetime
import hashlib
import json
import sys
import zipfile
from pathlib import Path
from typing import Callable

from PIL import Image

from tone_slots import oklab

ROOT = Path(__file__).resolve().parents[2]
ARCHIVE = Path.home() / "Desktop/Duskroot_Archive"
INDEX = "index.json"
KEY_HIGH, KEY_LOW = 150, 130    # a key colour: two channels above the first, the third below the second
FIRST_TONES = 48            # tones of the first cut, before near ones are merged
MERGE = 0.03                # OKLab distance below which two tones are one


def fail(message: str) -> None:
    print(f"hud parts: {message}", file=sys.stderr)
    sys.exit(1)


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def keyed(colour: tuple[int, ...]) -> bool:
    """Magenta gutter or cyan cut-out."""
    r, g, b = colour[:3]
    return (g > KEY_HIGH and b > KEY_HIGH and r < KEY_LOW) or (r > KEY_HIGH and b > KEY_HIGH and g < KEY_LOW)


def magenta(colour: tuple[int, ...]) -> bool:
    """Magenta gutter only: for art whose own colours include cyan and teal."""
    r, g, b = colour[:3]
    return r > KEY_HIGH and b > KEY_HIGH and g < KEY_LOW


def merged(palette: list[tuple[int, int, int]], counts: list[int]) -> dict[tuple[int, int, int], tuple[int, int, int]]:
    """Each tone of `palette` -> the most used tone within MERGE of it (most used first)."""
    kept: list[tuple[int, int, int]] = []
    result = {}
    for _, tone in sorted(zip(counts, palette), reverse=True):
        lab = oklab(tone)
        near = next((other for other in kept if sum((a - b) ** 2 for a, b in zip(lab, oklab(other))) ** 0.5 < MERGE), None)
        if near is None: kept.append(tone)
        result[tone] = near or tone
    return result


def snapped(picture: Image.Image, art: tuple[int, int], tones: int = 0, key: Callable[[tuple[int, ...]], bool] = keyed) -> Image.Image:
    """`picture` as art pixels, the key colours transparent.

    With `tones` the picture is cut to that many flat tones of its own; without, to
    FIRST_TONES of which near ones are merged (a large picture with small accents).
    `key` decides what is cut out (magenta for art with cyan in it).
    """
    body = [colour for colour in picture.get_flattened_data() if not key(colour)]
    strip = Image.new("RGB", (len(body), 1))
    strip.putdata(body)
    palette = strip.quantize(colors=tones or FIRST_TONES, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    mapped = picture.quantize(palette=palette, dither=Image.Dither.NONE).convert("RGB")
    same: dict = {}
    if not tones:
        used = palette.convert("RGB").getcolors(len(body))
        same = merged([tone for _, tone in used], [count for count, _ in used])
    flat = Image.new("RGBA", art, (0, 0, 0, 0))
    step_x, step_y = picture.width / art[0], picture.height / art[1]
    for y in range(art[1]):
        for x in range(art[0]):
            box = (round(x * step_x), round(y * step_y), round((x + 1) * step_x), round((y + 1) * step_y))
            raw = list(picture.crop(box).get_flattened_data())
            if sum(key(colour) for colour in raw) * 2 >= len(raw): continue
            found = [same.get(tone, tone) for tone, colour in zip(mapped.crop(box).get_flattened_data(), raw) if not key(colour)]
            flat.putpixel((x, y), max(set(found), key=found.count) + (255,))
    return flat


def sources_of(sheets: tuple[Path, ...]) -> list[dict]:
    return [{"file": sheet.name, "sha256": digest(sheet)} for sheet in sheets]


def check(folder: Path, sheet: Path, built: dict[str, Image.Image], more: tuple[Path, ...] = ()) -> None:
    if not (folder / INDEX).exists(): fail(f"{folder} is missing")
    stored = json.loads((folder / INDEX).read_text(encoding="utf-8"))
    if stored.get("source", {}).get("sha256") != digest(sheet) or stored.get("more_sources", []) != sources_of(more): fail("the runtime folder was built from another sheet")
    for name, part in built.items():
        current = Image.open(folder / f"{name}.png").convert("RGBA")
        if current.size != part.size or current.tobytes() != part.tobytes(): fail(f"{name}.png differs from the sheet")
        if stored.get("sha256", {}).get(f"{name}.png") != digest(folder / f"{name}.png"): fail(f"{name}.png differs from its index")
    print(f"hud parts: {folder} matches the sheet")


def write(folder: Path, sheet: Path, built: dict[str, Image.Image], archive: Path, label: str, more: tuple[Path, ...] = (),
          extra: dict | None = None) -> None:
    """The parts as version folder `folder`, with their index (plus `extra` fields) and a dated backup `label` in `archive`."""
    if folder.exists(): fail(f"{folder} exists; a changed part is the next version")
    if ROOT / "game" in archive.resolve().parents: fail("the backup belongs outside game/")
    folder.mkdir(parents=True)
    for name, part in built.items(): part.save(folder / f"{name}.png")
    index = {"version": int(folder.name[1:]), "parts": {name: list(part.size) for name, part in built.items()},
             "source": {"file": sheet.name, "sha256": digest(sheet)}, **({"more_sources": sources_of(more)} if more else {}),
             "sha256": {f"{name}.png": digest(folder / f"{name}.png") for name in built}, **(extra or {})}
    (folder / INDEX).write_text(json.dumps(index, indent=1) + "\n", encoding="utf-8")
    files = [folder / INDEX] + [folder / f"{name}.png" for name in built]
    target = archive / f"{datetime.date.today().isoformat()}_{label}_{folder.name}.zip"
    if target.exists(): fail(f"{target} exists")
    archive.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as packed:
        for source in (sheet,) + tuple(more): packed.write(source, source.name)
        for path in files: packed.write(path, str(path.relative_to(ROOT)))
    with zipfile.ZipFile(target) as packed:
        if packed.testzip() is not None or any(hashlib.sha256(packed.read(str(path.relative_to(ROOT)))).hexdigest() != digest(path) for path in files):
            fail(f"{target} does not read back")
    print(f"hud parts: exported {folder}; backup {target} (sha256 {digest(target)})")
