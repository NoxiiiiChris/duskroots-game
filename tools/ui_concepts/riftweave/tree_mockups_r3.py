"""Riftweave look mockups, round 3: direction D as one scrolling page.

The player's figure stands on the surface, the tree hangs below it through the
soil layers, the Ancients rest in the deep and the detail area follows below.
Review material, never shipped; see round 2 for what is real and what is code.

Usage: tree_mockups_r3.py <worktree> <out dir>
"""
from PIL import Image, ImageDraw

import tree_mockups as m
import tree_mockups_r2 as r

PAGE_H = 1640
SHIFT = 142  # the bed moves down so the figure has air to stand in
SURFACE = 108 + SHIFT
CORE_Y, RAIL_Y = 296, 344
TIERS = {1: 394, 2: 522, 3: 700}
SEAM_Y, ANCIENT_Y = 612, 884
COLUMN = 226
DETAIL_TOP = 1010
FIGURE = m.ROOT / "game/assets/runtime/characters/rifthollow/v6/animations/idle/south/frame_00.png"


class Roots(r.TexelRoots):
    def __init__(self) -> None:
        self.layer = Image.new("RGBA", (m.W // 2, PAGE_H // 2), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.layer)

    def onto(self, canvas: Image.Image) -> None:
        canvas.alpha_composite(self.layer.resize((m.W, PAGE_H), Image.NEAREST))

    def grow(self, a, b, seed: int, part: float) -> None:
        """The lit vein of a root, filled from its start up to `part`."""
        points = [(x // 2, y // 2) for x, y in m.root_points(a, b, seed, 7)]
        dense = []
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            steps = max(abs(x1 - x0), abs(y1 - y0), 1)
            dense += [(round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps)) for i in range(steps)]
        shown = dense[:max(1, round(len(dense) * part))]
        for x, y in shown:
            self.draw.rectangle((x - 1, y - 1, x + 1, y + 1), fill=m.ELEMENT_RAMP[1])
        for x, y in shown:
            self.draw.point((x, y), fill=m.ELEMENT_RAMP[4])
        if part < 1.0:  # the bright tip of the growing vein
            x, y = shown[-1]
            self.draw.rectangle((x - 1, y - 1, x + 1, y + 1), fill=m.PALE)


def layout() -> dict:
    positions = {"core": (m.W // 2, CORE_Y)}
    for i, branch in enumerate(m.BRANCH_ORDER):
        centre = m.W // 2 + round((i - 2.5) * COLUMN)
        for entry in m.DATA["branches"][branch]["nodes"]:
            offset = {0: 0, -14: -42, 14: 42, -19: -74, 19: 74}[entry["angle"]]
            positions[f"{branch}.{entry['id']}"] = (centre + offset, TIERS[entry["ring"]])
    return positions


def edges() -> list:
    found, seed = [], 0
    for branch in m.BRANCH_ORDER:
        for entry in m.DATA["branches"][branch]["nodes"]:
            for parent in entry["from"]:
                seed += 1
                found.append((branch, entry, parent, seed))
    return found


def page(growing: float = -1.0, detail: bool = True) -> Image.Image:
    """growing: -1 the resting page; 0..1 the root to the selected node fills; 2 the stage is set."""
    taken = dict(m.TAKEN)
    if growing >= 2:
        m.TAKEN[m.SELECTED] = 1
    canvas = Image.new("RGBA", (m.W, PAGE_H), (8, 10, 16, 255))
    bed = r.snap_bed("D", 720, False, 0.75)
    sky = bed.getpixel((4, 4))
    ImageDraw.Draw(canvas).rectangle((0, 0, m.W, SHIFT), fill=sky)
    canvas.alpha_composite(bed, (0, SHIFT))
    draw = ImageDraw.Draw(canvas)
    positions = layout()
    layer = Roots()
    core = positions["core"]
    for i, branch in enumerate(m.BRANCH_ORDER):
        first = m.DATA["branches"][branch]["nodes"][0]
        x = positions[f"{branch}.{first['id']}"][0]
        span = (core[0] // 2, RAIL_Y // 2, x // 2, RAIL_Y // 2)
        layer.draw.line(span, fill=m.INK, width=5)
        layer.draw.line(span, fill=m.BRONZE[1], width=3)
        if m.TAKEN.get(f"{branch}.{first['id']}", 0):
            layer.draw.line(span, fill=m.ELEMENT_RAMP[4], width=1)
    growing_edge = None
    for branch, entry, parent, seed in edges():
        key = f"{branch}.{entry['id']}"
        state = m.node_state(branch, entry)[0]
        if state == "rune":
            continue
        parent_key = "core" if parent == "core" else f"{branch}.{parent}"
        parent_lit = parent == "core" or m.TAKEN.get(parent_key, 0) > 0
        start = (positions[key][0], RAIL_Y) if parent == "core" else positions[parent_key]
        layer.root(start, positions[key], seed, parent_lit and m.TAKEN.get(key, 0) > 0, "root",
                   reach=parent_lit and state == "open")
        if key == m.SELECTED and parent_lit:
            growing_edge = (start, positions[key], seed)
    layer.root((core[0], SURFACE + 6), core, 400, True, "root")
    layer.root(core, (core[0], RAIL_Y), 401, True, "root")
    if 0.0 <= growing <= 1.0 and growing_edge is not None:
        layer.grow(*growing_edge, growing)
    layer.onto(canvas)
    for step in (0, 3, 5):
        x = m.W // 2 + round((step - 2.5) * COLUMN)
        draw.ellipse((x - 12, RAIL_Y - 12, x + 12, RAIL_Y + 12), fill=m.INK)
        draw.ellipse((x - 10, RAIL_Y - 10, x + 10, RAIL_Y + 10), fill=m.BRONZE[2])
        draw.ellipse((x - 6, RAIL_Y - 6, x + 6, RAIL_Y + 6), fill=m.ELEMENT_RAMP[4] if step == 0 else r.EMPTY)
    m.paste(canvas, m.icon("element_nature"), *core)
    m.paste(canvas, m.HUB, *core)
    figure = Image.open(FIGURE).convert("RGBA")
    figure = figure.crop(figure.getbbox())
    figure = figure.resize((figure.width * 2, figure.height * 2), Image.NEAREST)
    canvas.alpha_composite(figure, (core[0] - figure.width // 2, SURFACE + 4 - figure.height))
    r.nodes(canvas, positions)
    if growing == 2.0:  # the set stage answers with a bright ring
        x, y = positions[m.SELECTED]
        draw.ellipse((x - 36, y - 36, x + 36, y + 36), outline=m.PALE, width=2)
    for i in range(5):
        x = m.W // 2 + round((i - 2) * COLUMN)
        r.node(canvas, x, SEAM_Y, m.SEAM_ICONS[i], "locked" if i == 0 else "rune", 1, 0, kind="seam")
    for x in (34, m.W - 34):
        r.node(canvas, x, SEAM_Y, m.SEAM_ICONS[5], "rune", 1, 0, kind="seam")
    for i in range(8):
        r.sealed(canvas, 150 + i * 163, ANCIENT_Y)
    for i, name in enumerate(r.NAMES):
        centre = m.W // 2 + round((i - 2.5) * COLUMN)
        m.text(draw, (centre + 44, RAIL_Y + 24), name, 18, anchor="lm")
    m.text(draw, (core[0] + 86, SURFACE - 150), "Spielername", 26)
    m.text(draw, (core[0] + 86, SURFACE - 116), "Stufe 14  ·  Natur II", 18, m.ELEMENT_RAMP[4], bold=False)
    m.text(draw, (core[0] + 86, SURFACE - 90), "Freie Punkte  6", 18, bold=False)
    m.text(draw, (24, 20), "Rissgeflecht", 30)
    if detail:
        detail_area(canvas)
    m.TAKEN.clear()
    m.TAKEN.update(taken)
    return canvas


def detail_area(canvas: Image.Image) -> None:
    draw = ImageDraw.Draw(canvas)
    top = DETAIL_TOP
    draw.rectangle((0, top, m.W, top + 5), fill=m.INK)
    draw.rectangle((0, top + 2, m.W, top + 3), fill=m.BRONZE[1])
    draw.rectangle((0, top + 6, m.W, PAGE_H), fill=m.PLATE)
    big = m.icon("tpl_level").resize((96, 96), Image.NEAREST)
    m.paste(canvas, big, 120, top + 110)
    m.paste(canvas, m.CHOSEN.resize((120, 118), Image.NEAREST), 120, top + 110)
    m.text(draw, (40, top + 196), "Schichtkunde", 30)
    m.text(draw, (40, top + 236), "Formen  ·  Ring III", 20, m.GREY, bold=False)
    m.text(draw, (40, top + 266), "Stufe 0 / 2", 20, m.ELEMENT_RAMP[4])
    m.text(draw, (40, top + 330), "wächst aus  Kühne Formen", 18, m.GREY, bold=False)
    m.text(draw, (40, top + 356), "Ring III ist offen (Tat erfüllt)", 18, m.GREY, bold=False)
    draw.rectangle((40, top + 420, 300, top + 468), fill=m.INK)
    draw.rectangle((42, top + 422, 298, top + 466), fill=m.ELEMENT_RAMP[1])
    m.text(draw, (170, top + 444), "A  Setzen  ·  1 Punkt", 20, anchor="mm")
    m.text(draw, (40, top + 494), "X  zurücknehmen", 18, m.GREY, bold=False)

    left = 400
    m.text(draw, (left, top + 40), "Stufen", 20, m.BRONZE[3])
    rows = [("Doppelzug", "Ein Strich formt zwei Schichten.", "+ Natur: die untere Schicht wurzelt fest.", True),
            ("Dreifachzug", "Ein Strich formt drei Schichten.", "+ Natur: Schichten wachsen 10 % schneller zu.", False)]
    for i, (name, line, imprint, nxt) in enumerate(rows):
        y = top + 84 + i * 128
        draw.rectangle((left, y, left + 470, y + 108), fill=m.INK)
        draw.rectangle((left + 2, y + 2, left + 468, y + 106), fill=(28, 35, 52) if nxt else (20, 25, 38))
        r.gems(draw, left + 30, y - 2, 1, 0)
        m.text(draw, (left + 56, y + 12), name, 22, m.PALE if nxt else m.GREY)
        m.text(draw, (left + 56, y + 44), line, 18, m.PALE if nxt else m.GREY, bold=False)
        m.text(draw, (left + 56, y + 72), imprint, 16, m.ELEMENT_RAMP[4] if nxt else m.GREY, bold=False)
        if nxt:
            m.text(draw, (left + 456, y + 14), "als Nächstes", 14, m.BRONZE[3], anchor="ra", bold=False)

    right = 930
    m.text(draw, (right, top + 40), "Wissen", 20, m.BRONZE[3])
    m.text(draw, (right, top + 76), "Was geschichtet ist, trägt sich selbst.", 20, bold=False)
    m.text(draw, (right, top + 106), "Die Alten bauten ihre Hallen in Lagen aus Riss und Stein.", 18, m.GREY, bold=False)
    m.text(draw, (right, top + 190), "Verbunden", 20, m.BRONZE[3])
    for i, (name, note) in enumerate((("tpl_level", "Vorlage Ebene"), ("rift_bridge", "Zauber Rissbrücke"), ("reshape", "Naht Umformen"))):
        y = top + 252 + i * 70
        m.paste(canvas, m.icon(name), right + 30, y)
        m.paste(canvas, m.SOCKET, right + 30, y)
        m.text(draw, (right + 76, y), note, 18, anchor="lm", bold=False)
    m.text(draw, (m.W - 30, PAGE_H - 30), "LB / RB  Strang      Y  zum Kern      B  zurück zum Dämmerkodex", 16, m.GREY, anchor="rs", bold=False)


def strip(screen: Image.Image) -> Image.Image:
    """The first screen's bottom line: the focused node in short, and the hint to scroll."""
    draw = ImageDraw.Draw(screen)
    draw.rectangle((0, 838, m.W, m.H), fill=m.INK)
    draw.rectangle((0, 840, m.W, 841), fill=m.BRONZE[1])
    draw.rectangle((0, 844, m.W, m.H), fill=m.PLATE)
    m.text(draw, (30, 872), "Schichtkunde", 22, anchor="lm")
    m.text(draw, (200, 874), "Formen · Ring III · Stufe 0 / 2  ·  Doppelzug: Ein Strich formt zwei Schichten.", 18, m.GREY, anchor="lm", bold=False)
    m.text(draw, (m.W - 30, 872), "A  Setzen      Details: nach unten", 20, anchor="rm")
    return screen


def main() -> None:
    m.OUT.mkdir(parents=True, exist_ok=True)
    whole = page()
    jobs = {
        "D_seite": whole,
        "D_schirm1_baum": strip(whole.crop((0, 0, m.W, m.H))),
        "D_schirm2_details": whole.crop((0, PAGE_H - m.H, m.W, PAGE_H)),
    }
    for name, image in jobs.items():
        path = m.OUT / f"2026-10-12_tree_r3_{name}.png"
        if path.exists():
            raise SystemExit(f"refusing to overwrite {path}")
        image.convert("RGB").save(path)
        print(path)
    box = (20, 330, 320, 760)
    parts = [-1.0, -1.0] + [i / 8 for i in range(9)] + [2.0, 2.0, 3.0, 3.0, 3.0, 3.0]
    frames = []
    for part in parts:
        frame = page(part, detail=False).crop(box)
        frames.append(frame.resize((frame.width * 2, frame.height * 2), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
    path = m.OUT / "2026-10-12_tree_r3_D_wachsen_2x.gif"
    if path.exists():
        raise SystemExit(f"refusing to overwrite {path}")
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=100, loop=0)
    print(path)


if __name__ == "__main__":
    main()
