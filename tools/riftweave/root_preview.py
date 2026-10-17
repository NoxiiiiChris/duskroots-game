"""Review pictures of the root layer filled the way the game's vein shader fills it.

Usage: root_preview.py <dir of root_mask.py> <out dir> [node to grow]

The fill rule is the shader's, done here per texel: every segment has a fill of 0..1 and a vein
texel is lit when its progress (the mask's G) is not beyond its segment's fill. A root grows
through its segments in order at one speed; a segment several roots share keeps the largest
fill any of them gives it. Writes filled.png (a sample state, x2), zoom crops (x8) and
grow.gif (the named node's roots growing, stepped at the world's beat).
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

BEAT_MS = 100                   # the world's animation beat
GROW_STEPS = 12
SOIL = (30, 22, 26, 255)
LIT = (176, 232, 150, 255)      # stand-in for the element's bright tone
TIP = (240, 248, 220, 255)
TIP_TEXELS = 3
VEIN = 255                      # the mask's B on the vein itself; the wood beside it carries less
GLOW = (96, 168, 84)            # stand-in for the element's middle tone on the wood beside a lit vein
GLOW_MIX = (3, 5)               # three parts glow in five
SOCKET_RADIUS = 15              # texels; the bronze socket covers this disc in the game
SOCKET_FILL, SOCKET_RIM = (18, 22, 30, 255), (150, 104, 44, 255)
SAMPLE_TAKEN = ("shape.reach", "shape.lasso", "shape.forms", "shape.bridge", "dissolve.cut", "dissolve.harvest",
                "fight.blade", "body.pullup", "resonance.sense", "resonance.view", "seam.shape|dissolve")
DEFAULT_GROW = "shape.span"
ZOOM = 8
ZOOM_SIZE = (150, 100)


def fills_for(table: dict, taken: set, growing: str = "", share: float = 1.0) -> dict:
    """Fill per segment id: roots between two taken sockets are full, the growing node's roots as far as `share`."""
    lengths = {segment["id"]: segment["texels"] for segment in table["segments"]}
    fills = {}
    for root in table["roots"]:
        node = root["to"].split(":")[0]
        if root["from"] != "core" and root["from"] not in taken:
            continue
        if node in taken:
            part = 1.0
        elif node == growing:
            part = share
        else:
            continue
        reach, start = part * root["texels"], 0
        for segment in root["segments"]:
            fill = min(1.0, max(0.0, (reach - start) / lengths[segment]))
            fills[segment] = max(fills.get(segment, 0.0), fill)
            start += lengths[segment]
    return fills


def render(art: Image.Image, mask: Image.Image, table: dict, fills: dict, glow: bool = True) -> Image.Image:
    picture = Image.new("RGBA", art.size, SOIL)
    picture.alpha_composite(art)
    lengths = {segment["id"]: segment["texels"] for segment in table["segments"]}
    out, mask_px = picture.load(), mask.load()
    for y in range(art.height):
        for x in range(art.width):
            segment, progress, kind, alpha = mask_px[x, y]
            fill = fills.get(segment, 0.0)
            if alpha and fill > 0.0 and progress <= fill * 255:
                behind = (fill - progress / 255) * lengths[segment]
                if kind == VEIN:
                    out[x, y] = TIP if fill < 1.0 and behind < TIP_TEXELS else LIT
                elif glow:
                    r, g, b, _ = out[x, y]
                    out[x, y] = tuple((c * (GLOW_MIX[1] - GLOW_MIX[0]) + t * GLOW_MIX[0]) // GLOW_MIX[1] for c, t in zip((r, g, b), GLOW)) + (255,)
    draw = ImageDraw.Draw(picture)
    for x, y in table["sockets"].values():
        draw.ellipse((x - SOCKET_RADIUS, y - SOCKET_RADIUS, x + SOCKET_RADIUS, y + SOCKET_RADIUS), fill=SOCKET_FILL, outline=SOCKET_RIM)
    return picture


def enlarged(picture: Image.Image, factor: int) -> Image.Image:
    return picture.resize((picture.width * factor, picture.height * factor), Image.NEAREST).convert("RGB")


def crop_at(picture: Image.Image, place: tuple) -> Image.Image:
    left = min(max(0, place[0] - ZOOM_SIZE[0] // 2), picture.width - ZOOM_SIZE[0])
    top = min(max(0, place[1] - ZOOM_SIZE[1] + SOCKET_RADIUS + 4), picture.height - ZOOM_SIZE[1])
    return picture.crop((left, top, left + ZOOM_SIZE[0], top + ZOOM_SIZE[1]))


def main() -> None:
    source, out = Path(sys.argv[1]), Path(sys.argv[2])
    growing = sys.argv[3] if len(sys.argv) > 3 else DEFAULT_GROW
    out.mkdir(parents=True, exist_ok=True)
    art = Image.open(source / "roots.png").convert("RGBA")
    mask = Image.open(source / "roots_mask.png").convert("RGBA")
    table = json.loads((source / "roots.json").read_text())
    taken = set(SAMPLE_TAKEN)

    still = render(art, mask, table, fills_for(table, taken))
    enlarged(still, table["screen_pixels_per_texel"]).save(out / "filled.png")
    for name, key in (("core", "core"), ("keystone", "shape.bridge"), ("grow", growing)):
        enlarged(crop_at(still, table["sockets"][key]), ZOOM).save(out / f"filled_zoom_{name}.png")

    frames = []
    for step in range(GROW_STEPS + 1):
        frame = render(art, mask, table, fills_for(table, taken, growing, step / GROW_STEPS))
        frames.append(enlarged(crop_at(frame, table["sockets"][growing]), ZOOM // 2))
    frames += [frames[-1]] * 6
    frames[0].save(out / "grow.gif", save_all=True, append_images=frames[1:], duration=BEAT_MS, loop=0)
    print(out)


if __name__ == "__main__":
    main()
