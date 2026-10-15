"""Riftweave look mockups, round 5: the drawn root system and the drawn detail panel.

The node places follow Codex's root drawing (its sockets are found in the
picture), every vein is lit by the state of the root it belongs to, the world
darkens in steps into the soil and the detail area is built from three drawn
fields. Review material, never shipped.

Usage: tree_mockups_r5.py <worktree> <out dir> <parts dir> <world capture> <roots dir> <fields dir>
"""
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import tree_mockups as m
import tree_mockups_r2 as r
import tree_mockups_r3 as p
import tree_mockups_r4 as q

ROOTS = Path(sys.argv[5])
FIELDS = Path(sys.argv[6])
TOP = p.SURFACE
ROWS = (1, 6, 12, 7, 18, 8)     # sockets per row of the drawing: core, I, II, seams, III, the Ancients
GROOVE = (80, 32, 24)
DETAIL_TOP = 1016
PAGE_H = DETAIL_TOP + 480 + 44
FADE = 62                       # screen pixels below the feet over which the world darkens into the soil


def found_sockets() -> list:
    """The drawing's sockets as rows from top to bottom, each from left to right, in page pixels."""
    sockets = sorted(json.loads((ROOTS / "roots.json").read_text())["sockets"], key=lambda s: s[1])
    rows, start = [], 0
    for count in ROWS:
        rows.append(sorted((x, y + TOP) for x, y in sockets[start:start + count]))
        start += count
    return rows


def layout(rows: list) -> tuple:
    positions = {"core": rows[0][0]}
    for ring, row in ((1, rows[1]), (2, rows[2]), (3, rows[4])):
        ordered = []
        for branch in m.BRANCH_ORDER:
            entries = [e for e in m.DATA["branches"][branch]["nodes"] if e["ring"] == ring]
            ordered += [f"{branch}.{e['id']}" for e in sorted(entries, key=lambda e: e["angle"] if ring != 3 else {-19: 0, 0: 1, 19: 2}[e["angle"]])]
        if ring == 3:  # guide order in a strand: -74, 0, +74 pixels
            pass
        positions.update(dict(zip(ordered, row)))
    seams = rows[3]
    return positions, seams, rows[5]


def edge_list(positions: dict, seams: list) -> list:
    """(key of the fed node, parent place, child place, state) for every root."""
    found = []
    for branch, entry, parent, _ in p.edges():
        key = f"{branch}.{entry['id']}"
        parent_key = "core" if parent == "core" else f"{branch}.{parent}"
        state = m.node_state(branch, entry)[0]
        parent_lit = parent == "core" or m.TAKEN.get(parent_key, 0) > 0
        mode = "lit" if parent_lit and m.TAKEN.get(key, 0) > 0 else ("reach" if parent_lit and state == "open" else "dark")
        found.append((key, positions[parent_key], positions[key], mode))
    inner = seams[1:6]
    for i, place in enumerate(inner):
        left, right = m.BRANCH_ORDER[i], m.BRANCH_ORDER[i + 1]
        for parent in (f"{left}.{m.DATA['branches'][left]['nodes'][2]['id']}", f"{right}.{m.DATA['branches'][right]['nodes'][1]['id']}"):
            found.append((f"seam.{i}", positions[parent], place, "reach" if i == 0 else "dark"))
    first, last = m.BRANCH_ORDER[0], m.BRANCH_ORDER[5]
    found.append(("seam.5", positions[f"{first}.{m.DATA['branches'][first]['nodes'][1]['id']}"], seams[0], "dark"))
    found.append(("seam.5", positions[f"{last}.{m.DATA['branches'][last]['nodes'][2]['id']}"], seams[6], "dark"))
    return found


def root_layer(edges: list, growing: tuple = None) -> Image.Image:
    """The drawn roots with every vein in the tone of its root's state.

    growing: (key of a node, share 0..1): that node's roots fill from their parents.
    """
    layer = Image.open(ROOTS / "roots.png").convert("RGBA")
    pixels = layer.load()
    for cells in json.loads((ROOTS / "roots.json").read_text())["veins"]:
        best, best_score = None, 1e9
        for key, parent, child, mode in edges:
            to_parent = min(math.hypot(2 * x - parent[0], 2 * y + TOP - parent[1]) for x, y in cells)
            to_child = min(math.hypot(2 * x - child[0], 2 * y + TOP - child[1]) for x, y in cells)
            if to_parent < 70 and to_child < 70 and to_parent + to_child < best_score:
                best, best_score = (key, parent, child, mode), to_parent + to_child
        mode = best[3] if best else "dark"
        reach = 0.0
        if best and growing and best[0] == growing[0] and mode != "dark":
            mode, reach = "grow", growing[1] * math.hypot(best[2][0] - best[1][0], best[2][1] - best[1][1])
        for i, (x, y) in enumerate(cells):
            if mode == "lit":
                pixels[x, y] = m.ELEMENT_RAMP[4] + (255,)
            elif mode == "grow":
                far = math.hypot(2 * x - best[1][0], 2 * y + TOP - best[1][1])
                pixels[x, y] = (m.PALE if far > reach - 10 else m.ELEMENT_RAMP[4]) + (255,) if far <= reach else GROOVE + (255,)
            elif mode == "reach" and (x + y) % 4 < 2:
                pixels[x, y] = m.ELEMENT_RAMP[2] + (255,)
            else:
                pixels[x, y] = GROOVE + (255,)
    return layer.resize((layer.width * 2, layer.height * 2), Image.NEAREST)


def world(canvas: Image.Image, feet: tuple, soil: tuple) -> None:
    capture = Image.open(q.WORLD).convert("RGBA")
    height = round(q.WORLD_WIDTH * capture.height / capture.width)
    capture = capture.resize((q.WORLD_WIDTH, height), Image.NEAREST)
    left = round(q.FEET[0] * q.WORLD_WIDTH) - feet[0]
    top = round(q.FEET[1] * height) - feet[1]
    canvas.alpha_composite(capture.crop((left, top, left + m.W, top + feet[1] + FADE)), (0, 0))
    bands = (0.18, 0.36, 0.54, 0.72, 0.88)
    for i, share in enumerate(bands):  # below the figure's feet the world darkens into the soil in steps
        band = Image.new("RGBA", (m.W, 10 if i < len(bands) - 1 else 12), soil + (round(255 * share),))
        canvas.alpha_composite(band, (0, feet[1] + 10 + i * 10))


def tree(growing: tuple = None, set_stage: bool = False) -> tuple:
    taken = dict(m.TAKEN)
    if set_stage:
        m.TAKEN[m.SELECTED] = 1
    canvas = Image.new("RGBA", (m.W, PAGE_H), (8, 10, 16, 255))
    rows = found_sockets()
    positions, seams, ancients = layout(rows)
    core = positions["core"]
    bed = r.snap_bed("D", 720, False, 0.75)
    soil = bed.getpixel((300, 170))[:3]
    world(canvas, (core[0], TOP + 2), soil)
    canvas.alpha_composite(bed.crop((0, 108 + FADE, m.W, bed.height)), (0, TOP + FADE))
    canvas.alpha_composite(root_layer(edge_list(positions, seams), growing), (0, TOP))
    draw = ImageDraw.Draw(canvas)

    m.paste(canvas, m.icon("element_nature"), *core)
    m.paste(canvas, q.PART["core_ring"], *core)
    for step in (2, 3, 5):
        angle = math.radians(-90 + step * 60)
        m.paste(canvas, q.LENS_LIT if step == 3 else q.LENS_DARK,
                round(core[0] + 30 * math.cos(angle)), round(core[1] + 30 * math.sin(angle)))
    for branch in m.BRANCH_ORDER:
        for entry in m.DATA["branches"][branch]["nodes"]:
            key = f"{branch}.{entry['id']}"
            state, total, done = m.node_state(branch, entry)
            q.node(canvas, *positions[key], m.STAND_INS[key], state, total, done,
                   kind="keystone" if entry.get("kind") == "keystone" else "node", selected=key == m.SELECTED)
    order = [5, 0, 1, 2, 3, 4, 5]
    for i, place in enumerate(seams):
        q.node(canvas, *place, m.SEAM_ICONS[order[i]], "locked" if i == 1 else "rune", 1, 0, kind="seam")
    for place in ancients:
        m.paste(canvas, q.PART["sealed"], *place)
    for i, branch in enumerate(m.BRANCH_ORDER):
        first = positions[f"{branch}.{m.DATA['branches'][branch]['nodes'][0]['id']}"]
        m.text(draw, (first[0] + 42, first[1] - 30), r.NAMES[i], 18, anchor="lm")
    m.text(draw, (core[0] + 60, TOP - 96), "Spielername", 24)
    m.text(draw, (core[0] + 60, TOP - 66), "Stufe 14  ·  Natur II  ·  Freie Punkte 6", 18, m.ELEMENT_RAMP[4], bold=False)
    m.text(draw, (24, 20), "Rissgeflecht", 30)
    if set_stage:
        x, y = positions[m.SELECTED]
        draw.ellipse((x - 37, y - 37, x + 37, y + 37), outline=m.PALE, width=2)
    m.TAKEN.clear()
    m.TAKEN.update(taken)
    return canvas, positions


def snap_field(path: Path) -> Image.Image:
    """A drawn field on the texel grid, key colours transparent, 240 texels tall."""
    raw = Image.open(path).convert("RGB")
    data = list(raw.get_flattened_data())
    magenta = Image.new("L", raw.size)
    magenta.putdata([255 if (c[0] > 170 and c[2] > 170 and c[1] < 120) else 0 for c in data])
    box = magenta.point(lambda v: 255 - v).getbbox()
    raw, magenta = raw.crop(box), magenta.crop(box)
    size = (round(240 * raw.width / raw.height), 240)
    cyan = Image.new("L", raw.size)
    cyan.putdata([255 if (c[1] > 170 and c[2] > 170 and c[0] < 120) else 0 for c in raw.get_flattened_data()])
    small = raw.resize(size, Image.BOX).quantize(20, dither=Image.Dither.NONE).convert("RGBA")
    hole = [a > 127 or b > 127 for a, b in zip(cyan.resize(size, Image.BOX).get_flattened_data(),
                                                 magenta.resize(size, Image.BOX).get_flattened_data())]
    small.putdata([(0, 0, 0, 0) if gone else c for c, gone in zip(small.get_flattened_data(), hole)])
    return small.resize((size[0] * 2, size[1] * 2), Image.NEAREST)


def main() -> None:
    m.OUT.mkdir(parents=True, exist_ok=True)
    whole, _ = tree()
    fields = sorted(FIELDS.glob("*_codex_tree_detail_P2?_r1.png"))
    jobs = {"D_schirm1_baum": p.strip(whole.crop((0, 0, m.W, m.H)))}
    if len(fields) == 3:
        ImageDraw.Draw(whole).rectangle((0, DETAIL_TOP - 12, m.W, PAGE_H), fill=(8, 10, 16))
        x = 0
        for path in fields:
            field = snap_field(path)
            whole.alpha_composite(field, (x, DETAIL_TOP))
            print(path.name, field.size, "at", x)
            x += field.width
        jobs["D_schirm2_details_leer"] = whole.crop((0, PAGE_H - m.H, m.W, PAGE_H))
        jobs["D_seite"] = whole
    for name, image in jobs.items():
        path = m.OUT / f"2026-10-12_tree_r5_{name}.png"
        if path.exists():
            raise SystemExit(f"refusing to overwrite {path}")
        image.convert("RGB").save(path)
        print(path)
    box = (0, 380, 300, 800)
    frames = []
    for part in [None, None] + [i / 8 for i in range(9)] + ["set", "set", "done", "done", "done", "done"]:
        if part is None:
            frame = tree()[0]
        elif isinstance(part, float):
            frame = tree(growing=(m.SELECTED, part))[0]
        else:
            frame = tree(set_stage=True)[0] if part == "set" else stage_done()
        frame = frame.crop(box)
        frames.append(frame.resize((frame.width * 2, frame.height * 2), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
    path = m.OUT / "2026-10-12_tree_r5_D_wachsen_2x.gif"
    if path.exists():
        raise SystemExit(f"refusing to overwrite {path}")
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=100, loop=0)
    print(path)


def stage_done() -> Image.Image:
    taken = dict(m.TAKEN)
    m.TAKEN[m.SELECTED] = 1
    frame = tree()[0]
    m.TAKEN.clear()
    m.TAKEN.update(taken)
    return frame


if __name__ == "__main__":
    main()
