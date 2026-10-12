"""Clickable prototype of the Riftweave (the energy tree) in the Dämmerkodex: build/energy_tree/review.html.

    python3 tools/blender_pixel/ui/dusk_codex/build.py --clips static_open idle turn_fwd turn_back   # once: the book
    python3 tools/blender_pixel/ui/energy_tree/prototype.py

The page (view/*.js) draws the tree's spreads at runtime, one pixel per page
texel, and maps them into the book's frames through their UV maps and tones,
the way the game will (alpha-plan §15.2): overview spread (the root wheel as
a rift across the spread), one spread per branch, the spell index and one
spread per spell, page turns with the book's own clips. This script hands it the data: the tree (tree_model), the codex
page kit's sizes, colours, pixel font and element marks, the icons as tone
maps (icon_kit) and the book frames. Launch config `energy-tree-review`
(port 8771) serves build/energy_tree. Nodes and spells follow the proposal
of 2026-10-02 (plan/progression.md §6.1); their values are start values.
"""
from __future__ import annotations

import json
import shutil

import icon_kit
import tree_model
from tree_model import HERE

import codex_data  # noqa: E402  (the dusk_codex kit: tree_model puts it on the path)
import page_kit  # noqa: E402
import pixelfont  # noqa: E402
from codes import SLOT_BITS  # noqa: E402
from codex_pages import CELESTIAL  # noqa: E402
from texkit import PAL  # noqa: E402

REPO = icon_kit.REPO
BOOK_FRAMES = REPO / "build/codex/frames"
OUT = REPO / "build/energy_tree"
CLIPS = ("idle", "turn_fwd", "turn_back")
DRAWING = ("raster.js", "rules.js", "pages.js", "overview.js", "branch.js", "spells.js", "spreads.js")   # all but the browser's app.js
FRAME_LAYERS = ("frame", "uv", "tabs", "glow")
SCRIPTS = DRAWING + ("app.js",)
CHAPTER = "weave"          # the tree's chapter in the Dämmerkodex (the former "Zauber", user 2026-10-02)
# What the view's pages lay out today; more needs room there first (view/overview.js WHEEL and
# view/branch.js TIERS for rings, view/spells.js INDEX for the spell book rows and the slot tiles).
VIEW_LIMITS = {"rings": 3, "spells": 18, "slots": 4}
ICON_LIFT = 60             # an element mark's light pixels (page_kit.icon)
LEAD = (78, 82, 98)        # a lead no root can take yet
# world_props.ramp as data for the view (hue target, hue share, value factor, saturation step); None = the colour itself.
RAMP_STEPS = [(icon_kit.world_props.SHADOW_HUE, 0.22, 0.3, 0.12), (icon_kit.world_props.SHADOW_HUE, 0.16, 0.5, 0.1),
              (icon_kit.world_props.SHADOW_HUE, 0.07, 0.74, 0.05), None, (icon_kit.world_props.LIGHT_HUE, 0.14, 1.25, -0.06)]


def check_ramp() -> None:
    """The view ports world_props.ramp: its steps here must still give the same tones (snapshot.py
    checks the port itself against "rampCheck")."""
    for colour in page_kit.ELEMENTS.values():
        mine = [tuple(colour) if step is None else icon_kit.world_props.shift(colour, *step) for step in RAMP_STEPS]
        if mine != icon_kit.world_props.ramp(colour):
            raise SystemExit("world_props.ramp changed: update RAMP_STEPS in energy_tree/prototype.py")


def tabs_left() -> int:
    """Tabs on the left block while the tree lies open: every chapter up to its own."""
    return [c["id"] for c in codex_data.SPEC["chapters"]].index(CHAPTER) + 1


def book() -> dict:
    """Clip metadata for the view; the frames are copied next to the page."""
    clips = {}
    for clip in CLIPS:
        source = BOOK_FRAMES / clip
        if not (source / "clip.json").exists():
            raise SystemExit(f"book clip {clip} missing: run dusk_codex/build.py --clips static_open {' '.join(CLIPS)}")
        meta = json.loads((source / "clip.json").read_text())
        clips[clip] = {k: meta[k] for k in ("frames", "durations_ms", "slot_roles")}
        dest = OUT / "frames" / clip
        dest.mkdir(parents=True, exist_ok=True)
        for layer in FRAME_LAYERS:
            for file in source.glob(f"{layer}_*.png"):
                shutil.copy(file, dest / file.name)
    return {"clips": clips, "slotBits": SLOT_BITS, "chapters": len(codex_data.SPEC["chapters"]), "tabsLeft": tabs_left()}


def check_limits(tree: dict) -> None:
    have = {"rings": tree["rings"], "spells": len(tree["spells"]), "slots": tree["core"][-1]["slots"]}
    over = {key: (have[key], limit) for key, limit in VIEW_LIMITS.items() if have[key] > limit}
    if over:
        raise SystemExit(f"more than the view's pages lay out yet (have, limit): {over}; see VIEW_LIMITS")


def data() -> dict:
    tree = tree_model.export()
    check_limits(tree)
    icons = icon_kit.branch_icons()
    used = {n["icon"] for n in tree["nodes"].values()} | {s["icon"] for s in tree["spells"].values()}
    if used ^ set(icons):
        raise SystemExit(f"icons missing: {sorted(used - set(icons))}; icons nothing uses (delete them): {sorted(set(icons) - used)}")
    colours = {"outline": page_kit.OUTLINE, "border": page_kit.BORDER, "bevel": page_kit.BEVEL, "inner": page_kit.INNER,
               "panel": page_kit.PANEL, "text": page_kit.TEXT, "dim": page_kit.DIM, "track": page_kit.TRACK, "lead": LEAD,
               "ink": PAL["ink"], "inkSoft": PAL["ink_soft"], "inkTeal": PAL["ink_teal"], "burn": PAL["leather_burn"],
               "bronze": PAL["bronze"], "bronzeDark": PAL["bronze_dark"], "bronzeLight": PAL["bronze_light"]}
    return {
        "tree": tree, "languages": list(codex_data.LANGUAGES), "playerElement": codex_data.progress()["_player"]["element"],
        "elements": page_kit.ELEMENTS, "elementIcons": page_kit.ICONS, "celestial": CELESTIAL,
        "elementNames": {e: codex_data.STRINGS[f"ELEMENT_{e.upper()}"] for e in page_kit.ELEMENTS},
        "ancients": [{"element": a["element"]} for a in codex_data.ancient_registry()],
        "font": {"glyphs": pixelfont.G, "runes": pixelfont.RUNES, "height": len(pixelfont.G["A"]), "spacing": pixelfont.SPACING,
                 "spaceW": pixelfont.SPACE_W},
        "ramp": RAMP_STEPS, "rampCheck": {e: icon_kit.world_props.ramp(c) for e, c in page_kit.ELEMENTS.items()},
        "colours": colours,
        "page": {"w": page_kit.PAGE_W, "h": page_kit.PAGE_H, "card": page_kit.CARD, "inset": page_kit.INSET,
                 "line": page_kit.LINE, "textDy": page_kit.TEXT_DY, "titleH": page_kit.TITLE_H, "icon": page_kit.ICON,
                 "iconLift": ICON_LIFT},
        "icons": icons,
        "icon": {"size": icon_kit.SIZE, "neutral": icon_kit.NEUTRAL, "hotMix": icon_kit.HOT_MIX,
                 "energyTones": icon_kit.ELEMENT_TONES, "neutralTones": icon_kit.NEUTRAL_TONES,
                 "stateTones": {state: icon_kit.state_tones(state) for state in icon_kit.STATES}},
        "book": book(),
    }


def main() -> None:
    check_ramp()
    OUT.mkdir(parents=True, exist_ok=True)
    script = "\n".join((HERE / "view" / name).read_text() for name in SCRIPTS)
    embedded = json.dumps(data(), ensure_ascii=False).replace("</", "<\\/")   # no closing tag inside the script
    page = (HERE / "view/review.html").read_text().replace("__DATA__", embedded)
    (OUT / "review.html").write_text(page.replace("__SCRIPT__", script))
    print(f"review -> {OUT / 'review.html'}")


if __name__ == "__main__":
    main()
