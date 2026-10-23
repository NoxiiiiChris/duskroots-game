"""Element portals as world props in the binding C+ look (user 2026-10-20:
dungeon entrances after the alpha release, one per element, on the ruins'
rune gate grown to about 5 x 4.6 m; the element grown into the stone and its
veil in the opening as a shader mask; the posts' glyphs a key-colour mask the
shader tints; the keystone carries the game's element symbol; earth and flame
were the pilot, the other six followed on the user's word of 2026-10-21).

    python3 tools/blender_pixel/props/portal_props.py build --review-only

Models: `portal_models.py` (Blender side). Patterns (`source/tex/`, written
here): the ruins' two stone tones and ornament panel (`ruin_props`), plus
`symbol_<element>.png`, the UI's element symbols cut 1:1 from their atlas
(the keystone's decal). Placement in the game is a later package: until then a build runs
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
import tree_props  # noqa: E402
import volcanic_props  # noqa: E402

SET = prop_sets.PropSet("portals", "portal", "tools/blender_pixel/props/portal_props.py")
SYMBOLS = prop_sets.REPO / "game/assets/runtime/ui/element_symbols/v1"
SYMBOL_SIZE = "large"
# Glowing faces: the veins keep their flat colour, unshaded, and the keystone's
# symbol (a decal) glows; the glyphs (KEY) and the opening (VEIL_KEY) are
# shader masks.
GLOW_STRENGTH = 1.0
DECOR_PATTERN_PX = 64     # leaf patterns per tile (stone and bark bring their own size)
# A post's collider: the post with its base block's overhang (m).
POST_SOLID = models.POST + 2 * models.POST_SKIRT

PROPS = {
    element: {"stylise": "rock", "category": "ruin", "yaws": [0.0],
              "solids": [(side * models.POST_X, 0.0, POST_SOLID, POST_SOLID) for side in (-1, 1)],
              "clusters": models.clusters(element),
              "glow": {"colours": models.glow_colours(element), "strength": GLOW_STRENGTH, "unlit": True},
              "veil": True,
              "decal": {"image": str(SET.source / "tex" / f"symbol_{element}.png"), "glow": True}}
    for element in models.ELEMENTS
}


def symbol_images() -> dict:
    """Per element the UI's large element symbol (the title book's detail), cut 1:1 from the atlas."""
    from PIL import Image
    index = json.loads((SYMBOLS / "index.json").read_text())
    atlas = Image.open(SYMBOLS / "element.png").convert("RGBA")
    images = {}
    for element in models.ELEMENTS:
        x0, y0, w, h = index["symbols"][element][SYMBOL_SIZE]
        images[element] = atlas.crop((x0, y0, x0 + w, y0 + h))
    return images


def decor_pattern(element: str, part: str):
    """The pattern of a textured decor material (models.TEXTURED) in its element's tone."""
    base, kind, salt = models.LOOKS[element][part], models.TEXTURED[part], f"portal_{element}_{part}"
    if kind == "stone":
        return ruin_props.stone_pattern(base, salt)
    if kind == "bark":
        return tree_props.bark_pattern(base, "furrow", salt)
    if kind == "facet":
        return volcanic_props.basalt_pattern(base, salt)
    return prop_sets.leaf_pattern(base, salt, DECOR_PATTERN_PX)


def material_colours() -> dict:
    """Every colour a material of each element can render in: its flat tone,
    or every pixel tone of its pattern."""
    colours = {}
    for element, look in models.LOOKS.items():
        for part, colour in look.items():
            if part in models.TEXTURED:
                image = decor_pattern(element, part)
                colours[f"{element}_{part}"] = {c for _, c in image.getcolors(image.width * image.height)}
            else:
                colours[f"{element}_{part}"] = {colour}
    return colours


def key_like_colours() -> list[str]:
    """Element materials the post would take for something else (must stay
    empty): a shader key (glyph, veil, decal), or a glowing vein when the
    material is not that vein."""
    clashes = []
    for name, tones in material_colours().items():
        element, part = name.split("_", 1)
        vein = models.LOOKS[element].get("vein")
        for colour in tones:
            if prop_sets.is_key(colour) or prop_sets.key_edge(colour) or prop_sets.is_veil(colour) \
                    or prop_sets.flat_match(colour, (prop_sets.DECAL_KEY,)) \
                    or (part != "vein" and part not in models.GLOWING.get(element, ())
                        and vein is not None and prop_sets.flat_match(colour, (vein,))):
                clashes.append(name)
                break
    return clashes


def write_textures() -> None:
    folder = SET.source / "tex"
    folder.mkdir(parents=True, exist_ok=True)
    ruin_props.stone_pattern(ruin_props.STONE, "stone").save(folder / "stone.png")
    ruin_props.stone_pattern(ruin_props.STONE_B, "stone_b").save(folder / "stone_b.png")
    ruin_props.panel_pattern().save(folder / "panel.png")
    for element, image in symbol_images().items():
        image.save(folder / f"symbol_{element}.png")
    for element, look in models.LOOKS.items():
        for part in look:
            if part in models.TEXTURED:
                decor_pattern(element, part).save(folder / f"{element}_{part}.png")


def main() -> None:
    if "--blender-models" in sys.argv:
        models.build(SET)
        return
    clashes = key_like_colours()
    if clashes:
        raise SystemExit(f"element colours look like a shader key: {', '.join(clashes)}")
    if "--review-only" not in sys.argv:
        raise SystemExit("the portals are not placed in the game yet: build with --review-only")
    prop_sets.build(SET, PROPS, __file__, write_textures)


if __name__ == "__main__":
    main()
