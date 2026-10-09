"""Glimmfalter source model, second version (user 2026-10-09: the first one, flat wings with oval
patches, was rejected: rebuild completely; Documentation/domains/entities/cave-creatures-brief.md).

A dark moth whose wing marks, antenna tips and eyes glow. Its wings and antennae are drawn as pixel
art (the tables below, one character per pixel of the game's texel size) and built as thin plates, so
a wing seen face on shows the drawing pixel for pixel; the body is modelled. Real metres, facing -Y,
.L = +X, at rest lying flat with spread wings (the pose every clip starts from: it hovers upright
and folds its wings to a roof when it sits). The glowing parts are baked in the glow band's colour;
the game lets them glow in the colour of the rift's element.

    Blender --background --factory-startup --python tools/blender_pixel/characters/glimmfalter/source_model.py
"""
import json
import sys
from pathlib import Path

from mathutils import Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE.parents[1]))
import creature_source as cs  # noqa: E402

mk = cs.model_kit
CHAR = json.loads((HERE / "character.json").read_text())
CHITIN = CHAR["ramps"]["chitin"]
GLOW = CHAR["bands"][CHAR["style"]["energy_band"]]
PIXEL = CHAR["source_model"]["game_pixel_size"]      # one drawn pixel in metres: the game's texel

# The drawings: (first column, pixels) per row. d = dark rim and lines, b = the wing's ground, m = the
# lighter scales toward the body, l = light bands, G = glow.
TONES = {"d": CHITIN[3], "b": CHITIN[4], "m": CHITIN[5], "l": CHITIN[6], "G": GLOW}
# Fore wing (left side seen from above, the body to the left, the head toward the top): a long
# triangle swept forward, a scalloped outer edge with a glowing dot in each scallop, a light band
# along it, a dark line across the root's scales, and the glowing crescent in its middle.
FORE = [
    (22, "dd"),
    (18, "ddddbbd"),
    (16, "ddbbllbbbd"),
    (13, "dddbbbbllbGbd"),
    (11, "ddbbbbbbllbbbd"),
    (8, "dddbbGGGbbllbbbd"),
    (6, "ddbbbbGGbbbbbllbGbd"),
    (4, "ddmdbbbbGbbbbbllbbbd"),
    (2, "ddmmmdbbbbGbbbbllbbbd"),
    (0, "ddllmmmdbbbbGGbbbbllbGbd"),
    (0, "mllmmmdbbbbbbGGGbllbbbd"),
    (0, "mmmmmmdbbbbbbbbbllbbbd"),
    (0, "mmmmmddbbbbbbbbbllbGbd"),
    (0, "ddddddbbbbbbbbbbllddd"),
    (6, "dddddddddddd"),
]
FORE_ROOT_ROW = 11          # the row at the wing's hinge
FORE_FOLD = 14              # from this column on the wing follows its tip bone
# Hind wing: a rounded lobe with a short tail, a glowing ring (an eye with a glint) and dots along
# its lower edge.
HIND = [
    (0, "dddddddddd"),
    (0, "mmmmbbbbblddd"),
    (0, "mlmmbbbbbbblldd"),
    (0, "mllmbbbGGGGbllbd"),
    (0, "mmlmbbGddddGbllbd"),
    (0, "mmmmbbGdlddGbllbd"),
    (1, "dmmbbGddddGbllbd"),
    (2, "dbbbbGGGGbllbd"),
    (3, "dbbbbbbbllbGd"),
    (4, "dbbbbbllbbd"),
    (5, "dbbbllbGd"),
    (6, "dbllbbd"),
    (7, "dbGbd"),
    (8, "dbd"),
    (9, "d"),
]
HIND_ROOT_ROW = 3
# Antenna: a feathered comb with a glowing tip (drawn tip up).
ANTENNA = [(2, "G"), (1, "GGG"), (1, "dGd"), (0, "ddmdd"), (1, "dmd"), (1, "dmd"), (2, "m"), (2, "m"), (2, "m")]
ANTENNA_ROOT = Vector((0.012, -0.066, 0.067))
ANTENNA_WAY = Vector((0.45, -0.7, 0.55))        # from its root to its tip
ANTENNA_FLAT = Vector((0.84, 0.54, 0.0))        # the comb's width

BODY_Z = 0.045              # the body's middle above the ground while it lies flat
THORAX = ((0.0, 0.0, BODY_Z), (0.03, 0.04, 0.03))
HEAD = ((0.0, -0.05, BODY_Z + 0.004), (0.026, 0.024, 0.024))
COLLAR = ((0.0, -0.028, BODY_Z + 0.006), (0.032, 0.016, 0.03))
ABDOMEN_CENTRE, ABDOMEN_RADII = Vector((0.0, 0.085, BODY_Z - 0.004)), Vector((0.024, 0.06, 0.022))
ABDOMEN_TAPER = 0.55        # how much narrower the abdomen is at its end
ABDOMEN_BANDS, ABDOMEN_BAND_SHARE = 36.0, 0.42      # dark rings per metre along the abdomen, their share
EYE = (0.016, -0.066, BODY_Z + 0.012, 0.011)
FUR_CELLS, FUR_SIZE, FUR_LIGHT, FUR_DARK = 60.0, 0.012, 0.4, 0.25    # the thorax's fur: flecks
FUR_SHIFT = (0.007, 0.009, 0.005)
WING_ROOT_X, WING_Z, WING_THICKNESS = 0.018, BODY_Z + 0.012, 0.006
HIND_DROP = 0.007           # the hind wing lies this far below the fore wing
FORE_ROOT_Y, HIND_ROOT_Y = -0.005, 0.03             # where the wings hinge along the body
# Legs: three thin ones per side from under the thorax to the ground (y at the body, y at the foot).
LEG_ROOT_X, LEG_FOOT_X, LEG_RADIUS = 0.012, 0.045, 0.005
LEGS = [(-0.018, -0.04), (0.0, 0.0), (0.018, 0.04)]


def rows(drawing: list[tuple[int, str]]) -> list[str]:
    return [" " * start + pixels for start, pixels in drawing]


def width(drawing: list[tuple[int, str]]) -> int:
    return max(start + len(pixels) for start, pixels in drawing)


def wing(src: cs.Source, drawing: list, root_row: int, root_y: float, height: float, parts: list[tuple[str, range | None]]) -> None:
    """A wing pair from its drawing: the row `root_row` lies at `root_y` along the body; `parts` lists
    (bone, columns) for a wing split at a fold line."""
    origin = (WING_ROOT_X, root_y - (root_row + 0.5) * PIXEL, height)
    for bone, columns in parts:
        plates = cs.pixel_plates(rows(drawing), origin, (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), PIXEL, WING_THICKNESS, columns)
        for mark, part in plates.items():
            src.pair(part, "tone_" + mark, bone)


def tapered(p: Vector) -> Vector:
    back = max(0.0, (p.y - ABDOMEN_CENTRE.y) / ABDOMEN_RADII.y)
    narrow = 1.0 - ABDOMEN_TAPER * back
    p.x = ABDOMEN_CENTRE.x + (p.x - ABDOMEN_CENTRE.x) * narrow
    p.z = ABDOMEN_CENTRE.z + (p.z - ABDOMEN_CENTRE.z) * narrow
    return p


def build() -> dict:
    src = cs.Source()
    rnd = mk.rng("glimmfalter")
    way = ANTENNA_WAY.normalized()
    antenna_tip = ANTENNA_ROOT + way * (len(ANTENNA) * PIXEL)
    fore_fold = WING_ROOT_X + FORE_FOLD * PIXEL
    src.bone("body", (0, 0.03, BODY_Z), (0, -0.03, BODY_Z))
    src.bone("head", (0, -0.035, BODY_Z + 0.004), (0, -0.075, BODY_Z + 0.004), "body")
    src.bone("abdomen", (0, 0.03, BODY_Z - 0.002), (0, 0.14, BODY_Z - 0.006), "body")
    for side, s in ((".L", 1.0), (".R", -1.0)):
        def mirror(p, s=s) -> Vector:
            return Vector((s * p[0], p[1], p[2]))
        src.bone("antenna" + side, mirror(ANTENNA_ROOT), mirror(antenna_tip), "head")
        src.bone("wing_fore" + side, mirror((WING_ROOT_X, FORE_ROOT_Y, WING_Z)), mirror((fore_fold, FORE_ROOT_Y, WING_Z)), "body")
        src.bone("wing_fore_tip" + side, mirror((fore_fold, FORE_ROOT_Y, WING_Z)),
                 mirror((WING_ROOT_X + width(FORE) * PIXEL, FORE_ROOT_Y, WING_Z)), "wing_fore" + side)
        src.bone("wing_hind" + side, mirror((WING_ROOT_X, HIND_ROOT_Y, WING_Z - HIND_DROP)),
                 mirror((WING_ROOT_X + width(HIND) * PIXEL, HIND_ROOT_Y, WING_Z - HIND_DROP)), "body")
        src.bone("legs" + side, mirror((LEG_ROOT_X, 0.0, BODY_Z - 0.02)), mirror((LEG_FOOT_X, 0.0, 0.0)), "body")

    # body
    src.add(cs.ellipsoid(*THORAX, 3), "fur", "body")
    src.add(cs.ellipsoid(*COLLAR, 3), "collar", "body")
    src.add(cs.ellipsoid(*HEAD, 3), "head", "head")
    src.both(mk.blob(EYE[:3], EYE[3], rnd, 0.0, detail=2), "tone_G", "head")
    src.add(cs.shape(cs.ellipsoid(ABDOMEN_CENTRE, ABDOMEN_RADII, 3), tapered), "abdomen", "abdomen")

    # wings and antennae, drawn
    wing(src, FORE, FORE_ROOT_ROW, FORE_ROOT_Y, WING_Z, [("wing_fore", range(FORE_FOLD)), ("wing_fore_tip", range(FORE_FOLD, width(FORE)))])
    wing(src, HIND, HIND_ROOT_ROW, HIND_ROOT_Y, WING_Z - HIND_DROP, [("wing_hind", None)])
    flat = ANTENNA_FLAT.normalized()
    origin = ANTENNA_ROOT + way * (len(ANTENNA) * PIXEL) - flat * (width(ANTENNA) * PIXEL * 0.5)
    for mark, part in cs.pixel_plates(rows(ANTENNA), origin, flat, -way, PIXEL, WING_THICKNESS).items():
        src.pair(part, "tone_" + mark, "antenna")

    # legs
    for y_root, y_foot in LEGS:
        src.pair(mk.limb([(LEG_ROOT_X, y_root, BODY_Z - 0.02), (LEG_FOOT_X * 0.7, (y_root + y_foot) * 0.5, BODY_Z - 0.01),
                          (LEG_FOOT_X, y_foot, 0.0)], [LEG_RADIUS] * 3, rnd, 5, 0.0), "leg", "legs")

    return src.export(LOOKS, REPO / CHAR["source_model"]["file"], CHAR["source_model"]["texture_size"])


# ---------------------------------------------------------------- looks
def flat(tone):
    return lambda nt, at: cs.tone(nt, tuple(tone))


def fur_look(nt, at):
    """The thorax's fur: flecks a tone lighter and a tone darker."""
    light = cs.dots(nt, at, FUR_CELLS, FUR_SIZE, FUR_LIGHT)
    dark = cs.dots(nt, cs.moved(nt, at, FUR_SHIFT), FUR_CELLS, FUR_SIZE, FUR_DARK)
    return cs.pick(nt, light, cs.pick(nt, dark, CHITIN[5], CHITIN[4]), CHITIN[6])


def abdomen_look(nt, at):
    return cs.pick(nt, cs.stripes(nt, cs.axis(nt, at, 1), ABDOMEN_BANDS, ABDOMEN_BAND_SHARE), CHITIN[5], CHITIN[3])


LOOKS = {
    **{"tone_" + mark: flat(tone) for mark, tone in TONES.items()},
    "fur": fur_look,
    "collar": flat(CHITIN[6]),
    "head": flat(CHITIN[4]),
    "abdomen": abdomen_look,
    "leg": flat(CHITIN[3]),
}


if __name__ == "__main__":
    print("SOURCE_MODEL", json.dumps(build()))
