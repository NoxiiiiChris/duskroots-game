"""Review sheet of the node symbols N1 to N4: every snapped picture on the disc, named.

Shows each picture cut to the disc in a bronze socket at the real size and three
times as large, so the user judges what the disc keeps. Review material only.

Usage: node_sheet_review.py <worktree> <folder of the snapped sheets> <out png> [sheets, e.g. N5]
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(sys.argv[1])
SHEETS = Path(sys.argv[2])
OUT = Path(sys.argv[3])
SOCKET = Image.open(ROOT / "game/assets/runtime/ui/mode_wheel/v1/socket.png").convert("RGBA")
NAMES = {
    "N1": ["Weiter Griff", "Große Schlinge", "Kühne Formen", "Tragwerk", "Schichtkunde", "Leichter Schnitt",
           "Reiche Ernte", "Feines Sieb", "Tiefensinn"],
    "N2": ["Scheidekunst", "Ruhiger Atem", "Klimmzug", "Fester Tritt", "Weicher Fall", "Zähigkeit",
           "Tiefe Reserve", "Feste Schlinge", "Schnelle Bindung"],
    "N3": ["Ruhige Hand", "Starkes Band", "Feldgabe", "Spürsinn", "Weiter Blick", "Lerneifer",
           "Fusionssinn", "Langes Echo", "Splitterstoß"],
    "N4": ["Gleichschritt", "Leichter Schnitt (2)", "Schnelle Bindung (2)", "Ruhiger Atem (2)", "Starkes Band (2)",
           "Weicher Fall (2)"],
    "N5": ["Tragwerk", "Fester Tritt", "Ruhige Hand", "Klimmzug", "Schnelle Bindung", "Tragwerk (2)"],
    "N6": ["Finger vor Lippen", "Flache ruhige Hand", "Leise Katzenpfote", "Ohr durchgestrichen", "Schlafender Mond",
           "Stiller Tropfen"],
}
ONLY = sys.argv[4].split(",") if len(sys.argv) > 4 else ["N1", "N2", "N3", "N4"]
NAMES = {key: names for key, names in NAMES.items() if key in ONLY}
NAVY, PALE, GREY = (16, 21, 32), (232, 222, 196), (130, 136, 150)


def font(size: int) -> ImageFont.FreeTypeFont:
    face = ImageFont.truetype(str(ROOT / "game/art/fonts/Rubik.ttf"), size)
    try:
        face.set_variation_by_name("Bold")
    except Exception:
        pass
    return face


def main() -> None:
    mask = Image.new("L", (48, 48), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, 47, 47), fill=255)
    big_mask = mask.resize((144, 144), Image.NEAREST)
    cell_w, cell_h, columns = 240, 214, 6
    count = sum(len(names) for names in NAMES.values())
    rows = -(-count // columns)
    sheet = Image.new("RGBA", (cell_w * columns, 60 + rows * cell_h), NAVY + (255,))
    draw = ImageDraw.Draw(sheet)
    title = f"Knotensymbole {', '.join(NAMES)} auf der Scheibe: Echtgröße in der Fassung und dreifach"
    draw.text((20, 16), title, font=font(22), fill=PALE)
    index = 0
    for key, names in NAMES.items():
        snapped = Image.open(next(SHEETS.glob(f"*_codex_{key}_r1_g48_c1_snap48.png"))).convert("RGBA")
        for i, name in enumerate(names):
            picture = snapped.crop((i % 3 * 48, i // 3 * 48, i % 3 * 48 + 48, i // 3 * 48 + 48))
            x, y = index % columns * cell_w, 60 + index // columns * cell_h
            small = picture.copy()
            small.putalpha(mask)
            sheet.alpha_composite(small, (x + 16, y + 56))
            sheet.alpha_composite(SOCKET, (x + 16 + 24 - SOCKET.width // 2, y + 56 + 24 - SOCKET.height // 2))
            big = picture.resize((144, 144), Image.NEAREST)
            big.putalpha(big_mask)
            sheet.alpha_composite(big, (x + 84, y + 8))
            draw.text((x + 16, y + 160), f"{key}.{i + 1}  {name}", font=font(15), fill=PALE)
            index += 1
    if OUT.exists():
        raise SystemExit(f"refusing to overwrite {OUT}")
    sheet.convert("RGB").save(OUT)
    print(OUT)


if __name__ == "__main__":
    main()
