"""The boss rooms' props in the binding C+ look (A4.8 boss rooms BR7/BR8,
Documentation/plan/boss-rooms.md; ids, footprints and heights from
`BossRoomKit.PROPS`): the shared kit first, the earth and flame rooms' own
pieces after it. All self-modelled, at most 10k triangles per prop; placed
by BossRoom, never scattered (no biome weights).

    python3 tools/blender_pixel/props/bossroom_props.py build [--post-only] [--review-only] [--only id,id]

Models: `bossroom_models.py` (Blender side). Patterns (`source/tex/`,
written here): two cave stone tones with blotches and cracks, basalt, iron.
Build steps, outputs and the prop table's fields: `prop_sets.py`.
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bossroom_models as models  # noqa: E402
import prop_sets  # noqa: E402

SET = prop_sets.PropSet("bossroom", "boss", "tools/blender_pixel/props/bossroom_props.py")
PATTERN_PX = 64
# The cave's rock tones (warm grey, as the chamber placeholders' colours).
STONE = (112, 104, 94)
STONE_B = (96, 90, 84)
BASALT = (66, 64, 76)
BASALT_B = (56, 54, 66)
IRON = (62, 56, 54)
BLOTCHES = 14
BLOTCH_PX = (3, 6)
BLOTCH_TONE = (8, 12)
CRACKS = 4
CRACK_PX = (5, 10)
CRACK_TONE = 34
STREAK_SHARE = 0.3
STREAK_TONE = (-8, 6)
RUNE_GLOW = 0.8
# Three turns per prop, never mirrored; round flat pieces need one.
YAWS = [0.0, 120.0, 240.0]
FLAT_YAWS = [0.0]
STONE_PROP = {"stylise": "rock", "category": "ruin", "yaws": YAWS}
RUNES = {"glow": {"colours": [models.RUNE], "strength": RUNE_GLOW, "unlit": True}}
CRYSTAL = {"glow": {"colours": [models.CRYSTAL], "strength": RUNE_GLOW}}
AMBER = {"glow": {"colours": [models.AMBER], "strength": RUNE_GLOW}}
EMBERS = {"glow": {"colours": [models.EMBER], "strength": RUNE_GLOW, "unlit": True}}
# The fallen menhir lies along BossRoom's `turn`: eight turns to pick from;
# the stone head always looks out of the far side towards the camera.
LYING_YAWS = [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]
# Flat pieces lie on the ground: their measured footprint is the ground quad.
FLAT = {**STONE_PROP, "flat": True, "yaws": FLAT_YAWS}
LOOSE = {**STONE_PROP, "footprint": None}
# Light pieces rock when a body touches them, heavy stone stays still (user
# 2026-10-26; catalogue category "ruin" is rigid, "prop" answers a touch).
LIGHT_PIECE = {"category": "prop"}

PROPS = {
    "rune_circle": {**FLAT, **RUNES},
    "rune_circle_cold": dict(FLAT),
    "seal_earth": {**STONE_PROP, **RUNES},
    "seal_flame": {**STONE_PROP, **RUNES},
    "seal_empty": dict(STONE_PROP),
    "stone_pillar_a": dict(STONE_PROP),
    "stone_pillar_b": dict(STONE_PROP),
    "shrine": {**STONE_PROP, **RUNES},
    "brazier_cold": {**STONE_PROP, **LIGHT_PIECE},
    "pale_crystal": {**STONE_PROP, **CRYSTAL, **LIGHT_PIECE},
    "rubble_a": {**LOOSE, **LIGHT_PIECE},
    "rubble_b": {**LOOSE, **LIGHT_PIECE},
    "dead_heap": dict(STONE_PROP),
    # BR8 earth
    "menhir_a": dict(STONE_PROP),
    "menhir_b": dict(STONE_PROP),
    "menhir_c": dict(STONE_PROP),
    "menhir_fallen": {**STONE_PROP, "yaws": LYING_YAWS},
    "stone_head": {**STONE_PROP, "yaws": FLAT_YAWS},
    "amber_cluster": {**STONE_PROP, **AMBER, **LIGHT_PIECE},
    "stalactite_stub_a": {**STONE_PROP, **LIGHT_PIECE},
    "stalactite_stub_b": {**STONE_PROP, **LIGHT_PIECE},
    "scree_a": dict(FLAT),
    "scree_b": dict(FLAT),
    # BR8 flame
    "basalt_column_a": dict(STONE_PROP),
    "basalt_column_b": dict(STONE_PROP),
    "basalt_column_c": dict(STONE_PROP),
    "basalt_dais": {**FLAT, "flat": False, "footprint": None},
    "obsidian_shard_a": {**STONE_PROP, **LIGHT_PIECE},
    "obsidian_shard_b": {**STONE_PROP, **LIGHT_PIECE},
    "lava_crust_a": {**FLAT, **EMBERS},
    "lava_crust_b": {**FLAT, **EMBERS},
    "lava_vent": {**STONE_PROP, **EMBERS},
}


def stone_pattern(base: tuple, salt: str):
    """Blotches and thin dark cracks; tiles."""
    from PIL import Image
    rnd = random.Random(salt)
    image = Image.new("RGB", (PATTERN_PX, PATTERN_PX), base)
    for _ in range(BLOTCHES):
        cx, cy, radius = rnd.randrange(PATTERN_PX), rnd.randrange(PATTERN_PX), rnd.randint(*BLOTCH_PX)
        tone = prop_sets.shade(base, rnd.choice((-1, 1)) * rnd.randint(*BLOTCH_TONE))
        for dy in range(-radius, radius + 1):
            for dx in range(-radius, radius + 1):
                if dx * dx + dy * dy <= radius * radius:
                    image.putpixel(((cx + dx) % PATTERN_PX, (cy + dy) % PATTERN_PX), tone)
    dark = prop_sets.shade(base, -CRACK_TONE)
    for _ in range(CRACKS):
        x, y = rnd.randrange(PATTERN_PX), rnd.randrange(PATTERN_PX)
        dx, dy = rnd.choice(((1, 0), (0, 1), (1, 1), (1, -1)))
        for _ in range(rnd.randint(*CRACK_PX)):
            image.putpixel((x % PATTERN_PX, y % PATTERN_PX), dark)
            x, y = x + dx, y + dy + rnd.choice((0, 0, 1))
    return image


def streak_pattern(base: tuple, salt: str):
    """Fine upright streaks (basalt, forged iron); tiles."""
    from PIL import Image
    rnd = random.Random(salt)
    image = Image.new("RGB", (PATTERN_PX, PATTERN_PX), base)
    for x in range(PATTERN_PX):
        if rnd.random() < STREAK_SHARE:
            tone = prop_sets.shade(base, rnd.randint(*STREAK_TONE))
            for y in range(PATTERN_PX):
                image.putpixel((x, y), tone)
    return image


def write_textures() -> None:
    folder = SET.source / "tex"
    folder.mkdir(parents=True, exist_ok=True)
    stone_pattern(STONE, "stone").save(folder / "stone.png")
    stone_pattern(STONE_B, "stone_b").save(folder / "stone_b.png")
    streak_pattern(BASALT, "basalt").save(folder / "basalt.png")
    streak_pattern(IRON, "iron").save(folder / "iron.png")
    streak_pattern(BASALT_B, "basalt_b").save(folder / "basalt_b.png")


def main() -> None:
    if "--blender-models" in sys.argv:
        models.build(SET)
        return
    prop_sets.build(SET, PROPS, __file__, write_textures)


if __name__ == "__main__":
    main()
