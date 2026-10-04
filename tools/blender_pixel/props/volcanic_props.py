"""Basalt and slag as world props for the ash fields in the binding C+ look
(fragment mobs brief and roadmap A4.9: "basalt and slag props"; user
2026-10-03 on mockups: basalt column clusters tall and low, toppled columns,
slag boulders with and without embers, a slag heap and a spatter cone; all
self-modelled, at most 10k triangles per prop).

    python3 tools/blender_pixel/props/volcanic_props.py build [--post-only] [--review-only] [--only id,id]

Models: `volcanic_models.py` (Blender side). Patterns (`source/tex/`, written
here): two basalt tones with fine upright streaks and the columns' cross
joints, two slag tones with pores and rust. Build steps, outputs and the
prop table's fields: `prop_sets.py`.
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import prop_sets  # noqa: E402
import volcanic_models as models  # noqa: E402

SET = prop_sets.PropSet("volcanic", "volc", "tools/blender_pixel/props/volcanic_props.py")
# Patterns: 64 px per 2 m (models.STONE_METRES).
PATTERN_PX = 64
# Basalt: the tone of Gaiathyr's basalt columns (user 2026-10-03: "the same
# as in Gaiathyr's attack"; his FX band `basalt` in character.json), a dark
# grey with a faint violet cast, and a darker second tone. It takes the C+
# hewn ramp and the ash cap.
BASALT = (84, 82, 96)
BASALT_B = (70, 68, 82)
STREAK_TONE = (-8, 7)     # luma steps of the upright streaks
STREAK_SHARE = 0.35       # share of the pattern's columns that carry a streak
JOINT_EVERY = (10, 20)    # px between a column's cross joints
JOINT_STEP = (6, 9)       # px from one run of joints to the next, across
JOINT_PX = (3, 7)         # a joint's length
JOINT_TONE = -26
# Slag: black-brown with dark pores and rust patches.
SLAG = (62, 50, 50)
SLAG_B = (50, 42, 44)
PORES = 70                # per pattern
PORE_TONE = -22
PORE_RIM = 10
RUST = (96, 58, 44)
RUST_PATCHES = 5
RUST_PX = (2, 4)
RUST_FILL = 0.7           # share of a rust patch's pixels that rust
# Ember slag: cracks in the ember colour (models.EMBER), random walks
# EMBER_WIDTH px wide, turning with CRACK_TURN per step; they and the vents
# keep their colour and glow (the `glow` spec of prop_sets).
CRACK_DIRECTIONS = ((1, 0), (0, 1), (1, 1), (1, -1))
CRACK_TURN = 0.35
EMBER_CRACKS = 5
EMBER_STEPS = (14, 30)
EMBER_WIDTH = 2
# The ash fields only (their cap: ash dust on the basalt's up faces).
CAPS = ["ash"]
EMBER_GLOW = 0.8
# Three turns per prop, never mirrored (as the woodland set, user 2026-10-02).
YAWS = [0.0, 120.0, 240.0]
ROCK = {"stylise": "rock", "category": "rock", "caps": CAPS, "yaws": YAWS}
# Dissolved basalt columns yield basalt, slag stone like every rock (user 2026-10-04).
BASALT_MATTER = {"matter": "basalt"}
EMBERS = {"glow": {"colours": [models.EMBER], "strength": EMBER_GLOW, "unlit": True}}


def _prop(weight: int, **spec) -> dict:
    return {**ROCK, "cap_weights": {"ash": weight}, **spec}


# Scatter weights per turn (user 2026-10-03: basalt and slag replace half of
# the ash fields' rocks): together 189, beside the 190 of the rocks and
# crystals there (world_props.ROCKS_LIKE); the tall columns and the cone are
# the rarer landmarks.
PROPS = {
    "basalt_tall": _prop(8, solids=[(0.0, 0.0, *models.TALL_SOLID)], **BASALT_MATTER),
    "basalt_low": _prop(10, solids=[(0.0, 0.0, *models.LOW_SOLID)], **BASALT_MATTER),
    "basalt_fallen": _prop(9, **BASALT_MATTER),
    "slag_boulder": _prop(10, **EMBERS),
    "slag_boulder_cold": _prop(10),
    "slag_heap": _prop(10, footprint=None, **EMBERS),
    "slag_cone": _prop(6, solids=[(0.0, 0.0, *models.CONE_SOLID)], **EMBERS),
}


# --------------------------------------------------------------------------
# System Python: the patterns

def basalt_pattern(base: tuple, salt: str):
    """Fine upright streaks and short dark cross joints; tiles."""
    from PIL import Image
    rnd = random.Random(salt)
    image = Image.new("RGB", (PATTERN_PX, PATTERN_PX), base)
    for x in range(PATTERN_PX):
        if rnd.random() < STREAK_SHARE:
            tone = prop_sets.shade(base, rnd.randint(*STREAK_TONE))
            for y in range(PATTERN_PX):
                image.putpixel((x, y), tone)
    dark = prop_sets.shade(base, JOINT_TONE)
    for x0 in range(0, PATTERN_PX, rnd.randint(*JOINT_STEP)):
        y = rnd.randrange(PATTERN_PX)
        while y < PATTERN_PX * 2:
            for x in range(x0, x0 + rnd.randint(*JOINT_PX)):
                image.putpixel((x % PATTERN_PX, (y + rnd.choice((0, 0, 1))) % PATTERN_PX), dark)
            y += rnd.randint(*JOINT_EVERY)
    return image


def slag_pattern(base: tuple, salt: str):
    """Dark pores with a lit lower rim and a few rust patches; tiles."""
    from PIL import Image
    rnd = random.Random(salt)
    image = Image.new("RGB", (PATTERN_PX, PATTERN_PX), base)
    for _ in range(RUST_PATCHES):
        cx, cy, radius = rnd.randrange(PATTERN_PX), rnd.randrange(PATTERN_PX), rnd.randint(*RUST_PX)
        for dy in range(-radius, radius + 1):
            for dx in range(-radius, radius + 1):
                if dx * dx + dy * dy <= radius * radius and rnd.random() < RUST_FILL:
                    image.putpixel(((cx + dx) % PATTERN_PX, (cy + dy) % PATTERN_PX), RUST)
    for _ in range(PORES):
        x, y = rnd.randrange(PATTERN_PX), rnd.randrange(PATTERN_PX)
        image.putpixel((x, y), prop_sets.shade(base, PORE_TONE))
        image.putpixel(((x + 1) % PATTERN_PX, y), prop_sets.shade(base, PORE_TONE))
        image.putpixel((x, (y + 1) % PATTERN_PX), prop_sets.shade(base, PORE_RIM))
    return image


def ember_pattern(base: tuple, salt: str):
    """Slag with glowing cracks: the slag pattern crossed by ember-coloured
    random walks; tiles."""
    rnd = random.Random(salt)
    image = slag_pattern(base, salt)
    for _ in range(EMBER_CRACKS):
        x, y = rnd.randrange(PATTERN_PX), rnd.randrange(PATTERN_PX)
        dx, dy = rnd.choice(CRACK_DIRECTIONS)
        for _ in range(rnd.randint(*EMBER_STEPS)):
            for w in range(EMBER_WIDTH):
                image.putpixel(((x + w * abs(dy)) % PATTERN_PX, (y + w * abs(dx)) % PATTERN_PX), models.EMBER)
            if rnd.random() < CRACK_TURN:
                dx, dy = rnd.choice(CRACK_DIRECTIONS)
            x, y = x + dx, y + dy
    return image


def write_textures() -> None:
    folder = SET.source / "tex"
    folder.mkdir(parents=True, exist_ok=True)
    basalt_pattern(BASALT, "basalt").save(folder / "basalt.png")
    basalt_pattern(BASALT_B, "basalt_b").save(folder / "basalt_b.png")
    slag_pattern(SLAG, "slag").save(folder / "slag.png")
    slag_pattern(SLAG_B, "slag_b").save(folder / "slag_b.png")
    ember_pattern(SLAG, "slag_ember").save(folder / "slag_ember.png")


def main() -> None:
    if "--blender-models" in sys.argv:
        models.build(SET)
        return
    prop_sets.build(SET, PROPS, __file__, write_textures)


if __name__ == "__main__":
    main()
