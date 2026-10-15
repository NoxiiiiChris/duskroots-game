"""Riftweave look mockups, round 6: the detail screen after scrolling, front and back.

The tree shrinks to a strip with the chosen strand; under it stands the detail
panel built from the cut parts of sheet P3 (slab, plaques, rune tablet, seal,
clasp, card), stretched from their corners. All texts are the tree's own data.
Review material, never shipped.

Usage: tree_mockups_r6.py <worktree> <out dir> <parts T1 dir> <world capture> <detail parts dir>
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import tree_mockups as m
import tree_mockups_r4 as q

DETAIL = Path(sys.argv[5])
PART = {path.stem: Image.open(path).convert("RGBA") for path in DETAIL.glob("*.png") if path.stem != "preview"}
TREE = m.ROOT / "tools/blender_pixel/ui/energy_tree"
BRANCH = "shape"
NODE = "bridge"
ELEMENT = "nature"
STRIP_H = 232
CORNER = {"slab": 12, "plaque": 11, "tablet": 12, "card": 12}
EDGE_RUN = {"slab": 4, "plaque": 4, "tablet": None, "card": 4}
SOIL = (30, 22, 26)


def nine(name: str, width: int, height: int) -> Image.Image:
    """A part stretched from its corners and edges to width x height screen pixels (two per texel)."""
    part, corner = PART[name], CORNER[name]
    w, h = width // 2, height // 2
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    run = EDGE_RUN[name]  # texels of edge after a corner that repeat; None repeats the whole edge
    x_run = (corner, corner + run) if run else (corner, part.width - corner)
    y_run = (corner, corner + run) if run else (corner, part.height - corner)
    xs = ((0, corner, 0, corner), (*x_run, corner, w - corner), (part.width - corner, part.width, w - corner, w))
    ys = ((0, corner, 0, corner), (*y_run, corner, h - corner), (part.height - corner, part.height, h - corner, h))
    for sx0, sx1, dx0, dx1 in xs:
        for sy0, sy1, dy0, dy1 in ys:
            piece = part.crop((sx0, sy0, sx1, sy1))
            for dx in range(dx0, dx1, piece.width):  # edges and the face repeat, nothing is stretched
                for dy in range(dy0, dy1, piece.height):
                    out.alpha_composite(piece.crop((0, 0, min(piece.width, dx1 - dx), min(piece.height, dy1 - dy))), (dx, dy))
    return out.resize((w * 2, h * 2), Image.NEAREST)


def wrapped(draw, xy, value: str, size: int, width: int, fill=m.PALE, bold: bool = False, gap: int = 6) -> int:
    """Text broken to the width; returns the y below it."""
    face = m.font(size, bold)
    x, y = xy
    line = ""
    for word in value.split(" "):
        trial = (line + " " + word).strip()
        if draw.textlength(trial, font=face) > width and line:
            m.text(draw, (x, y), line, size, fill, bold=bold)
            y += size + gap
            line = word
        else:
            line = trial
    if line:
        m.text(draw, (x, y), line, size, fill, bold=bold)
        y += size + gap
    return y


def data() -> dict:
    tree = json.loads((TREE / "tree.json").read_text())
    branch = json.loads((TREE / "branches" / f"{BRANCH}.json").read_text())
    node = next(entry for entry in branch["nodes"] if entry["id"] == NODE)
    spell = json.loads((TREE / "spells" / f"{node['spell']}.json").read_text())
    return {"tree": tree, "branch": branch, "node": node, "spell": spell,
            "form": next(form for form in tree["forms"] if form["id"] == spell["form"])}


def strip(canvas: Image.Image, info: dict) -> None:
    """The tree shrunk to a strip: the core and the chosen strand along one root."""
    draw = ImageDraw.Draw(canvas)
    draw.rectangle((0, 0, m.W, STRIP_H), fill=SOIL)
    root = q.PART["root_vein"].rotate(90, expand=True)
    root = q.tinted(root)
    y = 118
    for x in range(120, 1320, root.width * 2):
        canvas.alpha_composite(root.resize((root.width * 2, root.height * 2), Image.NEAREST), (x, y - root.height))
    m.paste(canvas, m.icon("element_nature"), 96, y)
    m.paste(canvas, q.PART["core_ring"], 96, y)
    nodes = sorted(info["branch"]["nodes"], key=lambda entry: (entry["ring"], entry["angle"]))
    for i, entry in enumerate(nodes):
        key = f"{BRANCH}.{entry['id']}"
        state, total, done = m.node_state(BRANCH, entry)
        x = 300 + i * 190
        q.node(canvas, x, y, m.STAND_INS[key], state, total, done,
               kind="keystone" if entry.get("kind") == "keystone" else "node", selected=entry["id"] == NODE)
        m.text(draw, (x, y + 62), entry["name"]["de"], 16, m.PALE if entry["id"] == NODE else m.GREY, anchor="mm", bold=entry["id"] == NODE)
    m.text(draw, (24, 16), "Rissgeflecht  ·  " + info["branch"]["name"]["de"], 24)
    m.text(draw, (m.W - 24, 22), "LB / RB  Strang      nach oben: zurück zum Baum", 16, m.GREY, anchor="ra", bold=False)
    draw.rectangle((0, STRIP_H - 4, m.W, STRIP_H), fill=m.INK)


def medallion(canvas: Image.Image, draw, info: dict, x: int, top: int, side: str) -> None:
    node = info["node"]
    big = m.icon(m.STAND_INS[f"{BRANCH}.{NODE}"]).resize((96, 96), Image.NEAREST)
    frame = q.PART["keystone"]
    m.paste(canvas, big, x + 150, top + 96)
    m.paste(canvas, frame.resize((frame.width * 2, frame.height * 2), Image.NEAREST), x + 150, top + 96)
    canvas.alpha_composite(nine("plaque", 300, 64), (x, top + 176))
    m.text(draw, (x + 150, top + 208), node["name"]["de"], 28, anchor="mm")
    m.text(draw, (x + 150, top + 262), "Formen  ·  Ring III  ·  Schlüsselknoten", 16, m.GREY, anchor="mm", bold=False)
    for i in range(1):
        m.paste(canvas, q.GEM_FULL.resize((32, 34), Image.NEAREST), x + 150, top + 302)
    m.text(draw, (x + 150, top + 338), "Stufe 1 / 1", 18, m.ELEMENT_RAMP[4], anchor="mm")
    canvas.alpha_composite(nine("card", 300, 56), (x, top + 376))
    m.text(draw, (x + 150, top + 404), "X  Stufe zurücknehmen", 18, anchor="mm")
    other = "Rückseite: Wissen und Zauberstufen" if side == "front" else "Vorderseite: Stufen und Prägung"
    m.text(draw, (x + 150, top + 462), "Y  " + other, 16, m.GREY, anchor="mm", bold=False)


def front(info: dict) -> Image.Image:
    canvas = Image.new("RGBA", (m.W, m.H), (8, 10, 16, 255))
    strip(canvas, info)
    top = STRIP_H + 14
    canvas.alpha_composite(nine("slab", m.W - 40, m.H - top - 16), (20, top))
    draw = ImageDraw.Draw(canvas)
    node, spell, branch = info["node"], info["spell"], info["branch"]
    medallion(canvas, draw, info, 60, top + 30, "front")

    x = 410
    m.text(draw, (x, top + 36), "Stufen", 20, m.BRONZE[3])
    y = top + 70
    for stage in node["stages"]:
        canvas.alpha_composite(nine("plaque", 480, 104), (x, y))
        m.paste(canvas, q.GEM_FULL.resize((32, 34), Image.NEAREST), x + 34, y + 52)
        m.text(draw, (x + 66, y + 16), stage["name"]["de"], 22)
        wrapped(draw, (x + 66, y + 48), stage["text"]["de"], 17, 396)
        y += 116
    m.text(draw, (x, y + 10), "Zauber", 20, m.BRONZE[3])
    canvas.alpha_composite(nine("card", 480, 190), (x, y + 44))
    m.paste(canvas, m.icon("rift_bridge"), x + 46, y + 92)
    m.paste(canvas, m.SOCKET, x + 46, y + 92)
    m.text(draw, (x + 88, y + 62), spell["name"]["de"], 22)
    m.text(draw, (x + 88, y + 94), f"Zauberform: {info['form']['name']['de']}", 16, m.GREY, bold=False)
    below = wrapped(draw, (x + 20, y + 134), spell["text"]["de"], 17, 440)
    m.text(draw, (x + 20, below + 4), "Stufe 1 von 5  ·  25 Anwendungen bis zur nächsten", 16, m.ELEMENT_RAMP[4], bold=False)

    x = 930
    m.text(draw, (x, top + 36), "Prägung deines Elements", 20, m.BRONZE[3])
    seal = PART["seal"]
    draw.ellipse((x + 46 - 40, top + 116 - 40, x + 46 + 40, top + 116 + 40), fill=m.INK)
    m.paste(canvas, m.icon("element_nature"), x + 46, top + 116)
    m.paste(canvas, seal.resize((seal.width * 2, seal.height * 2), Image.NEAREST), x + 46, top + 116)
    m.text(draw, (x + 104, top + 84), "Natur  ·  Kernrang II", 18, m.ELEMENT_RAMP[4])
    wrapped(draw, (x + 104, top + 112), spell["imprint"][ELEMENT]["de"], 17, 330)
    wrapped(draw, (x + 104, top + 150), "Zweig: " + branch["imprint"][ELEMENT]["de"], 16, 330, m.GREY)

    m.text(draw, (x, top + 226), "Tat des Rings III", 20, m.BRONZE[3])
    clasp = PART["clasp_open"]
    m.paste(canvas, clasp.resize((clasp.width * 2, clasp.height * 2), Image.NEAREST), x + 46, top + 290)
    below = wrapped(draw, (x + 104, top + 268), branch["deeds"][1]["de"], 17, 330)
    m.text(draw, (x + 104, below + 2), "erfüllt", 16, m.ELEMENT_RAMP[4], bold=False)
    m.text(draw, (x, top + 372), "Tat des Rings II", 20, m.GREY)
    below = wrapped(draw, (x + 104, top + 404), branch["deeds"][0]["de"], 16, 330, m.GREY)
    m.text(draw, (x + 104, below + 2), "erfüllt", 16, m.GREY, bold=False)
    m.paste(canvas, m.dimmed(clasp, 0.6).resize((clasp.width * 2, clasp.height * 2), Image.NEAREST), x + 46, top + 426)
    return canvas


def back(info: dict) -> Image.Image:
    canvas = Image.new("RGBA", (m.W, m.H), (8, 10, 16, 255))
    strip(canvas, info)
    top = STRIP_H + 14
    canvas.alpha_composite(nine("slab", m.W - 40, m.H - top - 16), (20, top))
    draw = ImageDraw.Draw(canvas)
    node, spell, branch, tree = info["node"], info["spell"], info["branch"], info["tree"]
    medallion(canvas, draw, info, 60, top + 30, "back")

    x = 410
    m.text(draw, (x, top + 36), "Wissen", 20, m.BRONZE[3])
    canvas.alpha_composite(nine("tablet", 480, 230), (x, top + 70))
    below = wrapped(draw, (x + 34, top + 100), "„" + node["hint"]["de"] + "“", 19, 412, bold=True)
    wrapped(draw, (x + 34, below + 10), node["lore"]["de"], 17, 412)
    m.text(draw, (x, top + 322), "Wächst aus", 20, m.BRONZE[3])
    parents = [entry for entry in branch["nodes"] if entry["id"] in node["from"]]
    for i, entry in enumerate(parents):
        px = x + 40 + i * 230
        m.paste(canvas, m.icon(m.STAND_INS[f"{BRANCH}.{entry['id']}"]), px, top + 402)
        m.paste(canvas, m.SOCKET, px, top + 402)
        m.text(draw, (px + 40, top + 402), entry["name"]["de"], 17, anchor="lm", bold=False)
    m.text(draw, (x, top + 470), "Naht in Reichweite:  Umformen (mit Auflösen)", 16, m.GREY, bold=False)

    x = 930
    m.text(draw, (x, top + 36), "Zauberstufen  ·  " + spell["name"]["de"], 20, m.BRONZE[3])
    y = top + 70
    for i, level in enumerate(spell["levels"]):
        canvas.alpha_composite(nine("plaque", 450, 70), (x, y))
        m.paste(canvas, (q.GEM_FULL if i < 1 else q.PART["gem_empty"]).resize((32, 34), Image.NEAREST), x + 30, y + 35)
        m.text(draw, (x + 58, y + 10), f"Stufe {i + 2}", 16, m.ELEMENT_RAMP[4] if i < 1 else m.GREY)
        wrapped(draw, (x + 58, y + 34), level["de"], 16, 372, m.PALE if i < 2 else m.GREY)
        y += 78
    m.text(draw, (x, y + 8), "Zutat für die nächste Stufe", 18, m.BRONZE[3])
    wrapped(draw, (x, y + 36), tree["spell_levels"][0]["cost"]["de"], 16, 440)
    m.text(draw, (x, y + 70), "Mit Material", 18, m.BRONZE[3])
    wrapped(draw, (x, y + 98), spell["socket"]["de"], 15, 450, m.GREY)
    return canvas


def main() -> None:
    m.OUT.mkdir(parents=True, exist_ok=True)
    info = data()
    for name, image in {"D_detail_vorderseite": front(info), "D_detail_rueckseite": back(info)}.items():
        path = m.OUT / f"2026-10-12_tree_r6_{name}.png"
        if path.exists():
            raise SystemExit(f"refusing to overwrite {path}")
        image.convert("RGB").save(path)
        print(path)


if __name__ == "__main__":
    main()
