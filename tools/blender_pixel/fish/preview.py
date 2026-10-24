"""Quick shape preview of the fish anatomy without Blender (plain Python + Pillow): a flat-shaded clay
render of every species from the side, from above and from the game's 25 degree camera, drawn face by face
from back to front. For working on the anatomy tables only; the review renders go through Blender
(`review.py`).

    python3 tools/blender_pixel/fish/preview.py [species,...] [--px-per-m 400] [--out build/fish/preview.png]
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
sys.path.insert(0, str(HERE))
import anatomy  # noqa: E402
import species  # noqa: E402

ELEVATION = 25.0                 # the game camera's elevation (profiles/duskroot_pixel_creature_128.json)
LIGHT = (-0.45, -0.55, 0.7)      # toward the light: up, left and toward the camera
STEPS = [(0.0, 0.42), (0.25, 0.62), (0.55, 0.82), (0.8, 1.0)]   # clay light steps (cosine, brightness)
CLAY = {"body": (176, 168, 150), "eye": (60, 56, 70), "scute": (210, 200, 176), "fin": (150, 160, 170),
        "barbel": (196, 170, 140)}
BG = (54, 62, 72)
MARGIN = 12
GAME_M_PER_PX = 0.0177       # the player's sprite density (user 2026-10-23: the fish at it)
VIEWS = (("side", 90.0, 0.0), ("top", 90.0, 90.0), ("game E", 90.0, ELEVATION), ("game SE", 45.0, ELEVATION),
         ("game S", 0.0, ELEVATION))


def _project(p: tuple, yaw: float, elev: float) -> tuple[float, float, float]:
    """(screen x, screen up, depth) of a model point turned by yaw (degrees, 0 = facing the camera)."""
    a = math.radians(yaw)
    x = p[0] * math.cos(a) - p[1] * math.sin(a)
    y = p[0] * math.sin(a) + p[1] * math.cos(a)
    e = math.radians(elev)
    return x, y * math.sin(e) + p[2] * math.cos(e), y * math.cos(e) - p[2] * math.sin(e)


def _tone(part: str) -> tuple:
    if part.startswith("barbel"):
        return CLAY["barbel"]
    return CLAY.get(part, CLAY["fin"])


def render(model: anatomy.Model, yaw: float, elev: float, px_per_m: float, colour=None) -> Image.Image:
    pts = [_project(p, yaw, elev) for p in model.verts]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    w = int((max(xs) - min(xs)) * px_per_m) + 2 * MARGIN
    h = int((max(ys) - min(ys)) * px_per_m) + 2 * MARGIN
    img = Image.new("RGB", (w, h), BG)
    draw = ImageDraw.Draw(img)
    x0, y1 = min(xs), max(ys)
    light = anatomy._norm(LIGHT)
    order = sorted(model.faces, key=lambda f: -sum(pts[i][2] for i in f.verts) / len(f.verts))
    for face in order:
        a, b, c = (model.verts[i] for i in face.verts[:3])
        n = anatomy._norm(anatomy._cross(anatomy._add(b, a, -1.0), anatomy._add(c, a, -1.0)))
        # turn the normal with the model and face it to the camera (fins are seen from both sides)
        nt = _project(n, yaw, elev)
        to_cam = nt[2] < 0
        world_n = (n[0] * math.cos(math.radians(yaw)) - n[1] * math.sin(math.radians(yaw)),
                   n[0] * math.sin(math.radians(yaw)) + n[1] * math.cos(math.radians(yaw)), n[2])
        if not to_cam:
            world_n = tuple(-v for v in world_n)
        cosine = sum(u * v for u, v in zip(world_n, light))
        bright = max(m for t, m in STEPS if cosine >= t) if cosine >= 0 else STEPS[0][1]
        base = colour(face) if colour else _tone(face.part)
        fill = tuple(int(c * bright) for c in base)
        poly = [((pts[i][0] - x0) * px_per_m + MARGIN, (y1 - pts[i][1]) * px_per_m + MARGIN) for i in face.verts]
        draw.polygon(poly, fill=fill)
    return img


def morph_colour(model: anatomy.Model, morph):
    """face -> the morph's flat colour (looks.Morph.tone)."""
    body = anatomy.Body(model.anatomy)
    return lambda face: morph.colours[morph.tone(face, body.top_f, body.bottom_f)]


def morph_sheet(names: list[str], px_per_m: float, game_px_per_m: float, out: Path) -> Path:
    """Every morph of the species: the side and the game view at `px_per_m`, then the game views at the
    sprite's density (no smoothing, nearest-neighbour enlarged 4x) for a first feel of the pixel size."""
    import duskroot
    import morphs
    rows = []
    for name in names:
        kind = duskroot.KINDS[name]
        model = anatomy.build(kind.anatomy)
        scale = px_per_m * 0.4 / kind.anatomy.length_m
        for morph in morphs.MORPHS[name]():
            colour = morph_colour(model, morph)
            ims = [render(model, yaw, elev, scale, colour) for _, yaw, elev in VIEWS[:4]]
            small = [render(model, yaw, elev, game_px_per_m, colour) for yaw in (90.0, 45.0, 0.0, 315.0)
                     for elev in (ELEVATION,)]
            ims += [im.resize((im.width * 4, im.height * 4), Image.NEAREST) for im in small]
            rows.append((f"{kind.label}\n{morph.label}\n({name}, {kind.element})", ims))
    return _page(rows, out)


def _page(rows: list, out: Path) -> Path:
    width = max(sum(im.width for im in ims) + 12 * len(ims) for _, ims in rows) + 150
    height = sum(max(im.height for im in ims) + 8 for _, ims in rows) + 16
    page = Image.new("RGB", (width, height), (32, 36, 44))
    draw = ImageDraw.Draw(page)
    y = 8
    for label, ims in rows:
        draw.text((6, y + 6), label, fill=(230, 230, 220))
        x = 150
        for im in ims:
            page.paste(im, (x, y))
            x += im.width + 12
        y += max(im.height for im in ims) + 8
    out.parent.mkdir(parents=True, exist_ok=True)
    page.save(out)
    return out


def sheet(names: list[str], px_per_m: float, out: Path) -> Path:
    rows = []
    for name in names:
        model = anatomy.build(species.SPECIES[name])
        scale = px_per_m * 0.4 / species.SPECIES[name].length_m   # every fish drawn about as long
        rows.append((name, [render(model, yaw, elev, scale) for _, yaw, elev in VIEWS]))
    width = max(sum(im.width for im in ims) + 20 * len(ims) for _, ims in rows) + 120
    height = sum(max(im.height for im in ims) + 10 for _, ims in rows) + 30
    page = Image.new("RGB", (width, height), (32, 36, 44))
    draw = ImageDraw.Draw(page)
    for i, (label, _, _) in enumerate(VIEWS):
        draw.text((120 + i * 10, 8), "", fill=(220, 220, 220))
    y = 24
    for name, ims in rows:
        draw.text((8, y + 8), name, fill=(230, 230, 220))
        x = 120
        for (label, _, _), im in zip(VIEWS, ims):
            page.paste(im, (x, y))
            draw.text((x + 2, y + 2), label, fill=(200, 200, 190))
            x += im.width + 20
        y += max(im.height for im in ims) + 10
    out.parent.mkdir(parents=True, exist_ok=True)
    page.save(out)
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="?", default=",".join(species.SPECIES))
    ap.add_argument("--px-per-m", type=float, default=400.0)
    ap.add_argument("--out", default=str(REPO / "build" / "fish" / "preview.png"))
    ap.add_argument("--morphs", action="store_true", help="every morph in its colours")
    ap.add_argument("--game-px-per-m", type=float, default=1.0 / GAME_M_PER_PX)
    a = ap.parse_args()
    names = a.names.split(",")
    if a.morphs:
        print(morph_sheet(names, a.px_per_m, a.game_px_per_m, Path(a.out)))
    else:
        print(sheet(names, a.px_per_m, Path(a.out)))


if __name__ == "__main__":
    main()
