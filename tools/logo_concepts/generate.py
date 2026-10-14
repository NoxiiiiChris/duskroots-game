#!/usr/bin/env python3
"""Generate one Duskroot logo concept with Codex's built-in image tool.

Runs `codex exec` (ChatGPT login, no API key) with real game references
attached: the night-mood world capture, the runtime Rifthollow sprite and the
old logo as lettering heritage. The raw sheet is saved untouched to
~/Downloads/Inspo/logo_concepts/ as <date>_codex_<concept>_c<candidate>.png on
a flat key colour for cut-out. Concept material only, never shipped art: the
active mark stays game/art/references/game_style/main_logo.png until the user
approves a versioned replacement.

Usage:
    python3 tools/logo_concepts/generate.py E [--candidate 1]
"""
from __future__ import annotations

import argparse
import datetime as dt
import subprocess
import sys
from pathlib import Path

from PIL import Image

PROJECT = Path(__file__).resolve().parents[2]
OLD_LOGO = PROJECT / "game/art/references/game_style/main_logo.png"
NIGHT_MOOD = PROJECT / "visuals_v2_review/C_night/night_mood_1280x800.png"
RIFTHOLLOW = (PROJECT / "game/assets/runtime/characters/rifthollow/v4"
              / "animations/idle/south/frame_00.png")
OUT_DIR = Path.home() / "Downloads" / "Inspo" / "logo_concepts"
REF_DIR = OUT_DIR / "refs"
CODEX_TIMEOUT_S = 900
KEY_COLOUR = "#FF00FF"
RIFTHOLLOW_REF_HEIGHT = 512  # px; integer nearest-neighbour upscale of the sprite

WRAPPER = """Use your built-in image_gen tool (the imagegen skill's default built-in mode;
no API key, no CLI fallback) to generate exactly ONE image, then stop.

Attached images, in order:
(1) WORLD: a capture of the real game at night. This is the art direction to
    match: its pixel size, palette, lighting, wooden props, terraced grassy
    cliffs with earth sides, pines, water, lantern post, cabin and moon.
(2) HERO: the game's player character Rifthollow, shown large. Draw him
    exactly like this: a glossy near-black round body with a big round head,
    two small white vertical eyes, a small white dash mouth, white crack
    highlights on the head and body, black outline. No cape, no hood, no
    clothes, no new features, no different face.
(3) OLD LOGO: the previous title logo. Use only its lettering idea (cream
    chiselled letters with a dark outline, a four-point star inside the
    second O, roots growing from the letters) and its name. Do not reuse its
    layout, its flaws or its figure.

Hard requirements, in addition to the concept below:
- The word is exactly DUSKROOT, in one custom pixel-art lettering, upright and
  fully legible, every letter cleanly formed with consistent height and weight.
- It must look like it belongs to the same game as image (1): the same pixel
  size, the same hard-edged pixel art, the same limited palette and lighting.
  One consistent pixel size across the whole image: no anti-aliasing, no
  blur, no soft gradients, no smooth vector shapes, no painterly texture.
- Strong silhouette that still reads at thumbnail size, with a clear value
  hierarchy: the lettering and Rifthollow dominate.
- Rifthollow must stay readable: place him against the lighter lantern or
  moon glow, never against a dark forest.
- Nothing is cropped by the image edge; leave a clear margin on all sides.
- The background is one perfectly flat key colour {key}, no shadow, glow or
  gradient on it and no key colour inside the logo. Do not ask for transparency.
- No text other than DUSKROOT, no watermark, no signature, no frame.
- Image aspect ratio as stated in the concept.

When the image is generated, copy the selected file into the current directory as
{target} and print only its absolute path. Do not edit, crop or post-process it.

=== CONCEPT {concept} ===
{prompt}
"""

CONCEPTS: dict[str, str] = {
    "E": (
        "Terrace diorama, 3:2 landscape. A single floating chunk of the game's "
        "terraced terrain: a grassy top with the lantern post, a small cabin "
        "with lit windows, a pine and flowers, and Rifthollow standing in the "
        "lantern light at the centre. The big crescent moon sits behind it. The "
        "chunk's earth side faces the viewer and carries the lettering "
        "DUSKROOT as large cream letters set into it; the chunk's underside "
        "ends in hanging roots, with a young sprout growing between K and R."
    ),
    "F": (
        "Wordmark with companion, wide 3:1 landscape. Only the lettering "
        "DUSKROOT as the hero, big and chiselled, with moss on the top edges "
        "and roots hanging from the letters as in the old logo but cleaner and "
        "symmetric. Rifthollow stands on top of the letters holding a small "
        "lantern with a thin crescent moon above. No scenery. Built to be used "
        "as a header, a video corner mark and a banner."
    ),
    "G": (
        "Square emblem, 1:1. A round night medallion: a big full moon fills "
        "the upper part, below it a small grassy terrace with the lantern post "
        "and a hint of the cabin, and Rifthollow in the middle holding the "
        "lantern, large and clearly readable. Roots grow around the lower rim "
        "of the medallion and one sprout rises at the bottom. The lettering "
        "DUSKROOT is set in a compact band under the medallion. Designed to "
        "work as a profile picture."
    ),
    "I": (
        "Wordmark only, wide 3:1 landscape. An additional attached image (4) is "
        "the chosen wordmark. Reproduce its lettering, moss, leaves, sprout "
        "between K and R, star in the second O and root fan exactly, with the "
        "same pixel size and colours, but remove Rifthollow, the lantern, the "
        "moon and all sparkles. Nothing at all above the letters except the "
        "moss and leaves that grow on them."
    ),
    "H": (
        "Valley vista, 3:2 landscape. A view like the world capture: the "
        "terraced cliffs, a stream with a wooden bridge, the lit cabin and the "
        "moon over the dark pines and far water, framed loosely by a dark "
        "vignette of foliage, with Rifthollow in the foreground on the left "
        "terrace beside the lantern post. The lettering DUSKROOT is large "
        "across the lower third with roots creeping from the letters into "
        "the scene."
    ),
}


def prepare_references() -> list[Path]:
    """Return the three reference files, upscaling the sprite with hard pixels."""
    for source in (OLD_LOGO, NIGHT_MOOD, RIFTHOLLOW):
        if not source.exists():
            raise FileNotFoundError(source)
    REF_DIR.mkdir(parents=True, exist_ok=True)
    sprite = Image.open(RIFTHOLLOW).convert("RGBA")
    box = sprite.getchannel("A").getbbox()
    if box is None:
        raise ValueError("Rifthollow sprite is empty")
    sprite = sprite.crop(box)
    scale = max(1, RIFTHOLLOW_REF_HEIGHT // sprite.height)
    sprite = sprite.resize((sprite.width * scale, sprite.height * scale),
                           Image.Resampling.NEAREST)
    hero = REF_DIR / "rifthollow_south_ref.png"
    backdrop = Image.new("RGBA", (sprite.width + 80, sprite.height + 80),
                         (58, 70, 96, 255))
    backdrop.alpha_composite(sprite, (40, 40))
    backdrop.save(hero)
    return [NIGHT_MOOD, hero, OLD_LOGO]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("concept", choices=sorted(CONCEPTS))
    parser.add_argument("--candidate", type=int, default=1)
    parser.add_argument("--extra-ref", type=Path, default=None,
                        help="optional image (4), e.g. a chosen concept to rework")
    args = parser.parse_args()

    references = prepare_references()
    if args.extra_ref is not None:
        references.append(args.extra_ref)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    stamp = dt.date.today().isoformat()
    target = f"{stamp}_codex_{args.concept}_c{args.candidate}.png"
    instruction = WRAPPER.format(
        key=KEY_COLOUR, target=target, concept=args.concept,
        prompt=CONCEPTS[args.concept])
    command = ["codex", "exec", "--skip-git-repo-check", "-s", "workspace-write",
               "-C", str(OUT_DIR)]
    for reference in references:
        command += ["-i", str(reference)]
    command += ["--", instruction]
    result = subprocess.run(command, capture_output=True, text=True,
                            timeout=CODEX_TIMEOUT_S)
    produced = OUT_DIR / target
    if not produced.exists():
        print(result.stdout[-2000:], result.stderr[-2000:], file=sys.stderr)
        return 2
    print(produced)
    return 0


if __name__ == "__main__":
    sys.exit(main())
