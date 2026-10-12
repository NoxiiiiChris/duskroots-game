"""Still images of the prototype's spreads in the open book: build/energy_tree/snapshots/.

    python3 tools/blender_pixel/ui/energy_tree/prototype.py
    python3 tools/blender_pixel/ui/energy_tree/snapshot.py [--element frost] [--lang en] [--tab lore] [--spell-tab socket]

Runs the view's own drawing code headless (node view/snapshot.js, which also
checks the view's colour ramp against world_props.ramp) and maps each spread
into the book's rest frame like the page does (view/app.js composite()), for
pixel-exact review without a browser.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

import icon_kit
import prototype
from prototype import OUT

import codex_data  # noqa: E402  (the dusk_codex kit: tree_model puts it on the path)
from codes import SLOT_BITS  # noqa: E402
from page_kit import ELEMENTS, PAGE_W  # noqa: E402

REST = prototype.BOOK_FRAMES / "static_open"
PAGE_X = {"left": 0, "right": PAGE_W}   # slot role -> the page's left edge on a spread
ALPHA_MIN = 128            # a page texel below this alpha leaves the book's own pixel
ZOOM = 3


def on_book(spread: Image.Image) -> Image.Image:
    if not (REST / "clip.json").exists():
        raise SystemExit("book frame missing: run dusk_codex/build.py --clips static_open first")
    roles = json.loads((REST / "clip.json").read_text())["slot_roles"]
    frame = Image.open(REST / "frame_000.png").convert("RGBA")
    uv, tabs = (Image.open(REST / f"{layer}_000.png").convert("RGBA").load() for layer in ("uv", "tabs"))
    out, page, ramps, chapters = frame.load(), spread.load(), {}, len(codex_data.SPEC["chapters"])
    left = prototype.tabs_left()
    for y in range(frame.height):
        for x in range(frame.width):
            tab = tabs[x, y][0] - 1   # right block 0..N-1, left block N..2N-1; one side per chapter
            if tab >= 0 and not (tab - chapters < left if tab >= chapters else tab >= left):
                out[x, y] = (0, 0, 0, 0)
            u, v, code, alpha = uv[x, y]
            if not alpha:
                continue
            r, g, b, a = page[PAGE_X[roles[str(code & ((1 << SLOT_BITS) - 1))]] + u, v]
            if a >= ALPHA_MIN:
                ramp = ramps.setdefault((r, g, b), icon_kit.world_props.ramp((r, g, b)))
                out[x, y] = tuple(ramp[code >> SLOT_BITS]) + (255,)   # tone index + 1 = ramp index
    frame = frame.crop(frame.getbbox())
    return frame.resize((frame.width * ZOOM, frame.height * ZOOM), Image.NEAREST)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--element", choices=list(ELEMENTS), default=codex_data.progress()["_player"]["element"])
    ap.add_argument("--lang", choices=codex_data.LANGUAGES, default=codex_data.LANGUAGES[0])
    ap.add_argument("--tab", choices=("stages", "lore"), default="stages", help="the node detail's tab on the branch spreads")
    ap.add_argument("--spell-tab", choices=("level", "socket", "bond", "combo"), default="level", help="the tab on the spell spreads")
    a = ap.parse_args()
    dest = OUT / "snapshots"
    dest.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        done = subprocess.run(["node", str(prototype.HERE / "view/snapshot.js"), str(OUT / "review.html"), tmp, a.element, a.lang,
                               a.tab, a.spell_tab, *prototype.DRAWING], capture_output=True, text=True)
        if done.returncode:
            raise SystemExit(done.stderr[-2000:])
        count, w, h = (int(n) for n in done.stdout.split())
        for k in range(count):
            spread = Image.frombytes("RGBA", (w, h), (Path(tmp) / f"spread_{k}.rgba").read_bytes())
            on_book(spread).save(dest / f"spread_{k:02d}_{a.element}_{a.lang}_{a.tab}_{a.spell_tab}.png")
    print(f"snapshots -> {dest} ({count} spreads, {a.element}, {a.lang})")


if __name__ == "__main__":
    main()
