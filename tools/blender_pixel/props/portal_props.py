"""Element portals as world props in the binding C+ look (user 2026-10-20:
dungeon entrances after the alpha release, one per element, on the ruins'
rune gate grown to about 5 x 4.6 m; the element grown into the stone and its
veil in the opening as a shader mask; the posts' glyphs a key-colour mask the
shader tints; the keystone carries the game's element symbol; the pilot is
earth and flame, the other six follow the user's review).

    python3 tools/blender_pixel/props/portal_props.py build --review-only

Models: `portal_models.py` (Blender side). Patterns (`source/tex/`, written
here): the ruins' two stone tones and ornament panel (`ruin_props`), plus
`sigils.json`, the element symbols' pixel rows read from the UI's symbol
atlas. Placement in the game is a later package: until then a build runs
with --review-only (sprites and sheet in build/props/portals/review/ only).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import portal_models as models  # noqa: E402
import prop_sets  # noqa: E402
import ruin_props  # noqa: E402

SET = prop_sets.PropSet("portals", "portal", "tools/blender_pixel/props/portal_props.py")
SYMBOLS = prop_sets.REPO / "game/assets/runtime/ui/element_symbols/v1"
SYMBOL_SIZE = "large"
SYMBOL_ALPHA = 128        # a symbol pixel at or above this alpha is part of it
SYMBOL_DARK_SHARE = 0.3   # its darkest share is the carved contour, the rest glows
# Glowing faces: the veins and the keystone's symbol keep their flat colour,
# unshaded; the glyphs (KEY) and the opening (VEIL_KEY) are shader masks.
GLOW_STRENGTH = 1.0
# A post's collider: the post with its base block's overhang (m).
POST_SOLID = models.POST + 2 * models.POST_SKIRT

PROPS = {
    element: {"stylise": "rock", "category": "ruin", "yaws": [0.0],
              "solids": [(side * models.POST_X, 0.0, POST_SOLID, POST_SOLID) for side in (-1, 1)],
              "glow": {"colours": models.glow_colours(element), "strength": GLOW_STRENGTH, "unlit": True},
              "veil": True}
    for element in models.PILOT
}


def sigil_rows() -> dict:
    """Per element the symbol's pixels as runs [row, first x, last x, lit]: lit
    runs are the symbol's lighter tones (they glow), the others its dark
    contour (carved into the keystone)."""
    from PIL import Image
    index = json.loads((SYMBOLS / "index.json").read_text())
    atlas = Image.open(SYMBOLS / "element.png").convert("RGBA")
    out = {}
    for element, rects in index["symbols"].items():
        x0, y0, w, h = rects[SYMBOL_SIZE]
        pixels = {(x, y): atlas.getpixel((x0 + x, y0 + y)) for y in range(h) for x in range(w)}
        solid = {p: c for p, c in pixels.items() if c[3] >= SYMBOL_ALPHA}
        lumas = sorted(prop_sets.wp.luma(c[:3]) for c in solid.values())
        limit = lumas[int(len(lumas) * SYMBOL_DARK_SHARE)] if lumas else 0.0
        rows = []
        for y in range(h):
            run, lit = None, None
            for x in range(w + 1):
                c = solid.get((x, y))
                cls = None if c is None else prop_sets.wp.luma(c[:3]) >= limit
                if cls != lit and run is not None:
                    rows.append([y, run, x - 1, lit])
                    run = None
                if cls is not None and run is None:
                    run = x
                lit = cls
        out[element] = {"size": w, "rows": rows}
    return out


def write_textures() -> None:
    folder = SET.source / "tex"
    folder.mkdir(parents=True, exist_ok=True)
    ruin_props.stone_pattern(ruin_props.STONE, "stone").save(folder / "stone.png")
    ruin_props.stone_pattern(ruin_props.STONE_B, "stone_b").save(folder / "stone_b.png")
    ruin_props.panel_pattern().save(folder / "panel.png")
    (folder / "sigils.json").write_text(json.dumps(sigil_rows(), indent=1) + "\n")


def main() -> None:
    if "--blender-models" in sys.argv:
        models.build(SET)
        return
    if "--review-only" not in sys.argv:
        raise SystemExit("the portals are not placed in the game yet: build with --review-only")
    prop_sets.build(SET, PROPS, __file__, write_textures)


if __name__ == "__main__":
    main()
