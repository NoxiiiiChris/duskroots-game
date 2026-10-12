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
import codex_data  # noqa: E402
import codex_pages  # noqa: E402
from page_kit import (ALL, BACKDROPS, BARS, BIG, BORDER, CARD, DIM, ELEMENTS, HEART, HEART_LIGHT, HEART_OFF,  # noqa: E402
                      HEART_ON, HEART_STEP, ICON, ICON_PITCH, INSET, LABEL_W, LINE, MAX_STAT, OUTLINE, PANEL,
                      PORTRAIT_H, REPO, ROW, SPEC, TEXT, THUMB, THUMB_GAP, THUMBS, THUMB_ROWS, TRACK, backdrop, icon, label, new_page,
                      sprite, thumbnail, title, wrap)
import pixelfont  # noqa: E402
from codes import BASE_TONE, TONE_INDEX  # noqa: E402

OUT = REPO / "build/codex/cards"
TALLY = {"caught": "TALLY_CAUGHT", "defeated": "TALLY_DEFEATED"}

def being_view(entry: dict, found: dict) -> dict:
    """What a being's cards show: its definition with resolved texts, plus the player's findings."""
    t = codex_data.text
    view = {"id": entry["id"], "no": entry["order"], "element": entry["element"], "name": t(entry["name"]),
            "unknown": not found.get("discovered", False), "traces": found.get("traces", 0),
            "seen": found.get("seen", 0), "guess": codex_data.element_name(entry["element"]) + "?",
            "hint": t(entry.get("hint", ""))}
    if view["unknown"]:
        return view
    if len(entry["variants"]) > THUMBS * THUMB_ROWS:
        raise ValueError(f"{entry['chapter']}/{entry['id']}: {len(entry['variants'])} variants, the card shows {THUMBS * THUMB_ROWS}")
    view.update({k: t(entry[k]) for k in ("kind", "home", "size", "nature", "rule", "lore")},
                level=entry["level"], sprite=entry["sprite"], hearts=entry["hearts"], stats=entry["stats"],
                elements=ALL if entry["elements"] == "all" else entry["elements"],
                variants=[(v.get("sprite"), v.get("element"), v.get("hidden", False)) for v in entry["variants"]])
    view["tally"] = {k: found[k] for k in ("caught", "defeated") if k in found}
    return view


def being_pages(entry: dict, found: dict, _player: dict) -> list[list[Image.Image]]:
    view = being_view(entry, found)
    return [[profile_card(view)], [detail_card(view)]]


def profile_card(entry: dict) -> Image.Image:
    page, d = new_page()
    x0, _, x1, _ = CARD
    unknown = entry.get("unknown", False)
    py = title(d, entry, entry["name"], runes=unknown)   # an undiscovered name stays in runes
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
    level = codex_data.ui("LEVEL", level="?" if unknown else entry["level"])
    label(d, (x1 - INSET - 2 - pixelfont.length(level), hy - 2), level, DIM)
    by = hy + LINE
    for k, (name, colour) in enumerate(BARS):
        y = by + ROW * k
        value = 0 if unknown else entry["stats"][k]
        label(d, (x0 + INSET + 2, y), codex_data.ui(name), DIM)
        bx0, bx1 = x0 + INSET + 40, x1 - INSET - 14
        d.rectangle((bx0 - 1, y + 3, bx1 + 1, y + 9), fill=OUTLINE)
        d.rectangle((bx0, y + 4, bx1, y + 8), fill=TRACK)
        if value:
            fill_x = bx0 + (bx1 - bx0) * value // MAX_STAT
            d.rectangle((bx0, y + 4, fill_x, y + 8), fill=colour)
            d.line((bx0, y + 4, fill_x, y + 4), fill=tuple(min(255, c + 40) for c in colour))
        label(d, (bx1 + 4, y), str(value) if value else "?", TEXT)
    label(d, (x0 + INSET + 2, by + ROW * len(BARS)), codex_data.ui("UNDISCOVERED") if unknown else entry["kind"], DIM,
          x1 - x0 - 2 * INSET - 4)
    return page


def variants(page, d, items: list, y: int) -> int:
    """The variant boxes (framed in the variant's element), THUMBS in a row and THUMB_ROWS rows at most;
    returns the next free row."""
    x0 = CARD[0]
    label(d, (x0 + INSET + 2, y), codex_data.ui("VARIANTS"), DIM)
    y += LINE
    rows = (len(items[:THUMBS * THUMB_ROWS]) + THUMBS - 1) // THUMBS
    top = y
    for k, (path, element, hidden) in enumerate(items[:THUMBS * THUMB_ROWS]):
        bx = x0 + INSET + (k % THUMBS) * (THUMB[0] + THUMB_GAP) + 1
        y = top + (k // THUMBS) * (THUMB[1] + THUMB_GAP)
        edge = ELEMENTS[element] if element and not hidden else BORDER
        d.rectangle((bx, y, bx + THUMB[0] - 1, y + THUMB[1] - 1), fill=edge)
        d.rectangle((bx + 1, y + 1, bx + THUMB[0] - 2, y + THUMB[1] - 2), fill=PANEL)
        if path:
            art = thumbnail(sprite(path, element, hidden), THUMB)
            page.alpha_composite(art, (bx + (THUMB[0] - art.width) // 2, y + THUMB[1] - 2 - art.height))
        if hidden:
            label(d, (bx + THUMB[0] // 2 - 2, y + 2), "?", DIM)
    return top + rows * (THUMB[1] + THUMB_GAP) + 2


def detail_card(entry: dict) -> Image.Image:
    page, d = new_page()
    x0, _, x1, y1 = CARD
    unknown = entry.get("unknown", False)
    y = title(d, entry, codex_data.ui("HINT") if unknown else codex_data.ui("KINDS_LORE"))
    lx = x0 + INSET + 2
    width = x1 - x0 - 2 * INSET - 4
    if unknown:
        lines = wrap(entry["hint"], width - 6)
        box = (x0 + INSET, y + 2, x1 - INSET - 1, y + 7 + LINE * len(lines))
        d.rectangle(box, fill=PANEL)
        for k, line in enumerate(lines):
            label(d, (lx + 2, box[1] + 3 + LINE * k), line, TEXT)
        y = box[3] + 6
        guess = codex_data.ui("GUESS")
        label(d, (lx, y), guess, DIM)
        gx = lx + pixelfont.length(guess.upper()) + 5
        icon(d, gx, y + 2, entry["element"], True)
        label(d, (gx + ICON + 4, y), entry["guess"], TEXT)
        y = variants(page, d, [(None, None, True)] * THUMBS, y + LINE + 4)
        label(d, (lx, y), codex_data.ui("TRACES_FOUND", count=entry["traces"]), DIM)
        label(d, (lx, y + LINE), codex_data.ui("SIGHTED", count=entry["seen"] or codex_data.ui("NEVER")), DIM)
        return page
    y = variants(page, d, entry["variants"], y)
    for key, value in (("HOME", entry["home"]), ("SIZE", entry["size"]), ("NATURE", entry["nature"]),
                       ("ELEMENT", entry["rule"])):
        label(d, (lx, y), codex_data.ui(key), DIM)
        label(d, (lx + LABEL_W, y), value, TEXT, width - LABEL_W)
        y += LINE
    tally_y = y1 - INSET - LINE - 2
    lines = wrap(entry["lore"], width - 6)[:max(1, (tally_y - y - 8) // LINE)]
    box = (x0 + INSET, y + 2, x1 - INSET - 1, y + 5 + LINE * len(lines))
    d.rectangle(box, fill=PANEL)
    for k, line in enumerate(lines):
        label(d, (lx + 2, box[1] + 2 + LINE * k), line, TEXT)
    tally = codex_data.ui("TALLY_SEEN", count=entry["seen"]) + "  " + "  ".join(
        f"{codex_data.ui(TALLY[k])} {v}" for k, v in entry["tally"].items())
    label(d, (lx, tally_y), tally, DIM, width)
    return page


def shade_table(pages: list[Image.Image]) -> dict:
    colours = {c[:3] for p in pages for c in p.get_flattened_data() if c[3] >= 128}
    low = BASE_TONE + min(TONE_INDEX)   # the deepest tone a page pixel can take
    return {"%d,%d,%d" % c: [list(t) for t in world_props.ramp(c)[low:low + len(TONE_INDEX)]] for c in sorted(colours)}


# Page layouts by entry "layout" (codex_data.LAYOUT_FIELDS): (entry, its findings, the
# player) -> pages, each page a list of frames (one frame, or an animation). A new layout
# is one function here plus its required fields in codex_data.
LAYOUTS = {"being": being_pages, "ancient": codex_pages.ancient_pages, "elements": codex_pages.element_pages}
if set(LAYOUTS) != set(codex_data.LAYOUT_FIELDS):
    raise ValueError(f"layouts without pages or fields: {set(LAYOUTS) ^ set(codex_data.LAYOUT_FIELDS)}")


def book() -> tuple[list, dict]:
    """The book from its data: front matter, then every chapter's entries in order (each
    entry starts on a left page); the spread each chapter starts on. An empty chapter
    starts where the next filled one does (or after the last spread) and shows no page number."""
    found = codex_data.progress()
    player = found.get("_player", {})
    order, first, known, total = [("title", None), ("contents", None)], {}, 0, 0
    for chapter, entries in codex_data.book_entries():
        for entry in entries:
            mine = codex_data.findings(entry, found)
            pages = LAYOUTS[entry["layout"]](entry, mine, player)
            if len(order) % 2:
                order.append((f"{chapter['id']}_blank", [codex_pages.blank()[0]]))
            first.setdefault(chapter["id"], len(order) // 2)
            order += [(f"{chapter['id']}_{entry['id']}_{k}", frames) for k, frames in enumerate(pages)]
            if entry["layout"] in codex_data.COUNTED:
                total += 1
                known += bool(mine.get("discovered"))
    starts, following = {}, (len(order) + 1) // 2
    for chapter in reversed(SPEC["chapters"]):
        following = first.get(chapter["id"], following)
        starts[chapter["id"]] = following
    order[0] = ("title", [codex_pages.title_page(player.get("name", ""), known, total)])
    numbers = [2 * starts[c["id"]] + 1 if c["id"] in first else None for c in SPEC["chapters"]]
    order[1] = ("contents", [codex_pages.contents_page(numbers)])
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
