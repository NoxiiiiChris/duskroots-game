"""The elementals' shared blockout and rig (pure Python).

Every element's figure is built on these parts (user 2026-10-09: every body part moves on its own, so
a figure can put itself together from rubble on the ground, fall apart again and strike freely), so
all of them move on one rig and play the same clips. Read by the source models inside Blender
(`kit.py`: where each part's guide bone stands), by the poses (`poses.py`) and by `rig.py`, which
writes the rig into a figure's character.json.

Source metres, facing -Y, .L = +X. The rest spots give the body with its tail's lowest point on
z = 0; the built figure floats `HOVER` above that, over the foot of its whirl.

Guide bones: a part's bone starts in its middle and points back (+Y), so its axes are the model's
(a pose moves and turns a part in the model's x, y, z). A finger's bone runs along its claw (a
positive x turn curls it forward), a whirl tier's bone stands on the axis (a y turn spins it).
"""
from __future__ import annotations

HOVER = 0.155               # how high the body floats over the ground (m)
BONE = 0.1                  # a part's guide bone is this long
FOLD = 3                    # the whirl's sectors: it shows the same picture after a third of a turn


def _sides(table: dict) -> dict:
    """The table with every `.L` entry mirrored to `.R` (its spot and its parent)."""
    out = {}
    for name, (spot, radii, parent) in table.items():
        out[name] = (spot, radii, parent)
        if name.endswith(".L"):
            other = parent[:-2] + ".R" if parent and parent.endswith(".L") else parent
            out[name[:-2] + ".R"] = ((-spot[0], spot[1], spot[2]), radii, other)
    return out


# The left palm's middle: out beside the body, so it stands clear of it and of the whirl from every side.
HAND = (0.68, -0.04, 0.60)
# Fingers as a fan: where each claw's root sits from the palm's middle (across, + = outward; forward;
# height) and how long it is; the middle one hangs lowest. The thumb sits on the palm's inner side.
FINGERS = {"finger_a": ((-0.095, -0.07, -0.085), 0.17), "finger_b": ((0.0, -0.085, -0.105), 0.21),
           "finger_c": ((0.095, -0.07, -0.085), 0.17), "thumb": ((-0.17, -0.03, 0.0), 0.13)}
CHIPS = [  # x, y, z, radius: a loose arc above the left shoulder, a few beside the right hand
    (0.57, 0.05, 1.40, 0.055), (0.71, -0.02, 1.27, 0.038), (0.48, 0.12, 1.50, 0.03), (0.76, 0.07, 1.45, 0.026),
    (0.69, 0.02, 1.12, 0.03), (-0.76, 0.0, 0.84, 0.04), (-0.86, -0.05, 0.70, 0.026), (-0.71, 0.06, 0.99, 0.022),
]

# Parts: name -> (its middle at rest, its radii, the part it hangs on; None = the figure's centre of
# gravity). What hangs on `body` turns and leans with the torso; hands and chips float free of it. A
# part that hangs on another stays set on it (the jaw and brows on the head, a growth on its stone).
PARTS = _sides({
    "body": ((0.0, 0.03, 0.88), (0.36, 0.26, 0.30), None),          # the torso's pivot (no stone of its own)
    "inner": ((0.0, 0.0, 0.90), (0.30, 0.20, 0.25), "body"),         # the dark mass the stones sit on
    "core": ((0.0, -0.272, 0.762), (0.052, 0.04, 0.09), "body"),
    "back": ((0.0, 0.2, 0.92), (0.30, 0.15, 0.24), "body"),
    "loin.L": ((0.16, 0.2, 0.75), (0.16, 0.10, 0.13), "body"),
    "chest.L": ((0.18, -0.13, 0.85), (0.215, 0.15, 0.19), "body"),
    "flank.L": ((0.30, 0.04, 0.84), (0.12, 0.19, 0.19), "body"),
    "hump": ((0.0, 0.16, 1.13), (0.25, 0.18, 0.11), "body"),
    "shoulder.L": ((0.43, 0.02, 1.06), (0.24, 0.22, 0.19), "body"),
    "collar.L": ((0.25, 0.08, 1.12), (0.14, 0.15, 0.10), "body"),
    "growth.L": ((0.47, 0.06, 1.17), (0.14, 0.12, 0.2), "shoulder.L"),     # what grows out of a shoulder
    "growth_back": ((0.0, 0.29, 1.0), (0.24, 0.1, 0.14), "back"),
    "head": ((0.0, -0.15, 1.0), (0.215, 0.18, 0.13), "body"),
    "jaw": ((0.0, -0.2, 0.888), (0.16, 0.085, 0.04), "head"),
    "brow.L": ((0.082, -0.268, 1.086), (0.078, 0.036, 0.026), "head"),
    "belly": ((0.0, -0.02, 0.62), (0.30, 0.22, 0.15), "body"),
    "tail_1": ((0.015, 0.0, 0.43), (0.215, 0.18, 0.135), "body"),
    "tail_2": ((-0.01, 0.01, 0.255), (0.145, 0.125, 0.115), "body"),
    "hand.L": (HAND, (0.165, 0.135, 0.115), None),
    **{f"chip_{index + 1}": ((x, y, z), (radius, radius, radius), None) for index, (x, y, z, radius) in enumerate(CHIPS)},
})

# The whirl: its foot on the ground under the body and one bone per tier (from the ground up). A tier
# turns round its own axis, and the axes stand a little off the middle (the funnel's slight S), so a
# clip turns each tier at its own pace and lets the funnel sway.
WHIRL_TIERS = (0.0, 0.10, 0.23, 0.38, 0.54, 0.72)      # where each tier's bone starts and the last one ends
WHIRL_SWAY = ((0.0, 0.0), (0.012, 0.008), (0.026, 0.0), (0.012, -0.012), (-0.014, -0.004))    # each tier's axis (x, y)


# The free hands are render layers and, in the game, actors of their own: layer -> the hand's side.
HAND_LAYERS = {"hand_l": ".L", "hand_r": ".R"}


def rest(part: str) -> tuple[float, float, float]:
    """Where a part's middle floats in the built figure."""
    x, y, z = PARTS[part][0]
    return (x, y, z + HOVER)


def finger_root(name: str, side: str) -> tuple[float, float, float]:
    """Where a finger's claw starts on the hand of `side` (".L" / ".R"), in the built figure."""
    sign = 1.0 if side == ".L" else -1.0
    (across, forward, height), _ = FINGERS[name]
    return (sign * (HAND[0] + across), HAND[1] + forward, HAND[2] + height + HOVER)


def guide_bones() -> dict[str, tuple[tuple, tuple, str | None]]:
    """Every guide bone of the built figure: name -> (head, tail, parent), parents first."""
    bones: dict = {}
    for name, (_, _, parent) in PARTS.items():
        x, y, z = rest(name)
        bones[name] = ((x, y, z), (x, y + BONE, z), parent)
    for side in (".L", ".R"):
        for name, (_, length) in FINGERS.items():
            x, y, z = finger_root(name, side)
            bones[name + side] = ((x, y, z), (x, y, z - length), "hand" + side)
    bones["whirl"] = ((0.0, 0.0, 0.0), (0.0, BONE, 0.0), None)
    for index, ((x, y), low, high) in enumerate(zip(WHIRL_SWAY, WHIRL_TIERS, WHIRL_TIERS[1:])):
        bones[f"whirl_{index + 1}"] = ((x, y, low), (x, y, high), "whirl")
    return bones


def rig_name(bone: str) -> str:
    """A guide bone's name in the rig."""
    return bone.upper()


def rig_setup() -> dict:
    """The rig every elemental moves on, as character.json "rig_setup": COG (the hover) on the ground
    under the body, one bone per guide bone under it, the whirl on the ground beside it; every part
    follows its own bone alone."""
    bones = [["COG", {"ground": "body.head"}, "body.head", "ROOT", False]]
    for name, (_, _, parent) in guide_bones().items():
        on_ground = name.startswith("whirl")
        above = rig_name(parent) if parent else ("ROOT" if on_ground else "COG")
        bones.append([rig_name(name), f"{name}.head", f"{name}.tail", above, True])
    return {
        "note": "Generated by tools/blender_pixel/elementals/rig.py from elementals/layout.py (never edited here): "
                "one rig for every element. COG lifts the figure (loc y), BODY turns and leans the torso with every "
                "stone on it; each stone, the head with jaw and brows, the hands with their fingers, the growths "
                "and the chips have a bone of their own in the model's axes, so a clip moves each alone (it puts "
                "itself together from rubble, falls apart, strikes). WHIRL stands on the ground (its scale grows "
                "and folds the funnel), WHIRL_1-5 spin about their y axis and sway. No leg IK: it floats.",
        "bones": bones,
        "legs": [],
        "weight_map": {name: rig_name(name) for name in guide_bones()},
        "weight_default": "BODY",
    }
