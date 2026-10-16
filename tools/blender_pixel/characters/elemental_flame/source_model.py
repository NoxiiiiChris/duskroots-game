"""Flame elemental (Flammenwaechter / Flame Warden): a floating figure made of real flames throughout
(user 2026-10-10: nothing on it is solid): a slim torso of rising tongues of fire, narrow at the waist
and widest at the shoulders, a head of flame with two slanted white-hot eyes and no mouth, two fists of
fire with claws of flame, embers that float free and a pale core in its chest. Its lower body stands in
a funnel of fire. Self-modelled in source metres (character.json source_model "real_scale" sets the
real size), facing -Y, .L = +X, on the blockout and the bones every elemental shares
(tools/blender_pixel/elementals/layout.py); the tables give the body at the layout's rest spots, the
build lifts it to its hover height over the whirl's foot. Shared tools: elementals/kit.py and
whirl.py; its own parts and looks: elementals/flame.py.

    Blender --background --factory-startup --python tools/blender_pixel/characters/elemental_flame/source_model.py
"""
import json
import sys
from pathlib import Path

from mathutils import Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE.parents[1]))
from elementals import flame, kit as ek, layout, whirl as wh  # noqa: E402

cs, mk = ek.cs, ek.mk
CHAR = json.loads((HERE / "character.json").read_text())
FIRE, BLAZE, SPARK = (CHAR["ramps"][name] for name in ("fire", "blaze", "spark"))
FIRE_KEY = tuple(CHAR["cplus"]["fire"]["key"])    # the marker tone the post layers as fire

# Torso flames: part, size (a share of the layout's radii), its point's rise (times its own height
# above its top), its lean (x, y; m). Each is a bundle of tongues at its part's rest spot; a `.L` part
# gets a partner on the other side. The torso is a slim V: narrow at the waist, the shoulders its widest.
FLARES = [
    ("back", 0.8, 1.2, (0.0, 0.1)),
    ("loin.L", 0.75, 1.0, (0.06, 0.1)),
    ("chest.L", 0.82, 0.3, (0.08, -0.02)),
    ("flank.L", 0.7, 1.1, (0.1, 0.03)),
    ("hump", 0.7, 2.2, (0.03, 0.06)),
    ("shoulder.L", 0.66, 1.7, (0.2, 0.0)),
    ("collar.L", 0.75, 1.6, (0.06, 0.05)),
    ("belly", 0.72, 0.6, (0.0, -0.05)),
    ("tail_1", 0.75, 0.6, (0.04, 0.0)),
    ("tail_2", 0.8, 0.5, (-0.03, 0.0)),
]
# The mass of fire the bundles stand in: centre, radii.
INNER = [((0.0, 0.0, 0.90), (0.22, 0.16, 0.24)), ((0.0, 0.04, 1.04), (0.26, 0.14, 0.1)), ((0.0, 0.0, 0.62), (0.14, 0.12, 0.14))]

# Head: a bundle of flames behind a smooth face of fire; its eyes are white-hot slits, it has no mouth.
HEAD_CENTRE, HEAD_RADII, _ = layout.PARTS["head"]
HEAD_BACK, HEAD_RISE, HEAD_SIZE = 0.1, 2.0, 0.85  # the bundle stands this far behind the head's middle; its point's rise; its size
FACE, FACE_Z = (0.2, 0.07, 0.14), 1.0             # the face's radii and its middle's height
FACE_Y = HEAD_CENTRE[1] - 0.128                   # the face's front
EYE = [(0.03, 0.995), (0.15, 1.035), (0.168, 1.115), (0.035, 1.05)]       # left eye, x and z corners
JAW_SIZE = 0.8
CORE = layout.PARTS["core"][0]
CORE_RADII = (0.06, 0.04, 0.07)
# Flames on the shoulders and the back: part, foot, tip, radius, bend.
FLAMES = [
    ("growth.L", (0.45, 0.07, 1.12), (0.52, 0.12, 1.47), 0.085, (0.05, 0.0)),
    ("growth.L", (0.57, 0.02, 1.1), (0.72, 0.0, 1.34), 0.07, (-0.03, 0.02)),
    ("growth.L", (0.37, 0.15, 1.12), (0.33, 0.24, 1.36), 0.065, (0.03, 0.03)),
    ("growth.L", (0.50, -0.07, 1.13), (0.55, -0.14, 1.3), 0.05, (-0.02, -0.02)),
    ("growth.R", (-0.45, 0.09, 1.12), (-0.5, 0.15, 1.38), 0.078, (-0.04, 0.0)),
    ("growth.R", (-0.55, 0.0, 1.1), (-0.67, -0.03, 1.28), 0.055, (0.03, 0.02)),
    ("growth.R", (-0.38, 0.16, 1.12), (-0.35, 0.24, 1.29), 0.05, (-0.02, 0.02)),
    ("growth_back", (0.2, 0.28, 1.0), (0.3, 0.42, 1.27), 0.065, (0.03, -0.02)),
    ("growth_back", (-0.18, 0.28, 0.97), (-0.28, 0.4, 1.2), 0.055, (-0.03, 0.02)),
]
# Hands: a fist of fire whose flames rise from its back, knuckles, three claws and a thumb of flame.
PALM_SIZE, PALM_RISE, PALM_LEAN = 0.8, 1.1, (0.04, 0.03)
KNUCKLE_RADII, KNUCKLE_LIFT = (0.066, 0.066, 0.058), (0.0, -0.012, 0.04)
CLAW_RADII = [0.062, 0.05, 0.01]
CLAW_CURL = -0.06
CLAW_SPLAY = 0.055
THUMB_RADII, THUMB_LIFT, THUMB_CLAW, THUMB_LEAN = (0.058, 0.056, 0.05), 0.02, [0.05, 0.04, 0.01], (0.06, -0.03)
# Embers: the layout's chips as glowing splinters and red sparks.
EMBER_SIZE = 1.3
RED_EMBERS = (1, 4, 5, 7)
# Whirl: the funnel of fire and one sector's parts (elementals/flame.py `whirl`).
FUNNEL = wh.Funnel(height=0.72, foot=0.055, mouth=0.38, flare=1.1)
WHIRL = {
    "bands": [   # tier, start, sweep, low, high, width, ramp, tone, out
        (5, 0, 170, 0.57, 0.67, 0.13, "fire", 6, 0.012),
        (5, 120, 62, 0.70, 0.75, 0.085, "blaze", 5, 0.05),
        (4, 70, 160, 0.42, 0.51, 0.11, "blaze", 4, 0.0),
        (3, 15, 165, 0.275, 0.365, 0.095, "fire", 6, 0.006),
        (3, 108, 60, 0.40, 0.44, 0.075, "fire", 6, 0.05),
        (2, 80, 165, 0.145, 0.225, 0.08, "blaze", 4, 0.0),
        (1, 30, 160, 0.04, 0.10, 0.065, "fire", 6, 0.006),
    ],
    "cinders": [(5, 150, 0.71, 0.085, 0.05, 4), (3, 112, 0.33, 0.07, 0.03, 4)],      # tier, angle, height, out, radius, tone
    "embers": [  # tier, angle, height, out, radius
        (5, 88, 0.66, 0.1, 0.026), (5, 20, 0.72, 0.12, 0.018), (4, 135, 0.47, 0.085, 0.024), (4, 20, 0.52, 0.075, 0.03),
        (3, 60, 0.36, 0.09, 0.018), (2, 55, 0.27, 0.075, 0.02), (2, 5, 0.19, 0.07, 0.02), (1, 100, 0.1, 0.08, 0.016),
    ],
    "puffs": [(0, 0.16, 0.085, "fire", 6), (50, 0.23, 0.06, "fire", 6), (88, 0.15, 0.065, "blaze", 4)],     # angle, reach, radius, ramp, tone
}


def sided(part: str, centre, lean: tuple) -> list:
    """A part's own flames and, for a `.L` part, its partner's: (bone, centre, lean)."""
    out = [(part, centre, lean)]
    if part.endswith(".L"):
        out.append((part[:-2] + ".R", (-centre[0], centre[1], centre[2]), (-lean[0], lean[1])))
    return out


def head(src: cs.Source, rnd) -> None:
    centre = (HEAD_CENTRE[0], HEAD_CENTRE[1] + HEAD_BACK, HEAD_CENTRE[2])
    for piece in flame.blaze(centre, tuple(r * HEAD_SIZE for r in HEAD_RADII), rnd, HEAD_RISE, (0.0, 0.03)):
        src.add(piece, "fire", "head")
    centre, radii, _ = layout.PARTS["jaw"]
    src.add(mk.blob(centre, 1.0, rnd, 0.1, tuple(r * JAW_SIZE for r in radii), 2), "fire", "jaw")
    face = (0.0, FACE_Y + FACE[1], FACE_Z)
    src.add(cs.ellipsoid(face, FACE, 3), "fire", "head")
    for bone, eye in (("brow.L", EYE), ("brow.R", [(-x, z) for x, z in reversed(EYE)])):
        src.add(flame.inlay(face, FACE, eye), "white", bone)     # on the brows' bones: a clip slants and shuts them


def hand(src: cs.Source, rnd, side: str) -> None:
    s = 1.0 if side == ".L" else -1.0
    centre, radii, _ = layout.PARTS["hand" + side]
    palm = Vector(centre)
    for piece in flame.blaze(centre, tuple(r * PALM_SIZE for r in radii), rnd, PALM_RISE, (s * PALM_LEAN[0], PALM_LEAN[1])):
        src.add(piece, "fire", "hand" + side)
    claws = {name: spec for name, spec in layout.FINGERS.items() if name != "thumb"}
    widest = max(offset[0] for offset, _ in claws.values())
    for name, (offset, length) in claws.items():
        root = palm + Vector((s * offset[0], offset[1], offset[2]))
        src.add(mk.blob(tuple(root + Vector(KNUCKLE_LIFT)), 1.0, rnd, 0.1, KNUCKLE_RADII, 1), "fire", name + side)
        src.add(ek.claw(root, length, CLAW_RADII, rnd, (s * CLAW_SPLAY * offset[0] / widest, 0.0), CLAW_CURL), "fire", name + side)
    offset, length = layout.FINGERS["thumb"]
    root = palm + Vector((s * offset[0], offset[1], offset[2]))
    src.add(mk.blob(tuple(root + Vector((0.0, 0.0, THUMB_LIFT))), 1.0, rnd, 0.1, THUMB_RADII, 1), "fire", "thumb" + side)
    src.add(ek.claw(root, length, THUMB_CLAW, rnd, (-s * THUMB_LEAN[0], THUMB_LEAN[1]), CLAW_CURL), "fire", "thumb" + side)


def build() -> dict:
    src = cs.Source()
    rnd = mk.rng("elemental_flame")
    ek.bones(src)

    for part, size, rise, lean in FLARES:
        centre, radii, _ = layout.PARTS[part]
        for bone, at, way in sided(part, centre, lean):
            for piece in flame.blaze(at, tuple(r * size for r in radii), rnd, rise, way):
                src.add(piece, "fire", bone)
    for centre, radii in INNER:
        src.add(cs.ellipsoid(centre, radii, 3), "fire", "inner")

    head(src, rnd)
    src.add(cs.facet(cs.ellipsoid(CORE, CORE_RADII, 1)), "white", "core")
    for part, foot, tip, radius, bend in FLAMES:
        src.add(flame.tongue(foot, tip, radius, rnd, bend), "fire", part)
    for side in (".L", ".R"):
        hand(src, rnd, side)
    for index, (x, y, z, radius) in enumerate(layout.CHIPS):
        for piece in flame.ember((x, y, z), radius * EMBER_SIZE, rnd):
            src.add(piece, "ember_red" if index in RED_EMBERS else "glow", f"chip_{index + 1}")
    ek.raised(src)
    flame.whirl(src, rnd, CHAR, FUNNEL, **WHIRL)

    return src.export(LOOKS, REPO / CHAR["source_model"]["file"], CHAR["source_model"]["texture_size"])


LOOKS = {
    "fire": ek.flat(FIRE_KEY),
    "white": ek.flat(SPARK[-1]),
    "ember_red": ek.flat(BLAZE[-1]),
    "glow": ek.flat(CHAR["bands"]["glow"]),
    **flame.whirl_looks(CHAR),
}


if __name__ == "__main__":
    print("SOURCE_MODEL", json.dumps(build()))
