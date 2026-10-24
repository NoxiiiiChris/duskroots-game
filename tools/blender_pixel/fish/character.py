"""The pipeline's character values of a fish morph (plain Python, read by the Blender render and the post).

The fish render like the other self-modelled creatures (Erzknacker, Glimmfalter): flat tones lit by the
toon light's four steps, the profile's 25 degree camera and light rig, eight directions, then the binding
C+ look of the creatures (creature_cplus: the Ancients' and the Elementals' body post) with its materials
taken straight from the morph's flat colours. The sprite density is the player's (user 2026-10-23), so a
fish shows at its real (stylised) length beside the player.
"""
from __future__ import annotations

# Frames at the creatures' one density (0.0133 master m per px): the large kinds get a bigger frame, or their
# diagonal views and barbels leave the 128 px one.
PROFILE = "duskroot_pixel_creature_128"
PROFILE_LARGE = "duskroot_pixel_creature_192"
LARGE_M = 1.0                      # total length from which a kind takes PROFILE_LARGE
GAME_PIXEL_SIZE = 0.0177           # metres per sprite pixel: the player's density (Rifthollow 3.4 m / 192 px)
PREFIX, ROOT = "FISH", "FISH_ROOT"
# The toon light of a self-modelled creature (characters/erzknacker/character.json "light").
LIGHT_STEPS = [[0.0, 0.166375], [0.18, 0.3025], [0.5, 0.55], [0.85, 1.0]]
OUTLINE = (10, 8, 10)
NO_FACE = (255, 0, 255)
NO_GLOW = (255, 184, 77)           # a band no morph wears: kinds without a glowing element
# C+ post values (as the Elementals', characters/elemental_earth/character.json "cplus"); a swimming fish
# has no ground contact: no darker foot, no outline left open at the ground.
CPLUS = {"line_jump_px": 4, "deep_jump_px": 10, "foot_px": 0, "ground_px": 0, "ground_part_px": 0,
         "ground_cuts": [0.25, 0.7, 1.12]}


def profile_name(length_m: float) -> str:
    return PROFILE_LARGE if length_m >= LARGE_M else PROFILE


def character(kind: str, morph, length_m: float) -> dict:
    """The character dict of one morph (the shape the shared render and post modules read)."""
    if morph.glow not in ((), ("glow",)):
        raise ValueError(f"{kind}/{morph.name}: the energy band is one colour, the tone named 'glow'")
    glow = tuple(morph.colours["glow"]) if morph.glow else NO_GLOW
    return {
        "character": f"fish_{kind}_{morph.name}", "profile": profile_name(length_m), "prefix": PREFIX,
        "direction_root": ROOT, "rig": f"{PREFIX}_RIG", "light": {"steps": LIGHT_STEPS},
        "bands": {"outline": list(OUTLINE), "glow": list(glow), "no_face": list(NO_FACE)},
        "style": {"energy_band": "glow", "face_band": "no_face", "outline_band": "outline", "prequantize": True,
                  "energy_mode": "area", "post": "cplus"},
        "source_model": {"game_pixel_size": GAME_PIXEL_SIZE},
        "cplus": dict(CPLUS),
    }
