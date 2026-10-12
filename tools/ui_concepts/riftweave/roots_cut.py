"""Review cut of the drawn root system: texel grid, flat tones, sockets and veins found.

Usage: roots_cut.py <raw picture> <out dir>
Writes roots.png (720 x 480 texels, veins in ivory), roots.json (socket centres in
1440 x 960 guide pixels and every vein as a list of texels) and preview.png (x2 and x4 crop).
"""
import json
import sys
from pathlib import Path

from PIL import Image

RAW = Path(sys.argv[1])
OUT = Path(sys.argv[2])
TEXELS = (720, 480)
TONES = 6
OUTLINE = (28, 16, 12)
IVORY = (232, 222, 196)


def is_cyan(c) -> bool:
    return c[1] > 170 and c[2] > 170 and c[0] < 120


def is_magenta(c) -> bool:
    return c[0] > 170 and c[2] > 170 and c[1] < 120


def components(mask: list, width: int, height: int) -> list:
    seen = [False] * (width * height)
    found = []
    for start in range(width * height):
        if not mask[start] or seen[start]:
            continue
        seen[start] = True
        stack, cells = [start], []
        while stack:
            cell = stack.pop()
            cells.append((cell % width, cell // width))
            x, y = cell % width, cell // width
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < width and 0 <= ny < height:
                        other = ny * width + nx
                        if mask[other] and not seen[other]:
                            seen[other] = True
                            stack.append(other)
        found.append(cells)
    return found


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    raw = Image.open(RAW).convert("RGB")
    width, height = TEXELS
    data = list(raw.get_flattened_data())
    key = Image.new("L", raw.size)
    key.putdata([255 if (is_cyan(c) or is_magenta(c)) else 0 for c in data])
    cyan = Image.new("L", raw.size)
    cyan.putdata([255 if is_cyan(c) else 0 for c in data])
    body = Image.new("RGB", raw.size)
    body.putdata([OUTLINE if (is_cyan(c) or is_magenta(c)) else c for c in data])

    small = body.resize(TEXELS, Image.BOX)
    opaque = [value < 110 for value in key.resize(TEXELS, Image.BOX).get_flattened_data()]
    colours = list(small.get_flattened_data())
    strip = Image.new("RGB", (max(1, sum(opaque)), 1))
    strip.putdata([c for c, keep in zip(colours, opaque) if keep])
    palette = strip.quantize(TONES, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    mapped = list(small.quantize(palette=palette, dither=Image.Dither.NONE).convert("RGB").get_flattened_data())
    tones = sorted(set(c for c, keep in zip(mapped, opaque) if keep), key=lambda c: sum(c))
    pale = tones[-1]
    print("tones", tones)
    vein = [keep and c == pale for c, keep in zip(mapped, opaque)]

    out = Image.new("RGBA", TEXELS, (0, 0, 0, 0))
    out.putdata([(IVORY + (255,)) if v else ((c + (255,)) if keep else (0, 0, 0, 0))
                 for c, keep, v in zip(mapped, opaque, vein)])
    out.save(OUT / "roots.png")

    blobs = components([value > 127 for value in cyan.resize(TEXELS, Image.BOX).get_flattened_data()], width, height)
    sockets = [(round(2 * sum(x for x, _ in cells) / len(cells)), round(2 * sum(y for _, y in cells) / len(cells)))
               for cells in blobs if len(cells) > 150]
    veins = [cells for cells in components(vein, width, height) if len(cells) >= 6]
    print("sockets", len(sockets), "veins", len(veins))
    (OUT / "roots.json").write_text(json.dumps({"sockets": sockets, "veins": veins}))

    stage = Image.new("RGBA", (1440, 960), (40, 30, 34, 255))
    stage.alpha_composite(out.resize((1440, 960), Image.NEAREST))
    stage.convert("RGB").save(OUT / "preview.png")
    crop = out.crop((40, 90, 220, 240))
    zoom = Image.new("RGBA", (crop.width * 6, crop.height * 6), (40, 30, 34, 255))
    zoom.alpha_composite(crop.resize(zoom.size, Image.NEAREST))
    zoom.convert("RGB").save(OUT / "zoom.png")


if __name__ == "__main__":
    main()
