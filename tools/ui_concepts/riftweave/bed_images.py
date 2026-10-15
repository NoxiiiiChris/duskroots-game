"""Have Codex draw the bare bed of a Riftweave direction (no nodes, no roots).

Raw review material in ~/Downloads/Inspo/skill_tree/; nothing enters game/.
Usage: bed_images.py <direction> [<direction> ...]   (B, C, D)
"""
import datetime as dt
import subprocess
import sys
from pathlib import Path

OUT_DIR = Path.home() / "Downloads/Inspo/skill_tree"
HUD = Path.home() / "Downloads/Inspo/hud_mockups"
TIMEOUT_S = 1500

STYLE = """Real low-resolution pixel art on a true grid, drawn as large chunky pixels: flat colour
clusters, hard stepped edges, at most 12 colours, no anti-aliasing, no gradients, no glow, no blur,
no text, no icons, no sockets, no medallions, no chains, no light effects. It is a quiet, dark
BACKGROUND that bright round icons will be placed on later, so keep it low in contrast and dark;
detail lives in the outline and a few tone steps. Attached: H, the game's HUD, for the outline
weight and the dark navy and bronze tones only.
"""

DIRECTIONS = {
    "B": ("wurzelscheibe", "1:1", """One object, centred, seen straight from above, on a flat magenta #ff00ff
background that fills everything outside it: the cut face of an ancient tree trunk, a nearly
perfect circle about 330 art pixels across that fills 92 percent of the picture. Wood in dark
violet-brown and brown-black. Exactly four concentric zones separated by three clearly visible,
slightly irregular darker growth-ring grooves at 22, 44 and 66 percent of the radius, plus fine
faint rings between them. A small round hollow in the very centre. A rim of rough bark two to
three pixels thick. A few thin radial drying cracks. No leaves, no moss, no roots outside the
circle."""),
    "C": ("rissstein", "1:1", """One object, centred, seen straight from above, on a flat magenta #ff00ff
background that fills everything outside it: a round tablet of dark blue-grey slate, a nearly
perfect circle about 330 art pixels across that fills 92 percent of the picture. It is split into
six equal wedge segments by thin dark joints that meet in the centre. Three thin inlaid bronze
rings at 22, 44 and 66 percent of the radius, each held by a few small bronze clamps. A bevelled
lighter rim two pixels thick, a few hairline cracks and chipped spots. A small round hollow in
the very centre."""),
    "D": ("haengewurzeln", "16:10", """A full-picture background, edge to edge, no magenta: a cross-section of
the ground seen from the side. The top 12 percent is dark navy night air. Then the surface line
with a thin row of small dark grass tufts and pebbles. Below it four horizontal soil layers of
equal height that darken with depth and are separated by clear, slightly uneven lines: warm dark
brown topsoil with small stones, darker brown-violet earth, cold blue-black stone with pebbles,
and a deepest near-black layer with faint blue rock shapes. No roots, no plants below the surface,
no creatures. The bottom 8 percent fades to plain near-black."""),
}

WRAPPER = """Use your built-in image_gen tool (the imagegen skill's default built-in mode;
no API key, no CLI fallback) to generate exactly ONE image, then stop.

Image aspect ratio {ratio}, as large as the tool allows.

When the image is generated, copy the selected file into the current directory as
{target} and print only its absolute path. Do not edit, crop or post-process it.

=== PROMPT ===
{prompt}
"""


def main() -> int:
    status = 0
    for key in sys.argv[1:]:
        name, ratio, text = DIRECTIONS[key]
        target = f"{dt.date.today().isoformat()}_codex_tree_bed_{key}_{name}_r1.png"
        if (OUT_DIR / target).exists():
            print("exists, skipped:", target)
            continue
        image = HUD / "2026-10-11_hud_ingame_stage_r4.png"
        command = ["codex", "exec", "--skip-git-repo-check", "-s", "workspace-write", "-C", str(OUT_DIR),
                   "-i", str(image), "--", WRAPPER.format(ratio=ratio, target=target, prompt=text + "\n" + STYLE)]
        result = subprocess.run(command, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=TIMEOUT_S)
        if (OUT_DIR / target).exists():
            print(OUT_DIR / target)
        else:
            print("no image for", key, (result.stdout or "")[-800:], (result.stderr or "")[-800:])
            status = 2
    return status


if __name__ == "__main__":
    sys.exit(main())
