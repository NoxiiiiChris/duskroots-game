"""Riftweave look mockups, round 13: the detail panel's face made less smooth (review material).

The user found the panel's blue face too clean (2026-10-14) and asked for cheap visual tricks.
Four are shown alone and together, on the keystone's front of round 12, at the world's 100 ms
beat:
- slate: a drawn stone face instead of the plain tile (a texture, no cost when shown);
- veins: rift veins from the strip run down the column gutters and pulse (in the game: a mask
  in the root layer's format and the same one vein shader);
- spores: a few motes of sheet L1 drift over the face (sprites switched by script, no particles);
- light: a stepped additive light disc in the element's colour behind the medallion, the three
  columns as darker fields let into the stone, the strand's glyph pressed in as a faint relief
  (all static);
- rough: the card's and plaques' plain faces become the same slate, lighter by as much as
  their faces were (user 2026-10-14, after seeing the four together).
Everything lies between the frame and the text; the text stays on top. The approved slate is
the user's ChatGPT picture `2026-10-14_chatgpt_tree_panel_face_S1_r1.png`.

Usage: panel_face_r13.py <worktree> <out dir> <parts T1 dir> <world capture> <roots dir> <bed dir>
       <parts P3 dir> <life L1 dir> [slate picture]
Without a slate picture, a stand-in is cut from the bed's deep stone and darkened.
"""
import json
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

import detail_mockups_r12 as d
import tree_mockups as m

sys.path.insert(0, str(m.ROOT / "tools/ability_icons"))
import parts_export  # noqa: E402

NINE = d.nine                     # round 12's frame helper, kept apart from the stand-in page() puts in its place
ROUGH_PARTS = ("plaque", "card")  # the parts whose plain face becomes slate with the trick "rough"
LIFE = {path.stem: Image.open(path).convert("RGBA") for path in Path(sys.argv[8]).glob("*.png") if path.stem != "preview"}
SLATE = Path(sys.argv[9]) if len(sys.argv) > 9 else None
DATE = "2026-10-14"
KEY = "shape.bridge"
LOOP = 24                         # beats in an animation
TX = 2                            # screen pixels per texel
SLATE_ART = (240, 160)            # the drawn slate's art pixels
SLATE_TONES = 8
STAND_IN_DARK = 0.42              # how much of the bed's deep stone's brightness the stand-in keeps
STAND_IN_TINT = (14, 22, 40)      # added to the darkened stand-in so it leans to the panel's navy
FRAME_INSET = 8                   # texels of frame before the face begins
FIELD_DARK = 0.72                 # brightness kept inside a let-in field
FIELD_MARGIN = 10                 # screen pixels between a field and its column's content
FIELDS = ((d.LEFT_X - 20, 330), (d.MID_X - 14, d.MID_W + 28), (d.RIGHT_X - 14, d.RIGHT_W + 28))  # x, width
GUTTERS = (382, 902)              # screen x of the veins between the columns
VEIN_WANDER = 0.18                # chance per texel that a vein steps aside
VEIN_REACH = 3                    # texels a vein may wander from its line
ROOTLETS = 5                      # side rootlets per vein
ROOTLET_LEN = (5, 12)
VEIN_TONE, VEIN_WOOD_TONE = 2, 1   # steps of the element's ramp for a resting vein and the wood beside it
PULSE_LEN = 6                    # texels of the travelling pulse
PULSE_STEP = 9                    # texels the pulse moves per beat
SPORES = 12
SPORE_RISE_BEATS = 3              # beats per texel a spore rises
SPORE_FRAME_BEATS = 4
LIGHT_STEPS = ((44, 0.05), (32, 0.05), (21, 0.06))   # radius in texels, share of the light's colour added
RELIEF_SCALE = 8                  # texels per glyph pixel of the strand's relief
RELIEF_FACE, RELIEF_LIGHT, RELIEF_DARK = 1.18, 1.7, 0.55
RELIEF_BOTTOM = 30                # screen pixels between the relief and the panel's lower edge


def stand_in_slate() -> Image.Image:
    """The bed's deep stone, darkened towards the panel's navy (a stand-in until the slate is drawn)."""
    bed = Image.open(d.BED / "bed.png").convert("RGB")
    lines = json.loads((d.BED / "bed.json").read_text())["lines"]
    deep = bed.crop((0, lines[2] + 4, bed.width, bed.height))
    dark = deep.point(lambda value: round(value * STAND_IN_DARK))
    return ImageChops.add(dark, Image.new("RGB", deep.size, STAND_IN_TINT)).convert("RGBA")


def slate_texture() -> Image.Image:
    if SLATE is None:
        return stand_in_slate()
    return parts_export.snapped(Image.open(SLATE).convert("RGB"), SLATE_ART, SLATE_TONES)


def face_tones(name: str) -> set:
    source, corner = d.PART[f"{name}_nine"], d.FRAMES[name]["corner"]
    return {source.getpixel((x, y)) for x in range(corner, source.width - corner) for y in range(corner, source.height - corner)}


def brightness(tones: set) -> float:
    return sum(sum(tone[:3]) for tone in tones) / (3 * len(tones))


def hollow(name: str, width: int, height: int) -> Image.Image:
    """Frame `name` with its face cut out (the face tones of its compact source made clear)."""
    if f"{name}_hollow_nine" not in d.PART:
        face = face_tones(name)
        clear = d.PART[f"{name}_nine"].copy()
        for y in range(clear.height):
            for x in range(clear.width):
                if clear.getpixel((x, y)) in face:
                    clear.putpixel((x, y), (0, 0, 0, 0))
        d.PART[f"{name}_hollow_nine"] = clear
        d.FRAMES[f"{name}_hollow"] = d.FRAMES[name]
    return NINE(f"{name}_hollow", width, height)


def hollow_slab(width: int, height: int) -> Image.Image:
    return hollow("slab", width, height)


def rough(name: str, width: int, height: int, slate: Image.Image) -> Image.Image:
    """A plaque or card whose plain face became slate, as much lighter than the panel's as its face was
    (user 2026-10-14: the plaques get a rough face too)."""
    lift = brightness(face_tones(name)) / brightness(face_tones("slab"))
    face = tiled(slate, width, height).convert("RGB").point(lambda value: min(255, round(value * lift))).convert("RGBA")
    frame = hollow(name, width, height)
    out = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    inside = NINE(name, width, height).getchannel("A")  # the part's own outline: the face fills only inside it
    out.paste(face.crop((0, 0) + frame.size), (0, 0), inside)
    out.alpha_composite(frame)
    return out


def tiled(texture: Image.Image, width: int, height: int) -> Image.Image:
    big = texture.resize((texture.width * TX, texture.height * TX), Image.NEAREST)
    out = Image.new("RGBA", (width, height))
    for x in range(0, width, big.width):
        for y in range(0, height, big.height):
            out.alpha_composite(big, (x, y))
    return out


def vein_paths(height: int) -> list:
    """Per gutter a vein down the face and its side rootlets, as texel paths (seeded)."""
    rng = random.Random(13)
    paths = []
    for gutter in GUTTERS:
        line = (gutter - d.PANEL_X) // TX
        x, trunk = line, []
        for y in range(height // TX - FRAME_INSET):
            if rng.random() < VEIN_WANDER:
                x = max(line - VEIN_REACH, min(line + VEIN_REACH, x + rng.choice((-1, 1))))
            trunk.append((x, y))
        paths.append(trunk)
        for _ in range(ROOTLETS):
            start = rng.randrange(len(trunk) // 6, len(trunk) - 4)
            side = rng.choice((-1, 1))
            sx, sy = trunk[start]
            rootlet = [(sx + side * (i + 1), sy + (i + 1) // 2) for i in range(rng.randint(*ROOTLET_LEN))]
            paths.append(rootlet)
    return paths


class Face:
    """The panel's face for a set of tricks, one picture per beat."""

    def __init__(self, tricks: set) -> None:
        self.tricks = tricks
        self.frame = hollow_slab(d.PANEL_W, d.PANEL_H)
        self.slate = slate_texture()
        base = tiled(self.slate, d.PANEL_W, d.PANEL_H) if "slate" in tricks else NINE("slab", d.PANEL_W, d.PANEL_H)
        if "light" in tricks:
            base = self.fields_and_relief(base)
            base = self.lit(base)
        self.base = base
        self.veins = vein_paths(d.PANEL_H) if "veins" in tricks else []
        rng = random.Random(7)
        self.spores = [(rng.randrange(20, d.PANEL_W // TX - 20), rng.randrange(10, d.PANEL_H // TX - 10), rng.randrange(LOOP))
                       for _ in range(SPORES)] if "spores" in tricks else []

    def fields_and_relief(self, base: Image.Image) -> Image.Image:
        out = base.copy()
        top, bottom = 20, d.PANEL_H - 20
        for x, width in FIELDS:
            x -= d.PANEL_X
            box = (x, top, x + width, bottom)
            field = out.crop(box).convert("RGB").point(lambda value: round(value * FIELD_DARK)).convert("RGBA")
            out.paste(field, box[:2])
            draw = ImageDraw.Draw(out)
            draw.rectangle((box[0], box[1], box[2] - 1, box[1] + TX - 1), fill=m.INK)       # let in: dark above and left
            draw.rectangle((box[0], box[1], box[0] + TX - 1, box[3] - 1), fill=m.INK)
            draw.rectangle((box[0], box[3] - TX, box[2] - 1, box[3] - 1), fill=(46, 58, 84))  # light below and right
            draw.rectangle((box[2] - TX, box[1], box[2] - 1, box[3] - 1), fill=(46, 58, 84))
        glyph = d.node_of(KEY)[1]["glyph"]
        cell = RELIEF_SCALE * TX
        left = FIELDS[2][0] - d.PANEL_X + (FIELDS[2][1] - len(glyph[0]) * cell) // 2
        top = d.PANEL_H - RELIEF_BOTTOM - len(glyph) * cell
        def marked(gx: int, gy: int) -> bool:
            return 0 <= gy < len(glyph) and 0 <= gx < len(glyph[0]) and glyph[gy][gx] == "X"

        def shade(box: tuple, factor: float) -> None:
            patch = out.crop(box).convert("RGB").point(lambda value: min(255, round(value * factor)))
            out.paste(patch.convert("RGBA"), box[:2])

        for gy, row in enumerate(glyph):  # pressed into the stone: lit edge above and left, dark below and right
            for gx, mark in enumerate(row):
                if mark != "X":
                    continue
                x0, y0 = left + gx * cell, top + gy * cell
                x1, y1 = x0 + cell, y0 + cell
                shade((x0, y0, x1, y1), RELIEF_FACE)
                if not marked(gx, gy - 1):
                    shade((x0, y0, x1, y0 + TX), RELIEF_LIGHT)
                if not marked(gx - 1, gy):
                    shade((x0, y0, x0 + TX, y1), RELIEF_LIGHT)
                if not marked(gx, gy + 1):
                    shade((x0, y1 - TX, x1, y1), RELIEF_DARK)
                if not marked(gx + 1, gy):
                    shade((x1 - TX, y0, x1, y1), RELIEF_DARK)
        return out

    def lit(self, base: Image.Image) -> Image.Image:
        """Stepped light discs, added: the node's light on the stone behind the medallion."""
        light = Image.new("RGB", base.size, (0, 0, 0))
        draw = ImageDraw.Draw(light)
        cx, cy = d.LEFT_X + 150 - d.PANEL_X, 126
        colour = m.ELEMENT_RAMP[3]
        for radius, share in LIGHT_STEPS:
            layer = Image.new("RGB", base.size, (0, 0, 0))
            ImageDraw.Draw(layer).ellipse((cx - radius * TX, cy - radius * TX, cx + radius * TX, cy + radius * TX),
                                          fill=tuple(round(c * share) for c in colour))
            light = ImageChops.add(light, layer)
        del draw
        rgb = ImageChops.add(base.convert("RGB"), light)
        return rgb.convert("RGBA")

    def picture(self, beat: int) -> Image.Image:
        out = self.base.copy()
        draw = ImageDraw.Draw(out)
        dim, glow, bright = m.ELEMENT_RAMP[VEIN_TONE], m.ELEMENT_RAMP[VEIN_WOOD_TONE], m.ELEMENT_RAMP[4]
        for path in self.veins:
            head = (beat * PULSE_STEP) % (len(path) + PULSE_LEN * 4)
            for i, (x, y) in enumerate(path):
                near = 0 <= head - i < PULSE_LEN
                px, py = (x + 1) * TX, (y + FRAME_INSET) * TX
                draw.rectangle((px, py, px + TX - 1, py + TX - 1), fill=glow)   # the wood beside the vein
                draw.rectangle((x * TX, py, x * TX + TX - 1, py + TX - 1), fill=bright if near else dim)
        for sx, sy, phase in self.spores:
            step = beat + phase
            y = (sy - step // SPORE_RISE_BEATS) % (d.PANEL_H // TX - 2 * FRAME_INSET) + FRAME_INSET
            x = sx + (1 if (step // 6) % 2 else 0)
            sprite = LIFE["spore_1" if (step // SPORE_FRAME_BEATS) % 2 else "spore_2"]
            out.alpha_composite(sprite.resize((sprite.width * TX, sprite.height * TX), Image.NEAREST), (x * TX, y * TX))
        out.alpha_composite(self.frame)
        return out


def page(face: Face, beat: int) -> Image.Image:
    """The keystone's front of round 12 on this face."""
    original = d.nine

    def nine(name: str, width: int, height: int) -> Image.Image:
        if name == "slab" and (width, height) == (d.PANEL_W, d.PANEL_H):
            return face.picture(beat)
        if "rough" in face.tricks and name in ROUGH_PARTS:
            return rough(name, width, height, face.slate)
        return original(name, width, height)

    d.nine = nine
    try:
        return d.spell_front(KEY)
    finally:
        d.nine = original


def save(image: Image.Image, name: str) -> None:
    path = m.OUT / f"{DATE}_tree_r13_{name}"
    if path.exists():
        raise SystemExit(f"refusing to overwrite {path}")
    image.convert("RGB").save(path)
    print(path)


def gif(frames: list, name: str) -> None:
    path = m.OUT / f"{DATE}_tree_r13_{name}.gif"
    if path.exists():
        raise SystemExit(f"refusing to overwrite {path}")
    frames[0].convert("RGB").save(path, save_all=True, append_images=[f.convert("RGB") for f in frames[1:]],
                                  duration=d.BEAT_MS, loop=0)
    print(path)


def main() -> None:
    m.OUT.mkdir(parents=True, exist_ok=True)
    tag = "schiefer" if SLATE else "schiefer_platzhalter"
    variants = {"vorher": set(), tag: {"slate"}, "adern": {"veins"}, "sporen": {"spores"},
                "licht_felder": {"light"}, "alle": {"slate", "veins", "spores", "light"},
                "alle_raue_plaketten": {"slate", "veins", "spores", "light", "rough"}}
    for name, tricks in variants.items():
        face = Face(tricks)
        still = page(face, 3)
        save(still, f"{name}.png")
        crop = still.crop((d.PANEL_X, d.PANEL_TOP, d.PANEL_X + 720, d.PANEL_TOP + 400))
        save(crop.resize((crop.width * 2, crop.height * 2), Image.NEAREST), f"{name}_zoom_2x.png")
        if tricks & {"veins", "spores"}:
            gif([page(face, beat) for beat in range(LOOP)], name)


if __name__ == "__main__":
    main()
