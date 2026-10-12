"""Riftweave look mockups, round 2: directions B, C and D on beds drawn by Codex.

Review material, never shipped. Beds are the raw Codex pictures reduced to one
texel per HUD unit (2 screen px); discs and bronze sockets are the approved
parts; roots, cracks, seam and keystone frames and stage diamonds are code.

Usage: tree_mockups_r2.py <worktree> <out dir>
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

import tree_mockups as m

BEDS = Path.home() / "Downloads/Inspo/skill_tree"
NAMES = ["Formen", "Auflösen", "Kampf", "Körper", "Binden", "Resonanz"]
EMPTY = (22, 28, 42)


def snap_bed(key: str, texels: int, keyed: bool, darken: float) -> Image.Image:
    path = sorted(BEDS.glob(f"*_codex_tree_bed_{key}_*_r1.png"))[-1]
    image = Image.open(path).convert("RGBA")
    if keyed:
        pixels = image.load()
        for y in range(image.height):
            for x in range(image.width):
                r, g, b, _ = pixels[x, y]
                if r > 150 and b > 150 and g < 120 and r - g > 70:
                    pixels[x, y] = (10, 13, 20, 0)
        image = image.crop(image.getchannel("A").getbbox())
    size = (texels, round(texels * image.height / image.width))
    premultiplied = Image.new("RGBA", image.size, (10, 13, 20, 255))
    premultiplied.alpha_composite(image)
    small_rgb = premultiplied.convert("RGB").resize(size, Image.BOX)
    small_rgb = small_rgb.quantize(32, dither=Image.Dither.NONE).convert("RGB")
    small_rgb = small_rgb.point(lambda value: int(value * darken))
    alpha = image.getchannel("A").resize(size, Image.BOX).point(lambda a: 255 if a > 127 else 0)
    out = small_rgb.convert("RGBA")
    out.putalpha(alpha)
    return out.resize((size[0] * 2, size[1] * 2), Image.NEAREST)


def gems(draw: ImageDraw.ImageDraw, cx: int, cy: int, total: int, done: int) -> None:
    for i in range(total):
        angle = math.radians(90 + (i - (total - 1) / 2) * 27)
        x, y = round(cx + 31 * math.cos(angle)), round(cy + 31 * math.sin(angle))
        draw.polygon([(x, y - 7), (x + 7, y), (x, y + 7), (x - 7, y)], fill=m.INK)
        draw.polygon([(x, y - 5), (x + 5, y), (x, y + 5), (x - 5, y)], fill=m.BRONZE[2])
        if i < done:
            draw.polygon([(x, y - 4), (x + 4, y), (x, y + 4), (x - 4, y)], fill=m.ELEMENT_RAMP[4])
            draw.rectangle((x - 1, y - 2, x, y - 1), fill=m.PALE)
        else:
            draw.polygon([(x, y - 3), (x + 3, y), (x, y + 3), (x - 3, y)], fill=EMPTY)


def node(canvas: Image.Image, cx: int, cy: int, name: str, state: str, total: int, done: int,
         kind: str = "node", selected: bool = False) -> None:
    draw = ImageDraw.Draw(canvas)
    if state == "open" and done == 0:  # can be taken now: a bright ring outside the socket
        draw.ellipse((cx - 33, cy - 33, cx + 33, cy + 33), fill=m.INK)
        draw.ellipse((cx - 32, cy - 32, cx + 32, cy + 32), fill=m.ELEMENT_RAMP[4])
        draw.ellipse((cx - 30, cy - 30, cx + 30, cy + 30), fill=m.INK)
    m.draw_node(canvas, cx, cy, name, state, total, done, "none", kind=kind, selected=selected)
    if state != "rune":
        gems(draw, cx, cy, total, done)


def sealed(canvas: Image.Image, x: int, y: int) -> None:
    draw = ImageDraw.Draw(canvas)
    m.paste(canvas, m.RUNE, x, y)
    m.paste(canvas, m.HUB, x, y)
    draw.line((x - 12, y - 12, x + 12, y + 12), fill=m.INK, width=7)
    draw.line((x - 12, y + 12, x + 12, y - 12), fill=m.INK, width=7)
    draw.line((x - 12, y - 12, x + 12, y + 12), fill=m.BRONZE[1], width=3)
    draw.line((x - 12, y + 12, x + 12, y - 12), fill=m.BRONZE[1], width=3)
    draw.rectangle((x - 5, y - 5, x + 5, y + 5), fill=m.INK)
    draw.rectangle((x - 4, y - 4, x + 4, y + 4), fill=m.BRONZE[3])


def lens_ring(canvas: Image.Image, cx: int, cy: int) -> None:
    draw = ImageDraw.Draw(canvas)
    draw.ellipse((cx - 60, cy - 60, cx + 60, cy + 60), outline=m.INK, width=10)
    draw.ellipse((cx - 58, cy - 58, cx + 58, cy + 58), outline=m.BRONZE[1], width=6)
    draw.ellipse((cx - 57, cy - 57, cx + 57, cy + 57), outline=m.BRONZE[3], width=2)
    for step in (0, 3, 5):
        angle = math.radians(-60 + step * 60)
        x, y = round(cx + 56 * math.cos(angle)), round(cy + 56 * math.sin(angle))
        draw.ellipse((x - 10, y - 10, x + 10, y + 10), fill=m.INK)
        draw.ellipse((x - 8, y - 8, x + 8, y + 8), fill=m.BRONZE[2])
        draw.ellipse((x - 5, y - 5, x + 5, y + 5), fill=m.ELEMENT_RAMP[4] if step == 0 else EMPTY)
    m.paste(canvas, m.icon("element_nature"), cx, cy)
    m.paste(canvas, m.HUB, cx, cy)


class TexelRoots:
    """Roots and cracks drawn on the beds' grid: one texel is 2 screen px."""

    def __init__(self) -> None:
        self.layer = Image.new("RGBA", (m.W // 2, m.H // 2), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.layer)

    def root(self, a, b, seed: int, lit: bool, link: str, reach: bool = False) -> None:
        sway = 7 if link == "root" else 9
        points = [(x // 2, y // 2) for x, y in m.root_points(a, b, seed, sway)]
        wood = (70, 52, 46) if link == "root" else (16, 20, 30)
        self.draw.line(points, fill=m.INK, width=5 if link == "root" else 3)
        if link == "root":
            self.draw.line(points, fill=m.ELEMENT_RAMP[1] if lit else wood, width=3)
        if lit:
            self.draw.line(points, fill=m.ELEMENT_RAMP[4], width=1)
        elif reach:
            for i, (x, y) in enumerate(points):
                if i % 2 == 0:
                    self.draw.point((x, y), fill=m.ELEMENT_RAMP[3])
        elif link != "root":
            self.draw.line(points, fill=wood, width=1)

    def onto(self, canvas: Image.Image) -> None:
        canvas.alpha_composite(self.layer.resize((m.W, m.H), Image.NEAREST))


def roots(layer: TexelRoots, positions: dict, link: str, core_from=None) -> None:
    seed = 0
    for branch in m.BRANCH_ORDER:
        for entry in m.DATA["branches"][branch]["nodes"]:
            key = f"{branch}.{entry['id']}"
            state = m.node_state(branch, entry)[0]
            for parent in entry["from"]:
                parent_key = "core" if parent == "core" else f"{branch}.{parent}"
                parent_lit = parent == "core" or m.TAKEN.get(parent_key, 0) > 0
                seed += 1
                if state == "rune":
                    continue  # no root reaches a rune node yet
                start = positions[parent_key]
                if parent == "core" and core_from is not None:
                    start = core_from(positions[key])
                layer.root(start, positions[key], seed, parent_lit and m.TAKEN.get(key, 0) > 0, link,
                           reach=parent_lit and state == "open")


def nodes(canvas: Image.Image, positions: dict) -> None:
    for branch in m.BRANCH_ORDER:
        for entry in m.DATA["branches"][branch]["nodes"]:
            key = f"{branch}.{entry['id']}"
            state, total, done = m.node_state(branch, entry)
            node(canvas, *positions[key], m.STAND_INS[key], state, total, done,
                 kind="keystone" if entry.get("kind") == "keystone" else "node", selected=key == m.SELECTED)


def wheel(style: str, cx: int, cy: int) -> tuple:
    """The wheel alone on the dimmed world; returns the canvas and the node positions."""
    canvas = m.base_canvas()
    draw = ImageDraw.Draw(canvas)
    bed = snap_bed("B" if style == "root" else "C", 332, True, 0.7)
    m.paste(canvas, bed, cx, cy)
    radius = bed.width // 2
    radii = {1: round(radius * 0.33), 2: round(radius * 0.55), 3: round(radius * 0.82)}
    seam_r, ancient_r = round(radius * 0.69), radius + 38
    link = "root" if style == "root" else "crack"
    positions = {"core": (cx, cy)}
    for i, branch in enumerate(m.BRANCH_ORDER):
        for entry in m.DATA["branches"][branch]["nodes"]:
            spread = entry["angle"] * (17 / 19 if entry["ring"] == 3 else 1)
            angle = math.radians(-60 + i * 60 + spread)
            reach = radii[entry["ring"]]
            positions[f"{branch}.{entry['id']}"] = (round(cx + reach * math.cos(angle)), round(cy + reach * math.sin(angle)))
    layer = TexelRoots()
    roots(layer, positions, link)
    seams = []
    for i in range(6):
        angle = math.radians(-30 + i * 60)
        point = (round(cx + seam_r * math.cos(angle)), round(cy + seam_r * math.sin(angle)))
        seams.append(point)
        if i == 0:
            left, right = m.BRANCH_ORDER[0], m.BRANCH_ORDER[1]
            for parent in (f"{left}.{m.DATA['branches'][left]['nodes'][2]['id']}", f"{right}.{m.DATA['branches'][right]['nodes'][1]['id']}"):
                layer.root(positions[parent], point, 90, False, link, reach=True)
    stalks = []
    for i in range(8):
        angle = math.radians(-67.5 + i * 45)
        inner = (round(cx + (radius - 6) * math.cos(angle)) // 2, round(cy + (radius - 6) * math.sin(angle)) // 2)
        outer = (round(cx + ancient_r * math.cos(angle)), round(cy + ancient_r * math.sin(angle)))
        stalks.append(outer)
        layer.draw.line((*inner, outer[0] // 2, outer[1] // 2), fill=m.INK, width=5)
        layer.draw.line((*inner, outer[0] // 2, outer[1] // 2), fill=m.BRONZE[1] if style != "root" else (70, 52, 46), width=3)
    layer.onto(canvas)
    for outer in stalks:
        sealed(canvas, *outer)
    lens_ring(canvas, cx, cy)
    nodes(canvas, positions)
    for i, point in enumerate(seams):
        node(canvas, *point, m.SEAM_ICONS[i], "locked" if i == 0 else "rune", 1, 0, kind="seam")
    return canvas, positions, radius


def legend(draw, x: int, y: int) -> None:
    m.text(draw, (x, y), "Platzhalter: Wurzeln/Risse, Naht- und Schlüsselrahmen, Rauten sind Code;", 15, m.GREY, bold=False)
    m.text(draw, (x, y + 20), "30 Knotenbilder sind geliehene Scheiben.", 15, m.GREY, bold=False)
    m.text(draw, (x, y + 40), "Bett: Codex-Rohbild, auf das 2-px-Raster reduziert.", 15, m.GREY, bold=False)


def overview(style: str, title: str, note: str) -> Image.Image:
    cx, cy = 440, 462
    canvas, _, radius = wheel(style, cx, cy)
    draw = ImageDraw.Draw(canvas)
    for i, name in enumerate(NAMES):
        angle = math.radians(-60 + i * 60)
        x, y = round(cx + (radius + 26) * math.cos(angle)), round(cy + (radius + 26) * math.sin(angle))
        m.text(draw, (x, y), name, 20, anchor="mm")
    m.detail_panel(canvas, 880, 150, 520, 560, "gems")
    m.text(draw, (880, 30), title, 30)
    for i, line in enumerate(note.split("; ")):
        m.text(draw, (880, 72 + i * 24), line, 18, m.GREY, bold=False)
    legend(draw, 880, 750)
    m.text(draw, (880, 820), "LB / RB  Zweig      Y  zum Kern      A  setzen      X  zurücknehmen", 16, m.GREY, bold=False)
    return canvas


def branch_view(style: str, title: str) -> Image.Image:
    cx, cy = 440, 462
    source, positions, _ = wheel(style, cx, cy)
    box = (cx - 60, cy - 345, cx + 330, cy + 55)
    zoom = source.crop(box).resize(((box[2] - box[0]) * 2, (box[3] - box[1]) * 2), Image.NEAREST)
    canvas = m.base_canvas()
    canvas.alpha_composite(zoom, (30, 80))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle((28, 78, 30 + zoom.width + 1, 80 + zoom.height + 1), outline=m.BRONZE[1], width=2)
    for entry in m.DATA["branches"]["shape"]["nodes"]:
        x, y = positions[f"shape.{entry['id']}"]
        state = m.node_state("shape", entry)[0]
        label = "? ? ?" if state == "rune" else entry["name"]["de"]
        m.text(draw, (30 + (x - box[0]) * 2, 80 + (y - box[1]) * 2 + 86), label, 18,
               m.PALE if state != "locked" else m.GREY, anchor="mm")
    m.detail_panel(canvas, 880, 150, 520, 560, "gems")
    m.text(draw, (30, 24), title, 30)
    m.text(draw, (880, 30), "Zweigansicht: derselbe Ausschnitt doppelt so groß", 20)
    m.text(draw, (880, 62), "Scheiben 96 px, jeder Bildpunkt genau verdoppelt.", 18, m.GREY, bold=False)
    legend(draw, 880, 750)
    return canvas


def hanging(title: str, note: str) -> Image.Image:
    canvas = Image.new("RGBA", (m.W, m.H), m.NAVY + (255,))
    bed = snap_bed("D", 720, False, 0.75)
    canvas.alpha_composite(bed.crop((0, 0, m.W, m.H)), (0, 0))
    draw = ImageDraw.Draw(canvas)
    tiers = {1: 204, 2: 380, 3: 556}
    core = (m.W // 2, 96)
    column = 226
    positions = {"core": core}
    for i, branch in enumerate(m.BRANCH_ORDER):
        centre = m.W // 2 + round((i - 2.5) * column)
        for entry in m.DATA["branches"][branch]["nodes"]:
            offset = {0: 0, -14: -42, 14: 42, -19: -74, 19: 74}[entry["angle"]]
            positions[f"{branch}.{entry['id']}"] = (centre + offset, tiers[entry["ring"]])
    rail = 148
    layer = TexelRoots()
    for i, branch in enumerate(m.BRANCH_ORDER):  # the core's roots run along the rail to each strand
        first = positions[f"{branch}.{m.DATA['branches'][branch]['nodes'][0]['id']}"]
        lit = m.TAKEN.get(f"{branch}.{m.DATA['branches'][branch]['nodes'][0]['id']}", 0) > 0
        span = (core[0] // 2, rail // 2, first[0] // 2, rail // 2)
        layer.draw.line(span, fill=m.INK, width=5)
        layer.draw.line(span, fill=m.BRONZE[1], width=3)
        if lit:
            layer.draw.line(span, fill=m.ELEMENT_RAMP[4], width=1)
    roots(layer, positions, "root", core_from=lambda point: (point[0], rail))
    layer.root(core, (core[0], rail), 400, True, "root")
    layer.onto(canvas)
    for step in (0, 3, 5):  # the lenses: the turning ring laid out as a rail
        x = m.W // 2 + round((step - 2.5) * column)
        draw.ellipse((x - 12, rail - 12, x + 12, rail + 12), fill=m.INK)
        draw.ellipse((x - 10, rail - 10, x + 10, rail + 10), fill=m.BRONZE[2])
        draw.ellipse((x - 6, rail - 6, x + 6, rail + 6), fill=m.ELEMENT_RAMP[4] if step == 0 else EMPTY)
    m.paste(canvas, m.icon("element_nature"), *core)
    m.paste(canvas, m.HUB, *core)
    nodes(canvas, positions)
    for i in range(5):
        x = m.W // 2 + round((i - 2) * column)
        node(canvas, x, 468, m.SEAM_ICONS[i], "locked" if i == 0 else "rune", 1, 0, kind="seam")
    for x in (34, m.W - 34):  # the sixth seam joins the first and the last strand: shown at both edges
        node(canvas, x, 468, m.SEAM_ICONS[5], "rune", 1, 0, kind="seam")
    for i in range(8):
        sealed(canvas, 150 + i * 163, 738)
    for i, name in enumerate(NAMES):
        centre = m.W // 2 + round((i - 2.5) * column)
        m.text(draw, (centre + 44, 172), name, 18, anchor="lm")
    draw.rectangle((0, 826, m.W, m.H), fill=m.INK)
    draw.rectangle((0, 828, m.W, 829), fill=m.BRONZE[1])
    draw.rectangle((0, 832, m.W, m.H), fill=m.PLATE)
    m.paste(canvas, m.icon("tpl_level"), 44, 866)
    m.paste(canvas, m.CHOSEN, 44, 866)
    m.text(draw, (86, 838), "Schichtkunde", 22)
    m.text(draw, (250, 842), "Formen · Ring III · Stufe 0 / 2", 18, m.GREY, bold=False)
    m.text(draw, (86, 868), "Doppelzug: Ein Strich formt zwei Schichten.", 18, bold=False)
    m.text(draw, (m.W - 24, 852), "A  Setzen · 1 Punkt      Freie Punkte  6", 20, anchor="rm")
    m.text(draw, (m.W - 24, 880), "LB / RB  Strang      X  zurücknehmen      Y  Wissen und Stufen", 16, m.GREY, anchor="rm", bold=False)
    m.text(draw, (24, 20), title, 28)
    m.text(draw, (24, 56), note, 16, m.GREY, bold=False)
    return canvas


def main() -> None:
    m.OUT.mkdir(parents=True, exist_ok=True)
    jobs = {
        "B_wurzelscheibe": overview("root", "B  Wurzelscheibe", "Stammschnitt von Codex, Jahresringe = Ringe; Nähte sitzen auf der Ringgrenze."),
        "B_zweig": branch_view("root", "B  Wurzelscheibe · Zweig Formen"),
        "C_rissstein": overview("slate", "C  Rissstein", "Schiefertafel von Codex mit Bronzeringen; Risse reißen vom Kern zu den Fassungen."),
        "C_zweig": branch_view("slate", "C  Rissstein · Zweig Formen"),
        "D_haengewurzeln": hanging("D  Hängewurzeln", "Linsen auf der Schiene, Erdschichten = Ringe, sechste Naht an beiden Rändern."),
    }
    for name, image in jobs.items():
        path = m.OUT / f"2026-10-12_tree_r2_{name}.png"
        if path.exists():
            raise SystemExit(f"refusing to overwrite {path}")
        image.convert("RGB").save(path)
        print(path)


if __name__ == "__main__":
    main()
