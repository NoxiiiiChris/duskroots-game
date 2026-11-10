"""The Firnhauer juvenile (user 2026-11-01): about 1.8 m, the adult's master unchanged and rendered smaller, as its own
creature. Its camera sees the same master through a wider lens at the same screen density (its profile), so every pose,
effect, anchor and crystal number holds as approved; its character.json is the adult's with what differs:

    python3 tools/blender_pixel/characters/firnhauer_juvenile/from_adult.py     (writes character.json and the profile)

No riding (no depth images, no rider phases, no mounting clips); the same load groups otherwise. Paces and everything in
game metres in the runtime block scale with the body (the fox juvenile's rule); its real light is smaller and weaker.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
sys.path.insert(0, str(TOOLS))

ADULT_HEIGHT_M = 2.6
HEIGHT_M = 1.8
SCALE = HEIGHT_M / ADULT_HEIGHT_M
ADULT_PROFILE = "duskroot_pixel_creature_896"
PROFILE = "duskroot_pixel_firnhauer_juvenile_640"
FRAME_PX = 640
ANCHOR_ROW = 460
RIDING_CLIPS = ("mount_up", "dismount")
# The runtime values in game metres or of the body's weight: each with the body.
SCALED = ("body_radius_m", "body_height_m", "push_radius_m", "depth_half_width_m", "foot_radius_m", "foot_step_gap_m",
          "footfall_weight", "light_lift_m", "cover_sink_m")
# Its light (user 2026-11-01: a small one, between the calf's none and the adult's) and its crystals' halo.
LIGHT = {"calm_range_m": 2.0, "threat_range_m": 3.5, "calm_energy": 1.0, "threat_energy": 1.1}
HALO_STRENGTH = 0.28


def scaled_runtime(adult: dict) -> dict:
    """The adult's runtime block at this size (GaitWalker's paces too)."""
    from creature_export import _scaled_runtime
    runtime = json.loads(json.dumps(_scaled_runtime(adult, SCALE)))
    for key in SCALED:
        runtime[key] = round(adult[key] * SCALE, 3)
    runtime["glow"]["halo_strength"] = HALO_STRENGTH
    runtime["glow"]["light"].update(LIGHT)
    runtime["glow"]["light"]["height_m"] = round(adult["glow"]["light"]["height_m"] * SCALE, 2)
    return runtime


def character(adult: dict) -> dict:
    char = json.loads(json.dumps(adult))
    char["character"] = HERE.name
    char["profile"] = PROFILE
    char["runtime"] = scaled_runtime(adult["runtime"])
    char.pop("mount", None)
    for clip in RIDING_CLIPS:
        char["animations"][clip]["game"] = False
    char["load_groups"].pop("riding", None)
    char["decisions"]["juvenile"] = ("user 2026-11-01: every clip but riding, the same poses at the same beat with the "
                                     "ways scaled, a small real light, crystals and tusks like the adult's; approved by "
                                     "the user 2026-11-10 on the test stage beside the adult and the calf (gaits, the "
                                     "stance in eight directions by day and night, the clips), the light as it is")
    return char


def profile(adult: dict) -> dict:
    """The adult's profile with its density per master metre scaled: a wider lens on a smaller frame."""
    prof = json.loads(json.dumps(adult))
    per_px = adult["ortho_scale"] / adult["output_width"] / SCALE
    prof.update({"profile": PROFILE, "notes": f"Firnhauer juvenile: the adult's master at {HEIGHT_M} m on a smaller frame, one "
                 "texel still source_model.game_pixel_size in the game (from_adult.py)",
                 "logical_width": FRAME_PX, "logical_height": FRAME_PX, "output_width": FRAME_PX, "output_height": FRAME_PX,
                 "ortho_scale": round(per_px * FRAME_PX, 6), "frame_anchor": [FRAME_PX // 2, ANCHOR_ROW],
                 "game_pivot": [FRAME_PX // 2, ANCHOR_ROW]})
    return prof


if __name__ == "__main__":
    adult_char = json.loads((HERE.parent / "firnhauer" / "character.json").read_text())
    adult_prof = json.loads((TOOLS / "profiles" / f"{ADULT_PROFILE}.json").read_text())
    (HERE / "character.json").write_text(json.dumps(character(adult_char), indent=2, ensure_ascii=False) + "\n")
    (TOOLS / "profiles" / f"{PROFILE}.json").write_text(json.dumps(profile(adult_prof), indent=2) + "\n")
    print("WROTE", HERE / "character.json", PROFILE)
