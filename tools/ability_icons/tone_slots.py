#!/usr/bin/env python3
"""Reduce the snapped ability icon pictures to the twelve fixed tone slots.

The step after snap.py (Documentation/plan/ability-icons.md §5, §7). A snapped
picture has a few flat colours. Each of them takes the slot of the nearest
tone on the ladder of the picture's colour family (ground 2, symbol 5, glint;
a grey takes the neutral ramp), without dither. The darkest tone
becomes the outline where it runs along the symbol or is enclosed by it. The
result is one indexed master per icon: its pixel values are the slots, so any
element's ramp paints it (`paint`). The ramps are ramps.json, the pictures and
their colour families icons.json.

An automatic master is raw material: it goes to masters/v0 and is repaired by
hand as a new version before the user reviews it. Nothing here is shipped.

Usage:
    python3 tools/ability_icons/tone_slots.py SHEETS_DIR [--only ID,ID] [--out DIR]
        [--review REVIEW.png] [--zoom 4] [--table]
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

from PIL import Image

from snap import enlarged, plain_pictures

ROOT = Path(__file__).resolve().parent
ICONS = ROOT / "icons.json"
RAMPS = ROOT / "ramps.json"
MASTERS = ROOT / "masters"
AUTOMATIC = "v0"            # the version folder of the unrepaired masters

SLOTS = ("ground_0", "ground_1", "symbol_0", "symbol_1", "symbol_2", "symbol_3", "symbol_4",
         "neutral_0", "neutral_1", "neutral_2", "outline", "glint")
ELEMENTS = ("rift", "nature", "earth", "water", "flame", "frost", "sun", "moon", "star")
PLAYER = "player"           # an icon's colour when it follows the player's element
PLAYER_FAMILY = "rift"      # the family such an icon is generated and reduced in
OWN = "own"                 # an icon's colour when it keeps the colours it was painted in (a material)
GROUND = tuple(SLOTS.index(name) for name in ("ground_0", "ground_1"))
SYMBOL = tuple(SLOTS.index(f"symbol_{step}") for step in range(5))
NEUTRAL = tuple(SLOTS.index(f"neutral_{step}") for step in range(3))
OUTLINE, GLINT = SLOTS.index("outline"), SLOTS.index("glint")
LADDER = GROUND + SYMBOL + (GLINT,)     # the element's tones from dark to light
LIT = SYMBOL[2:] + NEUTRAL + (GLINT,)   # tones only the symbol carries
SHADED = (SYMBOL[1],) + LIT             # the symbol with its shadow side: what an outline runs along
DARKEST = GROUND[0]

# A grey: too little chroma for any family, and neither the ground's dark nor a highlight.
NEUTRAL_CHROMA = 0.02
NEUTRAL_LIGHTNESS = (0.3, 0.9)
NEIGHBOURS = ((1, 0), (-1, 0), (0, 1), (0, -1))
MIN_GROUND = 4              # a patch of the darkest tone smaller than this is outline, not ground

Colour = tuple[int, int, int]


def unhex(code: str) -> Colour:
    if len(code) != 6 or any(sign not in "0123456789abcdef" for sign in code):
        raise SystemExit(f"not a colour: {code!r}")
    return (int(code[0:2], 16), int(code[2:4], 16), int(code[4:6], 16))


def oklab(colour: Colour) -> tuple[float, float, float]:
    """Lightness and the two colour axes of OKLab, the space the tones are compared in."""
    r, g, b = ((v / 255.0) / 12.92 if v / 255.0 <= 0.04045 else ((v / 255.0 + 0.055) / 1.055) ** 2.4 for v in colour)
    l, m, s = (math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b),
               math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b),
               math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b))
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


def load_ramps(path: Path = RAMPS) -> dict[str, list[Colour]]:
    """Every element's twelve colours in slot order; anything else in the file fails."""
    data = json.loads(path.read_text())
    if tuple(data.get("slots", ())) != SLOTS:
        raise SystemExit(f"{path}: the slots are not {SLOTS}")
    neutral = [unhex(code) for code in data["neutral"]]
    if len(neutral) != len(NEUTRAL) or tuple(data["elements"]) != ELEMENTS:
        raise SystemExit(f"{path}: expected {len(NEUTRAL)} neutral tones and the elements {ELEMENTS}")
    ramps: dict[str, list[Colour]] = {}
    for element, ramp in data["elements"].items():
        ground, symbol = [unhex(code) for code in ramp["ground"]], [unhex(code) for code in ramp["symbol"]]
        if len(ground) != len(GROUND) or len(symbol) != len(SYMBOL):
            raise SystemExit(f"{path}: {element} needs {len(GROUND)} ground and {len(SYMBOL)} symbol tones")
        ramps[element] = ground + symbol + neutral + [unhex(ramp["outline"]), unhex(ramp["glint"])]
    return ramps


def load_icons(path: Path = ICONS) -> dict:
    """The icon list: ids are distinct, a colour is the player's or an element."""
    data = json.loads(path.read_text())
    seen: set[str] = set()
    for icon in data["icons"]:
        if icon["id"] in seen or icon["sheet"] not in data["sheets"] or icon["colour"] not in (PLAYER, OWN) + ELEMENTS:
            raise SystemExit(f"{path}: {icon['id']} is listed twice or names an unknown sheet or colour")
        seen.add(icon["id"])
    return data


def family(icon: dict) -> str:
    """The element whose ramp an icon is generated and reduced in."""
    return PLAYER_FAMILY if icon["colour"] == PLAYER else icon["colour"]


def slot_of(colour: Colour, ramp: list[Colour]) -> int:
    """The slot of the nearest colour in `ramp`: on the neutral ramp for a grey, else on the ladder."""
    tone = oklab(colour)
    grey = math.hypot(tone[1], tone[2]) < NEUTRAL_CHROMA and NEUTRAL_LIGHTNESS[0] < tone[0] < NEUTRAL_LIGHTNESS[1]
    return min(NEUTRAL if grey else LADDER, key=lambda slot: math.dist(oklab(ramp[slot]), tone))


def mark_outline(slots: list[list[int]]) -> None:
    """Sort the darkest tone anew: outline where it runs along the symbol or is enclosed by lit tones, else ground."""
    size = len(slots)
    inside = lambda x, y: 0 <= x < size and 0 <= y < size
    for row in slots: row[:] = [DARKEST if slot == OUTLINE else slot for slot in row]
    # What the border reaches without crossing a lit tone is ground, however it is painted.
    open_ground = [[False] * size for _ in range(size)]
    reach = [(x, y) for x in range(size) for y in range(size) if (x in (0, size - 1) or y in (0, size - 1)) and slots[y][x] not in LIT]
    for x, y in reach: open_ground[y][x] = True
    while reach:
        x, y = reach.pop()
        for dx, dy in NEIGHBOURS:
            nx, ny = x + dx, y + dy
            if inside(nx, ny) and not open_ground[ny][nx] and slots[ny][nx] not in LIT:
                open_ground[ny][nx] = True
                reach.append((nx, ny))
    outline = [(x, y) for y in range(size) for x in range(size) if slots[y][x] == DARKEST and (
        not open_ground[y][x] or any(inside(x + dx, y + dy) and slots[y + dy][x + dx] in SHADED for dx, dy in NEIGHBOURS))]
    for x, y in outline: slots[y][x] = OUTLINE
    # A scrap of ground left between outlines belongs to them.
    seen = [[False] * size for _ in range(size)]
    for y in range(size):
        for x in range(size):
            if seen[y][x] or slots[y][x] != DARKEST: continue
            patch, reach = [], [(x, y)]
            seen[y][x] = True
            while reach:
                px, py = reach.pop()
                patch.append((px, py))
                for dx, dy in NEIGHBOURS:
                    nx, ny = px + dx, py + dy
                    if inside(nx, ny) and not seen[ny][nx] and slots[ny][nx] == DARKEST:
                        seen[ny][nx] = True
                        reach.append((nx, ny))
            if len(patch) < MIN_GROUND:
                for px, py in patch: slots[py][px] = OUTLINE


def reduce_picture(picture: Image.Image, ramp: list[Colour], fixed: dict[str, str]) -> tuple[Image.Image, list[tuple[Colour, int, int]]]:
    """`picture` as a master in the slots of `ramp`, and its table of (colour, pixels, slot).

    `fixed` names the slot of single colours by hand ("rrggbb": slot name).
    """
    colours = {colour: count for count, colour in picture.getcolors(picture.width * picture.height)}
    chosen = {colour: SLOTS.index(fixed[code]) if (code := "%02x%02x%02x" % colour) in fixed else slot_of(colour, ramp) for colour in colours}
    pixels = picture.load()
    slots = [[chosen[pixels[x, y]] for x in range(picture.width)] for y in range(picture.height)]
    mark_outline(slots)
    table = sorted(((colour, count, chosen[colour]) for colour, count in colours.items()), key=lambda row: oklab(row[0])[0])
    return master_of(slots, ramp), table


def master_of(slots: list[list[int]], ramp: list[Colour]) -> Image.Image:
    """An indexed picture whose pixel values are the slots, shown in `ramp`."""
    master = Image.new("P", (len(slots[0]), len(slots)))
    master.putdata([slot for row in slots for slot in row])
    master.putpalette([value for colour in ramp for value in colour])
    return master


def own_master(picture: Image.Image) -> Image.Image:
    """A picture that keeps its own colours as an indexed master: its few colours from dark to light."""
    colours = sorted((colour for _, colour in picture.getcolors(picture.width * picture.height)), key=lambda colour: oklab(colour)[0])
    if len(colours) > len(SLOTS):
        raise SystemExit(f"a picture of {len(colours)} colours is not snapped")
    pixels = picture.load()
    return master_of([[colours.index(pixels[x, y]) for x in range(picture.width)] for y in range(picture.height)], colours)


def shown(icon: dict, master: Image.Image, ramps: dict[str, list[Colour]], element: str = "") -> Image.Image:
    """`master` as a picture: in its own colours, or in the ramp of `element` (its family's without one)."""
    return master.convert("RGB") if icon["colour"] == OWN else paint(master, ramps[element or family(icon)])


def load_master(path: Path, art: int) -> Image.Image:
    """A master from disk: indexed, art x art, no value beyond the slots."""
    master = Image.open(path)
    if master.mode != "P" or master.size != (art, art) or max(used_slots(master)) >= len(SLOTS):
        raise SystemExit(f"{path} is not an indexed {art} px master in {len(SLOTS)} slots")
    return master


def used_slots(master: Image.Image) -> list[int]:
    return sorted(slot for _, slot in master.getcolors())


def paint(master: Image.Image, ramp: list[Colour]) -> Image.Image:
    """`master` in the colours of `ramp`."""
    painted = master.copy()
    painted.putpalette([value for colour in ramp for value in colour])
    return painted.convert("RGB")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheets", type=Path, help="folder of the snapped sheets icons.json names")
    parser.add_argument("--only", default="", help="comma-separated icon ids; all without it")
    parser.add_argument("--out", type=Path, default=MASTERS / AUTOMATIC, help="folder of the masters")
    parser.add_argument("--review", type=Path, help="write each picture beside its master, enlarged")
    parser.add_argument("--zoom", type=int, default=4, help="enlargement of the review copy")
    parser.add_argument("--table", action="store_true", help="print which slot each colour of a picture took")
    args = parser.parse_args()

    icons, ramps = load_icons(), load_ramps()
    only = set(filter(None, args.only.split(",")))
    sheets: dict[str, list[Image.Image]] = {}
    for name, sheet in icons["sheets"].items():
        cols, rows = (int(part) for part in sheet["grid"].lower().split("x"))
        sheets[name] = plain_pictures(Image.open(args.sheets / sheet["file"]).convert("RGB"), cols, rows)
    args.out.mkdir(parents=True, exist_ok=True)
    pairs: list[Image.Image] = []
    for icon in icons["icons"]:
        if only and icon["id"] not in only: continue
        picture = sheets[icon["sheet"]][icon["picture"] - 1]
        if picture.size != (icons["art"], icons["art"]):
            raise SystemExit(f"{icon['id']}: the picture measures {picture.size}, not the art grid of {icons['art']}")
        if icon["colour"] == OWN:
            own_master(picture).save(args.out / f"{icon['id']}.png")
            print(f"{icon['id']} (own colours)")
            continue
        ramp = ramps[family(icon)]
        master, table = reduce_picture(picture, ramp, icon.get("map", {}))
        master.save(args.out / f"{icon['id']}.png")
        pairs += [picture, paint(master, ramp)]
        used = used_slots(master)
        print(f"{icon['id']} ({family(icon)}): {len(used)} slots: {' '.join(SLOTS[slot] for slot in used)}")
        for colour, count, slot in table if args.table else ():
            print(f"    {'%02x%02x%02x' % colour}  {count:5d}  {SLOTS[slot]}")
    if args.review:
        args.review.parent.mkdir(parents=True, exist_ok=True)
        enlarged(pairs, 6, args.zoom).save(args.review)
        print(args.review)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
