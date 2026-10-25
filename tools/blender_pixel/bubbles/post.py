"""Pixel post of the bubbles: raw passes -> frames, the packed sheet and its manifest (Pillow only).

    python3 tools/blender_pixel/bubbles/post.py

Per output pixel (a supersample x supersample block of the raw passes): binary alpha by majority, the
majority id colour names the material, the median light of that material's samples against the light of
a face looking at the camera picks the tone (bubbles.json "tone_cuts": shadow, base, light, highlight),
lone tones fold into their neighbours. Glyphs get the HUD's near-black outline, the bubbles the light
paper outline (pixelpost.outer_outline). The 9-slice pieces are cut from the template; its straight
edges must repeat exactly, and the tail piece must end in plain bottom edge on both sides.

Writes build/bubbles/frames/<piece>.png, build/bubbles/sheet.png and build/bubbles/manifest.json (the
runtime manifest: rects in the sheet, the emote bubble's glyph field, the 9-slice and its tail).
"""
from __future__ import annotations

import json
import statistics
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
sys.path.insert(0, str(HERE.parent))
from pixelpost import outer_outline  # noqa: E402

SPEC = json.loads((HERE / "bubbles.json").read_text())
BUILD = REPO / "build/bubbles"
RAW = BUILD / "raw"
FRAMES = BUILD / "frames"
OPAQUE = 128            # raw alpha from which a sample counts as shape
ID_TOLERANCE = 3        # id colours are flat emissions; rounding stays within this
SHEET_WIDTH = 128       # packed sheet width (px); shelves of frames in rows
SHEET_GAP = 1           # transparent px between packed frames
MANIFEST_SCHEMA = 1
N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))


def material_of(colour: tuple) -> str | None:
    for key, mat in SPEC["materials"].items():
        if all(abs(a - b) <= ID_TOLERANCE for a, b in zip(colour, mat["id"])):
            return key
    return None


def pixelize(name: str, front: float, span: float) -> tuple[Image.Image, list[list]]:
    """The frame of a piece and its per-pixel (material, tone) grid (None where transparent)."""
    ids = Image.open(RAW / f"id_{name}.png").convert("RGBA")
    data = Image.open(RAW / f"data_{name}.png").convert("RGBA")
    ss = SPEC["supersample"]
    w, h = ids.width // ss, ids.height // ss
    id_px, data_px = ids.load(), data.load()
    cuts = SPEC["tone_cuts"]
    grid: list[list] = [[None] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            samples = [(id_px[x * ss + i, y * ss + j], data_px[x * ss + i, y * ss + j][0])
                       for j in range(ss) for i in range(ss)]
            shape = [(material_of(c[:3]), light) for c, light in samples if c[3] >= OPAQUE]
            shape = [(m, light) for m, light in shape if m is not None]
            if 2 * len(shape) < ss * ss:
                continue
            mats = [m for m, _ in shape]
            mat = max(sorted(set(mats)), key=mats.count)
            light = statistics.median(light for m, light in shape if m == mat) / 255.0 * span
            ratio = light / front if front > 0 else 1.0
            tone = sum(1 for cut in cuts if ratio >= cut)
            grid[y][x] = (mat, tone)
    grid = fold_lone_tones(grid)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            if grid[y][x] is not None:
                mat, tone = grid[y][x]
                px[x, y] = (*SPEC["materials"][mat]["ramp"][tone], 255)
    return img, grid


def fold_lone_tones(grid: list[list]) -> list[list]:
    """A pixel whose tone none of its 4 neighbours shares, while three or more neighbours of the same
    material share one other tone, takes that tone (shading specks of a few samples)."""
    h, w = len(grid), len(grid[0])
    out = [row[:] for row in grid]
    for y in range(h):
        for x in range(w):
            cell = grid[y][x]
            if cell is None:
                continue
            near = [grid[y + dy][x + dx] for dx, dy in N4 if 0 <= x + dx < w and 0 <= y + dy < h]
            same = [n for n in near if n is not None and n[0] == cell[0]]
            if any(n[1] == cell[1] for n in same):
                continue
            tones = [n[1] for n in same]
            best = max(sorted(set(tones)), key=tones.count) if tones else None
            if best is not None and tones.count(best) >= 3:
                out[y][x] = (cell[0], best)
    return out


def nine_slice(frame: Image.Image) -> dict:
    """Cut the template into corners, edge strips, centre and tail; checks the edges repeat exactly."""
    shape = SPEC["bubbles"]["nine"]
    fw, fh = shape["frame"]
    c = shape["corner"]
    x0 = (fw - shape["body"][0]) // 2 - 1          # left outline column
    x1 = x0 + shape["body"][0] + 1                  # right outline column
    y0 = shape["top_row"] - 1                       # top outline row
    y1 = y0 + shape["body"][1] + 1                  # bottom outline row
    width, height = x1 - x0 + 1, y1 - y0 + 1
    body = frame.crop((x0, y0, x1 + 1, y1 + 1))
    tail_top = SPEC["bubbles"]["tail"]["top"]
    tail_cols = set(range(int(width / 2 - tail_top / 2) - 2, int(width / 2 + tail_top / 2) + 2))
    strip_x = c + 1
    columns = [tuple(body.getpixel((x, y)) for y in range(height)) for x in range(c, width - c)]
    top_rows = [col[:c] for col in columns]
    if len(set(top_rows)) != 1:
        raise ValueError("nine_template: the top edge does not repeat")
    bottom = [col[height - c:] for x, col in zip(range(c, width - c), columns) if x not in tail_cols]
    if len(set(bottom)) != 1:
        raise ValueError("nine_template: the bottom edge does not repeat away from the tail")
    rows = [tuple(body.getpixel((x, y)) for x in range(width)) for y in range(c, height - c)]
    if len(set(rows)) != 1:
        raise ValueError("nine_template: the side edges do not repeat")
    pieces = {
        "tl": body.crop((0, 0, c, c)), "t": body.crop((strip_x, 0, strip_x + 1, c)), "tr": body.crop((width - c, 0, width, c)),
        "l": body.crop((0, c, c, c + 1)), "c": body.crop((strip_x, c, strip_x + 1, c + 1)),
        "r": body.crop((width - c, c, width, c + 1)),
        "bl": body.crop((0, height - c, c, height)), "b": body.crop((strip_x, height - c, strip_x + 1, height)),
        "br": body.crop((width - c, height - c, width, height)),
    }
    # the tail: the narrowest centred band whose outer columns are plain bottom edge, from the corner rows
    # down to the frame's last opaque row
    plain = tuple(body.getpixel((strip_x, y)) for y in range(height - c, height))
    last = max(y for y in range(fh) for x in range(fw) if frame.getpixel((x, y))[3])
    for half in range(int(tail_top / 2) + 1, width // 2 - c):
        left, right = x0 + width // 2 - half, x0 + width // 2 + half - 1
        edge_ok = all(tuple(frame.getpixel((x, y0 + height - c + k)) for k in range(c)) == plain for x in (left, right))
        below_ok = all(not frame.getpixel((x, y))[3] for x in (left, right) for y in range(y1 + 1, last + 1))
        if edge_ok and below_ok:
            break
    else:
        raise ValueError("nine_template: no tail band ends in plain bottom edge")
    tail = frame.crop((left, y0 + height - c, right + 1, last + 1))
    return {"corner": c, "pieces": pieces, "tail": tail, "tail_join": c - 1, "template": [width, height]}


def check_field(frames: dict[str, Image.Image]) -> None:
    """Every glyph frame, centred in the emote bubble's field as WorldBubble places it, keeps all its
    visible pixels inside the field (a glyph never paints over the bubble's rim)."""
    emote = SPEC["bubbles"]["emote"]
    fx, fy = (emote["frame"][0] - emote["body"][0]) // 2, emote["top_row"]
    fw, fh = emote["body"]
    for name, img in frames.items():
        if "__" not in name:
            continue
        gx, gy = fx + (fw - img.width) // 2, fy + (fh - img.height) // 2
        box = img.getbbox()
        if box is None:
            continue
        if gx + box[0] < fx or gy + box[1] < fy or gx + box[2] > fx + fw or gy + box[3] > fy + fh:
            raise ValueError(f"{name}: its pixels leave the emote bubble's field")


def expected_pieces() -> list[str]:
    names = []
    for glyph, spec in SPEC["glyphs"].items():
        names += [f"{glyph}__grow{i}" for i in range(len(SPEC["grow_scales"]))]
        names += [f"{glyph}__loop{j}" for j in range(len(spec.get("loop", [])))]
    return names + ["emote_bubble", "nine_template"]


def pack(images: dict[str, Image.Image]) -> tuple[Image.Image, dict]:
    """Shelf packing in insertion order: name -> [x, y, w, h]."""
    rects, x, y, shelf = {}, 0, 0, 0
    for name, img in images.items():
        if x + img.width > SHEET_WIDTH:
            x, y, shelf = 0, y + shelf + SHEET_GAP, 0
        rects[name] = [x, y, img.width, img.height]
        x += img.width + SHEET_GAP
        shelf = max(shelf, img.height)
    sheet = Image.new("RGBA", (SHEET_WIDTH, y + shelf), (0, 0, 0, 0))
    for name, img in images.items():
        sheet.paste(img, tuple(rects[name][:2]))
    return sheet, rects


def main() -> None:
    raw = json.loads((RAW / "manifest.json").read_text())
    front, span = raw["front_light"], raw["data_light_span"]
    missing = [n for n in expected_pieces() if n not in raw["pieces"] or not (RAW / f"id_{n}.png").exists()]
    if missing:
        raise SystemExit(f"bubbles: raw passes missing for {', '.join(missing[:6])}"
                         f"{' ...' if len(missing) > 6 else ''}: run a full build (build.py without --only) first")
    FRAMES.mkdir(parents=True, exist_ok=True)
    frames: dict[str, Image.Image] = {}
    for name in expected_pieces():
        img, _grid = pixelize(name, front, span)
        if name in ("emote_bubble", "nine_template"):
            img = outer_outline(img, tuple(SPEC["outline"]["light"]))
        else:
            img = outer_outline(img, tuple(SPEC["glyph_outline"]))
        img.save(FRAMES / f"{name}.png")
        frames[name] = img
    check_field(frames)
    nine = nine_slice(frames["nine_template"])
    packed: dict[str, Image.Image] = {"emote_bubble": frames["emote_bubble"]}
    packed.update({f"nine_{k}": v for k, v in nine["pieces"].items()})
    packed["nine_tail"] = nine["tail"]
    glyphs: dict[str, dict] = {}
    for name in expected_pieces():
        if "__" not in name:
            continue
        glyph, step = name.split("__")
        kind = "grow" if step.startswith("grow") else "loop"
        glyphs.setdefault(glyph, {"grow": [], "loop": []})[kind].append(name)
        packed[name] = frames[name]
    sheet, rects = pack(packed)
    sheet.save(BUILD / "sheet.png")
    emote = SPEC["bubbles"]["emote"]
    field = [(emote["frame"][0] - emote["body"][0]) // 2, emote["top_row"], emote["body"][0], emote["body"][1]]
    manifest = {
        "schema": MANIFEST_SCHEMA,
        "sheet": "sheet.png",
        "glyph_frame": SPEC["glyph_frame"],
        "emote_bubble": {"rect": rects["emote_bubble"], "field": field},
        "nine": {"corner": nine["corner"], "pieces": {k: rects[f"nine_{k}"] for k in nine["pieces"]},
                 "tail": rects["nine_tail"], "tail_join": nine["tail_join"], "template": nine["template"]},
        "glyphs": {g: {"grow": [rects[n] for n in v["grow"]], "loop": [rects[n] for n in v["loop"]]}
                   for g, v in glyphs.items()},
    }
    (BUILD / "manifest.json").write_text(json.dumps(manifest, indent=1))
    print(f"bubbles: {len(frames)} frames, sheet {sheet.size[0]}x{sheet.size[1]}, {len(glyphs)} glyphs")


if __name__ == "__main__":
    main()
