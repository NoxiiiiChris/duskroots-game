"""The title scene's props in the binding C+ look (user 2026-10-15: the scene of
the title's ChatGPT mockup rebuilt in Blender for depth; set aside by the user
the same day, the title uses the snapped ChatGPT pictures, these models stay
as unused assets, docs/pipeline/README.md "Title scene models"): the altar under the
codex, five floating rune stones, two rock pillar clusters for the corners
and the two floating islands of the far sky (`title_islands.py`).

    python3 tools/blender_pixel/props/title_props.py build --review-only [--post-only] [--only id,id]

Models: `title_models.py` (Blender side). Always `--review-only`: the title's
props are no world props, so they never enter `biome_props.json`; the
sprites land in `build/props/title/review/` and reach the game only after the
user's review (art integration fails closed). Patterns (`source/tex/`):
the ruins' stone patterns in the night's darker indigo.
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import prop_sets  # noqa: E402
import ruin_props  # noqa: E402
import title_islands as islands  # noqa: E402
import title_models as models  # noqa: E402

SET = prop_sets.PropSet("title", "title", "tools/blender_pixel/props/title_props.py")
# Stone tones of the night scene (the mockup's black-blue stone).
STONE = (48, 54, 88)
STONE_B = (40, 46, 76)
PANEL = (24, 28, 48)
STONE_PROP = {"stylise": "rock", "category": "ruin", "yaws": [0.0]}
# The islands' windows and water keep their flat colour, unlit (`_glow.png`);
# their stone, grass, roofs, needles and bark each keep a ramp of their own.
ISLAND_CLUSTERS = 12
ISLAND_PROP = {**STONE_PROP, "afloat": True, "clusters": ISLAND_CLUSTERS,
               "glow": {"colours": [islands.WINDOW, islands.WATER, islands.WATER_LIGHT], "strength": 1.0, "unlit": True}}
GRASS_PX = 24
ROOF_PX = 12
ROOF_ROW = 3              # shingle rows: a dark line every this many pixels
ROOF_LINE = -10
ROOF_JOINT = -6
PROPS = {
    "altar": {**STONE_PROP, "flat": True},
    **{f"stone_{k}": {**STONE_PROP, "afloat": True} for k in range(len(models.STONES))},
    **{name: {**STONE_PROP} for name in models.CLUSTERS},
    **{name: dict(ISLAND_PROP) for name in islands.ISLANDS},
}


def write_textures() -> None:
    folder = SET.source / "tex"
    folder.mkdir(parents=True, exist_ok=True)
    ruin_props.stone_pattern(STONE, "title_stone").save(folder / "stone.png")
    ruin_props.stone_pattern(STONE_B, "title_stone_b").save(folder / "stone_b.png")
    from PIL import Image
    Image.new("RGB", (ruin_props.PANEL_PX, ruin_props.PANEL_PX), PANEL).save(folder / "panel.png")
    prop_sets.leaf_pattern(islands.GRASS, "title_grass", GRASS_PX).save(folder / "grass.png")
    roof = Image.new("RGB", (ROOF_PX, ROOF_PX), islands.ROOF)
    for y in range(ROOF_PX):
        for x in range(ROOF_PX):
            row = y // ROOF_ROW
            if y % ROOF_ROW == ROOF_ROW - 1:
                roof.putpixel((x, y), prop_sets.shade(islands.ROOF, ROOF_LINE))
            elif (x + row * 2) % 4 == 0:
                roof.putpixel((x, y), prop_sets.shade(islands.ROOF, ROOF_JOINT))
    roof.save(folder / "roof.png")


def main() -> None:
    if "--blender-models" in sys.argv:
        models.build(SET)
        return
    if "build" in sys.argv and "--review-only" not in sys.argv:
        raise SystemExit("the title's props are built with --review-only (they are no world props)")
    prop_sets.build(SET, PROPS, __file__, write_textures)


if __name__ == "__main__":
    main()
