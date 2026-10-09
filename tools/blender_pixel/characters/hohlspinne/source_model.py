"""Hohlspinne source model: a dark cave spider with a matt crescent on its abdomen and pale eyes
(user 2026-10-09, look A; Documentation/domains/entities/cave-creatures-brief.md). Self-modelled in
source metres (character.json source_model "real_scale" sets the real size), facing -Y, .L = +X. The
crescent and the eyes wear the key ramp `mark`, which the game recolours by the rift's element.

    Blender --background --factory-startup --python tools/blender_pixel/characters/hohlspinne/source_model.py [-- --rear-spots]
"""
import json
import math
import sys
from pathlib import Path

from mathutils import Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE.parents[1]))
import creature_source as cs  # noqa: E402

mk = cs.model_kit
CHAR = json.loads((HERE / "character.json").read_text())
CHITIN, MARK, FANG = (CHAR["ramps"][name] for name in ("chitin", "mark", "fang"))

# The two body parts: a big round abdomen that narrows a little to the rear, a low fore body.
ABDOMEN_CENTRE, ABDOMEN_RADII = Vector((0.0, 0.26, 0.43)), Vector((0.30, 0.34, 0.27))
ABDOMEN_TAPER = 0.18        # how much narrower the abdomen is at its rear end
ABDOMEN_FLOOR, ABDOMEN_FLOOR_SHARE = 0.24, 0.5
PROSOMA_CENTRE, PROSOMA_RADII = (0.0, -0.14, 0.27), (0.19, 0.21, 0.13)
# The crescent: a round patch on the abdomen's upper front left with a second round patch cut out of
# it (directions from the abdomen's middle, half angles in degrees). It opens to the right.
MOON_TOWARD, MOON_ANGLE = (-0.15, -0.22, 0.96), 42.0
MOON_CUT_TOWARD, MOON_CUT_ANGLE = (0.1, -0.14, 0.98), 35.0
# Open choice for the model gate (`-- --rear-spots`): two pairs of round spots down the abdomen's back
# in the mark's colour, so the rift's element also shows from behind (direction of the left spot from
# the abdomen's middle, half angle in degrees; the right one is its mirror image).
REAR_SPOTS = [((0.2, 0.45, 0.88), 5.5), ((0.3, 0.75, 0.55), 7.0)]
WITH_REAR_SPOTS = "--rear-spots" in sys.argv
# Bristles: flecks one tone lighter and one darker than the chitin (cells per metre, a fleck's size in
# metres, the share of cells with a light and with a dark fleck, the dark flecks' offset).
FLECK_CELLS, FLECK_SIZE = 30.0, 0.021
FLECK_LIGHT, FLECK_DARK = 0.34, 0.22
FLECK_SHIFT = (0.013, 0.017, 0.011)
# Eyes on the fore body's front: a large pair and a smaller one beside it (x, y, z, radius).
EYES = [(0.06, -0.315, 0.31, 0.034), (0.125, -0.25, 0.33, 0.024)]
# Jaws: a thick base hanging from the front, a pale fang below; feelers beside them.
CHELICERA = [(0.05, -0.30, 0.24), (0.055, -0.36, 0.17)]
FANG_TIP = (0.03, -0.37, 0.06)
PALP = [(0.11, -0.29, 0.24), (0.15, -0.40, 0.22), (0.13, -0.46, 0.12)]
SPINNERET = [(0.04, 0.56, 0.3), (0.05, 0.63, 0.25)]
# Legs: an arch of three parts: a thigh up to a high knee, a shin out to a second joint still well
# above the ground, a long pointed foot down to it. Four pairs along the fore body: where each sits
# (y), its yaw (degrees from straight out, + = backwards) and its length as a share (the first and
# the last pair are the longest). Bent at rest (about 64 % stretched): the planner needs reach both
# ways.
HIP_X, HIP_Z = 0.15, 0.25
KNEE_OUT, KNEE_Z = 0.22, 0.56
ANKLE_OUT, ANKLE_Z = 0.50, 0.28
FOOT_OUT = 0.62
LEGS = {"1": (-0.25, -58.0, 1.05), "2": (-0.17, -22.0, 0.95), "3": (-0.09, 18.0, 0.95), "4": (-0.01, 54.0, 1.05)}
THIGH_RADII, SHIN_RADII, FOOT_RADII = [0.05, 0.058, 0.05], [0.048, 0.044, 0.038], [0.036, 0.028, 0.01]
KNEE_RADIUS, ANKLE_RADIUS = 0.052, 0.04


def abdomen():
    def sculpt(p: Vector) -> Vector:
        back = max(0.0, (p.y - ABDOMEN_CENTRE.y) / ABDOMEN_RADII.y)
        narrow = 1.0 - ABDOMEN_TAPER * back * back
        p.x = ABDOMEN_CENTRE.x + (p.x - ABDOMEN_CENTRE.x) * narrow
        p.z = ABDOMEN_CENTRE.z + (p.z - ABDOMEN_CENTRE.z) * narrow
        return cs.pressed(ABDOMEN_FLOOR, ABDOMEN_FLOOR_SHARE)(p)
    return cs.shape(cs.ellipsoid(ABDOMEN_CENTRE, ABDOMEN_RADII, 4), sculpt)


def leg_points(y: float, yaw_deg: float, length: float) -> tuple[Vector, Vector, Vector, Vector]:
    """Hip, knee, ankle and foot tip of the left leg."""
    yaw = math.radians(yaw_deg)
    out = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    hip = Vector((HIP_X, y, HIP_Z))

    def at(reach: float, height: float) -> Vector:
        point = hip + out * reach * length
        point.z = height
        return point
    return hip, at(KNEE_OUT, KNEE_Z), at(ANKLE_OUT, ANKLE_Z), at(FOOT_OUT, 0.0)


def build() -> dict:
    src = cs.Source()
    rnd = mk.rng("hohlspinne")
    src.bone("body", (0, -0.14, 0.25), (0, 0.1, 0.25))
    src.bone("prosoma", (0, -0.02, 0.27), (0, -0.34, 0.27), "body")
    src.bone("abdomen", (0, 0.0, 0.33), (0, 0.58, 0.45), "body")
    for side, s in ((".L", 1.0), (".R", -1.0)):
        def mirror(p, s=s) -> Vector:
            return Vector((s * p[0], p[1], p[2]))
        src.bone("chelicera" + side, mirror(CHELICERA[0]), mirror(CHELICERA[1]), "prosoma")
        src.bone("fang" + side, mirror(CHELICERA[1]), mirror(FANG_TIP), "chelicera" + side)
        src.bone("palp" + side, mirror(PALP[0]), mirror(PALP[1]), "prosoma")
        src.bone("palp_tip" + side, mirror(PALP[1]), mirror(PALP[2]), "palp" + side)
        for key, (y, yaw, length) in LEGS.items():
            hip, knee, ankle, tip = leg_points(y, yaw, length)
            src.bone(f"leg_{key}_upper{side}", mirror(hip), mirror(knee), "prosoma")
            src.bone(f"leg_{key}_lower{side}", mirror(knee), mirror(ankle), f"leg_{key}_upper{side}")
            src.bone(f"leg_{key}_foot{side}", mirror(ankle), mirror(tip), f"leg_{key}_lower{side}")

    # body
    src.add(abdomen(), "abdomen", "abdomen")
    src.add(cs.ellipsoid(PROSOMA_CENTRE, PROSOMA_RADII, 3), "body", "prosoma")
    for x, y, z, radius in EYES:
        src.both(mk.blob((x, y, z), radius, rnd, 0.0, detail=2), "eye", "prosoma")
    src.both(cs.spike(SPINNERET[0], SPINNERET[1], 0.03, rnd, 6), "joint", "abdomen")

    # jaws and feelers
    src.pair(mk.limb(CHELICERA, [0.05, 0.04], rnd, 8, 0.0), "joint", "chelicera")
    src.pair(cs.spike(CHELICERA[1], FANG_TIP, 0.026, rnd), "fang", "fang")
    src.pair(mk.limb(PALP[:2], [0.03, 0.028], rnd, 8, 0.0), "body", "palp")
    src.pair(mk.limb(PALP[1:], [0.028, 0.018], rnd, 8, 0.0), "joint", "palp_tip")

    # legs: thigh, knee, shin, ankle, pointed foot
    for key, (y, yaw, length) in LEGS.items():
        hip, knee, ankle, tip = leg_points(y, yaw, length)
        src.pair(mk.limb([tuple(hip), tuple(hip.lerp(knee, 0.5)), tuple(knee)], THIGH_RADII, rnd, 10, 0.0),
                 "body", f"leg_{key}_upper")
        src.pair(mk.blob(tuple(knee), KNEE_RADIUS, rnd, 0.0, detail=2), "joint", f"leg_{key}_upper")
        src.pair(mk.limb([tuple(knee), tuple(knee.lerp(ankle, 0.5)), tuple(ankle)], SHIN_RADII, rnd, 10, 0.0),
                 "body", f"leg_{key}_lower")
        src.pair(mk.blob(tuple(ankle), ANKLE_RADIUS, rnd, 0.0, detail=2), "joint", f"leg_{key}_lower")
        src.pair(mk.limb([tuple(ankle), tuple(ankle.lerp(tip, 0.5)), tuple(tip)], FOOT_RADII, rnd, 8, 0.0),
                 "body", f"leg_{key}_foot")

    return src.export(LOOKS, REPO / CHAR["source_model"]["file"], CHAR["source_model"]["texture_size"])


# ---------------------------------------------------------------- looks
def abdomen_look(nt, at):
    """Dark chitin with the crescent."""
    way = cs.direction(nt, at, tuple(ABDOMEN_CENTRE))
    moon = cs.both_of(nt, cs.facing(nt, way, MOON_TOWARD, math.radians(MOON_ANGLE)),
                      cs.invert(nt, cs.facing(nt, way, MOON_CUT_TOWARD, math.radians(MOON_CUT_ANGLE))))
    if WITH_REAR_SPOTS:
        for (x, y, z), angle in REAR_SPOTS:
            for side in (1.0, -1.0):
                moon = cs.either(nt, moon, cs.facing(nt, way, (side * x, y, z), math.radians(angle)))
    return cs.pick(nt, moon, bristly(nt, at, CHITIN[4]), MARK[4])


def bristly(nt, at, base):
    """Dark chitin with a scatter of lighter and darker flecks: short bristles catching the light."""
    light = cs.dots(nt, at, FLECK_CELLS, FLECK_SIZE, FLECK_LIGHT)
    dark = cs.dots(nt, cs.moved(nt, at, FLECK_SHIFT), FLECK_CELLS, FLECK_SIZE, FLECK_DARK)
    index = CHITIN.index(base)
    return cs.pick(nt, light, cs.pick(nt, dark, base, CHITIN[index - 1]), CHITIN[index + 1])


def flat(tone):
    return lambda nt, at: cs.tone(nt, tuple(tone))


LOOKS = {
    "abdomen": abdomen_look,
    "body": lambda nt, at: bristly(nt, at, CHITIN[4]),
    "joint": flat(CHITIN[5]),
    "eye": flat(MARK[4]),
    "fang": flat(FANG[3]),
}


if __name__ == "__main__":
    print("SOURCE_MODEL", json.dumps(build()))
