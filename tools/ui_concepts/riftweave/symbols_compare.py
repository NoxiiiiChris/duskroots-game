"""Comparison sheet for the Riftweave's node symbols: the old tone-map tile beside the new idea.

For every node and seam: the prototype's old tile (enlarged), the approved disc
where one exists already (keystone spells, focus forms, seam spells), and the
proposed new symbol in words. A proposal, not a decision: the user picks.

Usage: symbols_compare.py <worktree> <out png>
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(sys.argv[1])
OUT = Path(sys.argv[2])
TREE = ROOT / "tools/blender_pixel/ui/energy_tree"
sys.path.insert(0, str(TREE))
sys.path.insert(0, str(ROOT / "tools/ability_icons"))

import icon_kit  # noqa: E402
from export import SHIPPED  # noqa: E402  (the atlas version the game loads)

UI = ROOT / "game/assets/runtime/ui/ability_icons" / SHIPPED
INDEX = json.loads((UI / "index.json").read_text())
ATLAS = Image.open(UI / "ability_icons.png").convert("RGBA")
ELEMENT = "nature"
BRANCHES = ("shape", "dissolve", "fight", "body", "bind", "resonance")
INK, NAVY, PALE, GREY, GOLD = (10, 13, 20), (16, 21, 32), (232, 222, 196), (130, 136, 150), (236, 190, 90)

# node or seam -> an approved disc that already carries it
EXISTING = {
    "shape.bridge": "rift_bridge", "dissolve.wave": "break_wave", "fight.discharge": "discharge",
    "body.glide": "glide", "bind.lure": "lure", "resonance.sight": "rift_sight",
    "fight.blade": "blade", "fight.wedge": "force", "fight.thread": "thread", "fight.shard": "shard",
    "seam.0": "reshape", "seam.2": "rift_shield", "seam.4": "soul_call", "seam.5": "imprint",
}
# node or seam -> the proposed new symbol (German, as shown to the user)
PROPOSED = {
    "shape.reach": "Ausgestreckte Hand", "shape.lasso": "Weite Seilschlinge", "shape.forms": "Steinbogen",
    "shape.span": "Balken auf einer Stütze", "shape.layers": "Drei gestapelte Platten",
    "dissolve.cut": "Feder", "dissolve.harvest": "Sichel mit Ähre", "dissolve.sieve": "Sieb mit Körnern",
    "dissolve.depth": "Senklot", "dissolve.part": "Keil spaltet einen Block",
    "fight.breath": "Lunge",
    "body.pullup": "Hand greift eine Kante", "body.step": "Fester Stiefel", "body.fall": "Kissen mit Pfeil nach unten",
    "body.tough": "Gepanzertes Herz", "body.reserve": "Phiole mit Blitz",
    "bind.loop": "Fester Knoten", "bind.quick": "Stoppuhr", "bind.calm": "Geschlossenes Auge",
    "bind.bond": "Pfote im Herz", "bind.gift": "Pfote mit Stern",
    "resonance.sense": "Pulsringe um einen Punkt", "resonance.view": "Fernrohr", "resonance.eager": "Offenes Buch mit Stern",
    "resonance.fusion": "Zwei Tropfen verschmelzen", "resonance.echo": "Sanduhr",
    "seam.1": "Platzender Stein mit Splittern", "seam.3": "Stiefelabdruck neben Pfotenabdruck",
}


def font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont:
    face = ImageFont.truetype(str(ROOT / "game/art/fonts/Rubik.ttf"), size)
    try:
        face.set_variation_by_name("Bold" if bold else "Regular")
    except Exception:
        pass
    return face


def disc(name: str) -> Image.Image:
    place = INDEX["icons"].index(name)
    colours = INDEX["colours"]
    colour = INDEX["bound"].get(name, ELEMENT)
    x = place % INDEX["columns"] * 48
    y = (place // INDEX["columns"] * len(colours) + colours.index(colour)) * 48
    cell = ATLAS.crop((x, y, x + 48, y + 48))
    mask = Image.new("L", (48, 48), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, 47, 47), fill=255)
    cell.putalpha(mask)
    return cell


def entries() -> list:
    """(group title, key, name, old icon id) for every node and seam."""
    found = []
    tree = json.loads((TREE / "tree.json").read_text())
    for branch in BRANCHES:
        data = json.loads((TREE / "branches" / f"{branch}.json").read_text())
        for node in data["nodes"]:
            found.append((data["name"]["de"], f"{branch}.{node['id']}", node["name"]["de"], node["icon"]))
    for i, seam in enumerate(tree["seams"]):
        found.append(("Nähte", f"seam.{i}", seam["name"]["de"], "seam." + "|".join(seam["between"])))
    return found


def main() -> None:
    old = icon_kit.branch_icons()
    rows = entries()
    row_h, column_w, per_column = 70, 720, 21
    sheet = Image.new("RGBA", (column_w * 2, 90 + per_column * row_h + 40), NAVY + (255,))
    draw = ImageDraw.Draw(sheet)
    draw.text((24, 16), "Rissgeflecht: Knotensymbole im Vergleich", font=font(26), fill=PALE)
    draw.text((24, 52), "links die alte Kachel (dreifach), daneben die vorhandene Scheibe oder die neue Idee in Worten", font=font(16, False), fill=GREY)
    last_group = None
    for i, (group, key, name, icon) in enumerate(rows):
        x, y = (i // per_column) * column_w + 24, 90 + (i % per_column) * row_h
        if icon in old:
            tile = icon_kit.render(old[icon], ELEMENT, "taken")
            sheet.alpha_composite(tile.convert("RGBA").resize((63, 63), Image.NEAREST), (x, y))
        else:
            draw.rectangle((x, y, x + 62, y + 62), outline=GREY)
        if group != last_group:
            draw.text((x + 78, y - 2), group.upper(), font=font(12), fill=GOLD)
            last_group = group
        draw.text((x + 78, y + 14), name, font=font(19), fill=PALE)
        if key in EXISTING:
            sheet.alpha_composite(disc(EXISTING[key]), (x + 300, y + 8))
            draw.text((x + 360, y + 22), "vorhandene Scheibe übernehmen", font=font(15, False), fill=GREY)
        else:
            draw.text((x + 78, y + 40), "neu:  " + PROPOSED[key], font=font(16, False), fill=(190, 230, 150))
    if OUT.exists():
        raise SystemExit(f"refusing to overwrite {OUT}")
    sheet.convert("RGB").save(OUT)
    print(OUT, len(rows), "entries,", len(PROPOSED), "new,", len(EXISTING), "existing")


if __name__ == "__main__":
    main()
