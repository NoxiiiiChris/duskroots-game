"""Dämmerkodex entries: data only, no hardcoded beings (pure Python).

User 2026-09-29: the book must scale; beings and other entries added later
plug in without code. An entry is one JSON file
`entries/<chapter id>/<entry id>.json`:

    {"layout": "being", "order": 4, "element": "frost", "name": {"de": "…", "en": "…"}, …}

- `layout` picks the page layout (cards.py LAYOUTS) and with it the required
  fields (LAYOUT_FIELDS); `order` sorts entries inside their chapter and is
  the number shown on the card.
- Text values are a plain string, a {"de", "en"} dict or {"loc": KEY} for a
  key of the game's localization (game/data/localization/ui.json). Every text
  a reader sees needs both languages (DUSK_CODEX_LANG picks one per build);
  the book's own labels live in strings.json.
- A chapter may also take entries from the game itself (codex.json chapter
  "source"): "ancient_registry" makes one entry per Ancient in
  AncientRegistry (force, fragments, title and folk-belief lines from
  ui.json); a file with the same id adds to or overrides it.

What the player has found lives apart from the definitions, in the progress
(the save later; `entries/_progress.json` for the preview): an entry without
progress, or with "discovered": false, shows its undiscovered pages.
"""
from __future__ import annotations

import json
import os
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
SPEC = json.loads((HERE / "codex.json").read_text())
ENTRIES = HERE / "entries"
# The preview's stand-in for the save; DUSK_CODEX_PROGRESS points a build at another
# one (e.g. a promo clip's findings).
PROGRESS = Path(os.environ.get("DUSK_CODEX_PROGRESS", ENTRIES / "_progress.json"))
UI = json.loads((REPO / "game/data/localization/ui.json").read_text())
STRINGS = json.loads((HERE / "strings.json").read_text())
LANGUAGES = ("de", "en")
# The book's language: codex.json "language", or DUSK_CODEX_LANG for one build.
LANG = os.environ.get("DUSK_CODEX_LANG", SPEC.get("language", "de"))
if LANG not in LANGUAGES:
    raise ValueError(f"Dämmerkodex language {LANG!r}: expected one of {LANGUAGES}")
# Required fields per layout: (always, once the player has discovered the entry). A being
# may be defined as a teaser only (name, element, hint) until its full card is written.
LAYOUT_FIELDS = {
    "being": (["name", "element", "order", "hint"],
              ["kind", "home", "size", "nature", "rule", "lore", "level", "sprite", "hearts", "stats", "elements",
               "variants"]),
    "ancient": (["name", "element", "order"], []),
    "elements": (["order"], []),
}
COUNTED = {"being", "ancient"}   # layouts of discoverable entries (the title page's tally)


def text(value) -> str:
    """Resolve a text value (string, {"de", "en"} or {"loc": key}) in the book's language."""
    if isinstance(value, dict):
        if "loc" in value:
            entry = UI.get(value["loc"])
            if entry is None:
                raise KeyError(f"localization key {value['loc']} missing in ui.json")
            return entry.get(LANG) or entry["en"]
        return value.get(LANG) or next(iter(value.values()))
    return str(value)


def ui(key: str, **fields) -> str:
    """A book UI text (strings.json) in the book's language, with its {fields} filled."""
    entry = STRINGS.get(key)
    if entry is None:
        raise KeyError(f"Dämmerkodex text {key} missing in strings.json")
    return entry[LANG].format(**fields)


def element_name(element: str) -> str:
    return ui(f"ELEMENT_{element.upper()}")


def ancient_registry() -> list[dict]:
    """One entry per Ancient of game/scripts/entities/ancient_registry.gd (the single source)."""
    src = (REPO / "game/scripts/entities/ancient_registry.gd").read_text()
    rows = re.findall(r'"(\w+)":\{"force":"(\w+)","category":(\w+),.*?"fragments":\[([^\]]*)\]\}', src)
    listed = src.count('"force":')
    if not rows or len(rows) != listed:
        raise ValueError(f"ancient_registry.gd: parsed {len(rows)} of {listed} Ancients "
                         "(one-line entries with force, category and fragments expected)")
    out = []
    for order, (aid, force, category, fragments) in enumerate(rows, 1):
        key = f"ANCIENT_{aid.upper()}"
        belief = []
        while f"{key}_LINE_{len(belief) + 1}" in UI:
            belief.append({"loc": f"{key}_LINE_{len(belief) + 1}"})
        out.append({"id": aid, "layout": "ancient", "order": order, "element": force, "category": category.lower(),
                    "name": aid.capitalize(), "epithet": {"loc": f"{key}_TITLE"} if f"{key}_TITLE" in UI else "",
                    "belief": belief, "fragments": re.findall(r'"(\w+)"', fragments)})
    return out


SOURCES = {"ancient_registry": ancient_registry}


def _files(chapter: str) -> dict[str, dict]:
    folder = ENTRIES / chapter
    out = {}
    for path in sorted(folder.glob("*.json")) if folder.exists() else []:
        if not path.name.startswith("_"):
            data = json.loads(path.read_text())
            if data.get("id", path.stem) != path.stem:
                raise ValueError(f"{chapter}/{path.name}: id {data['id']!r} differs from the file name")
            out[path.stem] = {**data, "id": path.stem}
    return out


# Entry fields a reader sees as text (any layout). Each must exist in every book
# language (scalability, user 2026-09-29): a new entry of any kind is localized
# or the build stops, so no language can fall behind silently.
TEXT_FIELDS = ("name", "epithet", "kind", "home", "size", "nature", "rule", "lore", "hint", "belief", "traces_text",
               "bond")


def _localized(entry: dict) -> None:
    """Every reader-facing text of the entry in every book language ({"de", "en"} or a
    game localization key that has them); plain strings only for proper names."""
    for field in TEXT_FIELDS:
        values = entry.get(field)
        for value in values if isinstance(values, list) else [values]:
            if value in (None, "") or (field == "name" and isinstance(value, str)):
                continue
            if isinstance(value, dict) and "loc" in value:
                have = UI.get(value["loc"], {})
            elif isinstance(value, dict):
                have = value
            else:
                have = {}
            lacking = [lang for lang in LANGUAGES if not have.get(lang)]
            if lacking:
                raise ValueError(f"{entry['chapter']}/{entry['id']}: {field} lacks {lacking} "
                                 "(every text needs all book languages, e.g. {\"de\": …, \"en\": …})")


def _missing(entry: dict, fields: list) -> None:
    missing = [f for f in fields if f not in entry]
    if missing:
        raise ValueError(f"{entry['chapter']}/{entry['id']}: missing {missing}")


def chapter_entries(chapter: dict) -> list[dict]:
    """A chapter's entries in reading order: its source's entries, completed or overridden
    by files of the same id, plus entries that exist only as files."""
    files = _files(chapter["id"])
    source = chapter.get("source")
    if source and source not in SOURCES:
        raise ValueError(f"chapter {chapter['id']}: unknown source {source!r} (codex_data.SOURCES)")
    entries = [{**base, **files.pop(base["id"], {})} for base in (SOURCES[source]() if source else [])]
    entries += files.values()
    for entry in entries:
        entry["chapter"] = chapter["id"]
        entry["layout"] = entry.get("layout", chapter.get("layout"))
        if entry["layout"] not in LAYOUT_FIELDS:
            raise ValueError(f"{chapter['id']}/{entry['id']}: unknown layout {entry['layout']!r}")
        _missing(entry, LAYOUT_FIELDS[entry["layout"]][0])
        _localized(entry)
        if not isinstance(entry["order"], int):
            raise ValueError(f"{chapter['id']}/{entry['id']}: order must be a whole number")
    orders = [e["order"] for e in entries]
    if len(set(orders)) != len(orders):
        raise ValueError(f"chapter {chapter['id']}: two entries share an order {sorted(orders)}")
    return sorted(entries, key=lambda e: e["order"])


def book_entries() -> list[tuple[dict, list[dict]]]:
    """Every chapter (codex.json order) with its entries. Entry ids are unique across the
    book: they key the player's findings (the save)."""
    chapters = {c["id"] for c in SPEC["chapters"]}
    stray = [p.name for p in ENTRIES.iterdir() if p.is_dir() and p.name not in chapters]
    if stray:
        raise ValueError(f"entries/{stray}: no chapter of that id in codex.json")
    out, seen = [], {}
    for chapter in SPEC["chapters"]:
        entries = chapter_entries(chapter)
        for entry in entries:
            if entry["id"] in seen:
                raise ValueError(f"entry id {entry['id']!r} in {seen[entry['id']]} and {chapter['id']}: ids key the "
                                 "save and must be unique across the book")
            seen[entry["id"]] = chapter["id"]
        out.append((chapter, entries))
    return out


def findings(entry: dict, found: dict) -> dict:
    """The player's findings for an entry; a discovered entry must carry its full definition."""
    mine = found.get(entry["id"], {})
    if mine.get("discovered"):
        _missing(entry, LAYOUT_FIELDS[entry["layout"]][1])
    return mine


def progress() -> dict:
    """The player's findings per entry id (the preview's stand-in for the save)."""
    return json.loads(PROGRESS.read_text()) if PROGRESS.exists() else {}
