"""Ruins as world props in the binding C+ look (user 2026-10-01: pillar kit
with rubble, free-standing arch, rune gate on a paved plaza with crystal
pedestals, ruined walls; all self-modelled, at most 10k triangles per prop).

    python3 tools/blender_pixel/props/ruin_props.py build [--post-only] [--review-only] [--only id,id]

Models: `ruin_models.py` (Blender side). Patterns (`source/tex/`, written
here): two stone tones with blotches and cracks, the dark ornament panel,
moss and ivy. Build steps, outputs and the prop table's fields:
`prop_sets.py`.
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import prop_sets  # noqa: E402
import ruin_models as models  # noqa: E402

SET = prop_sets.PropSet("ruins", "ruin", "tools/blender_pixel/props/ruin_props.py")
# Patterns: 64 px per 2 m for stone and plants, 16 px per 0.5 m for the panel
# (models.STONE_METRES, models.PANEL_METRES).
STONE_PX = 64
PANEL_PX = 16
# Stone base tones (the C+ ramp adds navy shadows and warm lights).
STONE = prop_sets.wp.RUIN_STONE
STONE_B = (86, 98, 132)
PANEL = (58, 66, 96)
PANEL_MOTIF = (104, 118, 150)
MOSS = (78, 124, 66)
IVY = (58, 108, 70)
BLOTCHES = 16             # per stone pattern
BLOTCH_PX = (3, 6)
BLOTCH_TONE = (10, 14)    # luma steps a blotch differs by
CRACKS = 5
CRACK_PX = (5, 11)
CRACK_TONE = 40
# Caps take this share of the up faces: hewn tops keep showing their stone.
CAP_SHARE = 0.6
# Orientations per prop (user 2026-10-01: four real turns, never mirrored);
# an intact pillar looks the same every quarter turn.
YAWS = [0.0, 45.0, 90.0, 135.0]
SQUARE_YAWS = [0.0, 45.0]
# Stone colour by biome (user 2026-10-01): blue-grey under the moss, swamp
# and snow caps (and the magic biome's violet moss, user 2026-10-02), the
# game's stone tones in stone, desert and ash.
GREY_CAPS = ("bare", "sand", "ash")
# Protected (user 2026-10-01): category "ruin" yields no matter.
STONE_PROP = {"stylise": "rock", "category": "ruin", "caps": prop_sets.ALL_CAPS, "grey_caps": GREY_CAPS,
              "cap_share": CAP_SHARE, "yaws": YAWS}
OVERGROWN = ("moss", "swamp", prop_sets.MAGIC)
# A gate leg's collider: its pillar and most of the plinth's overhang (m).
GATE_LEG = models.GATE_PILLAR + 0.1


def _overgrown(name: str, solids: list) -> dict:
    return {**STONE_PROP, "solids": solids, "objects": {cap: f"ruins_{name}_green" for cap in OVERGROWN}}


def _wall(kind: str) -> list:
    return [(0.0, 0.0, 2 * models.WALL_HALF[kind], models.WALL_DEPTH)]


def _pillar(size: str, state: str) -> dict:
    width = models.BASE[0][0] if size != "short" else models.SHAFT
    return {**STONE_PROP, "solids": [(0.0, 0.0, width, width)], "yaws": SQUARE_YAWS if state == "intact" else YAWS}


PROPS = {
    **{name: _pillar(size, state) for name, (size, state) in models.PILLARS.items()},
    "rubble_a": {**STONE_PROP, "solids": [(0.0, 0.0, *models.RUBBLE_A_SOLID)]}, "rubble_b": {**STONE_PROP, "footprint": None},
    "rubble_c": {**STONE_PROP}, "rubble_d": {**STONE_PROP}, "rubble_e": {**STONE_PROP},
    "arch": _overgrown("arch", [(side * models.ARCH_LEG_X, 0.0, models.ARCH_OUTER - models.ARCH_INNER, models.ARCH_DEPTH)
                                for side in (-1, 1)]),
    "gate": _overgrown("gate", [(side * models.GATE_HALF, 0.0, GATE_LEG, GATE_LEG) for side in (-1, 1)]),
    "plaza": {**STONE_PROP, "footprint": [2 * models.PLAZA_RIM[1], 2 * models.PLAZA_RIM[1]], "flat": True, "cap_share": 0.2,
              "yaws": [0.0]},
    "pedestal": {**STONE_PROP, "solids": [(0.0, 0.0, *models.PEDESTAL_SOLID)]},
    "wall_long": _overgrown("wall_long", _wall("long")),
    "wall_window": _overgrown("wall_window", _wall("window")),
    "wall_low": {**STONE_PROP, "solids": _wall("low")},
    "wall_pier": {**STONE_PROP, "solids": [
        (0.0, 0.0, 2 * models.PIER_HALF, 2 * models.PIER_HALF),
        ((models.PIER_HALF + models.PIER_WALL) / 2, 0.0, models.PIER_WALL - models.PIER_HALF, models.WALL_DEPTH)]},
}


# --------------------------------------------------------------------------
# System Python: the patterns

def stone_pattern(base, salt: str):
    """Blotches a tone lighter or darker and a few dark cracks; tiles."""
    from PIL import Image
    rnd = random.Random(salt)
    image = Image.new("RGB", (STONE_PX, STONE_PX), base)
    for _ in range(BLOTCHES):
        cx, cy, radius = rnd.randrange(STONE_PX), rnd.randrange(STONE_PX), rnd.randint(*BLOTCH_PX)
        tone = prop_sets.shade(base, rnd.choice((-1, 1)) * rnd.randint(*BLOTCH_TONE))
        for dy in range(-radius, radius + 1):
            for dx in range(-radius, radius + 1):
                if dx * dx + dy * dy <= radius * radius:
                    image.putpixel(((cx + dx) % STONE_PX, (cy + dy) % STONE_PX), tone)
    dark = prop_sets.shade(base, -CRACK_TONE)
    for _ in range(CRACKS):
        x, y = rnd.randrange(STONE_PX), rnd.randrange(STONE_PX)
        for _ in range(rnd.randint(*CRACK_PX)):
            for dx in (0, 1):
                image.putpixel(((x + dx) % STONE_PX, y % STONE_PX), dark)
            x += rnd.choice((-1, 0, 1, 1))
            y += rnd.choice((0, 1, 1))
    return image


def panel_pattern():
    """The recessed ornament band: a chain of diamonds down the middle
    (pattern column 0, the pillar's centre line)."""
    from PIL import Image
    image = Image.new("RGB", (PANEL_PX, PANEL_PX), PANEL)
    for y in range(PANEL_PX):
        reach = 2 - abs(y % 8 - 3) if y % 8 < 7 else -1
        for dx in range(-reach, reach + 1):
            image.putpixel((dx % PANEL_PX, y), PANEL_MOTIF)
    return image


def write_textures() -> None:
    folder = SET.source / "tex"
    folder.mkdir(parents=True, exist_ok=True)
    stone_pattern(STONE, "stone").save(folder / "stone.png")
    stone_pattern(STONE_B, "stone_b").save(folder / "stone_b.png")
    prop_sets.leaf_pattern(MOSS, "moss", STONE_PX).save(folder / "moss.png")
    prop_sets.leaf_pattern(IVY, "ivy", STONE_PX).save(folder / "ivy.png")
    panel_pattern().save(folder / "panel.png")


def main() -> None:
    if "--blender-models" in sys.argv:
        models.build(SET)
        return
    prop_sets.build(SET, PROPS, __file__, write_textures)


if __name__ == "__main__":
    main()
