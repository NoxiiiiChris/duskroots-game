"""Riftweave look mockups, round 1 (review material, never shipped).

Composes screen mockups at the game's base size from the approved parts
(ability icon atlas v3, the mode wheel's bronze sockets) and code-drawn
stand-ins for everything not drawn yet (beds, roots, stage marks).

Usage: tree_mockups.py <worktree> <out dir>
"""
import json
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(sys.argv[1])
OUT = Path(sys.argv[2])
UI = ROOT / "game/assets/runtime/ui"
TREE = ROOT / "tools/blender_pixel/ui/energy_tree"

W, H = 1440, 900
CELL = 48
ELEMENT = "nature"
BRANCH_ORDER = ["shape", "dissolve", "fight", "body", "bind", "resonance"]

# Every node's approved disc (atlas v4): the keystones are their spells' discs, the fight
# forms their own, the others the node symbols of sheets N1 to N6. The name is historic.
STAND_INS = {
    "shape.reach": "node_shape_reach", "shape.lasso": "node_shape_lasso", "shape.forms": "node_shape_forms",
    "shape.span": "node_shape_span", "shape.layers": "node_shape_layers", "shape.bridge": "rift_bridge",
    "dissolve.cut": "node_dissolve_cut", "dissolve.harvest": "node_dissolve_harvest", "dissolve.sieve": "node_dissolve_sieve",
    "dissolve.depth": "node_dissolve_depth", "dissolve.part": "node_dissolve_part", "dissolve.wave": "break_wave",
    "fight.blade": "blade", "fight.wedge": "force", "fight.thread": "thread",
    "fight.shard": "shard", "fight.breath": "node_fight_breath", "fight.discharge": "discharge",
    "body.pullup": "node_body_pullup", "body.step": "node_body_step", "body.fall": "node_body_fall",
    "body.tough": "node_body_tough", "body.reserve": "node_body_reserve", "body.glide": "glide",
    "bind.loop": "node_bind_loop", "bind.quick": "node_bind_quick", "bind.calm": "node_bind_calm",
    "bind.bond": "node_bind_bond", "bind.gift": "node_bind_gift", "bind.lure": "lure",
    "resonance.sense": "node_resonance_sense", "resonance.view": "node_resonance_view", "resonance.eager": "node_resonance_eager",
    "resonance.fusion": "node_resonance_fusion", "resonance.echo": "node_resonance_echo", "resonance.sight": "rift_sight",
}
SEAM_ICONS = ["reshape", "seam_shard_burst", "rift_shield", "seam_in_step", "soul_call", "imprint"]

# The sample player: stages set per node (a missing node has none).
TAKEN = {
    "shape.reach": 3, "shape.lasso": 2, "shape.forms": 3, "shape.span": 1, "shape.bridge": 1,
    "dissolve.cut": 3, "dissolve.harvest": 1, "dissolve.sieve": 2,
    "fight.blade": 2, "fight.wedge": 1,
    "body.pullup": 1,
    "resonance.sense": 2, "resonance.view": 1,
}
RING_OPEN = {"shape": 3, "dissolve": 2, "fight": 3, "body": 2, "bind": 2, "resonance": 2}
SELECTED = "shape.layers"

sys.path.insert(0, str(ROOT / "tools/ability_icons"))
from export import SHIPPED  # noqa: E402  (the atlas version the game loads)

ICONS = UI / "ability_icons" / SHIPPED
INDEX = json.loads((ICONS / "index.json").read_text())
ATLAS = Image.open(ICONS / "ability_icons.png").convert("RGBA")
SOCKET = Image.open(UI / "mode_wheel/v1/socket.png").convert("RGBA")
CHOSEN = Image.open(UI / "mode_wheel/v1/chosen.png").convert("RGBA")
HUB = Image.open(UI / "mode_wheel/v1/hub.png").convert("RGBA")
SMALL = Image.open(UI / "mode_wheel/v1/small.png").convert("RGBA")

DISC_MASK = Image.new("L", (CELL, CELL), 0)
ImageDraw.Draw(DISC_MASK).ellipse((0, 0, CELL - 1, CELL - 1), fill=255)


def icon(name: str, element: str = ELEMENT) -> Image.Image:
    place = INDEX["icons"].index(name)
    colours = INDEX["colours"]
    colour = INDEX["bound"].get(name, element)
    columns = INDEX["columns"]
    x = place % columns * CELL
    y = (place // columns * len(colours) + colours.index(colour)) * CELL
    cell = ATLAS.crop((x, y, x + CELL, y + CELL))
    cell.putalpha(DISC_MASK)
    return cell


def ramp_of(image: Image.Image, steps: int) -> list:
    """Flat tones of a picture, dark to light, as a stand-in palette."""
    counts = {}
    for pixel in image.getdata():
        if pixel[3] > 0:
            counts[pixel[:3]] = counts.get(pixel[:3], 0) + 1
    tones = sorted((c for c, n in counts.items() if n >= 6), key=lambda c: c[0] * 3 + c[1] * 6 + c[2])
    return [tones[round(i * (len(tones) - 1) / (steps - 1))] for i in range(steps)]


def lit_tones(image: Image.Image, floor: int) -> list:
    tones = {}
    for pixel in image.getdata():
        if pixel[3] > 0 and max(pixel[:3]) >= floor:
            tones[pixel[:3]] = tones.get(pixel[:3], 0) + 1
    return sorted(tones, key=lambda c: c[0] * 3 + c[1] * 6 + c[2])


def padlock() -> Image.Image:
    cell = icon("padlock").convert("RGBA")
    pixels = cell.load()
    for y in range(CELL):
        for x in range(CELL):
            if max(pixels[x, y][:3]) < 40:
                pixels[x, y] = (0, 0, 0, 0)
    lock = cell.crop(cell.getbbox())
    framed = Image.new("RGBA", (lock.width + 2, lock.height + 2), (0, 0, 0, 0))
    ImageDraw.Draw(framed).rectangle((0, 2, framed.width - 1, framed.height - 1), fill=(10, 13, 20, 255))
    framed.alpha_composite(lock, (1, 1))
    return framed


_element = ramp_of(icon("element_nature"), 6)
ELEMENT_RAMP = _element[:4] + [_element[4]]
_bronze = lit_tones(SOCKET, 70)
BRONZE = [_bronze[round(i * (len(_bronze) - 1) / 3)] for i in range(4)]
PADLOCK = padlock()
INK = (10, 13, 20)
NAVY = (16, 21, 32)
PLATE = (22, 28, 42)
PALE = (232, 222, 196)
GREY = (120, 126, 140)


def font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont:
    face = ImageFont.truetype(str(ROOT / "game/art/fonts/Rubik.ttf"), size)
    try:
        face.set_variation_by_name("Bold" if bold else "Regular")
    except Exception:
        pass
    return face


def dimmed(image: Image.Image, factor: float) -> Image.Image:
    out = image.copy()
    pixels = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = pixels[x, y]
            grey = (r * 3 + g * 6 + b) // 10
            pixels[x, y] = (int((r + grey) / 2 * factor), int((g + grey) / 2 * factor), int((b + grey) / 2 * factor), a)
    return out


def rune_disc() -> Image.Image:
    disc = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    draw = ImageDraw.Draw(disc)
    draw.ellipse((0, 0, CELL - 1, CELL - 1), fill=(14, 19, 30))
    draw.ellipse((3, 3, CELL - 4, CELL - 4), outline=BRONZE[1])
    draw.polygon([(24, 17), (31, 24), (24, 31), (17, 24)], fill=BRONZE[1])
    draw.polygon([(24, 21), (27, 24), (24, 27), (21, 24)], fill=(14, 19, 30))
    return disc


RUNE = rune_disc()


def paste(canvas: Image.Image, image: Image.Image, cx: int, cy: int) -> None:
    canvas.alpha_composite(image, (cx - image.width // 2, cy - image.height // 2))


def stage_marks(draw: ImageDraw.ImageDraw, cx: int, cy: int, total: int, done: int, style: str, lit: bool) -> None:
    on = ELEMENT_RAMP[4] if lit else BRONZE[2]
    off = (30, 36, 50)
    if style == "gems":  # diamonds on the socket's lower rim
        for i in range(total):
            angle = math.radians(90 + (i - (total - 1) / 2) * 26)
            x, y = round(cx + 31 * math.cos(angle)), round(cy + 31 * math.sin(angle))
            draw.polygon([(x, y - 5), (x + 5, y), (x, y + 5), (x - 5, y)], fill=INK)
            draw.polygon([(x, y - 3), (x + 3, y), (x, y + 3), (x - 3, y)], fill=on if i < done else off)
    elif style == "arcs":  # ring segments outside the socket
        span = 300 / total
        for i in range(total):
            start = -90 - 150 + i * span + 6
            box = (cx - 35, cy - 35, cx + 35, cy + 35)
            draw.arc(box, start, start + span - 12, fill=INK, width=5)
            draw.arc((box[0] + 1, box[1] + 1, box[2] - 1, box[3] - 1), start + 1, start + span - 13,
                     fill=on if i < done else off, width=3)
    elif style == "plates":  # stacked plates under the socket
        width = 12
        left = cx - (total * (width + 2) - 2) // 2
        for i in range(total):
            x = left + i * (width + 2)
            draw.rectangle((x - 1, cy + 31, x + width, cy + 38), fill=INK)
            draw.rectangle((x, cy + 32, x + width - 1, cy + 37), fill=on if i < done else off)
            if i < done:
                draw.rectangle((x, cy + 32, x + width - 1, cy + 33), fill=PALE if lit else BRONZE[3])
    elif style == "studs":  # round studs on the upper left rim, like growth buds
        for i in range(total):
            angle = math.radians(-135 + (i - (total - 1) / 2) * 24)
            x, y = round(cx + 32 * math.cos(angle)), round(cy + 32 * math.sin(angle))
            draw.ellipse((x - 5, y - 5, x + 5, y + 5), fill=INK)
            if i < done:
                draw.ellipse((x - 3, y - 3, x + 3, y + 3), fill=on)
            else:
                draw.ellipse((x - 3, y - 3, x + 3, y + 3), outline=BRONZE[1], fill=off)


def draw_node(canvas: Image.Image, cx: int, cy: int, name: str, state: str, total: int, done: int,
              style: str, kind: str = "node", selected: bool = False) -> None:
    """state: taken | open | locked | rune."""
    draw = ImageDraw.Draw(canvas)
    if kind == "seam":
        for grow, tone in ((40, INK), (38, BRONZE[1]), (36, BRONZE[2]), (34, INK)):
            draw.polygon([(cx, cy - grow), (cx + grow, cy), (cx, cy + grow), (cx - grow, cy)], fill=tone)
    if kind == "keystone":
        draw.ellipse((cx - 35, cy - 35, cx + 35, cy + 35), fill=INK)
        draw.ellipse((cx - 34, cy - 34, cx + 34, cy + 34), outline=BRONZE[2], width=2)
        for angle in (45, 135, 225, 315):
            x, y = round(cx + 34 * math.cos(math.radians(angle))), round(cy + 34 * math.sin(math.radians(angle)))
            draw.rectangle((x - 3, y - 3, x + 3, y + 3), fill=INK)
            draw.rectangle((x - 2, y - 2, x + 2, y + 2), fill=BRONZE[3])
    frame = CHOSEN if selected else SOCKET
    if state == "rune":
        paste(canvas, RUNE, cx, cy)
        paste(canvas, dimmed(frame, 0.7) if not selected else frame, cx, cy)
        return
    disc = icon(name)
    if state == "locked":
        disc = dimmed(disc, 0.45)
    elif state == "open" and done == 0:
        disc = dimmed(disc, 0.8)
    paste(canvas, disc, cx, cy)
    paste(canvas, frame, cx, cy)
    if state == "locked":
        canvas.alpha_composite(PADLOCK, (cx + 8, cy + 6))
    if state == "open" and done == 0:
        draw.ellipse((cx - 25, cy - 25, cx + 25, cy + 25), outline=ELEMENT_RAMP[4])
    stage_marks(draw, cx, cy, total, done, style, state == "taken" or done > 0)
    if selected:
        for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            x, y = cx + sx * 38, cy + sy * 38
            draw.line((x, y, x - sx * 10, y), fill=PALE, width=2)
            draw.line((x, y, x, y - sy * 10), fill=PALE, width=2)


def root_points(a, b, seed: int, sway: float) -> list:
    rng = random.Random(seed)
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / length, dx / length
    parts = max(2, int(length // 22))
    points = [a]
    for i in range(1, parts):
        t = i / parts
        offset = rng.uniform(-sway, sway)
        points.append((round(a[0] + dx * t + nx * offset), round(a[1] + dy * t + ny * offset)))
    points.append(b)
    return points


def draw_root(draw, a, b, seed: int, lit: bool, style: str, reach: bool = False) -> None:
    if style == "chain":
        length = math.hypot(b[0] - a[0], b[1] - a[1])
        count = int(length // 9)
        for i in range(count + 1):
            t = i / max(1, count)
            x, y = round(a[0] + (b[0] - a[0]) * t), round(a[1] + (b[1] - a[1]) * t)
            size = 3 if i % 2 else 2
            draw.rectangle((x - size - 1, y - size - 1, x + size + 1, y + size + 1), fill=INK)
            draw.rectangle((x - size, y - size, x + size, y + size), fill=BRONZE[2] if lit else BRONZE[0])
            if lit:
                draw.rectangle((x - 1, y - 1, x + 1, y + 1), fill=ELEMENT_RAMP[4])
        return
    if style == "crack":
        points = root_points(a, b, seed, 9)
        draw.line(points, fill=INK, width=7)
        draw.line(points, fill=ELEMENT_RAMP[2] if lit else (44, 52, 68), width=3 if lit else 1)
        if lit:
            draw.line(points, fill=ELEMENT_RAMP[4], width=1)
        return
    points = root_points(a, b, seed, 7)  # organic root
    draw.line(points, fill=INK, width=11)
    draw.line(points, fill=(58, 44, 40) if not lit else ELEMENT_RAMP[1], width=7)
    if lit:
        draw.line(points, fill=ELEMENT_RAMP[3], width=3)
        draw.line(points, fill=ELEMENT_RAMP[4], width=1)
    elif reach:
        for i, point in enumerate(points[::1]):
            if i % 2 == 0:
                draw.rectangle((point[0] - 1, point[1] - 1, point[0] + 1, point[1] + 1), fill=ELEMENT_RAMP[3])
    else:
        draw.line(points, fill=(78, 60, 52), width=1)


def load_tree() -> dict:
    tree = json.loads((TREE / "tree.json").read_text())
    branches = {name: json.loads((TREE / "branches" / f"{name}.json").read_text()) for name in BRANCH_ORDER}
    return {"tree": tree, "branches": branches}


DATA = load_tree()


def node_state(branch: str, node: dict) -> tuple:
    key = f"{branch}.{node['id']}"
    done = TAKEN.get(key, 0)
    total = len(node["stages"])
    parents = [p for p in node["from"]]
    reached = "core" in parents or any(TAKEN.get(f"{branch}.{p}", 0) for p in parents)
    if done:
        return ("taken" if done == total else "open"), total, done
    if not reached:
        return "rune", total, 0
    if node["ring"] > RING_OPEN[branch]:
        return "locked", total, 0
    return "open", total, 0


def text(draw, xy, value: str, size: int, fill=PALE, anchor: str = "la", bold: bool = True) -> None:
    draw.text(xy, value, font=font(size, bold), fill=fill, anchor=anchor, stroke_width=2, stroke_fill=INK)


def detail_panel(canvas: Image.Image, x: int, y: int, width: int, height: int, style: str) -> None:
    draw = ImageDraw.Draw(canvas)
    draw.rectangle((x, y, x + width, y + height), fill=INK)
    draw.rectangle((x + 2, y + 2, x + width - 2, y + height - 2), fill=BRONZE[1])
    draw.rectangle((x + 4, y + 4, x + width - 4, y + height - 4), fill=PLATE)
    for cx, cy in ((x + 3, y + 3), (x + width - 3, y + 3), (x + 3, y + height - 3), (x + width - 3, y + height - 3)):
        draw.rectangle((cx - 5, cy - 5, cx + 5, cy + 5), fill=INK)
        draw.rectangle((cx - 3, cy - 3, cx + 3, cy + 3), fill=BRONZE[3])
    big = icon("tpl_level").resize((96, 96), Image.NEAREST)
    paste(canvas, big, x + 76, y + 84)
    paste(canvas, CHOSEN.resize((120, 118), Image.NEAREST), x + 76, y + 84)
    text(draw, (x + 150, y + 36), "Schichtkunde", 30)
    text(draw, (x + 150, y + 76), "Formen · Ring III", 20, GREY, bold=False)
    text(draw, (x + 150, y + 104), "Stufe 0 / 2", 20, ELEMENT_RAMP[4])
    rows = [("Doppelzug", "Ein Strich formt zwei Schichten.", True), ("Dreifachzug", "Ein Strich formt drei Schichten.", False)]
    top = y + 170
    for i, (name, line, nxt) in enumerate(rows):
        cy = top + i * 74
        stage_marks(draw, x + 36, cy - 14, 1, 0, "gems" if style != "plates" else "plates", False)
        text(draw, (x + 64, cy), name, 22, PALE if nxt else GREY)
        text(draw, (x + 64, cy + 30), line, 18, GREY, bold=False)
    draw.rectangle((x + 24, top + 160, x + width - 24, top + 161), fill=BRONZE[1])
    text(draw, (x + 24, top + 176), "Wissen", 18, BRONZE[3])
    text(draw, (x + 24, top + 204), "Was geschichtet ist, trägt sich selbst.", 18, PALE, bold=False)
    draw.rectangle((x + 24, y + height - 70, x + 210, y + height - 26), fill=INK)
    draw.rectangle((x + 26, y + height - 68, x + 208, y + height - 28), fill=ELEMENT_RAMP[1])
    text(draw, (x + 117, y + height - 48), "Setzen  ·  1 Punkt", 20, anchor="mm")
    text(draw, (x + width - 24, y + height - 48), "Freie Punkte  6", 20, anchor="rm")


def base_canvas() -> Image.Image:
    canvas = Image.new("RGBA", (W, H), NAVY + (255,))
    draw = ImageDraw.Draw(canvas)
    rng = random.Random(7)
    for _ in range(260):  # the dimmed world behind the screen, as a stand-in
        x, y = rng.randrange(W), rng.randrange(H)
        size = rng.choice((2, 2, 4))
        draw.rectangle((x, y, x + size, y + size), fill=(20, 27, 40))
    return canvas


def radial(style: str, title: str, note: str) -> Image.Image:
    """style: chain | root | slate."""
    canvas = base_canvas()
    draw = ImageDraw.Draw(canvas)
    cx, cy = 440, 462
    radii = {1: 104, 2: 190, 3: 276}
    seam_r, ancient_r = 236, 372
    marks = {"chain": "gems", "root": "studs", "slate": "arcs"}[style]
    link = {"chain": "chain", "root": "root", "slate": "crack"}[style]

    if style == "root":  # the cut face of a trunk: growth rings are the tiers
        draw.ellipse((cx - 336, cy - 336, cx + 336, cy + 336), fill=INK)
        draw.ellipse((cx - 332, cy - 332, cx + 332, cy + 332), fill=(48, 36, 36))
        draw.ellipse((cx - 322, cy - 322, cx + 322, cy + 322), fill=(30, 24, 30))
        rng = random.Random(3)
        for radius in (62, 147, 233, 300):
            for step in range(0, 360, 3):
                if rng.random() < 0.82:
                    wobble = radius + rng.choice((-1, 0, 0, 1))
                    draw.arc((cx - wobble, cy - wobble, cx + wobble, cy + wobble), step, step + 3, fill=(46, 36, 40), width=2)
    if style == "slate":  # a round slate with inlaid bronze tier rings
        draw.ellipse((cx - 336, cy - 336, cx + 336, cy + 336), fill=INK)
        draw.ellipse((cx - 332, cy - 332, cx + 332, cy + 332), fill=(52, 60, 76))
        draw.ellipse((cx - 326, cy - 326, cx + 326, cy + 326), fill=(34, 41, 55))
        for i in range(6):
            angle = math.radians(-90 + i * 60)
            draw.line((cx + 70 * math.cos(angle), cy + 70 * math.sin(angle), cx + 326 * math.cos(angle), cy + 326 * math.sin(angle)), fill=(24, 30, 42), width=3)
        for radius, closed in ((147, False), (233, True)):
            draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), outline=BRONZE[0], width=3)
            draw.ellipse((cx - radius + 1, cy - radius + 1, cx + radius - 1, cy + radius - 1), outline=BRONZE[1], width=1)
    if style == "chain":  # nothing under the chains; tier rings are thin chain circles
        for radius in (147, 233):
            for step in range(0, 360, 4):
                angle = math.radians(step)
                x, y = round(cx + radius * math.cos(angle)), round(cy + radius * math.sin(angle))
                draw.rectangle((x - 1, y - 1, x + 1, y + 1), fill=BRONZE[0])

    positions = {}
    for i, branch in enumerate(BRANCH_ORDER):
        centre = -60 + i * 60
        for node in DATA["branches"][branch]["nodes"]:
            spread = node["angle"] * (17 / 19 if node["ring"] == 3 else 1)
            angle = math.radians(centre + spread)
            radius = radii[node["ring"]]
            positions[f"{branch}.{node['id']}"] = (round(cx + radius * math.cos(angle)), round(cy + radius * math.sin(angle)))
    positions["core"] = (cx, cy)

    seed = 0
    for branch in BRANCH_ORDER:
        for node in DATA["branches"][branch]["nodes"]:
            key = f"{branch}.{node['id']}"
            state = node_state(branch, node)[0]
            for parent in node["from"]:
                parent_key = "core" if parent == "core" else f"{branch}.{parent}"
                parent_lit = parent == "core" or TAKEN.get(parent_key, 0) > 0
                lit = parent_lit and TAKEN.get(key, 0) > 0
                seed += 1
                if state == "rune" and style != "chain":
                    continue  # no root reaches a rune node yet
                draw_root(draw, positions[parent_key], positions[key], seed, lit, link, reach=parent_lit and state == "open")

    seam_positions = []
    for i in range(6):
        angle = math.radians(-60 + i * 60 + 30)
        point = (round(cx + seam_r * math.cos(angle)), round(cy + seam_r * math.sin(angle)))
        seam_positions.append(point)
        left, right = BRANCH_ORDER[i], BRANCH_ORDER[(i + 1) % 6]
        for parent in (f"{left}.{DATA['branches'][left]['nodes'][2]['id']}", f"{right}.{DATA['branches'][right]['nodes'][1]['id']}"):
            if i == 0 or style == "chain":
                draw_root(draw, positions[parent], point, 90 + i, False, link, reach=i == 0)

    # The turning ring with its lens seats, rigid round the core.
    draw.ellipse((cx - 58, cy - 58, cx + 58, cy + 58), outline=INK, width=8)
    draw.ellipse((cx - 56, cy - 56, cx + 56, cy + 56), outline=BRONZE[1], width=4)
    draw.ellipse((cx - 55, cy - 55, cx + 55, cy + 55), outline=BRONZE[3], width=1)
    for step in (0, 3, 5):
        angle = math.radians(-60 + step * 60)
        x, y = round(cx + 56 * math.cos(angle)), round(cy + 56 * math.sin(angle))
        draw.ellipse((x - 9, y - 9, x + 9, y + 9), fill=INK)
        draw.ellipse((x - 7, y - 7, x + 7, y + 7), fill=BRONZE[2])
        draw.ellipse((x - 4, y - 4, x + 4, y + 4), fill=ELEMENT_RAMP[4] if step == 0 else (30, 36, 50))
    paste(canvas, icon("element_nature"), cx, cy)
    paste(canvas, HUB, cx, cy)

    for branch in BRANCH_ORDER:
        for node in DATA["branches"][branch]["nodes"]:
            key = f"{branch}.{node['id']}"
            state, total, done = node_state(branch, node)
            x, y = positions[key]
            draw_node(canvas, x, y, STAND_INS[key], state, total, done, marks,
                      kind="keystone" if node.get("kind") == "keystone" else "node", selected=key == SELECTED)
    for i, (x, y) in enumerate(seam_positions):
        draw_node(canvas, x, y, SEAM_ICONS[i], "locked" if i == 0 else "rune", 1, 0, marks, kind="seam")

    for i in range(8):  # the Ancients' sealed sockets on the rim
        angle = math.radians(-90 + i * 45 + 22.5)
        x, y = round(cx + ancient_r * math.cos(angle)), round(cy + ancient_r * math.sin(angle))
        if style != "chain":
            draw.line((cx + 326 * math.cos(angle), cy + 326 * math.sin(angle), x, y), fill=BRONZE[0], width=5)
        paste(canvas, RUNE, x, y)
        paste(canvas, HUB, x, y)
        draw.line((x - 12, y - 12, x + 12, y + 12), fill=BRONZE[1], width=3)
        draw.line((x - 12, y + 12, x + 12, y - 12), fill=BRONZE[1], width=3)
        draw.rectangle((x - 4, y - 4, x + 4, y + 4), fill=BRONZE[3])

    names = ["Formen", "Auflösen", "Kampf", "Körper", "Binden", "Resonanz"]
    for i, name in enumerate(names):
        angle = math.radians(-60 + i * 60)
        x, y = round(cx + 338 * math.cos(angle)), round(cy + 338 * math.sin(angle))
        text(draw, (x, y), name, 20, anchor="mm")

    detail_panel(canvas, 872, 150, 520, 560, marks)
    text(draw, (872, 30), title, 30)
    for i, line in enumerate(note.split("; ")):
        text(draw, (872, 72 + i * 24), line, 18, GREY, bold=False)
    text(draw, (872, 750), "Platzhalter: Betten, Wurzeln, Stufenmarken und 30 der Knotenbilder", 16, GREY, bold=False)
    text(draw, (872, 774), "sind hier Code-Skizzen bzw. geliehene Scheiben, keine fertige Pixelart.", 16, GREY, bold=False)
    return canvas


def hanging(title: str, note: str) -> Image.Image:
    """The roots hang down from the core through layers of ground."""
    canvas = base_canvas()
    draw = ImageDraw.Draw(canvas)
    tiers = {1: 268, 2: 404, 3: 540}
    bands = [(150, (34, 28, 34)), (336, (28, 24, 32)), (472, (23, 21, 30)), (612, (18, 18, 27)), (H, None)]
    for (top, tone), (bottom, _) in zip(bands, bands[1:]):
        draw.rectangle((0, top, W, bottom), fill=tone)
        draw.rectangle((0, top, W, top + 3), fill=INK)
        rng = random.Random(top)
        for x in range(0, W, 6):
            if rng.random() < 0.5:
                draw.rectangle((x, top + 4, x + 3, top + 5), fill=(46, 38, 42))
    core = (W // 2, 150)
    column = 226
    positions = {"core": core}
    for i, branch in enumerate(BRANCH_ORDER):
        centre = W // 2 + round((i - 2.5) * column)
        for node in DATA["branches"][branch]["nodes"]:
            offset = {0: 0, -14: -40, 14: 40, -19: -72, 19: 72}[node["angle"]]
            positions[f"{branch}.{node['id']}"] = (centre + offset, tiers[node["ring"]])
    seed = 0
    for branch in BRANCH_ORDER:
        for node in DATA["branches"][branch]["nodes"]:
            key = f"{branch}.{node['id']}"
            state = node_state(branch, node)[0]
            for parent in node["from"]:
                parent_key = "core" if parent == "core" else f"{branch}.{parent}"
                parent_lit = parent == "core" or TAKEN.get(parent_key, 0) > 0
                seed += 1
                if state == "rune":
                    continue
                start = positions[parent_key]
                if parent == "core":
                    start = (positions[key][0], 196)
                    draw_root(draw, (core[0], 196), start, seed + 40, TAKEN.get(key, 0) > 0, "root")
                draw_root(draw, start, positions[key], seed, parent_lit and TAKEN.get(key, 0) > 0, "root",
                          reach=parent_lit and state == "open")
    # The lens rail: the turning ring as a band under the core.
    draw.rectangle((150, 190, W - 150, 202), fill=INK)
    draw.rectangle((152, 192, W - 152, 200), fill=BRONZE[1])
    draw.rectangle((152, 192, W - 152, 193), fill=BRONZE[3])
    for step in (0, 3, 5):
        x = W // 2 + round((step - 2.5) * column)
        draw.ellipse((x - 11, 185, x + 11, 207), fill=INK)
        draw.ellipse((x - 9, 187, x + 9, 205), fill=BRONZE[2])
        draw.ellipse((x - 5, 191, x + 5, 201), fill=ELEMENT_RAMP[4] if step == 0 else (30, 36, 50))
    paste(canvas, icon("element_nature"), *core)
    paste(canvas, HUB, *core)
    names = ["Formen", "Auflösen", "Kampf", "Körper", "Binden", "Resonanz"]
    for i, branch in enumerate(BRANCH_ORDER):
        centre = W // 2 + round((i - 2.5) * column)
        text(draw, (centre, 222), names[i], 18, anchor="mm")
        for node in DATA["branches"][branch]["nodes"]:
            key = f"{branch}.{node['id']}"
            state, total, done = node_state(branch, node)
            draw_node(canvas, *positions[key], STAND_INS[key], state, total, done, "plates",
                      kind="keystone" if node.get("kind") == "keystone" else "node", selected=key == SELECTED)
    for i in range(5):  # seams between neighbouring strands (the sixth closes the circle: open point)
        x = W // 2 + round((i - 2) * column)
        draw_node(canvas, x, 472, SEAM_ICONS[i], "locked" if i == 0 else "rune", 1, 0, "plates", kind="seam")
    for i in range(8):
        x = 160 + i * 160
        paste(canvas, RUNE, x, 690)
        paste(canvas, HUB, x, 690)
        draw.line((x - 12, 678, x + 12, 702), fill=BRONZE[1], width=3)
        draw.line((x - 12, 702, x + 12, 678), fill=BRONZE[1], width=3)
        draw.rectangle((x - 4, 686, x + 4, 694), fill=BRONZE[3])
    for label, y in (("I", 268), ("II", 404), ("III", 540), ("Alte", 690)):
        text(draw, (28, y), label, 20, BRONZE[3], anchor="lm")
    text(draw, (40, 30), title, 30)
    text(draw, (40, 72), note, 18, GREY, bold=False)
    text(draw, (40, 760), "Schichtkunde  ·  Formen III  ·  Stufe 0 / 2  ·  Doppelzug: Ein Strich formt zwei Schichten.", 20)
    text(draw, (40, 792), "Detailfeld hier nur als Zeile angedeutet (kein Platz an der Seite). Platzhalter wie in A bis C.", 16, GREY, bold=False)
    text(draw, (W - 40, 760), "Freie Punkte  6", 20, anchor="ra")
    return canvas


def states_sheet() -> Image.Image:
    styles = [("gems", "1  Rauten am unteren Rand"), ("arcs", "2  Ringsegmente um die Fassung"),
              ("plates", "3  Plättchen unter der Fassung"), ("studs", "4  Knospen am Rand")]
    columns = [("offen 0/3", "open", 3, 0, "node", False), ("1/3", "open", 3, 1, "node", False),
               ("voll 3/3", "taken", 3, 3, "node", False), ("gewählt", "open", 2, 1, "node", True),
               ("gesperrt", "locked", 2, 0, "node", False), ("Rune", "rune", 3, 0, "node", False),
               ("Schlüssel", "taken", 1, 1, "keystone", False), ("Naht", "open", 1, 0, "seam", False)]
    sheet = Image.new("RGBA", (W, 4 * 150 + 110), NAVY + (255,))
    draw = ImageDraw.Draw(sheet)
    text(draw, (30, 24), "Knotenzustände und Stufenmarken in Echtgröße (links) und dreifach (rechts im Ausschnitt)", 24)
    for c, column in enumerate(columns):
        text(draw, (380 + c * 100, 78), column[0], 16, GREY, anchor="mm", bold=False)
    for r, (style, label) in enumerate(styles):
        cy = 160 + r * 150
        text(draw, (30, cy), label, 18, anchor="lm")
        row = Image.new("RGBA", (len(columns) * 100, 100), NAVY + (255,))
        for c, (_, state, total, done, kind, selected) in enumerate(columns):
            draw_node(row, 50 + c * 100, 48, "blade", state, total, done, style, kind=kind, selected=selected)
        sheet.alpha_composite(row, (330, cy - 48))
        zoom = row.crop((100, 0, 300, 100)).resize((300, 150), Image.NEAREST)
        sheet.alpha_composite(zoom, (1135, cy - 75))
    return sheet


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = {
        "A_kettenrad": radial("chain", "A  Kettenrad", "Freie Medaillons an Bronzeketten, nichts darunter; der gewachsene Pfad leuchtet in der Kette."),
        "B_wurzelscheibe": radial("root", "B  Wurzelscheibe", "Schnitt durch einen Stamm: Jahresringe sind die Ringe; Wurzeln wachsen vom Kern nach außen."),
        "C_rissstein": radial("slate", "C  Rissstein", "Runde Schiefertafel mit eingelegten Bronzeringen; Risse reißen vom Kern zu den Fassungen."),
        "D_haengewurzeln": hanging("D  Hängewurzeln", "Kein Rad: der Kern sitzt oben, sechs Stränge wachsen durch Erdschichten nach unten."),
        "S_zustaende": states_sheet(),
    }
    for name, image in jobs.items():
        path = OUT / f"2026-10-12_tree_r1_{name}.png"
        if path.exists():
            raise SystemExit(f"refusing to overwrite {path}")
        image.convert("RGB").save(path)
        print(path)


if __name__ == "__main__":
    main()
