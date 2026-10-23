"""Self-modelled world prop sets (ruins, flora, woodland, volcanic): the shared build steps.

A set tool (`ruin_props.py`, `flora_props.py`, `tree_props.py`) writes its
patterns, models its props in Blender at real metric size (`model_kit.py`, at
most 10k triangles per prop; trees have no limit, user 2026-10-02), exports `art/blender/props/<set>/source/<set>_split.glb`
(+ `.json`) and hands its `PropSet` and prop table to `build`:

    python3 tools/blender_pixel/props/<set tool>.py build [--post-only] [--review-only] [--only id,id]

Render: `world_props.py`'s Blender pass (one view at the game camera's
elevation, 24 px/m, the model turned by the prop's `yaw`). Post: the binding
C+ look (`world_props.stylise`) per biome cap, outline and crop. Faces in the
key colour KEY become the crystal mask (rune glow, pedestal crystals): light
grey in the sprite, tinted and lit by the prop shader with the biome's element.

Writes `game/assets/runtime/world/props/<set>/<prefix>_<id>[_<cap>].png`
(+ `_n.png` normal map with view depth in alpha, `_crystal.png`,
`provenance.json`; `_r<k>` before the cap when a prop has several turns),
the catalogue entries in `biome_props.json` (status review) and the contact
sheet `build/props/<set>/sheet_<set>.png` (`prop_sheet.py`).
`--review-only` writes sprites and sheet to `build/props/<set>/review/` only.

Prop table, id -> spec:
  object     model object (default `<set>_<id>`)
  objects    {cap: object}: another model under some caps (overgrown variants)
  stylise    C+ category of `world_props.stylise` ("rock": stone, "bush": plants,
             "tree": a tree with a `look`)
  clusters   material colours the C+ look keeps apart (default: the
             category's, `world_props.CLUSTERS`); for props of many materials
  look       tree look values (`tree_look.stylise` instead of the C+ post: a
             crown lit from the upper left, no caps, no glow faces)
  category   catalogue category (`WorldPropCatalog.CATEGORIES`); a "tree"
             collides with its trunk, not its crown
  caps       biome caps, one sprite each (default: one sprite, no cap)
  grey_caps  caps under which hewn stone takes the game's stone tones
             (GREY_LOOK) instead of its own blue-grey
  cap_share  share of the up faces a cap may take (paving: sparse; default 1)
  capped     plants: the cap also settles on the plant's blue-grey parts (a
             blue blossom under the magic moss; default: only on hewn stone)
  dusted     plants: the cap settles on every up face (snow on leaves, sand
             and ash dust), `cap_share` of them; glowing faces stay free.
             True: under every cap of the prop; a list: under these caps only
  dust_free  dusted plants: [sRGB, ...], flat colours the cap leaves free
             too (blossoms)
  decal      {"image": png path, "glow": bool}: faces in DECAL_KEY mark where
             the image is pasted 1:1 (a keystone's element symbol); with glow
             its pixels join the glow mask
  veil       True: faces in VEIL_KEY are a portal's opening; they become the
             `_veil.png` mask the prop shader fills with the animated veil
  glow       {"colours": [sRGB, ...], "strength": s}: the faces in these
             flat colours keep their colour and glow (`_glow.png`, catalogue
             `glow_mask`, `glow_strength`: a plant's blossoms, slag's
             embers); with "unlit": True they show the flat colour itself,
             unshaded (embers)
  matter     rocks: the material a dissolved prop yields instead of stone
             (catalogue `matter`, MaterialRegistry.prop_yield)
  rigid      never answers a passing body (a stump, a log: heavy wood stays
             as still as a rock, user 2026-10-08; catalogue `rigid`)
  flat       lies on the ground (paving, catalogue `flat`: a walkable ground
             quad): no foot shading, tops a tone darker
  afloat     lies on the water (floating leaves): no foot, so its lowest
             parts keep their outline and tone
  yaws       model turns in degrees, one sprite each (default [0]: the front
             faces the camera). User 2026-10-01: props stand turned differently
             and their light stays true, so these sprites are never mirrored
             (catalogue `mirror` false)
  solids     collision boxes in the model's own frame, [(x, y, width, depth)]
             in metres: turned with every yaw (catalogue `colliders`)
  footprint  without solids: [width, depth] m along the screen axes (default:
             measured); None: not solid
  wind       sway strength (plants)
  depth_strength  share of the sprite's depth the lighting uses (default 1)
  layer      scatter layer (default main)
  water      water plants (layer "water"): {"habitat": "bank" | "afloat" |
             "bed", "depth": [low, high] m of water at its spot (default
             for "bed": from the model's height plus SUBMERGED_CLEAR_M, so
             the plant stays under the surface), "special": True for the
             plants of special waters only, "lying": True for leaves the
             game draws lying on the surface} (catalogue `habitat`,
             `water_depth_m`, `special_water`, `lying`)
  biomes     {biome: scatter weight} of the sprite without a cap (default
             none: placed, not scattered); main-layer trees and bushes only
             name their biomes, `world_props.share_pack_weights` sets the weights
  cap_weights  {cap: scatter weight} of a capped sprite in its cap's biomes

Biomes: the registry's biome table (`tools/tile_pack/catalog.py`) names each
biome's ruin cap and cover density. A build fails when a biome has no cap or
element, or when its cover density and its cover props disagree, so a new
biome cannot stay without its props unnoticed (user 2026-10-02).

Magic biome (user 2026-10-02): under the cap MAGIC plants and a ruin's moss
and ivy turn violet, blossoms pale; a plant's blossoms get a glow mask
(`_glow.png`, catalogue `glow_mask`: they keep their colour and glow like
the magic cover's tips).
"""
from __future__ import annotations

import colorsys
from collections import Counter
import itertools
import json
import math
import random
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import prop_sheet  # noqa: E402
import tree_look  # noqa: E402
import world_props as wp  # noqa: E402

REPO = wp.REPO
# Glow faces of a model (runes, crystals): this flat colour.
KEY = (0, 255, 255)
KEY_HUE = (0.46, 0.54)
KEY_MIN = 0.7             # saturation and value above this
EDGE_HUE = (0.425, 0.59)  # blended edges of a glow face: towards the stone's blue ...
EDGE_SAT = 0.3            # ... but clearly off the stone's own hue
STRAY_KEY = (96, 100, 112)  # a key pixel outside the mask without a neighbour to copy
# A veil (a portal's opening, prop spec `veil`): faces in VEIL_KEY become the
# `_veil.png` mask the prop shader fills with the element's animated veil; the
# sprite keeps VEIL_FILL there (user 2026-10-20: the gate's veil is a shader).
# Blended edge pixels count while their hue stays magenta (no stone, plant or
# magic moss tone comes near that hue) and they keep some saturation and value.
VEIL_KEY = (255, 0, 255)
VEIL_HUE = (0.78, 0.92)
VEIL_SAT = 0.2
VEIL_VALUE = 0.15
VEIL_FILL = (34, 38, 58)
# A decal (prop spec `decal`: {"image": png path, "glow": bool}): faces in
# DECAL_KEY mark where a hand-drawn pixel image goes; the post pastes it 1:1,
# centred on the marked pixels (user 2026-10-21: the portals' keystone
# symbols in the detail of the UI's element symbols). The marked pixels are
# stone before the look, like the veil's.
DECAL_KEY = (255, 255, 0)
DECAL_ALPHA = 128
DECAL_RIM = 2             # px round the mark that are neutralised with it (its blended edge)
# The magic biome's cap: violet moss on stone, violet plants, pale blossoms.
# Leaves take the magic ground's hue (tile_pack/terrain_art.py, 4a3a82) and
# LEAF_SAT, LEAF_VALUE of their own saturation and value (lighter than the
# violet grass they stand in); blossoms mix BLOSSOM_SHARE towards the magic
# cover's glowing tips (ground_cover_styles.gd tip_glow) and glow as softly.
MAGIC = "magic"
MAGIC_HUE = 0.704
MAGIC_LEAF_SAT = 0.8
MAGIC_LEAF_VALUE = 1.25
MAGIC_BLOSSOM = (201, 184, 255)
MAGIC_BLOSSOM_SHARE = 0.6
MAGIC_GLOW = 0.4
# A rendered face counts as one of a plant's flat colours (`glow`,
# `dust_free`) within this distance per channel (the render's colour
# transform shifts dark tones).
FLAT_NEAR = 24
# Leaves and stems: their hue range, the hue the range turns round, the
# share of a green's distance from it that its violet keeps (so two greens
# stay two violets) and the saturation above which a colour is a leaf.
LEAFY_HUE = (0.17, 0.47)
LEAFY_MID = 0.32
LEAFY_SPREAD = 0.4
LEAFY_SAT = 0.2
# Hewn stone (cool blue-grey, hue and saturation range): it takes
# world_props.cool_stone_ramp, whose light tone keeps the cool hue.
HEWN_HUE = (0.55, 0.8)
HEWN_SAT = 0.5
# The game's stone tile tones (8a8794): hue and the share of the blue-grey
# stone's saturation they keep (user 2026-10-01: both stone colours, by biome).
GREY_HUE = 0.705
GREY_SAT = 0.27
# Hewn faces are flat: whole faces share one light value, which quantiles
# would split at random. Fixed cuts of the light pass instead: below them
# cast shadow, faces turned from the sun, faces towards the camera, tops.
HEWN_CUTS = (0.38, 0.565, 0.65)
# A fine seam needs this depth jump (m): a flat face turned 45 degrees from
# the view already steps 0.04 m per pixel.
HEWN_LINE_M = 0.11
# A solid prop without `solids` collides with this share of its measured
# extent, inside the catalogue's limits for a footprint side and a collision
# radius (m, WorldPropCatalog.validated).
MEASURED_SHARE = 0.8
FOOTPRINT_M = (0.25, 8.0)
RADIUS_MAX_M = 4.0
# Water plants: a submerged plant needs this much water over its top (m);
# the deepest water any plant is listed for.
SUBMERGED_CLEAR_M = 0.1
WATER_DEPTH_MAX_M = 99.0
# Paving is ground: its up faces take the tone of faces towards the camera.
FLAT_LIGHT = 0.9
# Plant patterns: dabs per pattern row, their tone steps and shape (px).
LEAF_DABS = 3
LEAF_TONES = (-26, -16, 16, 26)
LEAF_DAB = ((0, 0), (1, 0), (0, 1), (1, 1), (2, 1))
# A cap that takes only a share of the up faces lies in clumps (moss and
# dust: speckles of THIN_PX noise cells, each 2 x 2 px in wp.noise) or, per
# cap, in soft patches of PATCH_PX (snow: drifts; white speckles on dark
# stone read as a checkerboard).
THIN_PX = 2
PATCH_PX = {"snow": 7}


@dataclass
class PropSet:
    name: str             # "ruins": art/blender/props/ruins, build/props/ruins, runtime world/props/ruins
    prefix: str           # sprite and catalogue id prefix
    tool: str             # repo path of the set tool

    @property
    def source(self) -> Path:
        return REPO / f"art/blender/props/{self.name}/source"

    @property
    def glb(self) -> Path:
        return self.source / f"{self.name}_split.glb"

    @property
    def build_dir(self) -> Path:
        return REPO / f"build/props/{self.name}"

    @property
    def runtime(self) -> Path:
        return REPO / f"game/assets/runtime/world/props/{self.name}"

    @property
    def res_root(self) -> str:
        return f"res://assets/runtime/world/props/{self.name}"

    def index(self) -> dict:
        return {e["id"]: e for e in json.loads((self.source / f"{self.name}_split.json").read_text())["objects"]}


def shade(colour, delta: int) -> tuple:
    return tuple(max(0, min(255, c + delta)) for c in colour)


def leaf_pattern(base, salt: str, size: int):
    """A plant pattern: leaf dabs lighter and darker than `base`; tiles."""
    from PIL import Image
    rnd = random.Random(salt)
    image = Image.new("RGB", (size, size), base)
    for _ in range(size * LEAF_DABS):
        x, y = rnd.randrange(size), rnd.randrange(size)
        tone = shade(base, rnd.choice(LEAF_TONES))
        for dx, dy in LEAF_DAB:
            image.putpixel(((x + dx) % size, (y + dy) % size), tone)
    return image


def is_key(colour) -> bool:
    h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return KEY_HUE[0] <= h <= KEY_HUE[1] and s > KEY_MIN and v > KEY_MIN


def is_veil(colour) -> bool:
    h, sat, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return VEIL_HUE[0] <= h <= VEIL_HUE[1] and sat > VEIL_SAT and v > VEIL_VALUE


def take_veil(px: dict, spec: dict) -> set:
    """A `veil` prop's opening: its pixels, whose albedo becomes the prop's
    commonest colour before the look (a colour its clusters already have, so
    no fold, line or cluster carries the key colour into the stone). A prop
    without `veil` keeps its pixels untouched and has no opening."""
    if not spec.get("veil"):
        return set()
    return neutralise(px, {p for p, v in px.items() if is_veil(v["albedo"])})


def take_decal(px: dict, spec: dict) -> set:
    """A `decal` prop's marked pixels (DECAL_KEY), neutralised like a veil."""
    if not spec.get("decal"):
        return set()
    marked = {p for p, v in px.items() if flat_match(v["albedo"], (DECAL_KEY,))}
    if not marked:
        return set()
    # The mark's blended rim goes too (it lies under the pasted image): the box grown by DECAL_RIM.
    xs, ys = [p[0] for p in marked], [p[1] for p in marked]
    box = {(x, y) for x in range(min(xs) - DECAL_RIM, max(xs) + DECAL_RIM + 1)
           for y in range(min(ys) - DECAL_RIM, max(ys) + DECAL_RIM + 1) if (x, y) in px}
    return neutralise(px, box)


def neutralise(px: dict, marked: set) -> set:
    """Gives the marked pixels the prop's commonest other colour (or VEIL_FILL)."""
    common = Counter(tuple(v["albedo"]) for p, v in px.items() if p not in marked).most_common(1)
    for p in marked:
        px[p]["albedo"] = common[0][0] if common else VEIL_FILL
    return marked


def paste_decal(art, marked: set, image) -> set:
    """Pastes `image` (RGBA) 1:1, centred on the marked pixels' box; returns
    the pixels it covered (alpha at or above DECAL_ALPHA). Nothing is pasted
    outside the sprite."""
    if not marked:
        return set()
    xs, ys = [p[0] for p in marked], [p[1] for p in marked]
    left = (min(xs) + max(xs) + 1 - image.width) // 2
    top = (min(ys) + max(ys) + 1 - image.height) // 2
    covered = set()
    for y in range(image.height):
        for x in range(image.width):
            colour = image.getpixel((x, y))
            at = (left + x, top + y)
            if colour[3] >= DECAL_ALPHA and 0 <= at[0] < art.width and 0 <= at[1] < art.height:
                art.putpixel(at, tuple(colour[:3]) + (255,))
                covered.add(at)
    return covered


def mask_image(pixels: set, size: tuple, box: tuple):
    """A sprite mask (`_glow.png`, `_veil.png`): white on the pixels, cropped
    like the sprite itself."""
    from PIL import Image
    mask = Image.new("L", size, 0)
    for p in pixels:
        mask.putpixel(p, 255)
    return mask.crop(box)


def key_edge(colour) -> bool:
    """A glow face's edge pixel: the key colour blended with its surround."""
    h, s, _ = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return EDGE_HUE[0] <= h <= EDGE_HUE[1] and s > EDGE_SAT


def hewn(colour) -> bool:
    """Hewn stone (takes caps), not a plant or a glow face."""
    h, sat, _ = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return HEWN_HUE[0] <= h <= HEWN_HUE[1] and sat < HEWN_SAT


def hewn_ramp(colour) -> list[tuple]:
    """Stone props: the stone ramp with a light tone that keeps the cool
    hue; their moss and ivy take the plant ramp."""
    if not hewn(colour):
        return wp.ramp(colour)
    return wp.cool_stone_ramp(colour)


def grey_ramp(colour) -> list[tuple]:
    """hewn_ramp in the game's stone tones: the same value, the stone tile's
    hue, GREY_SAT of the saturation."""
    if not hewn(colour):
        return wp.ramp(colour)
    _, sat, value = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return hewn_ramp(tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(GREY_HUE, sat * GREY_SAT, value)))


def leafy(colour) -> bool:
    h, sat, _ = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return LEAFY_HUE[0] <= h <= LEAFY_HUE[1] and sat > LEAFY_SAT


def magic_tone(colour) -> tuple:
    """A plant colour in the magic biome: leaves violet, blossoms pale."""
    if not leafy(colour):
        return tuple(int(round(c * (1.0 - MAGIC_BLOSSOM_SHARE) + m * MAGIC_BLOSSOM_SHARE))
                     for c, m in zip(colour, MAGIC_BLOSSOM))
    h, sat, value = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    violet = colorsys.hsv_to_rgb(MAGIC_HUE + (h - LEAFY_MID) * LEAFY_SPREAD, sat * MAGIC_LEAF_SAT,
                                 min(1.0, value * MAGIC_LEAF_VALUE))
    return tuple(int(round(c * 255)) for c in violet)


def flat_match(colour, flats) -> bool:
    """A rendered face in one of the flat colours `flats`."""
    return any(all(abs(a - b) <= FLAT_NEAR for a, b in zip(colour, flat)) for flat in flats)


def glows(spec: dict, colour) -> bool:
    """A face in one of the plant's `glow` colours."""
    return flat_match(colour, spec.get("glow", {}).get("colours", ()))


def magic_ramp(colour) -> list[tuple]:
    """hewn_ramp with every plant colour in its magic tone."""
    return hewn_ramp(colour) if hewn(colour) else wp.ramp(magic_tone(colour))


def cap_biomes() -> dict:
    """cap -> biomes from the registry's biome table; every biome needs a
    cap and an element."""
    result: dict = {}
    for biome, entry in json.loads(wp.REGISTRY.read_text())["biomes"].items():
        cap = entry.get("ruin_cap")
        if cap not in wp.CAPS or biome not in wp.BIOME_FORCE:
            raise SystemExit(f"biome {biome}: no ruin cap or element; set ruin_cap in tools/tile_pack/catalog.py "
                             "(a cap of world_props.CAPS), run it, and name the biome's element in "
                             "world_props.BIOME_FORCE")
        result.setdefault(cap, []).append(biome)
    return result


HEWN_LOOK = {"ramp_of": hewn_ramp, "light_cuts": HEWN_CUTS, "line_m": HEWN_LINE_M}
GREY_LOOK = {**HEWN_LOOK, "ramp_of": grey_ramp}
# Biomes per cap for ruins and plants (the rocks' own lists: world_props.CAPS).
CAP_BIOMES = cap_biomes()
ALL_CAPS = list(CAP_BIOMES)


def look_of(spec: dict, cap) -> dict | None:
    """The C+ look of a sprite: hewn stone in its own blue-grey or the
    game's stone tones, everything in its magic tones under MAGIC."""
    look = {}
    if spec["stylise"] == "rock":
        look = dict(GREY_LOOK if cap in spec.get("grey_caps", ()) else HEWN_LOOK)
    if cap == MAGIC:
        look["ramp_of"] = magic_ramp
    if "clusters" in spec:
        look["clusters"] = spec["clusters"]
    return look or None


def objects_of(pset: PropSet, prop_id: str, spec: dict) -> dict:
    """cap -> model object of a prop."""
    default = spec.get("object", f"{pset.name}_{prop_id}")
    return {cap: spec.get("objects", {}).get(cap, default) for cap in spec.get("caps", [None])}


def turns_of(spec: dict) -> list[tuple]:
    """(id suffix, render suffix, yaw) per orientation of a prop."""
    yaws = spec.get("yaws", [0.0])
    return [(f"_r{k}" if len(yaws) > 1 else "", f"_y{round(yaw)}", yaw) for k, yaw in enumerate(yaws)]


def jobs_for(pset: PropSet, table: dict) -> list[dict]:
    index = pset.index()
    jobs = {}
    for prop_id, spec in table.items():
        for obj in objects_of(pset, prop_id, spec).values():
            for _, render, yaw in turns_of(spec):
                jobs[obj + render] = {"set": pset.name, "source": str(pset.glb.relative_to(REPO)), "object": obj,
                                      "render_name": obj + render, "category": spec["stylise"],
                                      "height": index[obj]["height"], "yaw_deg": yaw, "pivot": [0.0, 0.0]}
                if "look" in spec:
                    jobs[obj + render]["top_light"] = tree_look.TOP_LIGHT
    return list(jobs.values())


def patch_value(x: int, y: int, cell: int, salt: str) -> float:
    """Smooth value noise: wp.noise on a grid of `cell` px, blended between
    its corners."""
    # wp.noise repeats in 2 x 2 blocks: every grid node takes its own block.
    gx, gy, fx, fy = x // cell * 2, y // cell * 2, x % cell / cell, y % cell / cell
    fx, fy = fx * fx * (3.0 - 2.0 * fx), fy * fy * (3.0 - 2.0 * fy)
    top = wp.noise(gx, gy, salt) * (1.0 - fx) + wp.noise(gx + 2, gy, salt) * fx
    low = wp.noise(gx, gy + 2, salt) * (1.0 - fx) + wp.noise(gx + 2, gy + 2, salt) * fx
    return top * (1.0 - fy) + low * fy


def thinned(px: dict, share: float, cap, salt: str) -> set:
    """The pixels a cap of `share` leaves bare: clumps, or under a PATCH_PX
    cap everything above the share's quantile of the patch noise."""
    cell = PATCH_PX.get(cap)
    if cell is None:
        return {(x, y) for x, y in px if wp.noise(x // THIN_PX, y // THIN_PX, salt) >= share}
    values = {p: patch_value(p[0], p[1], cell, salt) for p in px}
    ranked = sorted(values.values())
    limit = ranked[min(len(ranked) - 1, int(len(ranked) * share))]
    return {p for p, value in values.items() if value >= limit}


def passes(pset: PropSet, obj: str, size: int, spec: dict, cap) -> dict:
    px = wp.load_passes(obj, size, pset.build_dir)
    share = spec.get("cap_share", 1.0)
    bare = thinned(px, share, cap, obj + "/thin") if share < 1.0 else set()
    for info in px.values():
        info["crystal"] = is_key(info["albedo"])
    # Blended edge pixels of a glow face, then key pixels the mask drops
    # (lone ones), take a neighbour's colour, until the mask keeps every key
    # pixel that is left.
    stray = [p for p, info in px.items() if not info["crystal"] and key_edge(info["albedo"])]
    while stray:
        for x, y in stray:
            near = [px[q]["albedo"] for q in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
                    if q in px and not is_key(px[q]["albedo"]) and not key_edge(px[q]["albedo"])]
            px[x, y]["crystal"] = False
            px[x, y]["albedo"] = near[0] if near else STRAY_KEY
        kept = wp.crystal_cleanup(px)
        stray = [p for p, info in px.items() if info["crystal"] and p not in kept]
    capped = spec["stylise"] == "rock" or spec.get("capped", False)
    dust = spec.get("dusted", False)
    dusty = dust is True or (bool(dust) and cap in dust)
    for (x, y), info in px.items():
        # Only hewn stone takes a cap (a blue blossom is no stone, unless
        # `capped`); a `dusted` plant takes it everywhere but on its glow.
        dusted = (dusty and not glows(spec, info["albedo"])
                  and not flat_match(info["albedo"], spec.get("dust_free", ())))
        info["capable"] = (capped and hewn(info["albedo"])) or dusted
        if (x, y) in bare:
            info["up"] = 0.0
        if spec.get("flat") or spec.get("afloat"):
            info["height"] = 1.0
        if spec.get("flat"):
            info["light"] *= FLAT_LIGHT
    if spec.get("capped") and not any(info["capable"] for info in px.values()):
        raise SystemExit(f"{obj}: `capped`, but none of its colours counts as hewn (HEWN_HUE, HEWN_SAT)")
    return px


def post(pset: PropSet, table: dict, folder: Path) -> dict:
    from PIL import Image
    meta = json.loads((pset.build_dir / "render.json").read_text())
    index = pset.index()
    folder.mkdir(parents=True, exist_ok=True)
    built = {}
    for prop_id, spec in table.items():
        for (cap, obj), (turn, render, yaw) in itertools.product(objects_of(pset, prop_id, spec).items(),
                                                                 turns_of(spec)):
            name = obj + render
            info, height = meta[name], index[obj]["height"]
            glow, crystal, strength = set(), set(), spec.get("glow", {}).get("strength", 0.0)
            veil, decal = set(), set()
            if "look" in spec:
                px = wp.load_passes(name, info["size"], pset.build_dir)
                art = tree_look.stylise(px, info["size"], info["depth_m"], height, spec["look"])
            else:
                px = passes(pset, name, info["size"], spec, cap)
                veil = take_veil(px, spec)
                decal = take_decal(px, spec)
                # A magic plant's blossoms glow (before the look recolours
                # them); elsewhere a plant's own `glow` colours.
                if cap == MAGIC and spec["stylise"] != "rock":
                    glow, strength = {p for p, v in px.items() if not leafy(v["albedo"])}, MAGIC_GLOW
                elif "glow" in spec:
                    glow = {p for p, v in px.items() if glows(spec, v["albedo"])}
                art, crystal = wp.stylise(px, info["size"], info["depth_m"], cap, name, spec["stylise"], None, height,
                                          look_of(spec, cap))
            if spec.get("glow", {}).get("unlit"):
                for p in glow:
                    art.putpixel(p, tuple(px[p]["albedo"]) + (255,))
            for p in veil:
                art.putpixel(p, VEIL_FILL + (255,))
            if decal:
                from PIL import Image as _Image
                with _Image.open(spec["decal"]["image"]) as image:
                    pasted = paste_decal(art, decal, image.convert("RGBA"))
                if spec["decal"].get("glow"):
                    glow |= pasted
            foot = {p for p, v in px.items() if v["height"] * height < wp.FOOT_M}
            final, normal, mask, box = wp.outline_and_crop(art, px, crystal, foot)
            stem = f"{pset.prefix}_{prop_id}{turn}" + (f"_{cap}" if cap else "")
            final.save(folder / f"{stem}.png")
            normal.save(folder / f"{stem}_n.png")
            if mask is not None:
                mask.save(folder / f"{stem}_crystal.png")
            if glow:
                mask_image(glow, art.size, box).save(folder / f"{stem}_glow.png")
            if veil:
                mask_image(veil, art.size, box).save(folder / f"{stem}_veil.png")
            measured = info["footprint"]
            if spec["category"] == "tree":
                measured = wp.trunk_footprint(px, measured, final.size[0] / wp.PX_PER_METRE)
            measured = [round(max(FOOTPRINT_M[0], min(FOOTPRINT_M[1], v * MEASURED_SHARE)), 3) for v in measured]
            built[stem] = {"prop": prop_id, "spec": spec, "cap": cap, "object": obj, "yaw": yaw, "size": final.size,
                           "anchor": [round(info["anchor"][0] - box[0], 1), round(info["anchor"][1] - box[1], 1)],
                           "footprint": spec.get("footprint", measured), "colliders": colliders(spec, yaw),
                           "mask": mask is not None, "glow": bool(glow), "glow_strength": strength, "veil": bool(veil),
                           "path": folder / f"{stem}.png", "height": height,
                           "depth": wp.depth_fields(px, info, height)}
        print("built", prop_id, len(spec.get("caps", [None])) * len(turns_of(spec)))
    return built


def colliders(spec: dict, yaw: float) -> list[dict]:
    """A prop's solids turned by `yaw`: size, centre from the anchor along
    the screen axes (x right, z towards the camera) and the box's own turn."""
    turn = math.radians(yaw)
    result = []
    for x, y, width, depth in spec.get("solids", []):
        across, away = x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn)
        result.append({"size": [round(width, 3), round(depth, 3)], "offset": [round(across, 3), round(-away, 3)],
                       "yaw_deg": yaw})
    return result


def bounds(boxes: list[dict]) -> tuple[list, list]:
    """Footprint and offset of the screen-aligned box round turned colliders."""
    xs, zs = [], []
    for box in boxes:
        turn = math.radians(box["yaw_deg"])
        for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            hx, hz = sx * box["size"][0] / 2, sz * box["size"][1] / 2
            xs.append(box["offset"][0] + hx * math.cos(turn) + hz * math.sin(turn))
            zs.append(box["offset"][1] - hx * math.sin(turn) + hz * math.cos(turn))
    return ([round(max(xs) - min(xs), 3), round(max(zs) - min(zs), 3)],
            [round((max(xs) + min(xs)) / 2, 3), round((max(zs) + min(zs)) / 2, 3)])


def scatter_biomes(spec: dict, cap) -> dict:
    """{biome: scatter weight} of a prop's sprite under `cap`."""
    if cap in spec.get("cap_weights", {}):
        return {biome: spec["cap_weights"][cap] for biome in CAP_BIOMES.get(cap, [])}
    return {} if cap else spec.get("biomes", {})


def entries(pset: PropSet, built: dict) -> list[dict]:
    result = []
    for stem, b in sorted(built.items()):
        spec = b["spec"]
        biomes = CAP_BIOMES.get(b["cap"], [])
        footprint, offset = b["footprint"], [0.0, 0.0]
        if b["colliders"]:
            footprint, offset = bounds(b["colliders"])
        entry = {"id": stem, "category": spec["category"], "status": "review",
                 "texture": f"{pset.res_root}/{stem}.png", "anchor_px": b["anchor"],
                 "world_height_m": round(b["size"][1] / wp.PX_PER_METRE, 3),
                 "collision_radius_m": round(min(RADIUS_MAX_M, min(footprint) * 0.5), 3) if footprint else 0.0,
                 "layer": spec.get("layer", "main"), "wind": spec.get("wind", 0.0),
                 "biomes": dict(scatter_biomes(spec, b["cap"])), "source": pset.tool, "mirror": False}
        if footprint:
            entry.update({"collision_footprint_m": footprint, "collision_offset_m": offset})
        if b["colliders"]:
            entry["colliders"] = b["colliders"]
        if spec.get("flat"):
            entry["flat"] = True
        if "matter" in spec:
            entry["matter"] = spec["matter"]
        if spec.get("rigid"):
            entry["rigid"] = True
        if "water" in spec:
            water = spec["water"]
            low, high = water.get("depth") or (b["height"] + SUBMERGED_CLEAR_M, WATER_DEPTH_MAX_M)
            entry.update({"habitat": water["habitat"], "water_depth_m": [round(low, 2), round(high, 2)]})
            if water.get("special"):
                entry["special_water"] = True
            if water.get("lying"):
                entry["lying"] = True
        entry.update({"normal_texture": f"{pset.res_root}/{stem}_n.png", "depth_strength": spec.get("depth_strength", 1.0)})
        if b["mask"]:
            entry["crystal_mask"] = f"{pset.res_root}/{stem}_crystal.png"
            entry["crystal_elements"] = {biome: wp.BIOME_FORCE[biome] for biome in biomes}
        if b["glow"]:
            entry.update({"glow_mask": f"{pset.res_root}/{stem}_glow.png", "glow_strength": b["glow_strength"]})
        entry.update(b["depth"])
        result.append(entry)
    return result


def write_catalogue(pset: PropSet, built: dict, whole_set: bool) -> None:
    """Registry entries and provenance; a whole-set build drops the set's
    entries that no longer exist, `--only` keeps the others."""
    new = entries(pset, built)
    registry = json.loads(wp.REGISTRY.read_text())
    props = registry["props"]
    # The set's entries stay one block at its place, sorted by id: their
    # order does not depend on which props were built last.
    at = next((i for i, p in enumerate(props) if p.get("source") == pset.tool), len(props))
    own = {} if whole_set else {p["id"]: p for p in props if p.get("source") == pset.tool}
    own.update({e["id"]: e for e in new})
    registry["props"] = (props[:at] + [own[stem] for stem in sorted(own)]
                         + [p for p in props[at:] if p.get("source") != pset.tool])
    wp.share_pack_weights(registry["props"])
    wp.REGISTRY.write_text(json.dumps(registry, indent=2) + "\n")
    path = pset.runtime / "provenance.json"
    old = json.loads(path.read_text())["assets"] if path.exists() and not whole_set else {}
    assets = {stem: {"object": b["object"], "yaw_deg": b["yaw"], "size": list(b["size"]), "sha256": wp.sha256(b["path"]),
                     "height_m": b["height"]} for stem, b in built.items()}
    path.write_text(json.dumps({"tool": pset.tool, "look": "C+ (user 2026-09-27)", "px_per_metre": wp.PX_PER_METRE,
                                "source": str(pset.glb.relative_to(REPO)), "source_sha256": wp.sha256(pset.glb),
                                "assets": {**old, **assets}}, indent=2) + "\n")


def check_cover(pset: PropSet, table: dict) -> None:
    """Every biome's cover density and cover props agree once the whole set
    `table` is built (see Biomes above); checked before anything is written."""
    registry = json.loads(wp.REGISTRY.read_text())
    planted = {biome for p in registry["props"] if p.get("source") != pset.tool and p.get("layer") == "cover"
               for biome, weight in p["biomes"].items() if weight}
    for spec in table.values():
        if spec.get("layer") == "cover":
            for cap in spec.get("caps", [None]):
                planted |= {biome for biome, weight in scatter_biomes(spec, cap).items() if weight}
    for biome, entry in registry["biomes"].items():
        if (biome in planted) != (entry["cover_density"] > 0.0):
            raise SystemExit(f"biome {biome}: cover_density {entry['cover_density']} but "
                             f"{'cover props' if biome in planted else 'no cover props'} in it; set the density in "
                             "tools/tile_pack/catalog.py (0.0: no plants there) or give the biome its plants")


def build(pset: PropSet, table: dict, tool_file: str, write_textures) -> None:
    if len(sys.argv) < 2 or sys.argv[1] != "build":
        raise SystemExit(f"usage: {Path(tool_file).name} build [--post-only] [--review-only] [--only id,id]")
    only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else list(table)
    unknown = [prop_id for prop_id in only if prop_id not in table]
    if unknown:
        raise SystemExit(f"unknown prop ids: {', '.join(unknown)}")
    chosen = {prop_id: table[prop_id] for prop_id in only}
    review = "--review-only" in sys.argv
    whole_set = len(chosen) == len(table)
    if whole_set and not review:
        check_cover(pset, table)
    pset.build_dir.mkdir(parents=True, exist_ok=True)
    if "--post-only" not in sys.argv:
        write_textures()
        # The source always holds every prop; --only limits the renders.
        subprocess.run([wp.BLENDER, "--background", "--factory-startup", "--python", tool_file, "--",
                        "--blender-models"], check=True)
        job_file = pset.build_dir / "jobs.json"
        job_file.write_text(json.dumps(jobs_for(pset, chosen)))
        meta_file = pset.build_dir / "render.json"
        rendered = json.loads(meta_file.read_text()) if meta_file.exists() else {}
        subprocess.run([wp.BLENDER, "--background", "--factory-startup", "--python", wp.__file__, "--", "--blender",
                        str(job_file), str(pset.build_dir)], check=True)
        # An `--only` render keeps the other props' render data for later `--post-only` runs.
        meta_file.write_text(json.dumps({**rendered, **json.loads(meta_file.read_text())}))
    folder = pset.build_dir / "review" if review else pset.runtime
    built = post(pset, chosen, folder)
    if whole_set:
        # Sprites of props and turns that no longer exist go with their
        # imports; the others keep theirs (and their UIDs).
        kept = {f"{stem}{suffix}.png" for stem, b in built.items()
                for suffix, written in (("", True), ("_n", True), ("_crystal", b["mask"]), ("_glow", b["glow"]),
                                                          ("_veil", b.get("veil", False))) if written}
        for old in folder.glob("*.png"):
            if old.name not in kept:
                old.unlink()
                old.with_name(old.name + ".import").unlink(missing_ok=True)
    if not review:
        write_catalogue(pset, built, whole_set)
    sheet_dir = pset.build_dir / "review" if review else pset.build_dir
    print("sheet", prop_sheet.sheet(pset.name, pset.prefix, built, sheet_dir))
