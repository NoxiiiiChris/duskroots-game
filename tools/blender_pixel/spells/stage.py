"""A still of spell effects at the game's relative sizes (pure: Pillow), for the user's art gate.

    python3 tools/blender_pixel/spells/stage.py <out.png> <label>=<build dir> [...] [--screen 0.6] [--view 3]

On a grass ground the Rifthollow casts (cast_flick_right, east, its contact pose, runtime v6) and each build's
first east frame sits on its right hand (hands.json) and once more a metre ahead. The player's frames are 3.4 m per
192 px, the creature exports 0.0079 m a texel, so the player is scaled to the creature texel grid. `--screen`
also shows the still at the screen's texel size (screen pixels per creature texel, nearest sampling as the GPU
draws it), every panel enlarged `--view` times for viewing.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
RUNTIME = REPO / "game/assets/runtime/characters/rifthollow/v6"
CLIP, FACING, POSE = "cast_flick_right", "east", 1
CREATURE_M = 0.0079
ANCHOR = (48, 64)
AHEAD_M = 1.0
GRASS = (78, 112, 56)
TEXT = (240, 240, 240)
PAD = 16


def _player() -> tuple[Image.Image, tuple[float, float], float]:
    hands = json.loads((RUNTIME / "hands.json").read_text())
    k = hands["pixel_size"] / CREATURE_M
    frame = Image.open(RUNTIME / "animations" / CLIP / FACING / f"frame_{POSE:02d}.png").convert("RGBA")
    x, y = hands["clips"][CLIP][FACING][POSE]["right"][:2]
    return frame.resize((round(frame.width * k), round(frame.height * k)), Image.NEAREST), (x * k, y * k), k


def panel(build: Path, label: str) -> Image.Image:
    frames = json.loads((build / "pixel" / "frames.json").read_text())
    bolt = Image.open(frames["e"][0]).convert("RGBA")
    player, hand, _ = _player()
    ahead = round(AHEAD_M / CREATURE_M)
    w = player.width + ahead + bolt.width
    img = Image.new("RGBA", (w + 2 * PAD, player.height + 2 * PAD), (*GRASS, 255))
    img.alpha_composite(player, (PAD, PAD))
    for dx in (0, ahead):
        img.alpha_composite(bolt, (round(PAD + hand[0] - ANCHOR[0] + dx), round(PAD + hand[1] - ANCHOR[1])))
    ImageDraw.Draw(img).text((4, 2), label, fill=TEXT)
    return img


def at_screen(img: Image.Image, screen: float) -> Image.Image:
    """The still as the GPU samples it with nearest filtering at `screen` screen pixels per texel."""
    return img.resize((max(1, round(img.width * screen)), max(1, round(img.height * screen))), Image.NEAREST)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("builds", nargs="+")
    ap.add_argument("--screen", type=float, default=0.0)
    ap.add_argument("--view", type=int, default=3)
    a = ap.parse_args()
    rows = []
    for spec in a.builds:
        label, folder = spec.split("=", 1)
        p = panel(Path(folder), label)
        cells = [p.resize((p.width * a.view // 2, p.height * a.view // 2), Image.NEAREST)]
        if a.screen:
            s = at_screen(p, a.screen)
            cells.append(s.resize((s.width * a.view, s.height * a.view), Image.NEAREST))
        rows.append(cells)
    width = max(sum(c.width for c in r) + PAD * (len(r) - 1) for r in rows)
    out = Image.new("RGBA", (width, sum(max(c.height for c in r) + PAD for r in rows)), (16, 16, 20, 255))
    y = 0
    for r in rows:
        x = 0
        for c in r:
            out.alpha_composite(c, (x, y))
            x += c.width + PAD
        y += max(c.height for c in r) + PAD
    a.out.parent.mkdir(parents=True, exist_ok=True)
    out.save(a.out)
    print(a.out)
