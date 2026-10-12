"""Self-modelled trees, stumps and the berry bush as world props (tree
rework, user 2026-10-02: own Blender models, no triangle limit; slim
conifers, round and lobed broadleaf trees, young trees, a blue-green egg
tree, a pink weeping tree, a birch, a palm, bare trees, charred stumps, a
berry bush; every model in three turns, never mirrored).

    python3 tools/blender_pixel/props/tree_props.py build [--post-only] [--review-only] [--only id,id]

Models: `tree_models.py` (Blender side). Patterns (`source/tex/`, written
here): bark with furrows and a lit ridge beside them, a birch's dark marks,
a palm's rings, a charred trunk's cracked blocks; leaves in three tones per
tree (the palm: two), each a pattern of overlapping leaf scales. Post: the trees' crown look
(`tree_look.py`, with a tone step from the leaf pattern); build steps,
outputs and the prop table's fields: `prop_sets.py`. Scatter weights: the
props name their biomes, `world_props.share_pack_weights` shares each
biome's tree and bush weight among all trees and bushes there.
"""
from __future__ import annotations

import random
import sys
from pathlib import Path
from typing import TYPE_CHECKING

sys.path.insert(0, str(Path(__file__).resolve().parent))
import prop_sets  # noqa: E402
import tree_look  # noqa: E402
import world_props as wp  # noqa: E402

if TYPE_CHECKING:
    from PIL import Image

SET = prop_sets.PropSet("woodland", "wood", "tools/blender_pixel/props/tree_props.py")
# Bark patterns: 64 px per BARK_METRES (about one pattern pixel per sprite
# pixel); base colour and kind per material.
BARK_PX = 64
BARK_METRES = 2.6
BARKS = {
    "bark": ((104, 72, 50), "furrow"), "bark_dark": ((78, 52, 40), "furrow"), "bark_lilac": ((168, 160, 196), "furrow"),
    "bark_pale": ((214, 208, 198), "birch"), "bark_palm": ((150, 108, 70), "rings"), "bark_char": ((40, 36, 44), "char"),
}
# Tone steps of the bark kinds (luma steps on the base colour).
FURROW_TONES = (-30, -20)
RIDGE_TONE = 14           # the lit edge beside a furrow
FURROW_GAP_PX = (4, 7)    # furrows stand this far apart
FURROW_BREAK = 0.05       # chance per row that a furrow pauses ...
FURROW_BREAK_PX = (2, 5)  # ... for this many rows
FURROW_SWAY = 0.18        # chance per row that it steps a pixel sideways
CHAR_CRACK = -14
CHAR_RIDGE = 20
ASH_FLECKS = (26, 40)     # pale ash on the charred blocks
ASH_FLECKS_PER_ROW = 2
ASH_FLECK = ((0, 0), (1, 0), (0, 1))
CHAR_ROW_PX = 5           # cross cracks every this many rows ...
CHAR_ROW_SHARE = 0.6      # ... along this share of the row
BIRCH_STREAK = -16
BIRCH_STREAK_PX = 5       # faint streaks every this many columns ...
BIRCH_STREAK_SHARE = 0.5  # ... along this share of the column
BIRCH_MARK = (60, 54, 58)
BIRCH_MARK_PX = (3, 9)    # a mark's length
BIRCH_MARKS_PER_ROW = 1.5
RING_PX = 5
RING_TONES = (-34, 16)    # a palm ring and the lit rim under it
RING_NICK = -18
RING_NICK_PX = 3
BARK_STEPS = {"furrow": FURROW_TONES + (RIDGE_TONE,), "char": (CHAR_CRACK, CHAR_RIDGE) + ASH_FLECKS,
              "birch": (BIRCH_STREAK,), "rings": RING_TONES + (RING_NICK,)}
# Leaf patterns: LEAF_PX per LEAF_METRES (pattern pixels a little larger
# than sprite pixels); base colour per material: main, dark (_b), light (_c).
LEAF_PX = 112
LEAF_METRES = 5.6
LEAVES = {
    "needle": (36, 112, 98), "needle_b": (30, 94, 90), "needle_c": (58, 138, 108),
    "leaf": (64, 148, 70), "leaf_b": (44, 118, 76), "leaf_c": (104, 176, 74),
    "leaf_oak": (58, 140, 84), "leaf_oak_b": (40, 110, 82), "leaf_oak_c": (92, 166, 86),
    "leaf_teal": (70, 150, 150), "leaf_teal_b": (52, 112, 136), "leaf_teal_c": (112, 186, 168),
    "leaf_pink": (232, 160, 202), "leaf_pink_b": (204, 124, 180), "leaf_pink_c": (246, 196, 222),
    "leaf_birch": (128, 176, 70), "leaf_birch_b": (96, 150, 70), "leaf_birch_c": (164, 200, 84),
    "leaf_bush": (60, 136, 66), "leaf_bush_b": (40, 104, 70), "leaf_bush_c": (96, 164, 72),
    "leaf_palm": (150, 190, 60), "leaf_palm_b": (108, 160, 58),
}
# A leaf scale: width and row height (px), how steeply its edge falls from
# the sides to its tip, the tones of its lit rim, the shadow under it and
# the scales' own variation.
SCALE_PX = (8, 7)
SCALE_SLOPE = 1.4
SCALE_LIGHT = 26
SCALE_DARK = -30
SCALE_VARY = (0, 0, 0, 10, -10)
BERRY = (236, 132, 40)
FLAT = {"berry": BERRY}

# Three turns per model (user 2026-10-02), each its own sprite with its own light.
YAWS = [0.0, 120.0, 240.0]
# Looks: the reworked trees' looks (tree_look.LOOKS) with the models' own
# colours kept, a tone step from the leaf pattern and the trunk's colours
# found apart from the crown's.
OWN = {"lift": tree_look.PLAIN, "texture": True, "colours": 3, "bark_clusters": 4}
LEAFY = {**tree_look.LOOKS["leaf"], **OWN}
NO_CROWN = 1.01           # a "crown_from" above the whole tree: nothing is foliage
LOOKS = {
    "conifer": {**tree_look.LOOKS["conifer"], **OWN},
    "leaf": LEAFY,
    # Blue-green and pink leaves: hardly any hue swing, or they turn green and salmon.
    "soft": {**LEAFY, "ramp": 0.3},
    "weeping": {**LEAFY, "ramp": 0.3, "form": 0.5, "up": 0.4, "cuts": (0.22, 0.52, 0.82)},
    "palm": {**LEAFY, "ramp": 0.5, "form": 0.15, "colours": 2},
    "bush": {**LEAFY, "form": 0.3, "accents": [BERRY]},
    "bare": {**LEAFY, "crown_from": NO_CROWN},
}
TREE = {"stylise": "tree", "category": "tree", "yaws": YAWS, "wind": wp.WIND["tree"],
        "depth_strength": wp.DEPTH_STRENGTH["tree"]}
BUSH = {"stylise": "bush", "category": "bush", "yaws": YAWS, "wind": wp.WIND["bush"],
        "depth_strength": wp.DEPTH_STRENGTH["bush"]}
STIFF_WIND = 0.2          # bare trees hardly sway
# The ash fields have no pack trees to share a weight with: a stump turn's
# own weight (user 2026-10-02: about one prop in six there is a stump; the
# rocks and crystals weigh 190 together, basalt and slag 189 since
# 2026-10-03, volcanic_props.py).
ASH_WEIGHT = 8


def bark_tones(bark: str) -> list[tuple]:
    """Every tone of a bark material's pattern: the trunk's colours for the look."""
    base, kind = BARKS[bark]
    return [base] + [prop_sets.shade(base, step) for step in BARK_STEPS[kind]] + ([BIRCH_MARK] if kind == "birch" else [])


def _prop(kind: dict, look: str, bark: str | None, biomes: tuple, weight: int = 1, **more) -> dict:
    """A prop in `biomes` (weight 1 names a biome: world_props.share_pack_weights sets the weight there)."""
    return {**kind, "look": {**LOOKS[look], "bark_tones": bark_tones(bark) if bark else []},
            "biomes": {biome: weight for biome in biomes}, **more}


# Biomes: user 2026-10-02 (no prop biome is a beach: the palm stands in the
# desert). The birch took the place of bp_tree_05, the bare trees of
# bp_tree_15 and 16, the berry bush of bp_bush_44 (world_props.TREES, BUSHES).
PROPS = {
    "conifer_slim_a": _prop(TREE, "conifer", "bark_dark", ("forest", "stone")),
    "conifer_slim_b": _prop(TREE, "conifer", "bark_dark", ("forest", "stone")),
    "conifer_young": _prop(TREE, "conifer", "bark_dark", ("forest", "stone")),
    "broadleaf_round_a": _prop(TREE, "leaf", "bark", ("grass", "forest")),
    "broadleaf_oak_a": _prop(TREE, "leaf", "bark", ("grass", "forest")),
    "broadleaf_young": _prop(TREE, "leaf", "bark", ("grass", "forest")),
    "birch_a": _prop(TREE, "leaf", "bark_pale", ("grass", "forest")),
    "egg_tree": _prop(TREE, "soft", "bark", ("magic", "grove")),
    "weeping_a": _prop(TREE, "weeping", "bark_lilac", ("grove",)),
    "palm_a": _prop(TREE, "palm", "bark_palm", ("desert",)),
    "bare_a": _prop(TREE, "bare", "bark", ("stone", "desert", "swamp"), wind=STIFF_WIND),
    "bare_b": _prop(TREE, "bare", "bark", ("stone", "desert", "swamp"), wind=STIFF_WIND),
    # Stumps stay still when a body runs into them (user 2026-10-08).
    **{name: _prop(TREE, "bare", "bark_char", ("ash",), ASH_WEIGHT, wind=0.0, rigid=True)
       for name in ("charred_a", "charred_b", "charred_c")},
    "berry_bush_a": _prop(BUSH, "bush", None, ("grass", "forest", "swamp")),
    "berry_bush_b": _prop(BUSH, "bush", None, ("grass", "forest", "swamp")),
}


# --------------------------------------------------------------------------
# System Python: the patterns

def bark_pattern(base: tuple, kind: str, salt: str) -> Image.Image:
    """A bark pattern (tiles sideways): furrows with a lit ridge beside
    them, a birch's dark marks, a palm's rings, a charred trunk's cracked
    blocks with ash flecks."""
    from PIL import Image
    rnd = random.Random(salt)
    size = BARK_PX
    image = Image.new("RGB", (size, size), base)
    px = image.load()
    shade = prop_sets.shade
    if kind in ("furrow", "char"):
        crack, ridge = (FURROW_TONES, RIDGE_TONE) if kind == "furrow" else ((CHAR_CRACK,), CHAR_RIDGE)
        x = rnd.randrange(3)
        while x < size:
            column, gap = x, 0
            tone = shade(base, rnd.choice(crack))
            for y in range(size):
                if gap:
                    gap -= 1
                elif rnd.random() < FURROW_BREAK:
                    gap = rnd.randint(*FURROW_BREAK_PX)
                else:
                    column += rnd.choice((-1, 1)) if rnd.random() < FURROW_SWAY else 0
                    px[column % size, y] = tone
                    px[(column + 1) % size, y] = shade(base, ridge)
            x += rnd.randint(*FURROW_GAP_PX)
    if kind == "char":
        for y in range(rnd.randrange(CHAR_ROW_PX), size, CHAR_ROW_PX):
            for x in range(size):
                if rnd.random() < CHAR_ROW_SHARE:
                    px[x, (y + rnd.choice((0, 0, 1))) % size] = shade(base, CHAR_CRACK)
        for _ in range(size * ASH_FLECKS_PER_ROW):
            x, y = rnd.randrange(size), rnd.randrange(size)
            tone = shade(base, rnd.choice(ASH_FLECKS))
            for dx, dy in ASH_FLECK:
                px[(x + dx) % size, (y + dy) % size] = tone
    if kind == "birch":
        for x in range(0, size, BIRCH_STREAK_PX):
            for y in range(size):
                if rnd.random() < BIRCH_STREAK_SHARE:
                    px[(x + rnd.choice((0, 0, 1))) % size, y] = shade(base, BIRCH_STREAK)
        for _ in range(round(size * BIRCH_MARKS_PER_ROW)):
            x, y = rnd.randrange(size), rnd.randrange(size)
            for dx in range(rnd.randint(*BIRCH_MARK_PX)):
                for dy in range(rnd.choice((1, 2, 2))):
                    px[(x + dx) % size, (y + dy) % size] = BIRCH_MARK
    if kind == "rings":
        for y in range(0, size, RING_PX):
            for x in range(size):
                px[x, y] = shade(base, RING_TONES[0])
                px[x, (y + 1) % size] = shade(base, RING_TONES[1])
        for _ in range(size):
            x, y = rnd.randrange(size), rnd.randrange(size)
            for dy in range(RING_NICK_PX):
                px[x, (y + dy) % size] = shade(base, RING_NICK)
    return image


def scale_pattern(base: tuple, salt: str) -> Image.Image:
    """A leaf pattern: rows of overlapping pointed leaf scales, each with a
    lit rim at its tip and the shadow it casts on the row below; tiles."""
    from PIL import Image
    rnd = random.Random(salt)
    width, rise = SCALE_PX
    image = Image.new("RGB", (LEAF_PX, LEAF_PX), base)
    px = image.load()
    vary: dict = {}
    for y in range(LEAF_PX):
        for x in range(LEAF_PX):
            tone = 0
            # The scale of this row, then the one above reaching down into it.
            for up in (0, 1):
                row = y // rise - up
                across = x + (width // 2 if row % 2 else 0)
                below = y % rise + up * rise - ((rise - 1) - abs(across % width - (width - 1) / 2) * SCALE_SLOPE)
                if not up:
                    cell = (across // width % (LEAF_PX // width), row)
                    tone = vary.setdefault(cell, rnd.choice(SCALE_VARY))
                if -0.5 <= below < 0.5:
                    tone = SCALE_LIGHT
                elif 0.5 <= below < 1.5:
                    tone = SCALE_DARK
            px[x, y] = prop_sets.shade(base, tone)
    return image


def write_textures() -> None:
    folder = SET.source / "tex"
    folder.mkdir(parents=True, exist_ok=True)
    for name, (base, kind) in BARKS.items():
        bark_pattern(base, kind, name).save(folder / f"{name}.png")
    for name, base in LEAVES.items():
        scale_pattern(base, name).save(folder / f"{name}.png")


def main() -> None:
    if "--blender-models" in sys.argv:
        import tree_models
        tree_models.build(SET, BARK_METRES, FLAT, {name: LEAF_METRES for name in LEAVES})
        return
    prop_sets.build(SET, PROPS, __file__, write_textures)


if __name__ == "__main__":
    main()
