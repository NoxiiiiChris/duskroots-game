"""The spell effect libraries of spells v1 and their clips (pure), Documentation/plan/spells.md §5.

One entry per runtime export (game/assets/runtime/spells/<library>/v1/): the element whose ramp it wears, the
creature profile it is rendered with (camera, light and the creature exports' density, ElementBolt PIXEL_SIZE
0.0079), its frame and anchor, and its clips: the module that models each pose, the poses and whether it loops,
every pose on the world's 100 ms beat. A bolt library holds the core in flight (`fly`, the clip ElementBolt
plays), the aura drawn behind it (`aura`), the three puffs its trail leaves in turn (`trail_a`, `trail_b`,
`trail_c`) and the burst at the hand (`launch`). The user's picks of 2026-10-17: the cores render "chunky" at
40 px, trails are puffs plus the game's particles, every element gets a launch burst, an impact with its own
spark crown, a ground mark and an aura; an impact library holds the eruption (`hit`) and the ground mark
(`mark`), Erdstoß's library its spike clusters.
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
# a bolt's frame (creature px): 96 wide and 128 tall round the anchor (48, 64) that MobProjectile.ANCHOR fixes, so
# the core sits in the frame's middle with 48 px to each side and 64 above and below (the game reads the frame's
# height from library.json)
BOLT_FRAME = (96, 128)
BOLT_ANCHOR = (48, 64)
BOLT_CLIPS = {
    "fly": {"module": "cores", "poses": 6, "loop": True},
    "aura": {"module": "auras", "poses": 6, "loop": True},
    "trail_a": {"module": "trails", "poses": 5, "loop": False, "form": 0},
    "trail_b": {"module": "trails", "poses": 5, "loop": False, "form": 1},
    "trail_c": {"module": "trails", "poses": 5, "loop": False, "form": 2},
    "launch": {"module": "launches", "poses": 5, "loop": False},
}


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


def _bolt(element: str) -> dict:
    return {"element": element, "kind": "bolt", "profile": "duskroot_pixel_creature_96", "frame": BOLT_FRAME,
            "anchor": BOLT_ANCHOR, "variants": VARIANTS, "size_px": CORE_PX, "clips": BOLT_CLIPS}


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


# Erdstoß's earth spikes: a cluster the game sets several times over the spell's area, in the impact's frame
SPIKE_CLIPS = {
    "spike_a": {"module": "spikes", "poses": 10, "loop": False, "form": 0},
    "spike_b": {"module": "spikes", "poses": 10, "loop": False, "form": 1},
}
SPIKES = {"element": "earth", "kind": "spikes", "profile": "duskroot_pixel_creature_96", "frame": IMPACT_FRAME,
          "anchor": IMPACT_ANCHOR, "variants": VARIANTS, "size_px": CORE_PX, "ground": True, "clips": SPIKE_CLIPS}

EFFECTS = {**{f"bolt_{e}": _bolt(e) for e in ELEMENTS}, **{f"impact_{e}": _impact(e) for e in ELEMENTS},
           "erdstoss_spikes": SPIKES}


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
