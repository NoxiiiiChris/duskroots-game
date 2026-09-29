"""Demo page content for the book preview: the beings' cards (Pillow only).

    python3 tools/blender_pixel/ui/dusk_codex/cards.py

User requests 2026-09-29: the pages carry cards like the reference card set,
filling the pages, detailed like a "Pokédex" (the being, its variants,
kinds, elements, ...). Every being gets a spread: the left page is its
profile card (number, name, portrait, the eight elements with the possible
ones lit, hearts, level, labelled stat bars, kind), the right page its
detail card (variants, home, size, nature, element rule, lore, sightings).
Unknown beings show a rune-script name and a hint instead (discovery book,
alpha-plan §15). All data is placeholder for the review; the game draws
real entries later through the frames' UV maps.

main() assembles the whole demo book (codex_pages.py adds the title page,
contents, elements and the Ancients) into build/codex/cards/: one PNG per
page (animated pages: one per frame), pages.json (page order, animation
timing, the spread each chapter starts on) and shade.json (every page colour
through the book's C+ ramp: deep, shadow, base, light) for the review page.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parents[1] / "props"))
import world_props  # noqa: E402
import codex_pages  # noqa: E402
from page_kit import (ALL, BACKDROPS, BARS, BIG, BORDER, CARD, DIM, ELEMENTS, HEART, HEART_LIGHT, HEART_OFF,  # noqa: E402
                      HEART_ON, HEART_STEP, ICON, ICON_PITCH, INSET, LABEL_W, LINE, MAX_STAT, OUTLINE, PANEL,
                      PORTRAIT_H, REPO, ROW, SPEC, TEXT, THUMB, THUMB_GAP, THUMBS, TRACK, backdrop, icon, label, new_page,
                      sprite, thumbnail, title, wrap)
import pixelfont  # noqa: E402
from codes import BASE_TONE, TONE_INDEX  # noqa: E402

OUT = REPO / "build/codex/cards"

ENTRIES = [
    {"id": "slime", "no": 1, "name": "Schleim", "kind": "Gallertwesen · Gegner", "level": 2, "element": "water",
     "elements": ALL, "sprite": "slime/v3", "hearts": 2, "stats": [3, 2, 1],
     "variants": [("slime/v3", e, False) for e in ("nature", "water", "flame", "sun")],
     "home": "Überall", "size": "0,5 - 1,0 m", "nature": "Hüpft, beißt",
     "rule": "Zufällig",
     "lore": "Gallert aus Rissmaterie. Jeder trägt das Element des Bodens in sich, auf dem er entstand.",
     "seen": 23, "caught": 0, "defeated": 7},
    {"id": "moosling", "no": 2, "name": "Moosling", "kind": "Gefährte · Fragment", "level": 4, "element": "nature",
     "elements": ["nature"], "sprite": "moosling/v3", "hearts": 3, "stats": [2, 3, 4],
     "variants": [("moosling/v3", "nature", False), ("moosling/v3", None, True)],
     "home": "Hain, Wald", "size": "0,9 m", "nature": "Neugierig", "rule": "Immer Natur",
     "lore": "Ein Splitter Sylvaroths. Er hebt den Kopf und hält inne, wenn uralte Spuren nahe sind.",
     "seen": 4, "caught": 1},
    {"id": "fadenfuchs", "no": 3, "name": "Fadenfuchs", "kind": "Wildtier · selten", "level": 5, "element": "flame",
     "elements": ALL, "sprite": "fadenfuchs/v1", "hearts": 3, "stats": [4, 5, 2],
     "variants": [("fadenfuchs/v1", "flame", False), ("fadenfuchs/v1", "water", False),
                  ("fadenfuchs/v1_juvenile", "frost", False), ("fadenfuchs/v1", None, True)],
     "home": "Wald, Wiese", "size": "0,9 · jung 0,6 m", "nature": "Scheu, jagt",
     "rule": "Zufällig",
     "lore": "Seine hellen Fäden glühen in der Farbe seines Elements. Wer ihn fangen will, braucht Geduld.",
     "seen": 2, "caught": 0},
    {"id": "unknown_frost", "no": 4, "unknown": True, "element": "frost",
     "rune_name": "Eisklang", "guess": "Frost?", "hint": "Man hört es nur bei Frost, hoch oben zwischen den Felsen. Ein Klirren, dann Stille."},
    {"id": "unknown_earth", "no": 5, "unknown": True, "element": "earth",
     "rune_name": "Sandecho", "guess": "Erde?", "hint": "Wo der Boden warm ist, bewegt sich etwas unter dem Sand. Es folgt dem Echo."},
]


def profile_card(entry: dict) -> Image.Image:
    page, d = new_page()
    x0, _, x1, _ = CARD
    unknown = entry.get("unknown", False)
    py = title(d, entry, entry["rune_name"] if unknown else entry["name"], runes=unknown)
    pbox = (x0 + INSET, py, x1 - INSET, py + PORTRAIT_H)
    d.rectangle((pbox[0] - 1, pbox[1] - 1, pbox[2], pbox[3]), fill=OUTLINE)
    backdrop(d, pbox, "unknown" if unknown else entry["element"], entry["id"])
    if unknown:
        w = BIG.getlength("?")
        d.text(((pbox[0] + pbox[2] - w) // 2, pbox[1] + 30), "?", font=BIG, fill=BACKDROPS["unknown"][0])
    else:
        art = sprite(entry["sprite"], entry["element"], False)
        page.alpha_composite(art, ((pbox[0] + pbox[2] - art.width) // 2 + 4, pbox[3] - 3 - art.height))
    # The eight elements down the portrait's left edge; the possible ones lit.
    d.rectangle((pbox[0], pbox[1], pbox[0] + ICON + 3, pbox[1] + 3 + ICON_PITCH * len(ALL)), fill=OUTLINE)
    for k, element in enumerate(ALL):
        icon(d, pbox[0] + 2, pbox[1] + 2 + ICON_PITCH * k, element, not unknown and element in entry["elements"])
    hy = pbox[3] + 4
    for k in range(3):
        on = not unknown and k < entry["hearts"]
        for j, row in enumerate(HEART):
            for i, ch in enumerate(row):
                if ch != ".":
                    d.point((x0 + INSET + 2 + HEART_STEP * k + i, hy + j),
                            fill=(HEART_LIGHT if ch == "H" else HEART_ON) if on else HEART_OFF)
    level = "STUFE ?" if unknown else f"STUFE {entry['level']}"
    label(d, (x1 - INSET - 2 - pixelfont.length(level), hy - 2), level, DIM)
    by = hy + LINE
    for k, (name, colour) in enumerate(BARS):
        y = by + ROW * k
        value = 0 if unknown else entry["stats"][k]
        label(d, (x0 + INSET + 2, y), name, DIM)
        bx0, bx1 = x0 + INSET + 40, x1 - INSET - 14
        d.rectangle((bx0 - 1, y + 3, bx1 + 1, y + 9), fill=OUTLINE)
        d.rectangle((bx0, y + 4, bx1, y + 8), fill=TRACK)
        if value:
            fill_x = bx0 + (bx1 - bx0) * value // MAX_STAT
            d.rectangle((bx0, y + 4, fill_x, y + 8), fill=colour)
            d.line((bx0, y + 4, fill_x, y + 4), fill=tuple(min(255, c + 40) for c in colour))
        label(d, (bx1 + 4, y), str(value) if value else "?", TEXT)
    label(d, (x0 + INSET + 2, by + ROW * len(BARS)), "Noch nicht entdeckt" if unknown else entry["kind"], DIM,
          x1 - x0 - 2 * INSET - 4)
    return page


def variants(page, d, items: list, y: int) -> int:
    """One row of variant boxes (framed in the variant's element); returns the next free row."""
    x0 = CARD[0]
    label(d, (x0 + INSET + 2, y), "Varianten", DIM)
    y += LINE
    for k, (path, element, hidden) in enumerate(items[:THUMBS]):
        bx = x0 + INSET + k * (THUMB[0] + THUMB_GAP) + 1
        edge = ELEMENTS[element] if element and not hidden else BORDER
        d.rectangle((bx, y, bx + THUMB[0] - 1, y + THUMB[1] - 1), fill=edge)
        d.rectangle((bx + 1, y + 1, bx + THUMB[0] - 2, y + THUMB[1] - 2), fill=PANEL)
        if path:
            art = thumbnail(sprite(path, element, hidden), THUMB)
            page.alpha_composite(art, (bx + (THUMB[0] - art.width) // 2, y + THUMB[1] - 2 - art.height))
        if hidden:
            label(d, (bx + THUMB[0] // 2 - 2, y + 2), "?", DIM)
    return y + THUMB[1] + THUMB_GAP + 2


def detail_card(entry: dict) -> Image.Image:
    page, d = new_page()
    x0, _, x1, y1 = CARD
    unknown = entry.get("unknown", False)
    y = title(d, entry, "Hinweis" if unknown else "Arten & Wissen")
    lx = x0 + INSET + 2
    width = x1 - x0 - 2 * INSET - 4
    if unknown:
        lines = wrap(entry["hint"], width - 6)
        box = (x0 + INSET, y + 2, x1 - INSET - 1, y + 7 + LINE * len(lines))
        d.rectangle(box, fill=PANEL)
        for k, line in enumerate(lines):
            label(d, (lx + 2, box[1] + 3 + LINE * k), line, TEXT)
        y = box[3] + 6
        label(d, (lx, y), "Vermutung", DIM)
        gx = lx + pixelfont.length("VERMUTUNG") + 5
        icon(d, gx, y + 2, entry["element"], True)
        label(d, (gx + ICON + 4, y), entry["guess"], TEXT)
        y = variants(page, d, [(None, None, True)] * THUMBS, y + LINE + 4)
        label(d, (lx, y), "Spuren gefunden: 1", DIM)
        label(d, (lx, y + LINE), "Gesichtet: nie", DIM)
        return page
    y = variants(page, d, entry["variants"], y)
    for name, value in (("Heimat", entry["home"]), ("Größe", entry["size"]), ("Wesen", entry["nature"]),
                        ("Element", entry["rule"])):
        label(d, (lx, y), name, DIM)
        label(d, (lx + LABEL_W, y), value, TEXT, width - LABEL_W)
        y += LINE
    tally_y = y1 - INSET - LINE - 2
    lines = wrap(entry["lore"], width - 6)[:max(1, (tally_y - y - 8) // LINE)]
    box = (x0 + INSET, y + 2, x1 - INSET - 1, y + 5 + LINE * len(lines))
    d.rectangle(box, fill=PANEL)
    for k, line in enumerate(lines):
        label(d, (lx + 2, box[1] + 2 + LINE * k), line, TEXT)
    tally = f"Gesichtet {entry['seen']}  " + (f"Besiegt {entry['defeated']}" if "defeated" in entry
                                               else f"Gefangen {entry['caught']}")
    label(d, (lx, tally_y), tally, DIM, width)
    return page


def shade_table(pages: list[Image.Image]) -> dict:
    colours = {c[:3] for p in pages for c in p.get_flattened_data() if c[3] >= 128}
    low = BASE_TONE + min(TONE_INDEX)   # the deepest tone a page pixel can take
    return {"%d,%d,%d" % c: [list(t) for t in world_props.ramp(c)[low:low + len(TONE_INDEX)]] for c in sorted(colours)}


def book() -> tuple[list, dict]:
    """The demo book: (page, frames) in reading order, and the spread each chapter starts on."""
    beings = {e["id"]: e for e in ENTRIES}
    order = [("title", [codex_pages.title_page("Rifthollow", 9, 120)]), ("contents", None)]
    for key in ("slime", "moosling", "fadenfuchs", "unknown_frost", "unknown_earth"):
        order += [(f"{key}_profile", [profile_card(beings[key])]), (f"{key}_detail", [detail_card(beings[key])])]
    order += [("elements_legend", [codex_pages.element_legend("flame")]),
              ("elements_matrix", [codex_pages.element_matrix(f) for f in range(codex_pages.MATRIX_FRAMES)])]
    order += [(f"sylvaroth_{k}", [img]) for k, img in enumerate(codex_pages.ancient_pages(codex_pages.SYLVAROTH))]
    spread = {name: i // 2 for i, (name, _) in enumerate(order)}
    # chapters of the demo: beings, elements and Ancients have pages; an empty chapter
    # starts where the next filled one does (it would stand right before it)
    first = {"beings": spread["slime_profile"], "elements": spread["elements_legend"],
             "ancients": spread["sylvaroth_0"]}
    starts, following = {}, (len(order) + 1) // 2   # a trailing empty chapter starts on the spread after the last
    for chapter in reversed(SPEC["chapters"]):
        following = first.get(chapter["id"], following)
        starts[chapter["id"]] = following
    order[1] = ("contents", [codex_pages.contents_page([2 * starts[c["id"]] + 1 for c in SPEC["chapters"]])])
    return order, starts


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()
    order, starts = book()
    pages, images = [], []
    for name, frames in order:
        files = []
        for k, img in enumerate(frames):
            file = f"{name}.png" if len(frames) == 1 else f"{name}_{k}.png"
            img.save(OUT / file)
            files.append(file[:-4])
            images.append(img)
        pages.append({"name": name, "frames": files, "ms": codex_pages.MATRIX_MS})
    chapters = [{"id": c["id"], "start_spread": starts[c["id"]]} for c in SPEC["chapters"]]
    (OUT / "pages.json").write_text(json.dumps({"pages": pages, "chapters": chapters}, indent=2))
    (OUT / "shade.json").write_text(json.dumps(shade_table(images)))
    print(f"cards -> {OUT} ({len(pages)} pages)")


if __name__ == "__main__":
    main()
