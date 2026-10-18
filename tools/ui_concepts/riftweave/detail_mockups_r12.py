"""Riftweave look mockups, round 12: the detail area worked out (review material, never shipped).

Decided by the user on 2026-10-14 before this round: a node with one stage (the keystones and
seams, all with a spell) fills its front by order, not by ornament: the stage sits in the spell
card and the spell's levels follow on the front, the back keeps knowledge, origin, material,
fusion, companion and sequence; a rune node shows its name and stages in the prototype's pixel
runes, its hint and the way there on one side with no button; the panel turns like a card about
its upright axis in steps of the world's beat; the strip shows the live world with the figure at
its left, the core under its feet, and the world darkens in steps into the soil where the
strand runs. The frames are the evened cut of sheet P3 (`tools/riftweave/parts_cut.py`).

Usage: detail_mockups_r12.py <worktree> <out dir> <parts T1 dir> <world capture> <roots dir> <bed dir> <parts P3 dir>
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import tree_mockups as m
import tree_mockups_r4 as q

sys.path.insert(0, str(m.ROOT / "tools/blender_pixel/ui/dusk_codex"))
import pixelfont  # noqa: E402

BED = Path(sys.argv[6])
DETAIL = Path(sys.argv[7])
PART = {path.stem: Image.open(path).convert("RGBA") for path in DETAIL.glob("*.png") if path.stem != "preview"}
FRAMES = json.loads((DETAIL / "frames.json").read_text())
STRINGS = m.DATA["tree"]["strings"]
DATE = "2026-10-14"
BEAT_MS = 100

STRIP_H = 256
WORLD_W = 336                    # screen pixels of live world at the strip's left
FEET = (168, 150)                # the figure's feet in the strip
STRAND_Y = 200                   # the strand's root and its sockets
FADE_STEPS = (0.82, 0.62, 0.42, 0.24, 0.1)   # how much world is left in each step into the soil
FADE_STEP = 14                   # screen pixels per step
NODE_X0, NODE_DX = 420, 168
PANEL_TOP = STRIP_H + 14
PANEL_X, PANEL_W = 20, m.W - 40
PANEL_H = m.H - PANEL_TOP - 16
LEFT_X, MID_X, RIGHT_X = 60, 410, 930
MID_W, RIGHT_W = 480, 450
LEVEL_H, LEVEL_GAP = 46, 6       # screen pixels of a spell level's plaque and the gap below it
WAY_DX = 126                    # screen pixels between the discs of a root's way
RUNE_BODY = 2                   # screen pixels per rune texel in running text
RUNE_TITLE = 4
FLIP = (1.0, 1.0, 0.62, 0.28, 0.04, 0.28, 0.62, 1.0, 1.0)   # the panel's width share per beat; the face changes at the edge


def nine(name: str, width: int, height: int) -> Image.Image:
    """A frame from its compact source, tiled to width x height screen pixels (two per texel)."""
    source, corner = PART[f"{name}_nine"], FRAMES[name]["corner"]
    w, h = max(width // 2, 2 * corner + 1), max(height // 2, 2 * corner + 1)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sw, sh = source.size
    cols = ((0, corner, 0, corner), (corner, sw - corner, corner, w - corner), (sw - corner, sw, w - corner, w))
    rows = ((0, corner, 0, corner), (corner, sh - corner, corner, h - corner), (sh - corner, sh, h - corner, h))
    for sx0, sx1, dx0, dx1 in cols:
        for sy0, sy1, dy0, dy1 in rows:
            piece = source.crop((sx0, sy0, sx1, sy1))
            for dx in range(dx0, dx1, piece.width):
                for dy in range(dy0, dy1, piece.height):
                    out.alpha_composite(piece.crop((0, 0, min(piece.width, dx1 - dx), min(piece.height, dy1 - dy))), (dx, dy))
    return out.resize((w * 2, h * 2), Image.NEAREST)


def crested_card(width: int, height: int) -> Image.Image:
    """The spell card with its ornament laid on the top edge's middle."""
    card = nine("card", width, height)
    place, crest = FRAMES["card_crest"], PART["card_crest"]
    out = Image.new("RGBA", (width, height - place["y"] * 2), (0, 0, 0, 0))
    out.alpha_composite(card, (0, -place["y"] * 2))
    x = round(width / 2 + place["centre_dx"] * 2 - crest.width)
    out.alpha_composite(crest.resize((crest.width * 2, crest.height * 2), Image.NEAREST), (x, 0))
    return out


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


def runes(canvas: Image.Image, xy: tuple, value: str, scale: int, fill, anchor: str = "la") -> int:
    """`value` in the codex's pixel runes; returns the width drawn."""
    width = pixelfont.length(value, True, scale)
    x, y = xy
    if anchor == "mm":
        x, y = x - width // 2, y - 7 * scale // 2
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    pixelfont.draw(ImageDraw.Draw(layer), (x, y), value, fill, True, scale)
    canvas.alpha_composite(layer)
    return width


def rune_lines(canvas: Image.Image, xy: tuple, value: str, width: int, fill) -> int:
    """Runes broken to the width; returns the y below them."""
    x, y = xy
    line = ""
    for word in value.split(" "):
        trial = (line + " " + word).strip()
        if pixelfont.length(trial, True, RUNE_BODY) > width and line:
            runes(canvas, (x, y), line, RUNE_BODY, fill)
            y += 7 * RUNE_BODY + 8
            line = word
        else:
            line = trial
    if line:
        runes(canvas, (x, y), line, RUNE_BODY, fill)
        y += 7 * RUNE_BODY + 8
    return y


def node_of(key: str) -> tuple:
    branch, node_id = key.split(".")
    data = m.DATA["branches"][branch]
    return branch, data, next(entry for entry in data["nodes"] if entry["id"] == node_id)


def spell_of(node: dict) -> tuple:
    spell = json.loads((m.TREE / "spells" / f"{node['spell']}.json").read_text())
    return spell, next(form for form in m.DATA["tree"]["forms"] if form["id"] == spell["form"])


def soil_band() -> Image.Image:
    """The bed behind the strip: the chosen ring's layer round the strand, at two pixels per texel."""
    bed = Image.open(BED / "bed.png").convert("RGBA")
    lines = json.loads((BED / "bed.json").read_text())["lines"]
    middle = (lines[1] + lines[2]) // 2  # ring III, where the shown strand's keystone sits
    top = middle - STRAND_Y // 2
    band = bed.crop((0, top, bed.width, top + STRIP_H // 2))
    return band.resize((band.width * 2, band.height * 2), Image.NEAREST).crop((0, 0, m.W, STRIP_H))


def world_window() -> Image.Image:
    """The live world round the figure (an old capture stands in), darkening in steps to the right and below."""
    capture = Image.open(q.WORLD).convert("RGBA")
    height = round(q.WORLD_WIDTH * capture.height / capture.width)
    capture = capture.resize((q.WORLD_WIDTH, height), Image.NEAREST)
    left = round(q.FEET[0] * q.WORLD_WIDTH) - FEET[0]
    top = round(q.FEET[1] * height) - FEET[1]
    world = capture.crop((left, top, left + m.W, top + STRIP_H))
    alpha = Image.new("L", world.size, 0)
    draw = ImageDraw.Draw(alpha)
    solid_x, solid_y = WORLD_W - len(FADE_STEPS) * FADE_STEP, FEET[1] + 8
    draw.rectangle((0, 0, solid_x - 1, solid_y - 1), fill=255)
    for i, share in enumerate(FADE_STEPS):  # a step runs as an L round the solid world
        reach_x, reach_y = solid_x + (i + 1) * FADE_STEP, solid_y + (i + 1) * FADE_STEP
        draw.rectangle((solid_x + i * FADE_STEP, 0, reach_x - 1, reach_y - 1), fill=round(255 * share))
        draw.rectangle((0, solid_y + i * FADE_STEP, reach_x - 1, reach_y - 1), fill=round(255 * share))
    world.putalpha(alpha)
    return world


def strip(canvas: Image.Image, chosen: str) -> None:
    """The tree shrunk to its strip: the world and the figure at the left, the chosen strand in the soil."""
    branch, data, _ = node_of(chosen)
    canvas.alpha_composite(soil_band(), (0, 0))
    canvas.alpha_composite(world_window(), (0, 0))
    nodes = sorted(data["nodes"], key=lambda entry: (entry["ring"], entry["angle"]))
    grown = [i for i, entry in enumerate(nodes) if m.TAKEN.get(f"{branch}.{entry['id']}", 0)]
    lit_until = NODE_X0 + grown[-1] * NODE_DX if grown else FEET[0]
    lit, dark = (part.rotate(90, expand=True) for part in (q.tinted(q.PART["root_vein"]), q.PART["root"]))
    lit, dark = (part.resize((part.width * 2, part.height * 2), Image.NEAREST) for part in (lit, dark))
    for x in range(FEET[0], m.W, lit.width):  # the vein shines as far as the last grown node
        piece = lit if x < lit_until else dark
        canvas.alpha_composite(piece, (x, STRAND_Y - piece.height // 2))
    m.paste(canvas, m.icon("element_nature"), FEET[0], STRAND_Y)
    m.paste(canvas, q.PART["core_ring"], FEET[0], STRAND_Y)
    draw = ImageDraw.Draw(canvas)
    for i, entry in enumerate(nodes):
        key = f"{branch}.{entry['id']}"
        state, total, done = m.node_state(branch, entry)
        x = NODE_X0 + i * NODE_DX
        q.node(canvas, x, STRAND_Y, m.STAND_INS[key], state, total, done,
               kind="keystone" if entry.get("kind") == "keystone" else "node", selected=key == chosen)
        if state == "rune":
            runes(canvas, (x, STRAND_Y + 46), entry["name"]["de"][:9], RUNE_BODY, m.GREY, "mm")
        else:
            m.text(draw, (x, STRAND_Y + 46), entry["name"]["de"], 16, m.PALE if key == chosen else m.GREY, anchor="mm", bold=key == chosen)
    m.text(draw, (24, 16), "Rissgeflecht  ·  " + data["name"]["de"], 24)
    m.text(draw, (m.W - 24, 22), "LB / RB  Strang      nach oben: zurück zum Baum", 16, m.GREY, anchor="ra", bold=False)


def page(chosen: str) -> Image.Image:
    canvas = Image.new("RGBA", (m.W, m.H), (8, 10, 16, 255))
    strip(canvas, chosen)
    return canvas


def gems(canvas: Image.Image, cx: int, cy: int, total: int, done: int) -> None:
    for i in range(total):
        part = q.GEM_FULL if i < done else q.PART["gem_empty"]
        m.paste(canvas, part.resize((32, 34), Image.NEAREST), round(cx + (i - (total - 1) / 2) * 38), cy)


def medallion(canvas: Image.Image, key: str, side: str) -> None:
    """The left column: the node's medallion, name, stages, the button and the way to the other side."""
    branch, data, node = node_of(key)
    state, total, done = m.node_state(branch, node)
    draw = ImageDraw.Draw(canvas)
    x, top = LEFT_X, PANEL_TOP + 30
    cx = x + 150
    keystone = node.get("kind") == "keystone"
    if state == "rune":
        m.paste(canvas, m.RUNE.resize((96, 96), Image.NEAREST), cx, top + 96)
    else:
        m.paste(canvas, m.icon(m.STAND_INS[key]).resize((96, 96), Image.NEAREST), cx, top + 96)
    frame = q.PART["keystone"] if keystone else m.SOCKET
    frame = frame.resize((frame.width * 2, frame.height * 2), Image.NEAREST)
    m.paste(canvas, m.dimmed(frame, 0.6) if state == "rune" else frame, cx, top + 96)
    canvas.alpha_composite(nine("plaque", 300, 64), (x, top + 176))
    if state == "rune":
        runes(canvas, (cx, top + 208), node["name"]["de"], RUNE_TITLE if len(node["name"]["de"]) < 9 else 3, m.GREY, "mm")
    else:
        m.text(draw, (cx, top + 208), node["name"]["de"], 28, anchor="mm")
    kind = STRINGS["KIND_keystone" if keystone else "KIND_node"]["de"]
    ring = STRINGS["RING_N"]["de"].format(ring="I" * node["ring"])
    m.text(draw, (cx, top + 262), f"{data['name']['de']}  ·  {ring}  ·  {kind}", 16, m.GREY, anchor="mm", bold=False)
    gems(canvas, cx, top + 302, total, done)
    if state == "rune":
        m.text(draw, (cx, top + 344), "Noch reicht keine Wurzel hin", 17, m.GREY, anchor="mm", bold=False)
        return
    m.text(draw, (cx, top + 338), STRINGS["STAGE"]["de"].format(rank=done, stages=total), 18, m.ELEMENT_RAMP[4], anchor="mm")
    canvas.alpha_composite(nine("card", 300, 56), (x, top + 376))
    button = "X  Stufe zurücknehmen" if done == total else f"A  {STRINGS['TAKE']['de']}"
    m.text(draw, (cx, top + 404), button, 18, anchor="mm")
    other = "Rückseite: Wissen und Herkunft" if side == "front" else "Vorderseite: Stufen und Prägung"
    m.text(draw, (cx, top + 462), "Y  " + other, 16, m.GREY, anchor="mm", bold=False)


def heading(draw, x: int, y: int, value: str, lit: bool = True) -> None:
    m.text(draw, (x, y), value, 20, m.BRONZE[3] if lit else m.GREY)


def imprint_and_deeds(canvas: Image.Image, key: str, imprint: str = None) -> None:
    """The right column of a front: the element's imprint as a seal, the ring's deeds as clasps.

    A spell's own imprint leads with the branch's below it; a node without a spell shows the branch's.
    """
    branch, data, node = node_of(key)
    draw = ImageDraw.Draw(canvas)
    x, top = RIGHT_X, PANEL_TOP
    heading(draw, x, top + 36, "Prägung deines Elements")
    seal = PART["seal"]
    draw.ellipse((x + 6, top + 76, x + 86, top + 156), fill=m.INK)
    m.paste(canvas, m.icon("element_nature"), x + 46, top + 116)
    m.paste(canvas, seal.resize((seal.width * 2, seal.height * 2), Image.NEAREST), x + 46, top + 116)
    m.text(draw, (x + 104, top + 84), "Natur  ·  Kernrang II", 18, m.ELEMENT_RAMP[4])
    branch_line = data["imprint"][m.ELEMENT]["de"]
    below = wrapped(draw, (x + 104, top + 112), imprint or branch_line, 17, 330)
    if imprint:
        wrapped(draw, (x + 104, below + 4), "Zweig: " + branch_line, 16, 330, m.GREY)
    clasp = PART["clasp_open"]
    y = top + 226
    for ring in range(node["ring"], 1, -1):
        lit = ring == node["ring"]
        heading(draw, x, y, f"Tat des Rings {'I' * ring}", lit)
        m.paste(canvas, (clasp if lit else m.dimmed(clasp, 0.6)).resize((clasp.width * 2, clasp.height * 2), Image.NEAREST), x + 46, y + 64)
        below = wrapped(draw, (x + 104, y + 42), data["deeds"][ring - 2]["de"], 17 if lit else 16, 330, m.PALE if lit else m.GREY)
        m.text(draw, (x + 104, below + 2), "erfüllt", 16, m.ELEMENT_RAMP[4] if lit else m.GREY, bold=False)
        y += 146


def spell_front(key: str) -> Image.Image:
    """A keystone's front: its one stage inside the spell card, the spell's levels below it."""
    canvas = page(key)
    canvas.alpha_composite(nine("slab", PANEL_W, PANEL_H), (PANEL_X, PANEL_TOP))
    medallion(canvas, key, "front")
    _, _, node = node_of(key)
    spell, form = spell_of(node)
    progress = m.DATA["tree"]["progress"]["spells"].get(node["spell"], {"level": 1, "uses": 0})
    draw = ImageDraw.Draw(canvas)
    x, top = MID_X, PANEL_TOP
    heading(draw, x, top + 36, f"{STRINGS['TAB_STAGES']['de']}  ·  {STRINGS['SPELLS']['de']}")
    card = crested_card(MID_W, 200)
    canvas.alpha_composite(card, (x, top + 64))
    y = top + 64 + card.height - 200
    m.paste(canvas, q.GEM_FULL.resize((32, 34), Image.NEAREST), x + 30, y + 44)
    m.paste(canvas, m.icon(m.STAND_INS[key]), x + 86, y + 44)
    m.paste(canvas, m.SOCKET, x + 86, y + 44)
    m.text(draw, (x + 126, y + 18), node["stages"][0]["name"]["de"] + ": " + spell["name"]["de"], 22)
    m.text(draw, (x + 126, y + 48), f"Zauberform: {form['name']['de']}", 16, m.GREY, bold=False)
    below = wrapped(draw, (x + 24, y + 84), spell["text"]["de"], 17, MID_W - 48)
    needed = m.DATA["tree"]["spell_levels"][progress["level"] - 1]["uses"]
    m.text(draw, (x + 24, below + 4), f"Stufe {progress['level']} von {len(spell['levels']) + 1}  ·  "
           f"{STRINGS['USES']['de'].format(uses=progress['uses'], needed=needed)}", 16, m.ELEMENT_RAMP[4], bold=False)
    y = top + 64 + card.height + 18
    heading(draw, x, y, "Zauberstufen")
    y += 34
    for i, level in enumerate(spell["levels"]):
        reached = i + 2 <= progress["level"]
        canvas.alpha_composite(nine("plaque", MID_W, LEVEL_H), (x, y))
        m.paste(canvas, (q.GEM_FULL if reached else q.PART["gem_empty"]).resize((26, 28), Image.NEAREST), x + 26, y + LEVEL_H // 2)
        m.text(draw, (x + 50, y + LEVEL_H // 2), f"{i + 2}", 16, m.ELEMENT_RAMP[4] if reached else m.GREY, anchor="lm")
        m.text(draw, (x + 74, y + LEVEL_H // 2), level["de"], 16, m.PALE if reached else m.GREY, anchor="lm", bold=False)
        y += LEVEL_H + LEVEL_GAP
    cost = m.DATA["tree"]["spell_levels"][progress["level"] - 1]["cost"]["de"]
    wrapped(draw, (x, y + 6), f"{STRINGS['COST']['de']} für Stufe {progress['level'] + 1}:  {cost}", 16, MID_W, m.GREY)
    imprint_and_deeds(canvas, key, spell["imprint"][m.ELEMENT]["de"])
    return canvas


def spell_back(key: str) -> Image.Image:
    """A keystone's back: knowledge and origin, then what the spell does with others."""
    canvas = page(key)
    canvas.alpha_composite(nine("slab", PANEL_W, PANEL_H), (PANEL_X, PANEL_TOP))
    medallion(canvas, key, "back")
    branch, data, node = node_of(key)
    spell, _ = spell_of(node)
    draw = ImageDraw.Draw(canvas)
    x, top = MID_X, PANEL_TOP
    heading(draw, x, top + 36, STRINGS["LORE"]["de"])
    canvas.alpha_composite(nine("tablet", MID_W, 230), (x, top + 70))
    below = wrapped(draw, (x + 34, top + 100), "„" + node["hint"]["de"] + "“", 19, MID_W - 68, bold=True)
    wrapped(draw, (x + 34, below + 10), node["lore"]["de"], 17, MID_W - 68)
    heading(draw, x, top + 322, "Wächst aus")
    for i, parent in enumerate(entry for entry in data["nodes"] if entry["id"] in node["from"]):
        px = x + 40 + i * 230
        m.paste(canvas, m.icon(m.STAND_INS[f"{branch}.{parent['id']}"]), px, top + 402)
        m.paste(canvas, m.SOCKET, px, top + 402)
        m.text(draw, (px + 40, top + 402), parent["name"]["de"], 17, anchor="lm", bold=False)
    x = RIGHT_X
    y = top + 36
    for label, field in (("SOCKET", "socket"), ("FUSION", "fusion"), ("COMPANION", "companion"), ("COMBO", "combo")):
        heading(draw, x, y, STRINGS[label]["de"])
        y = wrapped(draw, (x, y + 32), spell[field]["de"], 17, RIGHT_W) + 18
    return canvas


def node_front(key: str) -> Image.Image:
    """A node with stages: the stages, then where its roots run, beside the imprint and deeds."""
    canvas = page(key)
    canvas.alpha_composite(nine("slab", PANEL_W, PANEL_H), (PANEL_X, PANEL_TOP))
    medallion(canvas, key, "front")
    branch, data, node = node_of(key)
    _, total, done = m.node_state(branch, node)
    draw = ImageDraw.Draw(canvas)
    x, top = MID_X, PANEL_TOP
    heading(draw, x, top + 36, STRINGS["TAB_STAGES"]["de"])
    y = top + 70
    for i, stage in enumerate(node["stages"]):
        reached = i < done
        canvas.alpha_composite(nine("plaque", MID_W, 96), (x, y))
        m.paste(canvas, (q.GEM_FULL if reached else q.PART["gem_empty"]).resize((32, 34), Image.NEAREST), x + 34, y + 48)
        m.text(draw, (x + 66, y + 16), stage["name"]["de"], 21, m.PALE if reached or i == done else m.GREY)
        wrapped(draw, (x + 66, y + 46), stage["text"]["de"], 17, MID_W - 90, m.PALE if reached or i == done else m.GREY)
        y += 106
    heading(draw, x, y + 8, "Wurzelweg")
    children = [entry for entry in data["nodes"] if node["id"] in entry["from"]]
    parents = [entry for entry in data["nodes"] if entry["id"] in node["from"]]
    row = parents + [node] + children
    for i, entry in enumerate(row):
        px = x + 50 + i * WAY_DX
        m.paste(canvas, m.icon(m.STAND_INS[f"{branch}.{entry['id']}"]), px, y + 84)
        m.paste(canvas, m.CHOSEN if entry is node else m.SOCKET, px, y + 84)
        m.text(draw, (px, y + 124), entry["name"]["de"], 15, m.PALE if entry is node else m.GREY, anchor="mm", bold=entry is node)
        if i in (len(parents) - 1, len(parents)) and i < len(row) - 1:  # arrows into and out of the node only
            m.text(draw, (px + WAY_DX // 2, y + 84), "›", 22, m.BRONZE[2], anchor="mm")
    imprint_and_deeds(canvas, key)
    return canvas


def rune_front(key: str) -> Image.Image:
    """A node no root reaches: name and stages in runes, the hint and the way there readable."""
    canvas = page(key)
    canvas.alpha_composite(nine("slab", PANEL_W, PANEL_H), (PANEL_X, PANEL_TOP))
    medallion(canvas, key, "front")
    branch, data, node = node_of(key)
    draw = ImageDraw.Draw(canvas)
    x, top = MID_X, PANEL_TOP
    heading(draw, x, top + 36, STRINGS["TAB_STAGES"]["de"], False)
    y = top + 70
    for stage in node["stages"]:
        canvas.alpha_composite(m.dimmed(nine("plaque", MID_W, 96), 0.7), (x, y))
        m.paste(canvas, m.dimmed(q.PART["gem_empty"], 0.7).resize((32, 34), Image.NEAREST), x + 34, y + 48)
        runes(canvas, (x + 66, y + 16), stage["name"]["de"], 3, m.GREY)
        rune_lines(canvas, (x + 66, y + 50), stage["text"]["de"], MID_W - 90, (84, 90, 104))
        y += 106
    heading(draw, x, y + 8, STRINGS["LORE"]["de"], False)  # the knowledge waits in runes too, on the same side
    canvas.alpha_composite(m.dimmed(nine("tablet", MID_W, 150), 0.7), (x, y + 42))
    rune_lines(canvas, (x + 34, y + 72), node["lore"]["de"], MID_W - 68, (84, 90, 104))
    x = RIGHT_X
    heading(draw, x, top + 36, STRINGS["HINT"]["de"])
    canvas.alpha_composite(nine("tablet", RIGHT_W, 140), (x, top + 70))
    wrapped(draw, (x + 32, top + 100), "„" + node["hint"]["de"] + "“", 19, RIGHT_W - 64, bold=True)
    heading(draw, x, top + 236, "Weg dorthin")
    y = top + 280
    for parent in (entry for entry in data["nodes"] if entry["id"] in node["from"]):
        state, total, done = m.node_state(branch, parent)
        m.paste(canvas, m.icon(m.STAND_INS[f"{branch}.{parent['id']}"]), x + 30, y + 24)
        m.paste(canvas, m.SOCKET, x + 30, y + 24)
        m.text(draw, (x + 70, y + 8), parent["name"]["de"], 18)
        m.text(draw, (x + 70, y + 34), "zuerst eine Stufe setzen" if not done else "gesetzt", 16, m.GREY, bold=False)
        y += 70
    if node["ring"] > m.RING_OPEN[branch]:
        clasp = PART["clasp_closed"]
        m.paste(canvas, clasp.resize((clasp.width * 2, clasp.height * 2), Image.NEAREST), x + 30, y + 28)
        m.text(draw, (x + 70, y + 2), f"Tat des Rings {'I' * node['ring']}", 18)
        wrapped(draw, (x + 70, y + 30), data["deeds"][node["ring"] - 2]["de"], 16, RIGHT_W - 70, m.GREY)
    return canvas


def turning(front: Image.Image, back: Image.Image) -> list:
    """The panel turning about its upright axis, one picture per beat, its content squashed with it
    (user 2026-10-14); the face changes at the edge."""
    frames = []
    empty = page("shape.bridge").crop((0, PANEL_TOP, m.W, m.H))
    for i, share in enumerate(FLIP):
        whole = (front if i < len(FLIP) // 2 else back)
        if share == 1.0:
            frames.append(whole)
            continue
        canvas = whole.copy()
        canvas.paste(empty, (0, PANEL_TOP))
        width = max(round(PANEL_W * share), 24)
        panel = whole.crop((PANEL_X, PANEL_TOP, PANEL_X + PANEL_W, PANEL_TOP + PANEL_H))
        canvas.paste(panel.resize((width, PANEL_H), Image.NEAREST), (PANEL_X + (PANEL_W - width) // 2, PANEL_TOP))
        frames.append(canvas)
    return frames


def save(image: Image.Image, name: str) -> Path:
    path = m.OUT / f"{DATE}_tree_r12_{name}.png"
    if path.exists():
        raise SystemExit(f"refusing to overwrite {path}")
    image.convert("RGB").save(path)
    return path


def main() -> None:
    m.OUT.mkdir(parents=True, exist_ok=True)
    pictures = {"schluessel_vorne": spell_front("shape.bridge"), "schluessel_hinten": spell_back("shape.bridge"),
                "knoten_vorne": node_front("shape.lasso"), "rune_vorne": rune_front("body.tough")}
    for name, image in pictures.items():
        print(save(image, name))
    zooms = {"zoom_streifen_2x": (pictures["schluessel_vorne"].crop((0, 0, 720, STRIP_H)), 2),
             "zoom_karte_2x": (pictures["schluessel_vorne"].crop((MID_X - 10, PANEL_TOP + 50, MID_X + 500, PANEL_TOP + 330)), 2),
             "zoom_runen_2x": (pictures["rune_vorne"].crop((LEFT_X, PANEL_TOP + 180, MID_X + 500, PANEL_TOP + 420)), 2)}
    for name, (crop, scale) in zooms.items():
        print(save(crop.resize((crop.width * scale, crop.height * scale), Image.NEAREST), name))
    frames = turning(pictures["schluessel_vorne"], pictures["schluessel_hinten"])
    path = m.OUT / f"{DATE}_tree_r12_umdrehen.gif"
    if path.exists():
        raise SystemExit(f"refusing to overwrite {path}")
    durations = [BEAT_MS * 8] + [BEAT_MS] * (len(frames) - 2) + [BEAT_MS * 8]
    frames[0].convert("RGB").save(path, save_all=True, append_images=[f.convert("RGB") for f in frames[1:]],
                                  duration=durations, loop=0)
    print(path)


if __name__ == "__main__":
    main()
