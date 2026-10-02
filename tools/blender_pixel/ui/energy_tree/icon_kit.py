"""Icon kit of the energy tree: painted pixel icons as 21x21 tone maps.

An icon is drawn once in tones, not colours: the element ramp (1 line, 2 deep,
3 shadow, 4 base, 5 light, 6 white-hot) for rift energy and a neutral stone
ramp (a line, b dark, c mid, d light, e highlight) for matter. The page paints
it in the colour of the player's element and in the node's state (taken, open,
dormant), so one icon serves every element.

An icon is a function drawing on an Icon; icons/<branch>.py collect them in
ICONS by node id. `python3 tools/blender_pixel/ui/energy_tree/icon_kit.py`
writes the contact sheet build/energy_tree/icons.png (every icon, three
states, three elements); with module names (`icon_kit.py fight body`) only
those, into icons_<names>.png.
"""
from __future__ import annotations

import importlib
import sys
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "dusk_codex"))
sys.path.insert(0, str(HERE.parents[1] / "props"))
import world_props  # noqa: E402
from page_kit import ELEMENTS, OUTLINE, TRACK  # noqa: E402

SIZE = 21
TONES = ".123456abcde"
ELEMENT_TONES, NEUTRAL_TONES = "123456", "abcde"
NEUTRAL = [(20, 24, 40), (52, 56, 68), (96, 100, 112), (150, 146, 136), (232, 226, 210)]
HOT_MIX = 0.6              # white-hot: the light tone this far towards white
DORMANT_ENERGY = (0, 1, 1, 2, 2, 2)   # a dormant node's energy tones as neutral tones (no colour left)
STATES = ("taken", "open", "dormant")
SHEET_ELEMENTS = ("flame", "frost", "nature")
SHEET_ZOOM, SHEET_GAP = 6, 4
REPO = HERE.parents[3]


class Icon:
    """A 21x21 tone canvas. Coordinates are pixels, x right, y down; boxes include both corners."""

    def __init__(self) -> None:
        self.img = Image.new("L", (SIZE, SIZE), 0)
        self.d = ImageDraw.Draw(self.img)

    def px(self, x: int, y: int, tone: str) -> None:
        if 0 <= x < SIZE and 0 <= y < SIZE:
            self.img.putpixel((x, y), TONES.index(tone))

    def line(self, points: list, tone: str) -> None:
        self.d.line(points, fill=TONES.index(tone))

    def rect(self, box: tuple, tone: str) -> None:
        self.d.rectangle(box, fill=TONES.index(tone))

    def poly(self, points: list, tone: str) -> None:
        self.d.polygon(points, fill=TONES.index(tone))

    def disc(self, c: tuple, r: float, tone: str) -> None:
        self.d.ellipse((c[0] - r, c[1] - r, c[0] + r, c[1] + r), fill=TONES.index(tone))

    def ring(self, c: tuple, r: float, tone: str) -> None:
        self.d.ellipse((c[0] - r, c[1] - r, c[0] + r, c[1] + r), outline=TONES.index(tone))

    def arc(self, box: tuple, start: float, end: float, tone: str) -> None:
        """Pillow angles: degrees clockwise from 3 o'clock."""
        self.d.arc(box, start, end, fill=TONES.index(tone))

    def rows(self, x: int, y: int, rows: list[str]) -> None:
        """Hand-placed pixels: one string per row, a tone per pixel, a space leaves the pixel alone."""
        for j, row in enumerate(rows):
            for i, tone in enumerate(row):
                if tone != " ":
                    self.px(x + i, y + j, tone)

    def spark(self, x: int, y: int, arm: int = 1) -> None:
        """A glint: white-hot middle, light arms."""
        for k in range(1, arm + 1):
            for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)):
                self.px(x + dx, y + dy, "5")
        self.px(x, y, "6")

    def ellipse(self, box: tuple, tone: str) -> None:
        self.d.ellipse(box, fill=TONES.index(tone))

    def slab(self, box: tuple) -> None:
        """A stone block lit from the top left: highlight row, light left face, dark right face."""
        x0, y0, x1, y1 = box
        self.rect(box, "c")
        self.rect((x0, y0, x1, y0), "e")
        self.line([(x0, y0 + 1), (x0, y1)], "d")
        self.line([(x1, y0 + 1), (x1, y1)], "b")

    def chunk(self, x: int, y: int, w: int = 2) -> None:
        """A loose stone fragment, w wide and 2 tall."""
        self.rect((x, y, x + w - 1, y + 1), "c")
        self.rect((x, y, x + w - 1, y), "d")
        self.px(x, y, "e")

    def focus(self, x: int, y: int) -> None:
        """The focus: a floating stone octahedron, 5 wide and 7 tall, lit from the top left, an energy core."""
        self.rows(x, y, ["  e  ", " ed  ", " edc ", "ed6cb", " dcb ", "  cb ", "  b  "])

    def ground(self, x0: int = 2, x1: int = 18, y: int = 18) -> None:
        """The glow on the ground a motif stands on: a shadow line and a shorter deep one below."""
        self.line([(x0, y), (x1, y)], "3")
        self.line([(x0 + 2, y + 1), (x1 - 2, y + 1)], "2")

    def outline(self, tone: str = "a", only: str = TONES[1:]) -> None:
        """Ring every drawn pixel (of the tones in `only`) with a line where the canvas is still empty."""
        src = self.img.copy().load()
        for y in range(SIZE):
            for x in range(SIZE):
                if src[x, y]:
                    continue
                near = [src[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                        if 0 <= x + dx < SIZE and 0 <= y + dy < SIZE]
                if any(n and TONES[n] in only for n in near):
                    self.px(x, y, tone)

    def tone_rows(self) -> list[str]:
        px = self.img.load()
        return ["".join(TONES[px[x, y]] for x in range(SIZE)) for y in range(SIZE)]


def tone_colours(element: str) -> dict:
    """Tone -> colour for a taken node of this element."""
    ramp = world_props.ramp(ELEMENTS[element])
    hot = tuple(round(c + (255 - c) * HOT_MIX) for c in ramp[-1])
    return dict(zip(ELEMENT_TONES + NEUTRAL_TONES, ramp + [hot] + NEUTRAL))


def state_tones(state: str) -> dict:
    """Tone -> the tone it shows in for a node state: open has its energy one step darker; dormant
    has its matter one step darker and no energy (view/pages.js iconColours paints the same)."""
    tones = {t: t for t in TONES[1:]}
    if state == "open":
        tones.update({t: ELEMENT_TONES[max(0, k - 1)] for k, t in enumerate(ELEMENT_TONES)})
    if state == "dormant":
        tones.update({t: NEUTRAL_TONES[max(0, k - 1)] for k, t in enumerate(NEUTRAL_TONES)})
        tones.update({t: NEUTRAL_TONES[DORMANT_ENERGY[k]] for k, t in enumerate(ELEMENT_TONES)})
    return tones


def branch_icons(only: list[str] | None = None) -> dict:
    """Every icon as tone rows, by "<branch>.<node>" (and "seam.<a>|<b>"): the modules in icons/."""
    out = {}
    modules = sorted((HERE / "icons").glob("*.py"))
    unknown = set(only or ()) - {path.stem for path in modules}
    if unknown:
        raise SystemExit(f"no icon module named {sorted(unknown)} in icons/")
    for path in modules:
        if only and path.stem not in only:
            continue
        module = importlib.import_module(f"icons.{path.stem}")
        for nid, draw in module.ICONS.items():
            icon = Icon()
            draw(icon)
            out[f"{path.stem}.{nid}"] = icon.tone_rows()
    return out


def render(rows: list[str], element: str, state: str) -> Image.Image:
    colours, tones = tone_colours(element), state_tones(state)
    img = Image.new("RGBA", (SIZE, SIZE), TRACK + (255,))
    for y, row in enumerate(rows):
        for x, tone in enumerate(row):
            if tone != ".":
                img.putpixel((x, y), colours[tones[tone]] + (255,))
    return img


def sheet(only: list[str] | None = None) -> Path:
    icons = branch_icons(only)
    cell = SIZE * SHEET_ZOOM + SHEET_GAP
    columns = len(STATES) * len(SHEET_ELEMENTS)
    out = Image.new("RGBA", (columns * cell + SHEET_GAP, len(icons) * cell + SHEET_GAP), OUTLINE + (255,))
    for j, rows in enumerate(icons.values()):
        for i in range(columns):
            img = render(rows, SHEET_ELEMENTS[i // len(STATES)], STATES[i % len(STATES)])
            out.paste(img.resize((SIZE * SHEET_ZOOM,) * 2, Image.NEAREST), (SHEET_GAP + i * cell, SHEET_GAP + j * cell))
    path = REPO / "build/energy_tree" / ("icons_" + "_".join(only) + ".png" if only else "icons.png")
    path.parent.mkdir(parents=True, exist_ok=True)
    out.save(path)
    return path


if __name__ == "__main__":
    print(f"icons -> {sheet(sys.argv[1:] or None)}")
