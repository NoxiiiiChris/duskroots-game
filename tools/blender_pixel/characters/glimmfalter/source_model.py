"""Glimmfalter source model: a dark moth whose wing patches, antenna clubs and eyes glow (user
2026-10-09; Documentation/domains/entities/cave-creatures-brief.md). Self-modelled in real metres,
facing -Y, .L = +X, sitting with its wings spread. The glowing parts are baked in the glow band's
colour; the game lets them glow in the colour of the rift's element.

    Blender --background --factory-startup --python tools/blender_pixel/characters/glimmfalter/source_model.py
"""
import json
import math
import sys
from pathlib import Path

from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE.parents[1]))
import creature_source as cs  # noqa: E402

mk = cs.model_kit
CHAR = json.loads((HERE / "character.json").read_text())
CHITIN = CHAR["ramps"]["chitin"]
GLOW = CHAR["bands"][CHAR["style"]["energy_band"]]

BODY_Z = 0.045              # the body's middle above the ground while it sits
THORAX = ((0.0, 0.0, BODY_Z + 0.005), (0.034, 0.045, 0.034))
HEAD = ((0.0, -0.058, BODY_Z + 0.008), (0.029, 0.027, 0.027))
COLLAR = ((0.0, -0.03, BODY_Z + 0.012), (0.036, 0.022, 0.034))
ABDOMEN = ((0.0, 0.082, BODY_Z - 0.004), (0.027, 0.062, 0.025))
ABDOMEN_BANDS, ABDOMEN_BAND_SHARE = 30.0, 0.4      # dark bands per metre along the abdomen, their share
EYE = (0.017, -0.079, BODY_Z + 0.014, 0.011)
ANTENNA = [(0.012, -0.072, BODY_Z + 0.03), (0.028, -0.1, BODY_Z + 0.07), (0.05, -0.125, BODY_Z + 0.085)]
ANTENNA_RADIUS, CLUB_RADIUS = 0.006, 0.012
# Wings: outlines (x out, y back) of the left pair, counter-clockwise from above; the fore wing folds
# along FORE_FOLD (its outer part has a bone of its own). At rest they rise by DIHEDRAL from the root.
WING_ROOT_X, WING_Z, WING_THICKNESS = 0.02, BODY_Z + 0.02, 0.005
HIND_DROP = 0.004           # the hind wing lies this far below the fore wing
DIHEDRAL = math.radians(12.0)
FORE = [(0.02, 0.02), (0.09, 0.028), (0.15, 0.012), (0.195, -0.02), (0.21, -0.06), (0.2, -0.085), (0.13, -0.082),
        (0.07, -0.06), (0.02, -0.03)]
HIND = [(0.02, 0.06), (0.04, 0.11), (0.08, 0.14), (0.125, 0.125), (0.15, 0.085), (0.135, 0.05), (0.09, 0.03), (0.02, 0.012)]
FORE_FOLD = 0.11
WING_TIP_FROM = 0.15        # beyond this x the wings are one tone lighter
# Glowing patches (centre x, y and radii x, y; the right wing mirrors them).
PATCHES = [((0.115, -0.03), (0.043, 0.02)), ((0.18, -0.055), (0.011, 0.011)), ((0.095, 0.083), (0.027, 0.02))]
PATCH_DEPTH = 0.2           # the patches' reach in height (they are painted through the wing)
# Legs: three thin ones per side from under the thorax to the ground (y at the body, y at the foot).
LEG_ROOT_X, LEG_FOOT_X, LEG_RADIUS = 0.015, 0.05, 0.005
LEGS = [(-0.02, -0.045), (0.0, 0.0), (0.02, 0.045)]


def raised(part, drop: float = 0.0):
    """Turns a wing part up by the dihedral about its root line."""
    turn = Matrix.Rotation(-DIHEDRAL, 3, "Y")
    root = Vector((WING_ROOT_X, 0.0, WING_Z - drop))
    return cs.shape(part, lambda p: root + turn @ (p - root))


def wing_part(outline: list, keep_inner: bool | None, drop: float = 0.0):
    """A wing plate; `keep_inner` cuts it at the fold and keeps that side (None: the whole wing)."""
    part = cs.plate(outline, WING_Z - drop, WING_THICKNESS)
    if keep_inner is not None:
        mk.cut(part, (FORE_FOLD, 0.0, 0.0), (1.0 if keep_inner else -1.0, 0.0, 0.0))
    return raised(part, drop)


def build() -> dict:
    src = cs.Source()
    rnd = mk.rng("glimmfalter")
    src.bone("body", (0, 0.03, BODY_Z), (0, -0.03, BODY_Z))
    src.bone("head", (0, -0.04, BODY_Z + 0.008), (0, -0.085, BODY_Z + 0.008), "body")
    src.bone("abdomen", (0, 0.03, BODY_Z), (0, 0.14, BODY_Z - 0.006), "body")
    fold = Vector((FORE_FOLD, -0.03, WING_Z + (FORE_FOLD - WING_ROOT_X) * math.tan(DIHEDRAL)))
    tip = Vector((0.2, -0.07, WING_Z + (0.2 - WING_ROOT_X) * math.tan(DIHEDRAL)))
    hind_tip = Vector((0.13, 0.1, WING_Z - HIND_DROP + (0.13 - WING_ROOT_X) * math.tan(DIHEDRAL)))
    for side, s in ((".L", 1.0), (".R", -1.0)):
        def mirror(p, s=s) -> Vector:
            return Vector((s * p[0], p[1], p[2]))
        src.bone("antenna" + side, mirror(ANTENNA[0]), mirror(ANTENNA[-1]), "head")
        src.bone("wing_fore" + side, mirror((WING_ROOT_X, -0.01, WING_Z)), mirror(fold), "body")
        src.bone("wing_fore_tip" + side, mirror(fold), mirror(tip), "wing_fore" + side)
        src.bone("wing_hind" + side, mirror((WING_ROOT_X, 0.04, WING_Z - HIND_DROP)), mirror(hind_tip), "body")
        src.bone("legs" + side, mirror((LEG_ROOT_X, 0.0, BODY_Z - 0.02)), mirror((LEG_FOOT_X, 0.0, 0.0)), "body")

    # body
    src.add(cs.ellipsoid(*THORAX, 3), "body", "body")
    src.add(cs.ellipsoid(*HEAD, 3), "body", "head")
    src.add(cs.ellipsoid(*COLLAR, 3), "fur", "body")
    src.add(cs.ellipsoid(*ABDOMEN, 3), "abdomen", "abdomen")
    src.both(mk.blob(EYE[:3], EYE[3], rnd, 0.0, detail=2), "glow", "head")
    src.pair(mk.limb(ANTENNA, [ANTENNA_RADIUS] * len(ANTENNA), rnd, 6, 0.0), "body", "antenna")
    src.pair(mk.blob(ANTENNA[-1], CLUB_RADIUS, rnd, 0.0, detail=2), "glow", "antenna")

    # wings
    src.pair(wing_part(FORE, keep_inner=True), "wing", "wing_fore")
    src.pair(wing_part(FORE, keep_inner=False), "wing", "wing_fore_tip")
    src.pair(wing_part(HIND, None, HIND_DROP), "wing", "wing_hind")

    # legs
    for y_root, y_foot in LEGS:
        src.pair(mk.limb([(LEG_ROOT_X, y_root, BODY_Z - 0.02), (LEG_FOOT_X * 0.7, (y_root + y_foot) * 0.5, BODY_Z - 0.01),
                          (LEG_FOOT_X, y_foot, 0.0)], [LEG_RADIUS] * 3, rnd, 5, 0.0), "leg", "legs")

    return src.export(LOOKS, REPO / CHAR["source_model"]["file"], CHAR["source_model"]["texture_size"])


# ---------------------------------------------------------------- looks
def wing_look(nt, at):
    """Dark wings, a tone lighter toward the tips, with the glowing patches."""
    out = cs.axis(nt, at, 0, absolute=True)
    base = cs.pick(nt, cs.less(nt, out, WING_TIP_FROM), CHITIN[5], CHITIN[4])
    patches = None
    for (x, y), (rx, ry) in PATCHES:
        mark = cs.oval(nt, at, (x, y, WING_Z), (rx, ry, PATCH_DEPTH), mirror_x=True)
        patches = mark if patches is None else cs.either(nt, patches, mark)
    return cs.pick(nt, patches, base, GLOW)


def abdomen_look(nt, at):
    return cs.pick(nt, cs.stripes(nt, cs.axis(nt, at, 1), ABDOMEN_BANDS, ABDOMEN_BAND_SHARE), CHITIN[4], CHITIN[3])


def flat(tone):
    return lambda nt, at: cs.tone(nt, tuple(tone))


LOOKS = {
    "body": flat(CHITIN[4]),
    "fur": flat(CHITIN[6]),
    "abdomen": abdomen_look,
    "wing": wing_look,
    "leg": flat(CHITIN[3]),
    "glow": flat(GLOW),
}


if __name__ == "__main__":
    print("SOURCE_MODEL", json.dumps(build()))
