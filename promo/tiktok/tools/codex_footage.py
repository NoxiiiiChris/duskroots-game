"""Copies the exported Dämmerkodex frames into public/footage/codex/ and tints the
book's glow masks (build/codex/frames/<clip>/glow_NNN.png, greyscale) into RGBA
PNGs, so the clip draws them as plain images (no CSS masks that load unseen).

    python3 promo/tiktok/tools/codex_footage.py <exported frames dir>
"""
import shutil
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
OUT = HERE.parent / "public/footage/codex"
FRAMES = REPO / "build/codex/frames"
CLIPS = ["open", "close", "idle", "turn_fwd", "flip_fwd", "static_open", "static_closed"]
# The rift glow of the cover crystal and runes (COLORS.rift in src/brand.ts).
RIFT = (0x7F, 0xF0, 0xE0)


def main() -> None:
    exported = Path(sys.argv[1])
    if OUT.exists():
        shutil.rmtree(OUT)
    (OUT / "glow").mkdir(parents=True)
    for png in exported.glob("*.png"):
        shutil.copy2(png, OUT / png.name)
    for clip in CLIPS:
        for mask in sorted((FRAMES / clip).glob("glow_*.png")):
            alpha = Image.open(mask).convert("L")
            glow = Image.new("RGBA", alpha.size, RIFT + (0,))
            glow.putalpha(alpha)
            glow.save(OUT / "glow" / f"{clip}_{int(mask.stem.split('_')[1])}.png")
    print(f"codex footage -> {OUT}")


if __name__ == "__main__":
    main()
