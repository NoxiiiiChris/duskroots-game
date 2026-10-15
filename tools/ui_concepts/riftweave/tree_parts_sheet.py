"""Have Codex draw the Riftweave's bronze parts sheet T1 (raw review material).

Saved untouched to ~/Downloads/Inspo/skill_tree/; cut and snapped afterwards,
nothing enters game/ without the user's review.
Usage: tree_parts_sheet.py [round]
"""
import datetime as dt
import subprocess
import sys
from pathlib import Path

OUT_DIR = Path.home() / "Downloads/Inspo/skill_tree"
ANCHOR = Path.home() / "Downloads/Inspo/ability_icons/2026-10-11_codex_dial_parts_r1.png"
TIMEOUT_S = 1500

PROMPT = """A sprite sheet of game UI parts in real low-resolution pixel art, 3 columns by 2 rows.
Attached image A is the approved parts sheet of the same game: copy its layout exactly (six equal
square cells of flat cyan #00ffff separated and surrounded by flat magenta #ff00ff gutters), its
pixel size (each cell is a 64 x 64 art-pixel picture, every art pixel a crisp square), its bronze
tones, its dark brown outline one art pixel thick, its flat shading with a light edge on the upper
left, and the look of its rings and square studs. At most eight flat colours per picture, no
anti-aliasing, no gradients, no glow, no shadows on the cyan, no text. Cyan also fills every
opening where the game later shows a round icon; magenta appears only in the gutters.

The six pictures, in reading order:
1. Seam socket: the round ring of A's first picture (same size, same round cyan opening), set
   inside a bronze diamond frame, a square standing on its corner, whose four points reach up,
   right, down and left just beyond the ring; a small square stud on each point.
2. Keystone socket: the round ring of A's first picture (same size and opening) with a second,
   thinner bronze ring close around it and four leaf-shaped bronze prongs on the diagonals.
3. Sealed socket: the ring of A's third picture (same size), but its opening is closed by a dark
   bronze lid: two crossed flat bars from rim to rim and one square rivet in the centre; behind
   the bars a very dark brown plate, no cyan inside the ring.
4. Core ring: one thin bronze ring as large as the cell allows, about 60 art pixels across and 3
   art pixels thick, cyan inside, with six tiny notches spaced evenly round it.
5. Three small parts in one row, well apart, each centred on its third of the cell: a diamond
   stud about 13 art pixels tall with a bronze rim and a very dark inside; the same diamond stud
   with a pale ivory inside and one white glint; a round lens about 17 art pixels across, a
   bronze seat holding a pale ivory glass bead with one white glint.
6. Two pieces of root side by side, well apart, each a vertical strand about 9 art pixels wide
   that runs straight from the top edge of the cell to its bottom edge and repeats seamlessly:
   left a gnarled dark brown root with a darker outline and a few lighter bark flecks; right the
   same root with a channel one art pixel wide down its middle, filled with pale ivory.
"""

WRAPPER = """Use your built-in image_gen tool (the imagegen skill's default built-in mode;
no API key, no CLI fallback) to generate exactly ONE image, then stop.

Image aspect ratio 3:2, as large as the tool allows.

When the image is generated, copy the selected file into the current directory as
{target} and print only its absolute path. Do not edit, crop or post-process it.

=== PROMPT ===
{prompt}
"""


def main() -> int:
    round_number = sys.argv[1] if len(sys.argv) > 1 else "1"
    target = f"{dt.date.today().isoformat()}_codex_tree_parts_T1_r{round_number}.png"
    if (OUT_DIR / target).exists():
        print("exists:", target)
        return 1
    command = ["codex", "exec", "--skip-git-repo-check", "-s", "workspace-write", "-C", str(OUT_DIR),
               "-i", str(ANCHOR), "--", WRAPPER.format(target=target, prompt=PROMPT)]
    result = subprocess.run(command, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=TIMEOUT_S)
    if (OUT_DIR / target).exists():
        print(OUT_DIR / target)
        return 0
    print((result.stdout or "")[-800:], (result.stderr or "")[-800:])
    return 2


if __name__ == "__main__":
    sys.exit(main())
