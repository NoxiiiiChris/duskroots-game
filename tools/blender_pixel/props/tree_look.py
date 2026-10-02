"""Crown look of the reworked trees (user 2026-10-02; world_props.py builds them).

The old tree sprites took their tones from a nearly frontal light: a crown
had hardly any light and dark of its own, so the tone steps fell like noise
(speckled crowns), and the bark rule turned the dull greens of a conifer's
lower boughs brown. A reworked tree is lit from the upper left instead
(`TOP_LIGHT`, an extra light pass) and its crown is built up in three
layers, as on the user's reference trees:

- the clump: every leaf clump or bough is light on top and dark underneath
  (the top light with its shadows, mixed with the surface's up-facing share);
- the crown: its envelope (the blurred depth, rounded towards the
  silhouette) lit from the upper left, so the whole crown runs from light at
  the top left to dark at the bottom right;
- the colours: the crown keeps its few most used leaf colours, each a
  five-tone ramp with a wider swing than a prop's (lights lean yellow,
  shadows teal to navy); no texture speckle, small tone islands fold into
  their surroundings, depth jumps draw the dark gaps between clumps.

Trunk and roots keep the C+ look of world_props.stylise with the frontal
light, darkened where the crown shades them.

`LOOKS` holds the two looks the user chose on mockups (clear clumps for
broadleaf trees, a calmer build-up with more lights for conifers),
`REWORKED` the re-rendered trees with their look and their own values. The
self-modelled trees (`tree_props.py`) bring their looks with them.
"""
from __future__ import annotations

import colorsys
import math
from collections import Counter
from typing import TYPE_CHECKING, Callable

import world_props as wp

if TYPE_CHECKING:
    from PIL import Image

Pixel = tuple[int, int]
Colour = tuple[int, int, int]

# Sun of the extra light pass (world_props.PROP_LIGHT format): from the upper
# left, steeper than the props' sun, so a crown's top is lit and its
# underside and the trunk under it lie in shadow.
TOP_LIGHT = {"sun_deg": (34.5, 0.0, -77.0), "energy": 2.4, "ambient": 0.1}
# Direction to the light of the crown's envelope, in camera space (right, up,
# towards the viewer), normalised in `crown_form`.
FORM_LIGHT = (-0.45, 0.75, 0.48)
FORM_BLUR_PX = 9.0        # blur of the crown's depth into its envelope
FORM_ROUND_M = 2.2        # how far the envelope falls back at the silhouette
GREY_S = 0.16             # below this saturation a colour is grey
GREY_LEAF_HEIGHT = 0.3    # share of the tree height above which grey is foliage (painted lights, lichen)
LIGHT_CAP = 0.3           # a ramp's light tone stays below value 1 - LIGHT_CAP * saturation (no neon on saturated leaves)
SNOW_V = 0.75             # grey and brighter than this: snow
BARK_HUES = (0.95, 0.125)  # bark browns lie between these hues (through red)
BARK_S = 0.72             # a brown below this saturation
BARK_V = 0.5              # or below this value is bark, not an autumn leaf
SPREAD = (0.02, 0.98)     # quantiles a light value is stretched between
BARK_FRONT = 0.55         # share of the frontal light a trunk keeps in the crown's shadow
BARK_LIT = 0.6            # top light above which a trunk pixel is fully lit
MODE_VOTES = 5            # equal tones among a pixel and its neighbours that overrule it
FOLD_PASSES = 2           # rounds of wp.fold_lone over the finished tones
DEEP_LINE = 1.6           # depth jump, in LINE_M, that draws the line tone instead of the deep shadow
CLOSE_PASSES = 2          # rounds in which a pixel of the leaf mask follows its neighbours
CLOSE_LEAD = 2            # lead (of 8 neighbours) a majority needs to overrule a pixel
BLUR_REACH = 3            # a blur kernel reaches this many radii
FOOT_DARKEN = 0.78        # ground contact of a tone outside its ramp (world_props.stylise)
MIN_DEPTH_M = 0.01        # depth range a flat model is given at least (world_props.stylise)
ACCENT_NEAR = 3000        # squared sRGB distance within which a crown colour is one of a look's accents
BARK_NEAR = 150           # squared sRGB distance within which a colour is one of a look's bark tones
# Leaf ramp, dark to light without the base tone: hue it leans to, the lean
# and its gain per unit of a look's "ramp", the value factor and its gain,
# the saturation added and its gain.
LEAF_RAMP = [(wp.SHADOW_HUE, 0.1, 0.34, 0.27, 0.0, 0.16, 0.0), (wp.SHADOW_HUE, 0.06, 0.26, 0.47, 0.0, 0.13, 0.0),
             (wp.SHADOW_HUE, 0.03, 0.12, 0.72, 0.0, 0.07, 0.0), (wp.LIGHT_HUE, 0.06, 0.22, 1.2, 0.2, 0.0, 0.04)]

# A look's values: "form" the crown envelope's share of a leaf pixel's light,
# "up" the up-facing share inside the clump light (the rest is the top
# light), "ramp" the hue swing of the leaf ramp (LEAF_RAMP), "colours" the
# leaf colours a crown keeps, "cuts" the light quantiles between the four
# tones, "lift" a value factor and a saturation offset on the leaf colours,
# "texture" (self-modelled trees with a leaf pattern): the crown takes a tone
# step from its pattern's lights and darks, as bark does; "bark_clusters":
# the trunk's material colours are found apart from the crown's (a patterned
# trunk); "accents": colours a crown keeps beside its leaf colours (berries);
# "bark_tones": the tones of a trunk whose hue is not a bark brown.
LOOKS = {
    # Clear clumps (mockup variant 2).
    "leaf": {"form": 0.35, "up": 0.5, "ramp": 1.0, "colours": 2, "cuts": (0.15, 0.42, 0.72), "lift": (1.08, 0.08)},
    # Calmer, more lights, hardly any hue swing: the needles stay teal (mockup variant 3).
    "conifer": {"form": 0.2, "up": 0.3, "ramp": 0.25, "colours": 3, "cuts": (0.18, 0.45, 0.75), "lift": (1.0, 0.0),
                "bark": False},
}
# Reworked trees (split index): the look and the tree's own values. "bark":
# False skips world_props.bark, "snow" keeps white as a material of its own,
# "crown_from" is the share of the tree height below which nothing is foliage.
PLAIN = (1.0, 0.0)        # a "lift" that leaves the leaf colours as the model has them
REWORKED = {
    0: {"look": "conifer"}, 1: {"look": "conifer"}, 2: {"look": "conifer", "snow": True},
    3: {"look": "leaf"}, 4: {"look": "leaf", "lift": PLAIN},
    # Blossom trees: hardly any hue swing, or pink turns salmon and white turns cream.
    8: {"look": "leaf", "ramp": 0.3, "lift": PLAIN}, 9: {"look": "leaf", "ramp": 0.15, "lift": PLAIN, "colours": 3, "snow": True},
    10: {"look": "leaf", "ramp": 0.6, "lift": PLAIN, "colours": 3},
    17: {"look": "leaf", "ramp": 0.6, "lift": (0.92, -0.06), "colours": 3},
    # The magic tree's trunk carries a pale rune below its crown; its leaves stay dusky.
    18: {"look": "leaf", "ramp": 0.3, "lift": (0.95, -0.1), "colours": 3, "crown_from": 0.46},
}


def look_of(index: int) -> dict | None:
    """The merged look values of a reworked tree, or None for a tree that keeps its sprite."""
    if index not in REWORKED:
        return None
    return {**LOOKS[REWORKED[index]["look"]], **REWORKED[index]}


def is_bark(colour: Colour) -> bool:
    h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return (h > BARK_HUES[0] or h < BARK_HUES[1]) and s >= GREY_S and (s < BARK_S or v < BARK_V)


def is_grey(colour: Colour) -> bool:
    return colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))[1] < GREY_S


def is_snow(colour: Colour) -> bool:
    _, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in colour))
    return s < GREY_S and v > SNOW_V


def leaf_ramp(colour: Colour, strength: float) -> list[Colour]:
    """Five tones, dark to light, with a wider swing than wp.ramp. The light
    tone stays under the LIGHT_CAP value, but never under the base tone's."""
    tones = [wp.shift(colour, hue, lean + lean_gain * strength, value + value_gain * strength, sat + sat_gain * strength)
             for hue, lean, lean_gain, value, value_gain, sat, sat_gain in LEAF_RAMP]
    base_v = max(colour) / 255.0
    h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in tones[-1]))
    light = tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(h, s, min(v, max(1.0 - LIGHT_CAP * s, base_v))))
    return tones[:-1] + [tuple(colour), light]


def apart(colour: Colour, other: Colour) -> int:
    """Squared sRGB distance of two colours."""
    return sum((a - b) ** 2 for a, b in zip(colour, other))


def is_trunk(colour: Colour, look: dict) -> bool:
    """Bark by its hue, or one of the look's own bark tones (a pale, lilac or charred trunk)."""
    return is_bark(colour) or any(apart(colour, tone) < BARK_NEAR for tone in look.get("bark_tones", ()))


def is_accent(colour: Colour, look: dict) -> bool:
    """One of the colours the look's crown keeps beside its leaf colours."""
    return any(apart(colour, accent) < ACCENT_NEAR for accent in look.get("accents", ()))


def foliage(px: dict, look: dict) -> set[Pixel]:
    """The crown's pixels: above the look's "crown_from" (share of the tree
    height) everything that is not trunk; grey only up in the tree. A pixel
    then follows a clear majority of its neighbours (twice)."""
    crown_from = look.get("crown_from", 0.0)
    trunk = {colour: is_trunk(colour, look) for colour in {v["albedo"] for v in px.values()}}
    leaf = {p: v["height"] >= crown_from and not trunk[v["albedo"]]
            and (not is_grey(v["albedo"]) or v["height"] > GREY_LEAF_HEIGHT) for p, v in px.items()}
    for _ in range(CLOSE_PASSES):
        closed = {}
        for (x, y), own in leaf.items():
            votes = [leaf[q] for q in ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy) if q in leaf]
            lead = sum(votes) * 2 - len(votes)
            closed[x, y] = lead > 0 if abs(lead) > CLOSE_LEAD else own
        leaf = closed
    return {p for p, own in leaf.items() if own}


def blurred(grid: list[list[float]], radius: float) -> list[list[float]]:
    """Gaussian blur of a square grid, zero outside it."""
    reach = int(math.ceil(radius * BLUR_REACH))
    kernel = [math.exp(-0.5 * (k / radius) ** 2) for k in range(-reach, reach + 1)]
    total = sum(kernel)
    kernel = [k / total for k in kernel]
    size = len(grid)

    def along(line: list[float]) -> list[float]:
        return [sum(kernel[k + reach] * line[i + k] for k in range(max(-reach, -i), min(reach, size - 1 - i) + 1))
                for i in range(size)]
    rows = [along(row) for row in grid]
    columns = [along([rows[y][x] for y in range(size)]) for x in range(size)]
    return [[columns[x][y] for x in range(size)] for y in range(size)]


def crown_form(px: dict, leaf: set[Pixel], size: int, depth_m: float) -> dict[Pixel, float]:
    """Light on the crown's envelope: the leaf pixels' view distance blurred
    over the crown and pushed back towards its silhouette, lit by FORM_LIGHT."""
    mask = [[0.0] * size for _ in range(size)]
    far = [[0.0] * size for _ in range(size)]
    for (x, y) in leaf:
        mask[y][x] = 1.0
        far[y][x] = (1.0 - px[x, y]["depth"]) * depth_m
    cover = blurred(mask, FORM_BLUR_PX)
    far = blurred(far, FORM_BLUR_PX)
    envelope = [[far[y][x] / max(cover[y][x], 1e-3) + FORM_ROUND_M * (1.0 - cover[y][x]) ** 2 for x in range(size)]
                for y in range(size)]
    length = math.sqrt(sum(c * c for c in FORM_LIGHT))
    light = [c / length for c in FORM_LIGHT]
    form = {}
    for (x, y) in leaf:
        # Slope of the envelope in metres per metre (central difference, one-sided at the border).
        x0, x1, y0, y1 = max(x - 1, 0), min(x + 1, size - 1), max(y - 1, 0), min(y + 1, size - 1)
        gx = (envelope[y][x1] - envelope[y][x0]) / (x1 - x0) * wp.PX_PER_METRE
        gy = (envelope[y1][x] - envelope[y0][x]) / (y1 - y0) * wp.PX_PER_METRE
        norm = math.sqrt(gx * gx + gy * gy + 1.0)
        form[x, y] = max(0.0, (gx * light[0] - gy * light[1] + light[2]) / norm)
    return form


def quantile(ordered: list[float], share: float) -> float:
    """Linear quantile of a sorted list."""
    spot = share * (len(ordered) - 1)
    low = int(math.floor(spot))
    high = min(low + 1, len(ordered) - 1)
    return ordered[low] + (ordered[high] - ordered[low]) * (spot - low)


def spread(values: list[float]) -> Callable[[float], float]:
    """Stretches values between their SPREAD quantiles to 0..1."""
    ordered = sorted(values)
    low, high = quantile(ordered, SPREAD[0]), quantile(ordered, SPREAD[1])
    return lambda v: min(1.0, max(0.0, (v - low) / max(high - low, 1e-6)))


def material_clusters(px: dict, pixels: list[Pixel], count: int, first: int = 0) -> dict[Pixel, int]:
    """The material colour cluster of each of `pixels` (median cut of their albedo), numbered from `first`."""
    from PIL import Image
    if not pixels:
        return {}
    strip = Image.new("RGB", (len(pixels), 1))
    strip.putdata([wp.normalised(px[p]["albedo"]) for p in pixels])
    quant = strip.quantize(colors=count, method=Image.MEDIANCUT)
    return {p: first + k for p, k in zip(pixels, quant.get_flattened_data() if hasattr(quant, "get_flattened_data")
                                         else quant.getdata())}


def stylise(px: dict, size: int, depth_m: float, height_m: float, look: dict) -> Image.Image:
    """The tree's art from its passes (`px` of wp.load_passes with the top light)."""
    from PIL import Image
    pixels = list(px)
    if any(v["toplight"] is None for v in px.values()):
        raise SystemExit("A reworked tree has no toplight pass: build it without --post-only")
    leaf = foliage(px, look)
    leaf_px = [p for p in pixels if p in leaf]
    bark_px = [p for p in pixels if p not in leaf]
    if look.get("bark_clusters"):
        # A patterned trunk keeps its own colours beside a crown of many leaf tones.
        index = {**material_clusters(px, leaf_px, wp.TREE_CLUSTERS),
                 **material_clusters(px, bark_px, look["bark_clusters"], wp.TREE_CLUSTERS)}
    else:
        index = material_clusters(px, pixels, wp.TREE_CLUSTERS)
    bases = {}
    for k in set(index.values()):
        members = sorted((px[p]["albedo"] for p in pixels if index[p] == k), key=wp.luma)
        bases[k] = wp.material_base(members[len(members) // 2])
    # The crown keeps its most used leaf colours (and snow); every other colour in it joins the nearest.
    used = Counter(index[p] for p in leaf_px)
    kept = [k for k, _ in used.most_common() if not is_bark(bases[k]) and not is_grey(bases[k])][:look["colours"]]
    if look.get("snow"):
        kept += [k for k in used if is_snow(bases[k])]
    kept += [k for k in used if k not in kept and is_accent(bases[k], look)]
    if not kept:
        kept = [used.most_common(1)[0][0]] if used else []
    joined = {k: k if k in kept else min(kept, key=lambda j: apart(bases[k], bases[j]))
              for k in used}
    lift = look["lift"]
    leaf_ramps = {k: wp.ramp(bases[k]) if is_snow(bases[k])
                  else leaf_ramp(wp.shift(bases[k], 0.0, 0.0, lift[0], lift[1]), look["ramp"]) for k in kept}
    bark_ramps = {k: wp.ramp(c) for k, c in bases.items()}

    value = {}
    if leaf_px:
        form = crown_form(px, leaf, size, depth_m)
        top, up, shape = (spread([px[p]["toplight"] for p in leaf_px]), spread([px[p]["up"] for p in leaf_px]),
                          spread([form[p] for p in leaf_px]))
        for p in leaf_px:
            clump = (1.0 - look["up"]) * top(px[p]["toplight"]) + look["up"] * up(px[p]["up"])
            value[p] = (1.0 - look["form"]) * clump + look["form"] * shape(form[p])
    for p in bark_px:
        value[p] = px[p]["light"] * (BARK_FRONT + (1.0 - BARK_FRONT) * min(1.0, px[p]["toplight"] / BARK_LIT))
    leaf_values, bark_values = sorted(value[p] for p in leaf_px), sorted(value[p] for p in bark_px)
    cuts = {True: [quantile(leaf_values, q) for q in look["cuts"]] if leaf_px else [],
            False: [quantile(bark_values, q) for q in wp.CUTS] if bark_px else []}
    textured = look.get("texture", False)
    lum = {p: wp.luma(px[p]["albedo"]) for p in (pixels if textured else bark_px)}
    art = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out = art.load()
    tone_ramp = {}
    for p in pixels:
        x, y = p
        step = sum(1 for c in cuts[p in leaf] if value[p] > c)
        if p not in leaf or textured:
            # Bark keeps its texture detail (world_props.stylise); a crown only when its leaves carry a pattern.
            near = [lum[q] for q in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)) if q in lum]
            local = sum(near) / len(near) if near else lum[p]
            step += 1 if lum[p] > local + wp.HIGHPASS else -1 if lum[p] < local - wp.HIGHPASS else 0
        tone_ramp[p] = leaf_ramps[joined[index[p]]] if p in leaf else bark_ramps[index[p]]
        out[p] = tone_ramp[p][max(1, min(4, step + 1))] + (255,)
    # Calm cel areas: a leaf pixel takes the tone most of its surroundings share.
    src = art.copy().load()
    for (x, y) in leaf_px:
        votes = Counter(src[q][:3] for q in ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)) if q in leaf)
        best, count = votes.most_common(1)[0]
        if count >= MODE_VOTES and best in tone_ramp[x, y]:
            out[x, y] = best + (255,)
    for _ in range(FOLD_PASSES):
        art = wp.fold_lone(art, pixels)
    out = art.load()
    # Dark gaps: a pixel under or beside a nearer surface (the pass's depth is nearness).
    jump = wp.LINE_M / max(depth_m, MIN_DEPTH_M)
    for p, tone in wp.inner_lines({p: 1.0 - v["depth"] for p, v in px.items()}, jump, jump * DEEP_LINE).items():
        out[p] = tone_ramp[p][tone] + (255,)
    # Ground contact as on every prop: one tone darker at the very bottom.
    for p in pixels:
        if px[p]["height"] * height_m >= wp.FOOT_M:
            continue
        if out[p][:3] in tone_ramp[p]:
            out[p] = tone_ramp[p][max(1, tone_ramp[p].index(out[p][:3]) - 1)] + (255,)
        else:
            out[p] = tuple(int(c * FOOT_DARKEN) for c in out[p][:3]) + (255,)
    return art
