"""The spell effect libraries of spells v1 and their clips (pure), Documentation/plan/spells.md §5.

One entry per runtime export (game/assets/runtime/spells/<library>/<version>/): the element whose ramp it wears,
the creature profile it is rendered with (camera, light and the creature exports' density, ElementBolt PIXEL_SIZE
0.0079), its frame and anchor, and its clips: the module that models each pose, the poses and whether it loops,
every pose on the world's 100 ms beat. The user's picks of 2026-10-17 (package 3): the cores render "chunky" at
40 px, every element gets a launch burst, an impact with its own spark crown, a ground mark and an aura. Feel
pass 2 (2026-10-18, version 2 where a library changed): a bolt library holds the core with its comet tail
(`fly`), the aura drawn behind it (`aura`), the loose sparks the game scatters along the way (`spark_a`,
`spark_b`) and the burst at the hand (`launch`); an impact library the eruption (`hit`) and the ground mark
(`mark`); Erdstoß's library its spike clusters and their ground mark; Glutatem's the flame at the hand and the
fire balls; the smoke where the Rissentladung strikes and the dust round Bruchwelle's rim their bursts.
"""
from __future__ import annotations

import importlib
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
RAMPS = json.loads((TOOLS.parent / "ability_icons" / "ramps.json").read_text())
BEAT_MS = 100
# master metres per texel of the creature profiles (2.56 m / 192 px = 1.28 m / 96 px)
TEXEL_M = 1.28 / 96.0
# the core's diameter in creature pixels (user 2026-10-17: 40 px, about 0.32 m in the game)
CORE_PX = 40
ELEMENTS = ("flame", "frost", "water", "earth", "nature", "sun", "moon", "star")
# the user's pick (2026-10-17): "chunky", every texel 2 x 2 creature pixels (about the player's pixel size);
# "fine" stays for comparison renders
VARIANTS = {"chunky": {"texel": 2}, "fine": {"texel": 1}}
DEFAULT_VARIANT = "chunky"
# an impact's frame (creature px): 192 wide and tall, its ground centre at (96, 152): 152 px (1.2 game m) of room
# above the ground for the eruption and its flash at the bolt's height, 96 px to each side for the spark crown,
# 40 px below for the near half of the ground mark seen at 25 degrees; ground parts below the ground are held out
# (render.py)
IMPACT_FRAME = (192, 192)
IMPACT_ANCHOR = (96, 152)
IMPACT_CLIPS = {
    "hit": {"module": "impacts", "poses": 8, "loop": False},
    "mark": {"module": "marks", "poses": 5, "loop": False, "durations_ms": [1200, 300, 300, 300, 300]},
}


def ramp(element: str) -> list[str]:
    """The element's approved icon ramp from dark to light (tools/ability_icons/ramps.json): its outline, the
    five symbol tones and its glint."""
    e = RAMPS["elements"][element]
    return [e["outline"], *e["symbol"], e["glint"]]


# the flame's mark burns (user 2026-10-17: real fire like the flame elemental's trail): low flames flicker on the
# scorch for a second and burn down, embers and smoke, then the ash fades as the other marks do
FLAME_MARK = {"module": "marks", "poses": 17, "loop": False,
              "durations_ms": [BEAT_MS] * 13 + [600, 300, 300, 300]}


def _impact(element: str) -> dict:
    clips = dict(IMPACT_CLIPS)
    if element == "flame":
        clips["mark"] = FLAME_MARK
    return {"element": element, "kind": "impact", "profile": "duskroot_pixel_creature_96", "frame": IMPACT_FRAME,
            "anchor": IMPACT_ANCHOR, "variants": VARIANTS, "size_px": CORE_PX, "ground": True, "clips": clips}


def fire_heats(element: str) -> list[list[int]]:
    """A fire's heat colours from a flame's rim inward (the flame ramp's glowing tones, look.py GLOW): the game's
    fire shader pair (dr_creature_fire_glow, dr_creature_fire_fringe, as the flame elemental) keeps them unlit,
    lets them flicker and draws the rim heats see-through. Only the flame burns."""
    if element != "flame":
        return []
    return [[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in ramp(element)[1:]]


# Erdstoß's earth spikes, version 2 (feel pass 2, user 2026-10-18): a cluster the game sets several times over the
# spell's area, in the impact's frame, three forms in turn, each on its ground mark (`cracks`: it forms with the
# crack and the rise, holds 1.6 s while the spikes stand, then closes up in three steps)
SPIKE_CLIPS = {
    "spike_a": {"module": "thrust", "poses": 10, "loop": False, "form": 0},
    "spike_b": {"module": "thrust", "poses": 10, "loop": False, "form": 1},
    "spike_c": {"module": "thrust", "poses": 10, "loop": False, "form": 2},
    "cracks": {"module": "thrust", "poses": 6, "loop": False, "durations_ms": [BEAT_MS, BEAT_MS, 1600, 300, 300, 300]},
}
# its frame: 256 wide, 224 tall, the ground centre at (128, 168), room for the dust rolling out 0.6 m round the
# cluster and the stones it throws
SPIKES_FRAME = (256, 224)
SPIKES_ANCHOR = (128, 168)
# the user's pick (2026-10-18): the stone with veins of earth light that flare as the spikes rise
SPIKES = {"element": "earth", "kind": "spikes", "profile": "duskroot_pixel_creature_96", "frame": SPIKES_FRAME,
          "anchor": SPIKES_ANCHOR, "variants": VARIANTS, "size_px": CORE_PX, "ground": True, "glow": True,
          "clips": SPIKE_CLIPS}

# Glutatem's fire breath (feel pass 2, user 2026-10-18): the flame at the hand and the fire balls the game moves
# out along the cone, in one frame round the hand: 360 wide, 288 tall, the hand at (180, 192), so a ball has room
# to grow and its smoke to rise, the tongue to reach 1.25 m to each side and 0.6 m down on screen (seen at 25
# degrees); the sheets crop each cell to what it shows
BREATH_FRAME = (360, 288)
BREATH_ANCHOR = (180, 192)
BREATH_CLIPS = {
    "tongue": {"module": "breath", "poses": 6, "loop": True},
    "ball_a": {"module": "breath", "poses": 10, "loop": False, "form": 0},
    "ball_b": {"module": "breath", "poses": 10, "loop": False, "form": 1},
    "ball_c": {"module": "breath", "poses": 10, "loop": False, "form": 2},
}
BREATH = {"element": "flame", "kind": "breath", "profile": "duskroot_pixel_creature_96", "frame": BREATH_FRAME,
          "anchor": BREATH_ANCHOR, "variants": VARIANTS, "size_px": CORE_PX, "clips": BREATH_CLIPS}

# the smoke where the Rissentladung's line strikes (feel pass 2, user 2026-10-18), in the rift's ramp: 288 wide, 304
# tall, the ground point at (144, 240), room for the cloud to roll out 0.75 m and rise 1.7 m; its last three poses
# linger
RIFT_SMOKE = {"element": "rift", "kind": "smoke", "profile": "duskroot_pixel_creature_96", "frame": (288, 304),
              "anchor": (144, 240), "variants": VARIANTS, "size_px": CORE_PX, "ground": True,
              "clips": {"burst": {"module": "smoke", "poses": 11, "loop": False,
                                  "durations_ms": [BEAT_MS] * 8 + [200, 200, 200]}}}
# the dust bursts round Bruchwelle's rim (feel pass 2), in the earth ramp: 224 wide, 208 tall, the ground point at
# (112, 160), room for the plume to rise 1.1 m and its dust to roll out 0.5 m
BREAK_DUST = {"element": "earth", "kind": "dust", "profile": "duskroot_pixel_creature_96", "frame": (224, 208),
              "anchor": (112, 160), "variants": VARIANTS, "size_px": CORE_PX, "ground": True,
              "clips": {"burst_a": {"module": "smoke", "poses": 8, "loop": False, "form": 0},
                        "burst_b": {"module": "smoke", "poses": 8, "loop": False, "form": 1}}}

# the bolt with a comet tail (feel pass 2, user 2026-10-18: the short tail with loose sparks the game scatters,
# picked over a long tail breaking up alone): a frame of 256 x 192 round the core's middle at (128, 96), room for
# the tail flying sideways; the aura and the launch are package 3's, only drawn in the larger frame
COMET_FRAME = (256, 192)
COMET_ANCHOR = (128, 96)


def _comet(element: str) -> dict:
    clips = {"fly": {"module": "comets", "poses": 6, "loop": True},
             "aura": {"module": "auras", "poses": 6, "loop": True},
             "spark_a": {"module": "comets", "poses": 5, "loop": False, "form": 0},
             "spark_b": {"module": "comets", "poses": 5, "loop": False, "form": 1},
             "launch": {"module": "launches", "poses": 5, "loop": False}}
    return {"element": element, "kind": "bolt", "profile": "duskroot_pixel_creature_96", "frame": COMET_FRAME,
            "anchor": COMET_ANCHOR, "variants": VARIANTS, "size_px": CORE_PX, "clips": clips}


EFFECTS = {**{f"bolt_{e}": _comet(e) for e in ELEMENTS}, **{f"impact_{e}": _impact(e) for e in ELEMENTS},
           "erdstoss_spikes": SPIKES, "glutatem": BREATH, "rift_smoke": RIFT_SMOKE,
           "break_dust": BREAK_DUST}


def module(effect: str, clip: str):
    return importlib.import_module(EFFECTS[effect]["clips"][clip]["module"])


def poses(effect: str, clip: str, variant: str) -> list[dict]:
    """The pose parameters of a clip: its index, the share of the clip at the pose's start (0 up to below 1: a
    loop closes on its first pose, a clip played once shows its last remains before it is gone) and the
    variant."""
    n = EFFECTS[effect]["clips"][clip]["poses"]
    return [{"index": i, "phase": i / n, "count": n, "clip": clip, "variant": variant} for i in range(n)]


def durations(effect: str, clip: str) -> list[int]:
    spec = EFFECTS[effect]["clips"][clip]
    return list(spec.get("durations_ms", [BEAT_MS] * spec["poses"]))
