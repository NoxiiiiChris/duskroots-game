"""Review sheet of the bubbles: build/bubbles/review.png (Pillow only; reads build/bubbles/ and game art).

Every glyph's grow steps and loop frames in the emote bubble, the 9-slice composed round sample texts in
Pixelify (the font the game sets in bubbles, one font pixel per texel, no smoothing) and round the
interact prompt's key, at 1x, 2x and 3x, on world ground tiles and on the HUD's dark plaque. The
composition follows the runtime manifest exactly as WorldBubble will (glyph centred in the field, the
9-slice grown to the text, the tail centred under it).
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
BUILD = REPO / "build/bubbles"
GAME = REPO / "game"
FONT = GAME / "art/fonts/PixelifySans.ttf"
FONT_PX = 11            # Pixelify's design pixel is ~1/11 em: one font pixel per bubble texel
TEXT_COLOUR = (243, 234, 210)
TEXT_PAD = (4, 3)       # texels between the outline and the text (x, y); WorldBubble.TEXT_PAD
TEXT_WIDTH = 120        # wrap width in texels; WorldBubble.TEXT_WIDTH
MEASURE = 8             # widths measured at this many times FONT_PX, as WorldBubble.MEASURE_SCALE (hinting
                        # narrows or widens the font at 11 px; the game draws it at 11 px per texel pixel)
LINE_STEP = 10          # texels from one text line to the next
CAP = 7                 # Pixelify's cap height and descender at FONT_PX (texels)
DESCENT = 2
KEY_PAD = (3, 2)        # texels round the interact prompt's key
GROUNDS = ["ground_grass_a", "ground_sand_a", "ground_forest_floor_a", "ground_dirt_a"]
HUD_PLAQUE = GAME / "assets/runtime/ui/hud/v2/plaque.png"
SNOW = (226, 234, 242)  # no snow ground tile ships yet: a flat snow tone
CAVE = (14, 12, 22)
KEY_ATLAS = GAME / "assets/runtime/ui/input_icons/v1/rune_stone.png"
KEY_RECT = (0, 32, 16, 16)          # key:E in the rune stone atlas (input_icons/v1/index.json)
LOCALE = GAME / "data/localization/ui.json"
# sample texts: a mode hint, a layer hint, a short and the longest tool message, in both languages
SAMPLES = ["WHEEL_MODE_BUILD", "WHEEL_LAYER_TEMPLATE", "TOOL_PICK_NONE", "TOOL_DIG_NOTHING"]
LANGUAGES = ("de", "en")
SCALES = (1, 2, 3)
# text at the screen pixels per texel the game draws it with (one pixel per texel is too far out to read,
# and hinting at 11 px differs between Pillow and Godot)
TEXT_SCALES = (2, 3, 4)
MARGIN = 6
LABEL = (230, 230, 230)


def crop(sheet: Image.Image, rect: list) -> Image.Image:
    x, y, w, h = rect
    return sheet.crop((x, y, x + w, y + h))


def emote(sheet: Image.Image, manifest: dict, glyph: Image.Image | None) -> Image.Image:
    bubble = crop(sheet, manifest["emote_bubble"]["rect"]).copy()
    if glyph is not None:
        fx, fy, fw, fh = manifest["emote_bubble"]["field"]
        bubble.alpha_composite(glyph, (fx + (fw - glyph.width) // 2, fy + (fh - glyph.height) // 2))
    return bubble


def nine(sheet: Image.Image, manifest: dict, width: int, height: int) -> Image.Image:
    """The 9-slice body of width x height texels (outline included) with the tail centred under it."""
    n = manifest["nine"]
    c = n["corner"]
    width, height = max(width, 2 * c + 1), max(height, 2 * c + 1)
    p = {k: crop(sheet, r) for k, r in n["pieces"].items()}
    tail = crop(sheet, n["tail"])
    out = Image.new("RGBA", (width, height + tail.height - n["tail_join"] - 1), (0, 0, 0, 0))
    for x in range(c, width - c):
        out.paste(p["t"], (x, 0))
        out.paste(p["b"], (x, height - c))
        for y in range(c, height - c):
            out.paste(p["c"], (x, y))
    for y in range(c, height - c):
        out.paste(p["l"], (0, y))
        out.paste(p["r"], (width - c, y))
    out.paste(p["tl"], (0, 0))
    out.paste(p["tr"], (width - c, 0))
    out.paste(p["bl"], (0, height - c))
    out.paste(p["br"], (width - c, height - c))
    out.alpha_composite(tail, ((width - tail.width) // 2, height - 1 - n["tail_join"]))
    return out


def width(text: str, measure: ImageFont.FreeTypeFont) -> int:
    return -(-int(measure.getlength(text) * 1000) // (MEASURE * 1000))


def wrap(text: str, measure: ImageFont.FreeTypeFont) -> list[str]:
    lines, line = [], ""
    for word in text.split():
        trial = f"{line} {word}".strip()
        if width(trial, measure) <= TEXT_WIDTH or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    return lines + [line]


def text_bubble(sheet: Image.Image, manifest: dict, text: str, scale: int) -> Image.Image:
    """The text bubble at `scale` screen pixels per texel: the art grown in whole pixels, the text drawn at
    FONT_PX * scale as the game draws it."""
    measure = ImageFont.truetype(str(FONT), FONT_PX * MEASURE)
    lines = wrap(text, measure)
    wide = max(width(line, measure) for line in lines)
    height = (len(lines) - 1) * LINE_STEP + CAP + DESCENT
    body = nine(sheet, manifest, wide + 2 * TEXT_PAD[0] + 2, height + 2 * TEXT_PAD[1] + 2)
    body = body.resize((body.width * scale, body.height * scale), Image.NEAREST)
    draw = ImageDraw.Draw(body)
    draw.fontmode = "1"
    font = ImageFont.truetype(str(FONT), FONT_PX * scale)
    for i, line in enumerate(lines):
        draw.text(((TEXT_PAD[0] + 1) * scale, (1 + TEXT_PAD[1] + CAP + i * LINE_STEP) * scale), line, font=font,
                  fill=TEXT_COLOUR, anchor="ls")
    return body


def key_bubble(sheet: Image.Image, manifest: dict) -> Image.Image:
    key = crop(Image.open(KEY_ATLAS).convert("RGBA"), list(KEY_RECT))
    body = nine(sheet, manifest, key.width + 2 * KEY_PAD[0] + 2, key.height + 2 * KEY_PAD[1] + 2)
    body.alpha_composite(key, (KEY_PAD[0] + 1, KEY_PAD[1] + 1))
    return body


def ground(width: int, height: int, kind: str) -> Image.Image:
    if kind == "hud":
        tile = Image.open(HUD_PLAQUE).convert("RGBA").crop((8, 8, 40, 30))
    elif kind == "snow":
        return Image.new("RGBA", (width, height), (*SNOW, 255))
    elif kind == "cave":
        return Image.new("RGBA", (width, height), (*CAVE, 255))
    else:
        tile = Image.open(GAME / f"assets/runtime/world/terrain/{kind}.png").convert("RGBA")
    out = Image.new("RGBA", (width, height))
    for y in range(0, height, tile.height):
        for x in range(0, width, tile.width):
            out.paste(tile, (x, y))
    return out


def strip(items: list[Image.Image], scale: int, kind: str, gap: int = 4, grow: bool = True) -> Image.Image:
    """`items` side by side on a ground; `grow`: grown by `scale` here (else they come at their scale)."""
    times = scale if grow else 1
    width = sum(i.width for i in items) * times + gap * scale * (len(items) + 1)
    height = max(i.height for i in items) * times + 2 * gap * scale
    out = ground(width, height, kind)
    x = gap * scale
    for item in items:
        big = item.resize((item.width * times, item.height * times), Image.NEAREST)
        out.alpha_composite(big, (x, gap * scale + (height - 2 * gap * scale - big.height)))
        x += big.width + gap * scale
    return out


def main() -> None:
    manifest = json.loads((BUILD / "manifest.json").read_text())
    sheet = Image.open(BUILD / manifest["sheet"]).convert("RGBA")
    rows: list[tuple[str, Image.Image]] = []
    glyph_names = list(manifest["glyphs"])
    full = [emote(sheet, manifest, crop(sheet, manifest["glyphs"][g]["grow"][-1])) for g in glyph_names]
    for scale in SCALES:
        for kind in ("ground_grass_a", "hud"):
            rows.append((f"{scale}x  full step in the emote bubble  ({kind})", strip(full, scale, kind)))
    for kind in ("snow", "cave", "ground_sand_a", "ground_forest_floor_a"):
        rows.append((f"2x  full step  ({kind})", strip(full, 2, kind)))
    steps = []
    for g in glyph_names:
        frames = manifest["glyphs"][g]
        steps += [emote(sheet, manifest, None)] + [emote(sheet, manifest, crop(sheet, r)) for r in frames["grow"]]
        steps += [emote(sheet, manifest, crop(sheet, r)) for r in frames["loop"]]
    half = len(steps) // 2
    rows.append(("3x  pop: empty bubble, grow steps 0-2, loop frames (first half)", strip(steps[:half], 3, "ground_grass_a", 2)))
    rows.append(("3x  (second half)", strip(steps[half:], 3, "ground_grass_a", 2)))
    locale = json.loads(LOCALE.read_text())
    for language in LANGUAGES:
        for scale in TEXT_SCALES:
            key = key_bubble(sheet, manifest)
            texts = [text_bubble(sheet, manifest, locale[k][language], scale) for k in SAMPLES]
            texts.append(key.resize((key.width * scale, key.height * scale), Image.NEAREST))
            for kind in ("ground_grass_a", "hud"):
                rows.append((f"{scale}x  text bubbles ({language}, Pixelify) and the interact prompt  ({kind})",
                             strip(texts, scale, kind, grow=False)))
    label_font = ImageFont.load_default()
    width = max(r.width for _, r in rows) + 2 * MARGIN
    height = sum(r.height + 14 for _, r in rows) + 2 * MARGIN
    out = Image.new("RGBA", (width, height), (24, 24, 30, 255))
    draw = ImageDraw.Draw(out)
    y = MARGIN
    for label, row in rows:
        draw.text((MARGIN, y), label, font=label_font, fill=LABEL)
        out.alpha_composite(row, (MARGIN, y + 12))
        y += row.height + 14
    out.save(BUILD / "review.png")
    print(f"bubbles: review {out.size[0]}x{out.size[1]} -> {BUILD / 'review.png'}")


if __name__ == "__main__":
    main()
