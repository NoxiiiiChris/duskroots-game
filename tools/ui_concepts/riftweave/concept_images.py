"""Have Codex paint one concept picture per Riftweave look direction.

Raw review material in ~/Downloads/Inspo/skill_tree/; nothing enters game/.
Usage: concept_images.py <direction> [<direction> ...]   (A, B, C, D)
"""
import datetime as dt
import subprocess
import sys
from pathlib import Path

OUT_DIR = Path.home() / "Downloads/Inspo/skill_tree"
ICONS = Path.home() / "Downloads/Inspo/ability_icons"
HUD = Path.home() / "Downloads/Inspo/hud_mockups"
TIMEOUT_S = 1500

COMMON = """A 16:10 full-screen game UI concept for a pixel-art game: the skill tree screen
"Riftweave". Real low-resolution pixel art on a true grid: flat colour clusters, hard edges, no
anti-aliasing, no gradients, no glow blur, no text, no letters, no numbers. Dark navy surroundings.
Attached, in order: M (a rough layout sketch of this direction: keep its layout, node count and
node positions, and redraw everything as finished pixel art), H (the game's HUD: match its bronze
medallion sockets, chain links and outline weight), S (the approved round icon discs: every node is
such a 48 pixel disc with one clear symbol, in green tones, set in a round bronze socket).
Structure to keep: an element core in the middle with a leaf disc; six branches of six nodes each
growing outward through three tiers (1, then 2, then 3 nodes); six diamond-framed seam nodes between
neighbouring branches; eight larger sealed sockets of ancient beings, closed with crossed bronze
bars; a bronze ring round the core carrying three small lenses. Paths the player has grown glow in
bright leaf green, paths not grown yet are dark; unknown nodes are dark discs with a small bronze
diamond rune; locked nodes are dimmed with a small grey padlock. The right third of the screen
stays an empty dark navy panel with a thin bronze frame (space for text).
"""

DIRECTIONS = {
    "A": ("kettenrad", """Direction "chain wheel": the medallions float free over the dark, joined only by
short bronze chain links; nothing lies beneath them. Grown paths are chains whose links carry a
bright green pixel core. Tier rings are thin circles of tiny bronze links."""),
    "B": ("wurzelscheibe", """Direction "root disc": the wheel is the cut face of an ancient trunk seen from
above, dark bark-brown and violet-black wood with irregular growth rings that mark the tiers. Thick
gnarled roots with stepped pixel edges grow from the core outward to each socket; grown roots carry
a bright green vein, ungrown roots are dark wood. The sealed sockets sit on root stumps at the rim."""),
    "C": ("rissstein", """Direction "rift stone": the wheel is a round dark slate tablet in six segments
with inlaid bronze tier rings held by small clamps. Angular cracks split from the core to each inset
bronze socket; grown cracks are filled with bright green light, others are thin dark fissures. The
sealed sockets are bolted to the rim with bronze cross bars."""),
    "D": ("haengewurzeln", """Direction "hanging roots", not a wheel: a cross-section of the ground. The core
sits at the top centre on the surface line; a bronze rail with three lenses runs beneath it; six root
strands hang down side by side through three horizontal soil layers that darken with depth (tier 1,
2, 3 nodes per strand); diamond seam nodes sit between neighbouring strands; the eight sealed
sockets rest in the deepest dark layer in one row. No side panel in this direction: a narrow dark
strip at the bottom stays empty instead."""),
}

WRAPPER = """Use your built-in image_gen tool (the imagegen skill's default built-in mode;
no API key, no CLI fallback) to generate exactly ONE image, then stop.

Image aspect ratio 16:10, as large as the tool allows.

When the image is generated, copy the selected file into the current directory as
{target} and print only its absolute path. Do not edit, crop or post-process it.

=== PROMPT ===
{prompt}
"""


def main() -> int:
    status = 0
    for key in sys.argv[1:]:
        name, text = DIRECTIONS[key]
        target = f"{dt.date.today().isoformat()}_codex_tree_{key}_{name}_r1.png"
        if (OUT_DIR / target).exists():
            print("exists, skipped:", target)
            continue
        images = [OUT_DIR / f"2026-10-12_tree_r1_{key}_{name}.png",
                  HUD / "2026-10-11_hud_ingame_stage_r4.png",
                  ICONS / "2026-10-11_review_v1_plain.png"]
        missing = [str(image) for image in images if not image.exists()]
        if missing:
            print("missing attachment:", ", ".join(missing))
            return 1
        command = ["codex", "exec", "--skip-git-repo-check", "-s", "workspace-write", "-C", str(OUT_DIR)]
        for image in images:
            command += ["-i", str(image)]
        command += ["--", WRAPPER.format(target=target, prompt=COMMON + "\n" + text)]
        result = subprocess.run(command, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=TIMEOUT_S)
        if (OUT_DIR / target).exists():
            print(OUT_DIR / target)
        else:
            print("no image for", key, (result.stdout or "")[-800:], (result.stderr or "")[-800:])
            status = 2
    return status


if __name__ == "__main__":
    sys.exit(main())
