"""Riftweave look mockups, round 4: direction D with Codex's cut parts.

The world shows above the ground (an old capture as a stand-in), the figure
stands in it at its own size, the core sits under its feet inside a small
turning ring, and seam, keystone and sealed sockets, stage diamonds and the
lens are the review cut of parts sheet T1. Roots are still drawn by code, in
the tones of Codex's root piece. Review material, never shipped.

Usage: tree_mockups_r4.py <worktree> <out dir> <parts dir> <world capture>
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

import tree_mockups as m
import tree_mockups_r2 as r
import tree_mockups_r3 as p

PARTS = Path(sys.argv[3])
WORLD = Path(sys.argv[4])
FEET = (0.478, 0.519)       # the figure's feet in the capture, as shares of its size
WORLD_WIDTH = 1500
TRUNK_Y = 342               # where a strand's root turns down
PART = {path.stem: Image.open(path).convert("RGBA") for path in PARTS.glob("*.png") if path.stem != "preview"}


def tones_of(image: Image.Image) -> list:
    found = {}
    for pixel in image.get_flattened_data():
        if pixel[3]:
            found[pixel[:3]] = found.get(pixel[:3], 0) + 1
    return sorted(found, key=lambda c: c[0] * 3 + c[1] * 6 + c[2])


WOOD = tones_of(PART["root"])


def tinted(image: Image.Image) -> Image.Image:
    """The pale ivory of a part in the player's element; the white glint stays."""
    out = image.copy()
    pixels = out.load()
    for y in range(out.height):
        for x in range(out.width):
            red, green, blue, alpha = pixels[x, y]
            if alpha and min(red, green, blue) > 150 and not (red > 245 and green > 245 and blue > 245):
                pixels[x, y] = m.ELEMENT_RAMP[4] + (255,)
    return out


GEM_FULL, LENS_LIT = tinted(PART["gem_full"]), tinted(PART["lens"])
LENS_DARK = m.dimmed(PART["lens"], 0.35)


class Roots(p.Roots):
    def root(self, a, b, seed: int, lit: bool, link: str = "root", reach: bool = False) -> None:
        points = [(x // 2, y // 2) for x, y in m.root_points(a, b, seed, 7)]
        self.draw.line(points, fill=WOOD[0], width=5)
        self.draw.line(points, fill=WOOD[len(WOOD) // 2], width=3)
        for i, (x, y) in enumerate(points):
            if i % 2:
                self.draw.point((x - 1, y), fill=WOOD[-1])
        if lit:
            self.draw.line(points, fill=m.ELEMENT_RAMP[1], width=3)
            self.draw.line(points, fill=m.ELEMENT_RAMP[4], width=1)
        elif reach:
            for i, (x, y) in enumerate(points):
                if i % 2 == 0:
                    self.draw.point((x, y), fill=m.ELEMENT_RAMP[3])


def gems(canvas: Image.Image, cx: int, cy: int, total: int, done: int) -> None:
    for i in range(total):
        offset = i - (total - 1) / 2
        x, y = round(cx + offset * 17), cy + 33 - round(abs(offset) * 3)
        m.paste(canvas, GEM_FULL if i < done else PART["gem_empty"], x, y)


def node(canvas: Image.Image, cx: int, cy: int, name: str, state: str, total: int, done: int,
         kind: str = "node", selected: bool = False) -> None:
    draw = ImageDraw.Draw(canvas)
    if state == "open" and done == 0 and kind == "node":
        draw.ellipse((cx - 33, cy - 33, cx + 33, cy + 33), fill=m.INK)
        draw.ellipse((cx - 32, cy - 32, cx + 32, cy + 32), fill=m.ELEMENT_RAMP[4])
        draw.ellipse((cx - 30, cy - 30, cx + 30, cy + 30), fill=m.INK)
    m.draw_node(canvas, cx, cy, name, state, total, done, "none", kind="node", selected=selected)
    if kind in ("seam", "keystone") and not selected:
        frame = PART[kind]
        m.paste(canvas, m.dimmed(frame, 0.7) if state == "rune" else frame, cx, cy)
        if state == "locked":
            canvas.alpha_composite(m.PADLOCK, (cx + 8, cy + 6))
    if state != "rune":
        gems(canvas, cx, cy, total, done)


def world_strip(canvas: Image.Image, feet: tuple) -> None:
    capture = Image.open(WORLD).convert("RGBA")
    height = round(WORLD_WIDTH * capture.height / capture.width)
    capture = capture.resize((WORLD_WIDTH, height), Image.NEAREST)
    left = round(FEET[0] * WORLD_WIDTH) - feet[0]
    top = round(FEET[1] * height) - feet[1]
    canvas.alpha_composite(capture.crop((left, top, left + m.W, top + feet[1] + 24)), (0, 0))


def ground(canvas: Image.Image) -> None:
    bed = r.snap_bed("D", 720, False, 0.75)
    sky = bed.getpixel((4, 4))[:3]
    pixels = bed.load()
    for y in range(0, 132):  # the bed's night air goes; the grass tufts stay
        for x in range(bed.width):
            if sum(abs(a - b) for a, b in zip(pixels[x, y][:3], sky)) < 60:
                pixels[x, y] = (0, 0, 0, 0)
    canvas.alpha_composite(bed, (0, p.SHIFT))


def page() -> Image.Image:
    canvas = Image.new("RGBA", (m.W, p.PAGE_H), (8, 10, 16, 255))
    core = (m.W // 2, p.CORE_Y)
    world_strip(canvas, (core[0], p.SURFACE + 2))
    ground(canvas)
    draw = ImageDraw.Draw(canvas)
    positions = p.layout()
    layer = Roots()
    for branch, entry, parent, seed in p.edges():
        key = f"{branch}.{entry['id']}"
        state = m.node_state(branch, entry)[0]
        if state == "rune":
            continue
        parent_key = "core" if parent == "core" else f"{branch}.{parent}"
        parent_lit = parent == "core" or m.TAKEN.get(parent_key, 0) > 0
        lit = parent_lit and m.TAKEN.get(key, 0) > 0
        if parent == "core":  # a strand's first root fans out from the core and turns down
            turn = (positions[key][0], TRUNK_Y)
            layer.root(core, turn, seed + 200, lit, reach=state == "open")
            layer.root(turn, positions[key], seed, lit, reach=state == "open")
        else:
            layer.root(positions[parent_key], positions[key], seed, lit, reach=parent_lit and state == "open")
    layer.root((core[0], p.SURFACE + 6), core, 400, True)
    layer.onto(canvas)

    m.paste(canvas, m.icon("element_nature"), *core)
    m.paste(canvas, PART["core_ring"], *core)
    for step in range(6):  # the ring's notches; three carry a lens, the ring turns as a whole
        angle = math.radians(-90 + step * 60)
        x, y = round(core[0] + 30 * math.cos(angle)), round(core[1] + 30 * math.sin(angle))
        if step in (2, 3, 5):
            m.paste(canvas, LENS_LIT if step == 3 else LENS_DARK, x, y)

    for branch in m.BRANCH_ORDER:
        for entry in m.DATA["branches"][branch]["nodes"]:
            key = f"{branch}.{entry['id']}"
            state, total, done = m.node_state(branch, entry)
            node(canvas, *positions[key], m.STAND_INS[key], state, total, done,
                 kind="keystone" if entry.get("kind") == "keystone" else "node", selected=key == m.SELECTED)
    for i in range(5):
        x = m.W // 2 + round((i - 2) * p.COLUMN)
        node(canvas, x, p.SEAM_Y, m.SEAM_ICONS[i], "locked" if i == 0 else "rune", 1, 0, kind="seam")
    for x in (34, m.W - 34):
        node(canvas, x, p.SEAM_Y, m.SEAM_ICONS[5], "rune", 1, 0, kind="seam")
    for i in range(8):
        m.paste(canvas, PART["sealed"], 150 + i * 163, p.ANCIENT_Y)
    for i, name in enumerate(r.NAMES):
        centre = m.W // 2 + round((i - 2.5) * p.COLUMN)
        m.text(draw, (centre + 44, p.TIERS[1] - 22), name, 18, anchor="lm")
    m.text(draw, (core[0] + 60, p.SURFACE - 96), "Spielername", 24)
    m.text(draw, (core[0] + 60, p.SURFACE - 66), "Stufe 14  ·  Natur II  ·  Freie Punkte 6", 18, m.ELEMENT_RAMP[4], bold=False)
    m.text(draw, (24, 20), "Rissgeflecht", 30)
    p.detail_area(canvas)
    return canvas


def main() -> None:
    m.OUT.mkdir(parents=True, exist_ok=True)
    whole = page()
    preview = Image.open(PARTS / "preview.png")
    jobs = {
        "D_schirm1_baum": p.strip(whole.crop((0, 0, m.W, m.H))),
        "D_schirm2_details": whole.crop((0, p.PAGE_H - m.H, m.W, p.PAGE_H)),
        "D_seite": whole,
        "T1_teile_geschnitten": preview,
    }
    for name, image in jobs.items():
        path = m.OUT / f"2026-10-12_tree_r4_{name}.png"
        if path.exists():
            raise SystemExit(f"refusing to overwrite {path}")
        image.convert("RGB").save(path)
        print(path)


if __name__ == "__main__":
    main()
