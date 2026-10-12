"""Earth elemental: a floating boulder torso with a grim stone face, an amber core and amber crystals
on its shoulders, kin of Gaiathyr's rock (layered strata, glowing veins). After the user's reference
image (2026-10-09): the torso tapers to a point, no legs, no arms; two clawed hands and rock chips
float free. Its lower body stands in a whirl of rock dust. Self-modelled in source metres
(character.json source_model "real_scale" sets the real size), facing -Y, .L = +X, on the blockout and
the bones every elemental shares (tools/blender_pixel/elementals/layout.py: every stone, the head
with jaw and brows, the hands with their fingers, the crystal clusters and the chips each on a bone
of its own); the tables give the body at the layout's rest spots, the build lifts it to its hover
height over the whirl's foot. Shared tools and looks: elementals/kit.py, whirl.py and earth.py.

    Blender --background --factory-startup --python tools/blender_pixel/characters/elemental_earth/source_model.py
"""
import json
import sys
from pathlib import Path

from mathutils import Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE.parents[1]))
from elementals import earth, kit as ek, layout, whirl as wh  # noqa: E402

cs, mk = ek.cs, ek.mk
CHAR = json.loads((HERE / "character.json").read_text())
ROCK = CHAR["ramps"]["rock"]

# Torso stones: part, look, turn (degrees), cuts. Each is a broken stone at its part's rest spot and
# of its size; a `.L` part gets a partner on the other side (cut on its own, never a mirror image).
STONES = [
    ("back", "rock_b", (8, 0, 0), 7),
    ("loin.L", "rock_b", (0, 0, 14), 5),
    ("chest.L", "rock_a", (0, 0, -8), 6),
    ("flank.L", "rock_b", (0, 0, 0), 6),
    ("hump", "rock_b", (0, 0, 0), 6),
    ("shoulder.L", "rock_c", (0, -14, 0), 7),
    ("collar.L", "rock_b", (0, -24, 0), 5),       # from the shoulder to the hump
    ("belly", "rock_b", (0, 6, 0), 7),
    ("tail_1", "rock_a", (4, -8, 20), 6),
    ("tail_2", "rock_b", (-5, 9, -30), 6),          # the tail's last stone: the funnel under it is the point
]
# The dark mass the stones sit on: centre, radii.
INNER = [((0.0, 0.0, 0.90), (0.30, 0.20, 0.25)), ((0.0, 0.04, 1.06), (0.32, 0.17, 0.11)), ((0.0, 0.0, 0.66), (0.20, 0.15, 0.12))]

# Face: a stone with a flat front; brows, eyes, mouth and tusks stand on that front.
FACE_CENTRE, FACE_RADII, _ = layout.PARTS["head"]
FACE_FRONT = 0.6
FACE_Y = FACE_CENTRE[1] - FACE_RADII[1] * FACE_FRONT
HEAD_TOP = ((0.0, -0.07, 1.135), (0.225, 0.17, 0.075), (-6, 0, 0), 5)
BROW_TURN = (0, -17, 0)                                                       # the left brow: its outer end stands higher
SOCKET = [(0.028, 0.994), (0.158, 1.03), (0.165, 1.086), (0.032, 1.046)]      # left eye, x and z corners
EYE = [(0.048, 1.008), (0.145, 1.036), (0.149, 1.072), (0.052, 1.04)]
MOUTH_X = [-0.135, -0.09, -0.045, 0.0, 0.045, 0.09, 0.135]
MOUTH_Z, MOUTH_JAG, MOUTH_WIDTH = 0.945, 0.011, 0.022
TUSKS = [(0.088, 0.925, 0.972, 0.021), (-0.088, 0.925, 0.968, 0.019)]         # x, foot z, tip z, radius
# Core: an amber gem low in the chest between the two chest stones.
CORE = layout.PARTS["core"][0]
CORE_RADIUS, CORE_UP, CORE_DOWN, CORE_DEPTH = 0.052, 0.08, 0.1, 0.04
# The gem's girdle (x, z round the core, from its top over the viewer's right) and the facets that glint.
CORE_OUTLINE = [(0.0, CORE_UP), (CORE_RADIUS, CORE_UP * 0.25), (CORE_RADIUS, -CORE_DOWN * 0.25), (0.0, -CORE_DOWN),
                (-CORE_RADIUS, -CORE_DOWN * 0.25), (-CORE_RADIUS, CORE_UP * 0.25)]
CORE_GLINT = (5,)
VEIN_REACH = (0.24, 0.2, 0.2)
# Crystals: part, foot, tip, radius. A cluster on the left shoulder, a smaller one on the right, two on the back.
CRYSTALS = [
    ("growth.L", (0.45, 0.07, 1.16), (0.53, 0.12, 1.5), 0.07),
    ("growth.L", (0.56, 0.02, 1.13), (0.71, 0.0, 1.32), 0.06),
    ("growth.L", (0.37, 0.15, 1.15), (0.33, 0.25, 1.35), 0.055),
    ("growth.L", (0.50, -0.06, 1.17), (0.54, -0.14, 1.29), 0.04),
    ("growth.R", (-0.45, 0.09, 1.16), (-0.52, 0.15, 1.37), 0.066),
    ("growth.R", (-0.54, 0.0, 1.13), (-0.66, -0.03, 1.27), 0.045),
    ("growth.R", (-0.38, 0.16, 1.15), (-0.35, 0.24, 1.28), 0.038),
    ("growth_back", (0.2, 0.28, 1.02), (0.33, 0.42, 1.24), 0.055),
    ("growth_back", (-0.18, 0.28, 0.98), (-0.3, 0.4, 1.16), 0.045),
]
# Hands: a broad palm stone with a level broken top (where an arm would be), three thick claws under
# a ridge of knuckle stones and a thumb on the inner side; all sizes in metres.
PALM_TOP = 0.72
KNUCKLE_RADII, KNUCKLE_LIFT = (0.066, 0.066, 0.058), (0.0, -0.012, 0.04)
CLAW_RADII = [0.062, 0.052, 0.012]
CLAW_CURL = -0.05                                 # how far a claw's middle curls forward
CLAW_SPLAY = 0.055                                # the outer claws' tips lean this far outward
THUMB_RADII, THUMB_LIFT, THUMB_CLAW, THUMB_LEAN = (0.058, 0.056, 0.05), 0.02, [0.05, 0.04, 0.01], (0.06, -0.03)
CLAW_TIP = 0.36                                   # below this height a claw is two tones lighter
CHIP_SIZE, CHIP_SQUASH = 1.9, (1.0, 0.8, 0.85)    # the layout's chip radii are scaled by this
# Whirl: the funnel from the ground to the belly and one sector's parts (elementals/earth.py `whirl`).
FUNNEL = wh.Funnel(height=0.72, foot=0.055, mouth=0.38, flare=1.1)
WHIRL = {
    "bands": [   # tier, start, sweep, low, high, width, tone, out
        (5, 0, 170, 0.57, 0.67, 0.13, 6, 0.012),
        (5, 120, 62, 0.70, 0.75, 0.085, 6, 0.05),         # a wisp flung off the mouth (wide enough to read as dust, not as a line)
        (4, 70, 160, 0.42, 0.51, 0.11, 5, 0.0),
        (3, 15, 165, 0.275, 0.365, 0.095, 6, 0.006),
        (3, 108, 60, 0.40, 0.44, 0.075, 6, 0.05),
        (2, 80, 165, 0.145, 0.225, 0.08, 5, 0.0),
        (1, 30, 160, 0.04, 0.10, 0.065, 6, 0.006),
    ],
    "stones": [  # tier, angle, height, out, radius, tone
        (5, 150, 0.71, 0.085, 0.07, 6), (5, 40, 0.62, 0.075, 0.04, 7), (4, 20, 0.52, 0.075, 0.055, 7),
        (3, 112, 0.33, 0.07, 0.042, 6), (2, 5, 0.19, 0.07, 0.03, 7),
    ],
    "sparks": [  # tier, angle, height, out, radius, glows
        (5, 88, 0.66, 0.1, 0.03, False), (4, 135, 0.47, 0.085, 0.026, True), (2, 55, 0.27, 0.075, 0.022, False),
    ],
    "puffs": [(0, 0.16, 0.085), (50, 0.23, 0.06), (88, 0.15, 0.065)],     # angle, reach, radius
}


def face(src: cs.Source, rnd) -> None:
    src.add(ek.hewn(FACE_CENTRE, FACE_RADII, rnd, 4, keep=(0.82, 0.95), flat=[((0, -1, 0), FACE_FRONT)]), "rock_face", "head")
    centre, radii, turn, cuts = HEAD_TOP
    src.add(ek.hewn(centre, radii, rnd, cuts, turn=turn), "rock_a", "head")
    centre, radii, _ = layout.PARTS["jaw"]
    src.add(ek.hewn(centre, radii, rnd, 4, keep=(0.7, 0.92)), "rock_b", "jaw")
    for side, sign in ((".L", 1.0), (".R", -1.0)):
        centre, radii, _ = layout.PARTS["brow" + side]
        src.add(ek.hewn(centre, radii, rnd, 4, keep=(0.7, 0.9), turn=(BROW_TURN[0], sign * BROW_TURN[1], sign * BROW_TURN[2])),
                "rock_brow", "brow" + side)
    earth.marks(src, SOCKET, FACE_Y, 1, "hollow", "head")
    earth.marks(src, EYE, FACE_Y, 2, "glow", "head")
    upper = [(x, MOUTH_Z + (MOUTH_JAG if i % 2 == 0 else -MOUTH_JAG)) for i, x in enumerate(MOUTH_X)]
    lower = [(x, z - MOUTH_WIDTH) for x, z in reversed(upper)]
    src.add(ek.slab(lower + upper, FACE_Y - ek.MARK_LIFT), "hollow", "head")
    for x, foot, tip, radius in TUSKS:
        src.add(cs.spike((x, FACE_Y - 0.004, foot), (x, FACE_Y - 0.03, tip), radius, rnd, 4), "claw", "jaw")


def hand(src: cs.Source, rnd, side: str) -> None:
    s = 1.0 if side == ".L" else -1.0
    centre, radii, _ = layout.PARTS["hand" + side]
    palm = Vector(centre)
    src.add(ek.hewn(palm, radii, rnd, 6, flat=[((0, 0, 1), PALM_TOP)], turn=(0, 0, s * 10)), "rock_c", "hand" + side)
    claws = {name: spec for name, spec in layout.FINGERS.items() if name != "thumb"}
    widest = max(offset[0] for offset, _ in claws.values())
    for name, (offset, length) in claws.items():
        root = palm + Vector((s * offset[0], offset[1], offset[2]))
        src.add(ek.hewn(root + Vector(KNUCKLE_LIFT), KNUCKLE_RADII, rnd, 4, keep=(0.7, 0.92)), "rock_b", name + side)
        src.add(earth.claw(root, length, CLAW_RADII, rnd, (s * CLAW_SPLAY * offset[0] / widest, 0.0), CLAW_CURL), "claw", name + side)
    offset, length = layout.FINGERS["thumb"]
    root = palm + Vector((s * offset[0], offset[1], offset[2]))
    src.add(ek.hewn(root + Vector((0.0, 0.0, THUMB_LIFT)), THUMB_RADII, rnd, 4, keep=(0.7, 0.92)), "rock_b", "thumb" + side)
    src.add(earth.claw(root, length, THUMB_CLAW, rnd, (-s * THUMB_LEAN[0], THUMB_LEAN[1]), CLAW_CURL), "claw", "thumb" + side)


def build() -> dict:
    src = cs.Source()
    rnd = mk.rng("elemental_earth")
    ek.bones(src)

    for part, look, turn, cuts in STONES:
        centre, radii, _ = layout.PARTS[part]
        earth.stone(src, rnd, part, look, centre, radii, turn, cuts)
    for centre, radii in INNER:
        src.add(cs.ellipsoid(centre, radii, 3), "hollow", "inner")

    face(src, rnd)
    earth.core(src, CORE, CORE_OUTLINE, CORE_DEPTH, CORE_GLINT)
    for part, foot, tip, radius in CRYSTALS:
        earth.crystal(src, rnd, part, foot, tip, radius)
    for side in (".L", ".R"):
        hand(src, rnd, side)
    for index, (x, y, z, radius) in enumerate(layout.CHIPS):
        turn = (rnd.uniform(0, 360), rnd.uniform(0, 360), rnd.uniform(0, 360))
        radii = tuple(radius * CHIP_SIZE * share for share in CHIP_SQUASH)
        src.add(ek.hewn((x, y, z), radii, rnd, 5, keep=(0.45, 0.8), turn=turn, detail=1), "rock_d", f"chip_{index + 1}")
    ek.raised(src)
    earth.whirl(src, rnd, CHAR, FUNNEL, **WHIRL)

    return src.export(LOOKS, REPO / CHAR["source_model"]["file"], CHAR["source_model"]["texture_size"])


LOOKS = {
    **earth.looks(CHAR, layout.rest("core"), VEIN_REACH,
                  claw=lambda nt, at: cs.pick(nt, cs.less(nt, cs.axis(nt, at, 2), CLAW_TIP + layout.HOVER), ROCK[6], ROCK[8])),
    **earth.whirl_looks(CHAR),
}


if __name__ == "__main__":
    print("SOURCE_MODEL", json.dumps(build()))
