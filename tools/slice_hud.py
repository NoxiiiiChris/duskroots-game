"""Reproducible nearest-neighbour extraction of the supplied HUD atlas.

No generated replacement art: RGB comes exclusively from the original sheet.
The filled bar has no empty version; cut its measured inner window out and
export that same window as a binary mask. Source rectangles are x,y,w,h.
"""
from pathlib import Path
import hashlib
import json
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "game/art/2d/ui/duskroot_hud_tileset_v1.png"
OUT = ROOT / "game/art/2d/ui/sliced"
REGIONS = {
    "bar_frame": ((174, 625, 406, 84), (106, 10)),
    "energy_frame": ((174, 759, 406, 84), (106, 10)),
    "mana_frame": ((174, 897, 406, 84), (106, 10)),
    "fill_area": ((185, 650, 329, 38), (125, 7)),
    "heart": ((52, 1033, 193, 174), (10, 10)),
    "lightning": ((291, 1024, 158, 191), (10, 10)),
    "moon": ((488, 1022, 187, 192), (10, 10)),
    "portrait": ((731, 43, 489, 495), (52, 52)),
    "compass": ((730, 577, 314, 324), (10, 10)),
    "clock": ((1000, 791, 222, 218), (10, 10)),
}


def main():
    source = Image.open(SOURCE).convert("RGBA")
    assert source.size == (1254, 1254), "Atlas changed: remeasure regions first"
    OUT.mkdir(exist_ok=True)
    # Measured beveled inner boundary, deliberately inside the brass edge.
    window = Image.new("L", source.size)
    ImageDraw.Draw(window).polygon(
        [(190, 650), (508, 650), (513, 655), (513, 682),
         (508, 687), (190, 687), (185, 682), (185, 655)], fill=255)
    previews = Image.new("RGBA", (640, 440), (25, 29, 40, 255))
    pen = ImageDraw.Draw(previews)
    for index, (name, (region, size)) in enumerate(REGIONS.items()):
        x, y, w, h = region
        assert 0 <= x < x+w <= source.width and 0 <= y < y+h <= source.height
        crop = source.crop((x, y, x+w, y+h))
        crop.putalpha(crop.getchannel("A").point(lambda a: 255 if a >= 128 else 0))
        if name in ("bar_frame", "energy_frame", "mana_frame"):
            # Reuse the canonical native inner mask. The source fill windows
            # differ by one source pixel, below the nearest output grid.
            x, y, w, h = REGIONS["bar_frame"][0]
            mask = window.crop((x, y, x+w, y+h)).resize(size, Image.Resampling.NEAREST)
            crop = crop.resize(size, Image.Resampling.NEAREST)
            crop.paste((0, 0, 0, 0), (0, 0), mask)
            rgba_mask = Image.new("RGBA", size, "white")
            rgba_mask.putalpha(mask)
            if name == "bar_frame":
                rgba_mask.save(OUT / "bar_mask.png")
        else:
            crop = crop.resize(size, Image.Resampling.NEAREST)
        crop.save(OUT / (name + ".png"))
        px, py = (index % 2)*320, (index // 2)*75
        pen.text((px+4, py+2), f"{name} {region} -> {size}", fill="white")
        previews.alpha_composite(crop.resize((size[0]*2, size[1]*2), Image.Resampling.NEAREST), (px+4, py+16))
    previews.save(ROOT / "artifacts/hud-slices.png")
    (OUT / "regions.json").write_text(json.dumps({
        "source": str(SOURCE.relative_to(ROOT)),
        "sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
        "regions": {k: {"rect": r, "native_size": s} for k, (r, s) in REGIONS.items()},
        "inner_window": [185, 650, 329, 38],
    }, indent=2)+"\n")
    print("HUD atlas slices and binary fill mask written; source unchanged.")


if __name__ == "__main__":
    main()
