"""Erzknacker source model: an armoured beetle with crusher mandibles that carries its vein's ore as
crystals on its wing cases (user 2026-10-09, Documentation/domains/entities/cave-creatures-brief.md).
Self-modelled in source metres (character.json source_model "real_scale" sets the real size), facing
-Y, .L = +X. The ore is modelled in the copper key ramp, which the game recolours per vein.

    Blender --background --factory-startup --python tools/blender_pixel/characters/erzknacker/source_model.py
"""
import json
import math
import sys
from pathlib import Path

import bmesh
from mathutils import Vector

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE.parents[1]))
import creature_source as cs  # noqa: E402

mk = cs.model_kit
CHAR = json.loads((HERE / "character.json").read_text())
STONE, BONE, ORE = (CHAR["ramps"][name] for name in ("stone", "bone", "ore"))

# Wing cases: one dome, split along the back's seam; its underside is pressed flat and its rim flares.
SHELL_CENTRE = Vector((0.0, 0.17, 0.27))
SHELL_RADII = Vector((0.33, 0.38, 0.23))
SHELL_FLOOR = 0.17
SHELL_FLOOR_SHARE = 0.25    # what is left of the dome's depth below the floor
RIM_HEIGHT = 0.06           # the rim flares over this height above the floor,
RIM_FLARE = 0.05            # by this share of its distance from the middle
# Neck shield and head.
COLLAR_CENTRE, COLLAR_RADII, COLLAR_FLOOR = (0.0, -0.21, 0.245), (0.31, 0.17, 0.165), 0.15
COLLAR_BACK = -0.075        # behind this the shield is the dark gap before the wing cases
HEAD_CENTRE, HEAD_RADII = (0.0, -0.41, 0.17), (0.15, 0.13, 0.105)
# Mandibles: crushers that slant down to their hooks, a little flattened, one tooth on each segment.
JAW_ROOT = [(0.07, -0.50, 0.13), (0.21, -0.62, 0.115), (0.225, -0.75, 0.10)]
JAW_TIP = [(0.225, -0.75, 0.10), (0.165, -0.87, 0.085), (0.055, -0.915, 0.075)]
JAW_ROOT_RADII, JAW_TIP_RADII = [0.06, 0.078, 0.064], [0.064, 0.048, 0.012]
JAW_FLAT = 0.8
JAW_TEETH = [((0.155, -0.64), (0.07, -0.655), "mandible"), ((0.14, -0.82), (0.075, -0.80), "mandible_tip")]
TOOTH_RADIUS = 0.04
ANTENNA = [(0.08, -0.5, 0.25), (0.14, -0.58, 0.34), (0.22, -0.68, 0.37), (0.30, -0.76, 0.33)]
ANTENNA_RADII = [0.018, 0.016, 0.014, 0.013]
# Legs: a thigh out and up to the knee, a shin almost straight down to the ankle, a broad flat foot
# out along the ground with two claws. The knees stay below the shell's shoulder; bent at rest (about
# 64 % stretched): the planner needs reach both ways. Per pair: where it sits along the body and its
# yaw (degrees from straight out, + = backwards).
HIP_X, HIP_Z = 0.2, 0.13
KNEE_OUT, KNEE_Z = 0.2, 0.24
ANKLE_OUT, ANKLE_Z = 0.26, 0.055
FOOT_OUT, FOOT_Z = 0.37, 0.036
THIGH_RADII, SHIN_RADII, FOOT_RADII = [0.05, 0.068, 0.056], [0.056, 0.05, 0.04], [0.05, 0.054, 0.042]
FOOT_FLAT = 0.6             # the foot's height as a share of its width
KNEE_RADIUS, ANKLE_RADIUS = 0.058, 0.046
CLAW_SPLAY, CLAW_LENGTH, CLAW_RADIUS = math.radians(30.0), 0.055, 0.02
LEGS = {"f": (-0.26, -48.0), "m": (-0.04, 4.0), "h": (0.2, 50.0)}
# Ore clusters per wing case: x, y, radius and height of the main crystal (each side its own set,
# never a mirror image); smaller crystals lean away from its foot.
ORE_LEFT = [(0.10, 0.08, 0.07, 0.30), (0.21, 0.28, 0.05, 0.19), (0.12, 0.38, 0.04, 0.13)]
ORE_RIGHT = [(-0.12, 0.22, 0.075, 0.32), (-0.21, 0.06, 0.045, 0.16), (-0.08, -0.03, 0.038, 0.11)]
ORE_SINK = 0.04             # a crystal's foot sits this deep in the shell
ORE_LEAN = 0.4              # share of its height a main crystal leans outward
ORE_TIP = 0.32              # share of a crystal's height that is its point
ORE_SIDES = 6
SATELLITES = 2              # smaller crystals per cluster:
SATELLITE_RADIUS, SATELLITE_HEIGHT = (0.45, 0.6), (0.35, 0.55)   # shares of the main crystal's
SATELLITE_OUT = 0.9         # their feet this share of the main radius from its axis,
SATELLITE_LEAN = 0.55       # leaning away by this share of their height
ORE_SEAM_CLEAR = 0.035      # no crystal stands closer than this to the back's seam
# Armour plates: about 1 / scale metres across, joints this wide, the lit edge below a joint this high.
PLATES_SHELL, PLATES_COLLAR = 6.5, 5.0
JOINT_WIDTH = 0.014
EDGE_HEIGHT = 0.016
DARK_PLATES = 0.4           # share of the plates one tone darker
BACK_SEAM = 0.008           # half width of the seam between the wing cases


def shell_height(x: float, y: float) -> float:
    """The wing cases' surface height above the point (x, y)."""
    u = 1.0 - ((x - SHELL_CENTRE.x) / SHELL_RADII.x) ** 2 - ((y - SHELL_CENTRE.y) / SHELL_RADII.y) ** 2
    return SHELL_CENTRE.z + SHELL_RADII.z * math.sqrt(max(0.0, u))


def pressed(floor: float, share: float):
    """Presses everything below `floor` flat to `share` of its depth."""
    def move(p: Vector) -> Vector:
        if p.z < floor:
            p.z = floor - (floor - p.z) * share
        return p
    return move


def wing_case() -> bmesh.types.BMesh:
    def flare(p: Vector) -> Vector:
        p = pressed(SHELL_FLOOR, SHELL_FLOOR_SHARE)(p)
        if SHELL_FLOOR <= p.z < SHELL_FLOOR + RIM_HEIGHT:
            grow = 1.0 + RIM_FLARE * (1.0 - (p.z - SHELL_FLOOR) / RIM_HEIGHT)
            p.x = SHELL_CENTRE.x + (p.x - SHELL_CENTRE.x) * grow
            p.y = SHELL_CENTRE.y + (p.y - SHELL_CENTRE.y) * grow
        return p

    part = cs.shape(cs.ellipsoid(SHELL_CENTRE, SHELL_RADII, 5), flare)
    mk.cut(part, (0.0, 0.0, 0.0), (-1.0, 0.0, 0.0))
    return part


def jaw_height(y: float) -> float:
    """The mandibles' middle height at `y` (they slant down from the root to the hook)."""
    (_, y0, z0), (_, y1, z1) = JAW_ROOT[0], JAW_TIP[-1]
    return z0 + (z1 - z0) * (y - y0) / (y1 - y0)


def flat_jaw(part: bmesh.types.BMesh) -> bmesh.types.BMesh:
    def move(p: Vector) -> Vector:
        middle = jaw_height(p.y)
        p.z = middle + (p.z - middle) * JAW_FLAT
        return p
    return cs.shape(part, move)


def flat_foot(p: Vector) -> Vector:
    p.z = FOOT_Z + (p.z - FOOT_Z) * FOOT_FLAT
    return p


def leg_points(y: float, yaw_deg: float) -> tuple[Vector, Vector, Vector, Vector, Vector]:
    """Hip, knee, ankle, foot tip and the way out, of the left leg."""
    yaw = math.radians(yaw_deg)
    out = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    hip = Vector((HIP_X, y, HIP_Z))

    def at(reach: float, height: float) -> Vector:
        point = hip + out * reach
        point.z = height
        return point
    return hip, at(KNEE_OUT, KNEE_Z), at(ANKLE_OUT, ANKLE_Z), at(FOOT_OUT, FOOT_Z), out


def cone(base, tip, radius: float, rnd) -> bmesh.types.BMesh:
    """A faceted spike (tooth, claw)."""
    return cs.facet(mk.limb([tuple(base), tuple(tip)], [radius, radius * 0.12], rnd, 5, 0.0))


def crystal(foot: Vector, radius: float, height: float, lean: Vector, rnd) -> tuple[bmesh.types.BMesh, bmesh.types.BMesh]:
    """A crystal as (shaft, point): a prism leaning by `lean` (m at its apex) with a pointed end, the
    two as parts of their own so the point can wear a lighter tone."""
    spin = rnd.uniform(0.0, math.pi)
    top = foot + lean * (1.0 - ORE_TIP) + Vector((0.0, 0.0, height * (1.0 - ORE_TIP)))
    apex = foot + lean + Vector((0.0, 0.0, height))
    ring = [Vector((radius * math.cos(spin + math.tau * i / ORE_SIDES), radius * math.sin(spin + math.tau * i / ORE_SIDES), 0.0))
            for i in range(ORE_SIDES)]
    shaft, point = bmesh.new(), bmesh.new()
    low = [shaft.verts.new(foot + r) for r in ring]
    high = [shaft.verts.new(top + r) for r in ring]
    rim = [point.verts.new(top + r) for r in ring]
    peak = point.verts.new(apex)
    for i in range(ORE_SIDES):
        j = (i + 1) % ORE_SIDES
        shaft.faces.new((low[i], low[j], high[j], high[i]))
        point.faces.new((rim[i], rim[j], peak))
    return cs.facet(shaft), cs.facet(point)


def ore_cluster(src: cs.Source, x: float, y: float, radius: float, height: float, side: str, rnd) -> None:
    def grow(at_x: float, at_y: float, r: float, h: float, lean: Vector) -> None:
        foot = Vector((at_x, at_y, shell_height(at_x, at_y) - ORE_SINK))
        shaft, point = crystal(foot, r, h, lean, rnd)
        src.add(shaft, "ore", "elytron" + side)
        src.add(point, "ore_point", "elytron" + side)

    outward = Vector(((x - SHELL_CENTRE.x) / SHELL_RADII.x, (y - SHELL_CENTRE.y) / SHELL_RADII.y, 0.0))
    grow(x, y, radius, height, outward * ORE_LEAN * height)
    start = rnd.uniform(0.0, math.tau)
    for k in range(SATELLITES):
        angle = start + math.tau * k / SATELLITES + rnd.uniform(-0.4, 0.4)
        away = Vector((math.cos(angle), math.sin(angle), 0.0))
        at = Vector((x, y, 0.0)) + away * radius * SATELLITE_OUT
        if (at.x > 0.0) != (side == ".L") or abs(at.x) < ORE_SEAM_CLEAR:
            continue
        h = height * rnd.uniform(*SATELLITE_HEIGHT)
        grow(at.x, at.y, radius * rnd.uniform(*SATELLITE_RADIUS), h, away * SATELLITE_LEAN * h)


def build() -> dict:
    src = cs.Source()
    rnd = mk.rng("erzknacker")
    src.bone("body", (0, -0.02, 0.2), (0, 0.3, 0.2))
    src.bone("abdomen", (0, 0.15, 0.16), (0, 0.5, 0.15), "body")
    src.bone("thorax", (0, -0.02, 0.22), (0, -0.36, 0.22), "body")
    src.bone("head", (0, -0.36, 0.18), (0, -0.54, 0.16), "thorax")
    for side, s in ((".L", 1.0), (".R", -1.0)):
        def mirror(p, s=s) -> Vector:
            return Vector((s * p[0], p[1], p[2]))
        src.bone("elytron" + side, (s * 0.12, -0.08, 0.4), (s * 0.2, 0.5, 0.3), "body")
        src.bone("mandible" + side, mirror(JAW_ROOT[0]), mirror(JAW_ROOT[-1]), "head")
        src.bone("mandible_tip" + side, mirror(JAW_TIP[0]), mirror(JAW_TIP[-1]), "mandible" + side)
        src.bone("antenna" + side, mirror(ANTENNA[0]), mirror(ANTENNA[-1]), "head")
        for key, (y, yaw) in LEGS.items():
            hip, knee, ankle, tip, _ = leg_points(y, yaw)
            src.bone(f"leg_{key}_upper{side}", mirror(hip), mirror(knee), "thorax")
            src.bone(f"leg_{key}_lower{side}", mirror(knee), mirror(ankle), f"leg_{key}_upper{side}")
            src.bone(f"leg_{key}_foot{side}", mirror(ankle), mirror(tip), f"leg_{key}_lower{side}")

    # body: wing cases, belly, neck shield, head with a brow plate
    src.pair(wing_case(), "shell", "elytron")
    src.add(cs.ellipsoid((0.0, 0.15, 0.15), (0.27, 0.34, 0.10), 3), "under", "abdomen")
    src.add(cs.ellipsoid((0.0, -0.2, 0.14), (0.24, 0.16, 0.09), 3), "under", "thorax")
    src.add(cs.shape(cs.ellipsoid(COLLAR_CENTRE, COLLAR_RADII, 4), pressed(COLLAR_FLOOR, 0.3)), "collar", "thorax")
    src.add(cs.ellipsoid(HEAD_CENTRE, HEAD_RADII, 3), "head", "head")
    src.add(cs.ellipsoid((0.0, -0.47, 0.215), (0.115, 0.075, 0.05), 3), "brow", "head")
    src.both(mk.blob((0.118, -0.475, 0.2), 0.032, rnd, 0.0, detail=2), "eye", "head")

    # mandibles: a broad root, a hooked tip, a crushing tooth on each
    src.pair(flat_jaw(mk.limb(JAW_ROOT, JAW_ROOT_RADII, rnd, 10, 0.0)), "jaw_root", "mandible")
    src.pair(flat_jaw(mk.limb(JAW_TIP, JAW_TIP_RADII, rnd, 10, 0.0)), "jaw_tip", "mandible_tip")
    for (bx, by), (tx, ty), bone in JAW_TEETH:
        src.pair(cone((bx, by, jaw_height(by)), (tx, ty, jaw_height(ty)), TOOTH_RADIUS, rnd), "jaw_tip", bone)

    # antennae: a curved feeler with a club
    src.pair(mk.limb(ANTENNA, ANTENNA_RADII, rnd, 6, 0.0), "antenna", "antenna")
    end = Vector(ANTENNA[-1])
    src.pair(mk.blob(tuple(end + (end - Vector(ANTENNA[-2])).normalized() * 0.02), 0.026, rnd, 0.0, (1.0, 1.4, 1.0), 2),
             "joint", "antenna")

    # legs: thigh, knee, shin, ankle, a foot with two claws
    for key, (y, yaw) in LEGS.items():
        hip, knee, ankle, tip, out = leg_points(y, yaw)
        src.pair(mk.limb([tuple(hip), tuple(hip.lerp(knee, 0.5)), tuple(knee)], THIGH_RADII, rnd, 10, 0.0),
                 "leg", f"leg_{key}_upper")
        src.pair(mk.blob(tuple(knee), KNEE_RADIUS, rnd, 0.0, detail=2), "joint", f"leg_{key}_upper")
        src.pair(mk.limb([tuple(knee), tuple(knee.lerp(ankle, 0.5)), tuple(ankle)], SHIN_RADII, rnd, 10, 0.0),
                 "leg", f"leg_{key}_lower")
        src.pair(mk.blob(tuple(ankle), ANKLE_RADIUS, rnd, 0.0, detail=2), "joint", f"leg_{key}_lower")
        foot = mk.limb([tuple(ankle), tuple(ankle.lerp(tip, 0.55)), tuple(tip)], FOOT_RADII, rnd, 8, 0.0)
        src.pair(cs.shape(foot, flat_foot), "leg", f"leg_{key}_foot")
        side_way = Vector((-out.y, out.x, 0.0))
        for turn in (-1.0, 1.0):
            claw_tip = tip + (out * math.cos(CLAW_SPLAY) + side_way * turn * math.sin(CLAW_SPLAY)) * CLAW_LENGTH
            claw_tip.z = 0.0
            src.pair(cone(tip, claw_tip, CLAW_RADIUS, rnd), "claw", f"leg_{key}_foot")

    # ore: clusters of crystals grown out of the wing cases
    for clusters, side in ((ORE_LEFT, ".L"), (ORE_RIGHT, ".R")):
        for x, y, radius, height in clusters:
            ore_cluster(src, x, y, radius, height, side, rnd)

    return src.export(LOOKS, REPO / CHAR["source_model"]["file"], CHAR["source_model"]["texture_size"])


# ---------------------------------------------------------------- looks
def plates(scale: float, back_gap: bool):
    """Stone armour: plates in two tones, dark joints, each plate's upper edge lit; on the wing cases
    the seam along the back, on the neck shield the dark gap before the wing cases."""
    def look(nt, at):
        joints = cs.seams(nt, at, scale, JOINT_WIDTH)
        lit_edge = cs.both_of(nt, cs.seams(nt, cs.moved(nt, at, (0.0, 0.0, EDGE_HEIGHT)), scale, JOINT_WIDTH),
                              cs.invert(nt, joints))
        stone = cs.pick(nt, cs.cell_pick(nt, at, scale, DARK_PLATES), STONE[7], STONE[6])
        armour = cs.pick(nt, joints, cs.pick(nt, lit_edge, stone, STONE[8]), STONE[4])
        if back_gap:
            return cs.pick(nt, cs.less(nt, cs.axis(nt, at, 1), COLLAR_BACK), STONE[4], armour)
        return cs.pick(nt, cs.less(nt, cs.axis(nt, at, 0, absolute=True), BACK_SEAM), armour, STONE[3])
    return look


def flat(tone):
    return lambda nt, at: cs.tone(nt, tuple(tone))


LOOKS = {
    "shell": plates(PLATES_SHELL, back_gap=False),
    "collar": plates(PLATES_COLLAR, back_gap=True),
    "under": flat(STONE[4]),
    "head": flat(STONE[5]),
    "brow": flat(STONE[7]),
    "leg": flat(STONE[6]),
    "joint": flat(STONE[7]),
    "antenna": flat(STONE[5]),
    "jaw_root": flat(BONE[3]),
    "jaw_tip": flat(BONE[4]),
    "claw": flat(BONE[3]),
    "eye": flat(CHAR["bands"][CHAR["style"]["energy_band"]]),
    "ore": flat(ORE[4]),
    "ore_point": flat(ORE[5]),
}


if __name__ == "__main__":
    print("SOURCE_MODEL", json.dumps(build()))
