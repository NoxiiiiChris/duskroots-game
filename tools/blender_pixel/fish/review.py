"""Fish review: the C+ post of the Blender renders and the review sheets (plain Python + Pillow).

    Blender --background --factory-startup --python tools/blender_pixel/fish/render_blender.py -- --kind <kind> --out build/fish/raw
    python3 tools/blender_pixel/fish/review.py post [kind,...] [--morph m]  -> build/fish/pixel/<kind>/<morph>/<dir>.png
    python3 tools/blender_pixel/fish/review.py sheets [kind,...]   -> build/fish/sheets/<kind>.png + overview.png

The post is the creatures' binding C+ look (creature_cplus.Frame and Look, as the Ancients' and Elementals'
bodies): every flat colour of the morph is one C+ material (its normalised colour the key, the prop look's
material base its ramp), the tone cuts are the light quantiles of the morph's own eight views (as
creature_cplus.derive takes them from a rest pose). Review only: nothing goes into game/.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
sys.path.insert(0, str(HERE))
import creature_cplus  # noqa: E402
import character  # noqa: E402
import duskroot  # noqa: E402
import morphs  # noqa: E402
from looks import Morph  # noqa: E402
from model_gate import ORDER  # noqa: E402  (the sheets' column order: S, SE, E, ... SW)

cp = creature_cplus.cp
OUT = REPO / "build" / "fish"
RAW, PIXEL, SHEETS = OUT / "raw", OUT / "pixel", OUT / "sheets"


def profile(kind: str) -> dict:
    """The kind's render profile (character.profile_name: large kinds have a bigger frame). Read here, not
    through blender_render_rig.load_profile, which needs Blender."""
    name = character.profile_name(duskroot.KINDS[kind].anatomy.length_m)
    return {**json.loads((TOOLS / "profiles" / f"{name}.json").read_text()), "profile": name}


GROUNDS = {"mid": (86, 104, 96), "dark": (24, 30, 38)}   # a mid and a dark ground under every row
ZOOM = 3            # integer scale of the sheet's pixel rows (nearest neighbour)
PAD, LABEL_W = 6, 190
TEXT = (232, 232, 222)
PAGE = (36, 40, 48)
WATER_PLANTS = REPO / "game" / "assets" / "runtime" / "world" / "props" / "aquatic"
PLANTS = ("reed", "lily_pads_a", "seagrass_a", "kelp_a", "finger_coral")   # beside the fish on the overview
CUTS_FILE = "cuts.json"          # the morph's tone cuts, taken from its rest pose
PROP_M_PER_PX = 1.0 / cp.PX_PER_METRE   # world props render at the props' density
PLAYER = REPO / "game" / "assets" / "runtime" / "characters" / "rifthollow" / "v7" / "animations"
PLAYER_POSES = ("idle", "swim_idle")   # the player beside the fish, at the same density (3.4 m / 192 px)
FONT_FILE, FONT_SIZE = "/System/Library/Fonts/Helvetica.ttc", 13   # the sheets' labels need umlauts


def label_font() -> ImageFont.ImageFont:
    try:
        return ImageFont.truetype(FONT_FILE, FONT_SIZE)
    except OSError:
        return ImageFont.load_default()


def morph_character(kind: str, morph: Morph) -> dict:
    """The morph's character dict with its flat colours as the C+ materials (the glow band stays exact)."""
    char = character.character(kind, morph, duskroot.KINDS[kind].anatomy.length_m)
    glow = set(morph.glow)
    char["cplus"]["materials"] = [{"key": list(cp.normalised(c)), "base": list(cp.material_base(c))}
                                  for name, c in morph.colours.items() if name not in glow]
    return char


def post_morph(kind: str, morph: Morph) -> dict:
    """The eight C+ frames of one morph (logical = output size), written as PNGs; returns their paths."""
    folder = RAW / kind / morph.name
    man = json.loads((folder / "manifest.json").read_text())
    char = morph_character(kind, morph)
    prof = profile(kind)
    frame = creature_cplus.Frame(char, prof, man["data"])
    anchor = prof["frame_anchor"][1]
    pixels = {d: frame.reduce(REPO / man["frames"][d][0], REPO / man["data"]["frames"][d][0], anchor)
              for d in man["frames"]}
    light = sorted(i["light"] for px in pixels.values() for i in px.values() if not i["glow"])
    char["cplus"]["cuts"] = [round(light[int(len(light) * q)], 3) for q in cp.CUTS]
    # the cuts stay fixed from the rest pose on, so a clip's tone areas never flicker (review_clips.py)
    (PIXEL / kind / morph.name).mkdir(parents=True, exist_ok=True)
    (PIXEL / kind / morph.name / CUTS_FILE).write_text(json.dumps({"cuts": char["cplus"]["cuts"]}))
    look = creature_cplus.Look(char)
    size = (prof["output_width"], prof["output_height"])
    out = {}
    for d, px in pixels.items():
        img = look.stylise(px, size, frame.m_px, effect=False)
        path = PIXEL / kind / morph.name / f"{d.lower()}.png"
        path.parent.mkdir(parents=True, exist_ok=True)
        img.save(path)
        out[d] = str(path)
    return out


def _frames(kind: str, morph: Morph) -> dict:
    return {d: Image.open(PIXEL / kind / morph.name / f"{d.lower()}.png").convert("RGBA") for d in ORDER}


def crop_box(images: list[Image.Image]) -> tuple:
    boxes = [im.getchannel("A").getbbox() for im in images if im.getchannel("A").getbbox()]
    return (min(b[0] for b in boxes) - 2, min(b[1] for b in boxes) - 2, max(b[2] for b in boxes) + 2,
            max(b[3] for b in boxes) + 2)


def kind_sheet(kind: str) -> Path:
    """One kind: per morph a row of the eight directions at ZOOM on the mid ground, then on the dark one,
    each with its 1x sprite beside it."""
    k = duskroot.KINDS[kind]
    rows = []
    for morph in morphs.MORPHS[kind]():
        frames = _frames(kind, morph)
        rows.append((morph, frames))
    box = crop_box([f for _, frames in rows for f in frames.values()])
    cw, ch = (box[2] - box[0]) * ZOOM, (box[3] - box[1]) * ZOOM
    head = 46
    width = LABEL_W + len(ORDER) * (cw + PAD) + PAD
    height = head + len(rows) * len(GROUNDS) * (ch + PAD) + PAD
    page = Image.new("RGB", (width, height), PAGE)
    draw = ImageDraw.Draw(page)
    title = f"{k.label}  ({k.species}, element {k.element}, {k.anatomy.length_m:.2f} m)"
    draw.text((PAD, 6), title, fill=TEXT, font=label_font())
    for i, d in enumerate(ORDER):
        draw.text((LABEL_W + i * (cw + PAD) + 2, 28), d, fill=TEXT, font=label_font())
    y = head
    for morph, frames in rows:
        for ground, colour in GROUNDS.items():
            draw.text((PAD, y + 4), f"{morph.label} ({morph.name})\n{ground}", fill=TEXT, font=label_font())
            for i, d in enumerate(ORDER):
                x = LABEL_W + i * (cw + PAD)
                cell = Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), colour + (255,))
                cell.alpha_composite(frames[d].crop(box))
                page.paste(cell.resize((cw, ch), Image.NEAREST), (x, y))
            small = Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), colour + (255,))
            small.alpha_composite(frames["E"].crop(box))
            page.paste(small, (PAD, y + ch - small.height))
            y += ch + PAD
    path = SHEETS / f"{kind}.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    page.save(path)
    return path


def overview(kinds: list[str]) -> Path:
    """Every morph of every kind seen from the side (E) at its game size beside the player's frame and the
    water plants (scaled from the props' 24 px/m to the fish density, nearest neighbour), at ZOOM."""
    poses = [PLAYER / pose / "east" / "frame_00.png" for pose in PLAYER_POSES]
    plants = [WATER_PLANTS / f"aqua_{n}_r0.png" for n in PLANTS]
    plants = [p for p in plants if p.exists()]
    k_plant = PROP_M_PER_PX / character.GAME_PIXEL_SIZE
    figures = []
    for kind in kinds:
        for morph in morphs.MORPHS[kind]():
            im = _frames(kind, morph)["E"]
            figures.append((f"{duskroot.KINDS[kind].label}\n{morph.label}", im.crop(im.getchannel("A").getbbox())))
    if not figures:
        raise SystemExit("no rendered kind to show (render_blender.py first)")
    scenery = []
    for pose, path in zip(PLAYER_POSES, poses):
        if path.exists():
            im = Image.open(path).convert("RGBA")
            scenery.append((f"Rifthollow {pose}", im.crop(im.getchannel("A").getbbox())))
    for p in plants:
        im = Image.open(p).convert("RGBA")
        im = im.crop(im.getchannel("A").getbbox())
        size = (round(im.width * k_plant), round(im.height * k_plant))
        scenery.append((p.stem.removesuffix("_r0"), im.resize(size, Image.NEAREST)))
    cols = 8
    cell_w = max(im.width for _, im in figures) * ZOOM + 16
    cell_h = max(im.height for _, im in figures) * ZOOM + 40
    rows = -(-len(figures) // cols)
    scen_h = max(im.height for _, im in scenery) * ZOOM + 40 if scenery else 0
    scen_w = sum(im.width * ZOOM + 16 for _, im in scenery)
    width = max(cols * cell_w, scen_w) + 2 * PAD
    page = Image.new("RGB", (width, rows * cell_h + scen_h + 3 * PAD + 24), GROUNDS["mid"])
    draw = ImageDraw.Draw(page)
    draw.text((PAD, 4), "Game sizes (fish 0.0177 m/px; plants scaled to that density), view E",
              fill=TEXT, font=label_font())
    for i, (label, im) in enumerate(figures):
        x, y = PAD + (i % cols) * cell_w, 24 + (i // cols) * cell_h
        page.paste(im.resize((im.width * ZOOM, im.height * ZOOM), Image.NEAREST), (x, y + 28),
                   im.resize((im.width * ZOOM, im.height * ZOOM), Image.NEAREST))
        draw.text((x, y), label, fill=TEXT, font=label_font())
    x, y = PAD, 24 + rows * cell_h + PAD
    for label, im in scenery:
        big = im.resize((im.width * ZOOM, im.height * ZOOM), Image.NEAREST)
        page.paste(big, (x, y + scen_h - 24 - big.height), big)
        draw.text((x, y + scen_h - 18), label, fill=TEXT, font=label_font())
        x += big.width + 16
    path = SHEETS / "overview.png"
    page.save(path)
    return path


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("step", choices=("post", "sheets"))
    ap.add_argument("kinds", nargs="?", default=",".join(duskroot.KINDS))
    ap.add_argument("--morph", default=None, help="post: only this morph (one rendered with render_blender --morph)")
    a = ap.parse_args()
    kinds = [k for k in a.kinds.split(",") if (RAW / k).exists()]
    if a.step == "post":
        for kind in kinds:
            chosen = [m for m in morphs.MORPHS[kind]() if not a.morph or m.name == a.morph]
            if not chosen:
                raise SystemExit(f"{kind} has no morph {a.morph!r}")
            for morph in chosen:
                if not (RAW / kind / morph.name / "manifest.json").exists():
                    raise SystemExit(f"{kind}/{morph.name} is not rendered: render it, or post with --morph")
                post_morph(kind, morph)
                print("posted", kind, morph.name)
        return
    for kind in kinds:
        print(kind_sheet(kind))
    print(overview(kinds))


if __name__ == "__main__":
    main()
