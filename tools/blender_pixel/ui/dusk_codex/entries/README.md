# Dämmerkodex entries

The book is built from data (user 2026-09-29: new beings and other entries
plug in without code). `codex_data.py` loads everything here; `cards.py`
turns each entry into pages through its layout and lays the book out:
contents, page numbers, chapter starts and chapter tabs follow by themselves.

## Add an entry

Create `entries/<chapter id>/<entry id>.json` (chapter ids: codex.json
"chapters"). The chapter's `layout` is the default; `order` (a whole number,
unique in the chapter) sorts the entry inside its chapter and is the number
on its card. Entry ids are unique across the whole book: they key the
player's findings (the save), so a companion form of a being gets its own id.

```json
{
  "layout": "being",
  "order": 6,
  "name": {"de": "Moorlicht", "en": "Bog Light"},
  "element": "water",
  "elements": ["water", "moon"],
  "kind": "Irrlicht · selten",
  "level": 3,
  "sprite": "moorlicht/v1",
  "hearts": 2,
  "stats": [1, 4, 5],
  "variants": [{"sprite": "moorlicht/v1", "element": "water"}, {"hidden": true}],
  "home": "Sumpf",
  "size": "0,4 m",
  "nature": "Lockt, flieht",
  "rule": "Wasser, selten Mond",
  "lore": "…",
  "hint": "Über dem Moor tanzt nachts ein Licht, das vor dir zurückweicht."
}
```

- Text values: a string, `{"de": …, "en": …}`, or `{"loc": "KEY"}` for the
  game's `game/data/localization/ui.json`.
- `sprite`: a runtime creature folder under `game/assets/runtime/creatures/`
  (its `idle/south/frame_00.png`, else `perch/…`, is the portrait; before the runtime export the
  review uses the pipeline build in `build/sprites/`); `elements`: a list or `"all"`.
- Required fields per layout: `codex_data.LAYOUT_FIELDS`, split into always
  (a being: name, element, order, hint) and once discovered (the full card).
  A being can therefore start as a teaser and get its card later. A missing
  field, an unknown layout or source, a folder without a chapter, a duplicate
  id or order, or more variants than the card shows stops the build with the
  entry named.
- The pixel font covers upper case, umlauts, digits and the card punctuation;
  a character it lacks stops the build (add it to `pixelfont.G`).

## Entries from the game

A chapter with `"source"` takes its entries from the game: `ancient_registry`
makes one `ancient` entry per Ancient in `AncientRegistry` (force, fragments;
title and folk-belief lines from ui.json). A file with the same id adds to it
(e.g. `ancients/sylvaroth.json`: trace notes, avatar bond).

## Findings

What the player found is not part of an entry: `_progress.json` (the save
later) holds per entry id `discovered`, `seen`, `caught`/`defeated`,
`traces`, `lines_found`, `bond_open`, `resonance` (0..1), … and `_player`
(name, element). Undiscovered entries show their rune name and hint.

## New chapters

A chapter is one entry in codex.json "chapters" (id, de/en name, rgb, 7x7
icon, optional layout/source); its tab colour, contents line and tab follow.
Tabs are part of the book model, so a new chapter needs one Blender rebuild
(`build.py`); up to 10 fit the page height with the current `tab_pitch`, more
stop the build until `tab_pitch`/`tab_h` shrink. A chapter without entries
has no page number in the contents.

## New layouts

A new kind of page is one function in `cards.py` `LAYOUTS` (entry, findings,
player → pages) and its required fields in `codex_data.LAYOUT_FIELDS`.
