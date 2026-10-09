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
# never a mirror image). Round it lean smaller crystals, a druse of tiny ones crusts its foot, and the
# cluster sits in a socket of broken rock.
ORE_LEFT = [(0.10, 0.08, 0.07, 0.30), (0.21, 0.28, 0.05, 0.19), (0.12, 0.38, 0.04, 0.13)]
ORE_RIGHT = [(-0.12, 0.22, 0.075, 0.32), (-0.21, 0.06, 0.045, 0.16), (-0.08, -0.03, 0.038, 0.11)]
ORE_SINK = 0.04             # a crystal's foot sits this deep in the shell
ORE_LEAN = 0.4              # share of its height a main crystal leans outward
ORE_TIP = 0.32              # share of a crystal's height that is its point
ORE_SIDES = 6
SATELLITES = 3              # smaller crystals per cluster:
SATELLITE_RADIUS, SATELLITE_HEIGHT = (0.4, 0.6), (0.35, 0.6)     # shares of the main crystal's
SATELLITE_OUT = 0.9         # their feet this share of the main radius from its axis,
SATELLITE_LEAN = 0.55       # leaning away by this share of their height
DRUSE = 6                   # tiny crystals round a cluster's foot:
DRUSE_RADIUS, DRUSE_HEIGHT = (0.14, 0.22), (0.16, 0.28)          # shares of the main crystal's
DRUSE_OUT = (1.2, 1.9)      # their feet this share of the main radius from its axis
SOCKET_RADIUS, SOCKET_FLAT = 1.75, 0.3    # the rock socket: share of the main radius, its height share
ORE_SEAM_CLEAR = 0.035      # no crystal stands closer than this to the back's seam
# A crystal's faces wear three tones by where they face (a fixed light from the front left, so every
# crystal shows a light, a middle and a dark side from all round); its point is one tone lighter.
FACET_LIGHT = math.radians(215.0)
FACET_STEPS = (0.5, -0.3)   # cosine to that light above which a face is light, middle
ORE_DARK = 3                # the dark face's index in the ore ramp
# Growth bands across the crystals (per metre of height, their share) and glints (cells per metre, a
# glint's size in metres, the share of cells with one).
GROWTH_BANDS, GROWTH_SHARE = 11.0, 0.14
GLINT_CELLS, GLINT_SIZE, GLINT_SHARE = 22.0, 0.022, 0.22
# Ore in the armour: the joints within this reach of a cluster (share of its main radius, plus metres)
# carry ore instead of shadow.
VEIN_REACH = (2.4, 0.05)
VEIN_DEPTH = 0.3            # the reach in height (the veins are painted through the dome)
# Armour plates: about 1 / scale metres across, joints this wide, the lit edge below a joint this high.
PLATES_SHELL, PLATES_COLLAR = 6.5, 5.0
JOINT_WIDTH = 0.014
EDGE_HEIGHT = 0.016
DARK_PLATES = 0.4           # share of the plates one tone darker
BACK_SEAM = 0.008           # half width of the seam between the wing cases
# Pores in the stone: cells per metre, a pore's size in metres, the share of cells with one.
PORE_CELLS, PORE_SIZE, PORE_SHARE = 26.0, 0.021, 0.3


def shell_height(x: float, y: float) -> float:
    """The wing cases' surface height above the point (x, y)."""
    u = 1.0 - ((x - SHELL_CENTRE.x) / SHELL_RADII.x) ** 2 - ((y - SHELL_CENTRE.y) / SHELL_RADII.y) ** 2
    return SHELL_CENTRE.z + SHELL_RADII.z * math.sqrt(max(0.0, u))


def wing_case() -> bmesh.types.BMesh:
    def flare(p: Vector) -> Vector:
        p = cs.pressed(SHELL_FLOOR, SHELL_FLOOR_SHARE)(p)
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


def crystal(foot: Vector, radius: float, height: float, lean: Vector, rnd) -> list[tuple[bmesh.types.BMesh, str]]:
    """A crystal as its faces with their looks: a prism leaning by `lean` (m at its apex) with a pointed
    end. Each face is a part of its own (flat under smooth shading) in the tone of where it faces."""
    spin = rnd.uniform(0.0, math.pi)
    top = foot + lean * (1.0 - ORE_TIP) + Vector((0.0, 0.0, height * (1.0 - ORE_TIP)))
    apex = foot + lean + Vector((0.0, 0.0, height))
    ring = [Vector((radius * math.cos(spin + math.tau * i / ORE_SIDES), radius * math.sin(spin + math.tau * i / ORE_SIDES), 0.0))
            for i in range(ORE_SIDES)]
    faces = []
    for i in range(ORE_SIDES):
        j = (i + 1) % ORE_SIDES
        toward = math.cos(spin + math.tau * (i + 0.5) / ORE_SIDES - FACET_LIGHT)
        tone = ORE_DARK + sum(toward > step for step in FACET_STEPS)
        for corners, index in (((foot + ring[i], foot + ring[j], top + ring[j], top + ring[i]), tone),
                               ((top + ring[i], top + ring[j], apex), tone + 1)):
            part = bmesh.new()
            part.faces.new([part.verts.new(corner) for corner in corners])
            faces.append((part, f"ore_{index}"))
    return faces


def ore_cluster(src: cs.Source, x: float, y: float, radius: float, height: float, side: str, rnd) -> None:
    def grow(at_x: float, at_y: float, r: float, h: float, lean: Vector) -> None:
        if (at_x > 0.0) != (side == ".L") or abs(at_x) < ORE_SEAM_CLEAR:
            return
        foot = Vector((at_x, at_y, shell_height(at_x, at_y) - ORE_SINK))
        for part, look in crystal(foot, r, h, lean, rnd):
            src.add(part, look, "elytron" + side)

    def ring(count: int, out: tuple, radii: tuple, heights: tuple, lean_share: float) -> None:
        start = rnd.uniform(0.0, math.tau)
        for k in range(count):
            angle = start + math.tau * k / count + rnd.uniform(-0.4, 0.4)
            away = Vector((math.cos(angle), math.sin(angle), 0.0))
            at = Vector((x, y, 0.0)) + away * radius * rnd.uniform(*out)
            h = height * rnd.uniform(*heights)
            grow(at.x, at.y, radius * rnd.uniform(*radii), h, away * lean_share * h)

    socket = mk.blob((x, y, shell_height(x, y) - ORE_SINK * 0.5), radius * SOCKET_RADIUS, rnd, 0.22, (1.0, 1.0, SOCKET_FLAT), 1)
    src.add(cs.facet(socket), "socket", "elytron" + side)
    outward = Vector(((x - SHELL_CENTRE.x) / SHELL_RADII.x, (y - SHELL_CENTRE.y) / SHELL_RADII.y, 0.0))
    grow(x, y, radius, height, outward * ORE_LEAN * height)
    ring(SATELLITES, (SATELLITE_OUT, SATELLITE_OUT), SATELLITE_RADIUS, SATELLITE_HEIGHT, SATELLITE_LEAN)
    ring(DRUSE, DRUSE_OUT, DRUSE_RADIUS, DRUSE_HEIGHT, SATELLITE_LEAN)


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
    src.add(cs.shape(cs.ellipsoid(COLLAR_CENTRE, COLLAR_RADII, 4), cs.pressed(COLLAR_FLOOR, 0.3)), "collar", "thorax")
    src.add(cs.ellipsoid(HEAD_CENTRE, HEAD_RADII, 3), "head", "head")
    src.add(cs.ellipsoid((0.0, -0.47, 0.215), (0.115, 0.075, 0.05), 3), "brow", "head")
    src.both(mk.blob((0.118, -0.475, 0.2), 0.032, rnd, 0.0, detail=2), "eye", "head")

    # mandibles: a broad root, a hooked tip, a crushing tooth on each
    src.pair(flat_jaw(mk.limb(JAW_ROOT, JAW_ROOT_RADII, rnd, 10, 0.0)), "jaw_root", "mandible")
    src.pair(flat_jaw(mk.limb(JAW_TIP, JAW_TIP_RADII, rnd, 10, 0.0)), "jaw_tip", "mandible_tip")
    for (bx, by), (tx, ty), bone in JAW_TEETH:
        src.pair(cs.spike((bx, by, jaw_height(by)), (tx, ty, jaw_height(ty)), TOOTH_RADIUS, rnd), "jaw_tip", bone)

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
            src.pair(cs.spike(tip, claw_tip, CLAW_RADIUS, rnd), "claw", f"leg_{key}_foot")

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
        stone = cs.pick(nt, cs.dots(nt, at, PORE_CELLS, PORE_SIZE, PORE_SHARE), stone, STONE[5])
        armour = cs.pick(nt, joints, cs.pick(nt, lit_edge, stone, STONE[8]), STONE[4])
        if back_gap:
            return cs.pick(nt, cs.less(nt, cs.axis(nt, at, 1), COLLAR_BACK), STONE[4], armour)
        veins = None
        for x, y, radius, _ in ORE_LEFT + ORE_RIGHT:
            reach = radius * VEIN_REACH[0] + VEIN_REACH[1]
            near = cs.oval(nt, at, (x, y, shell_height(x, y)), (reach, reach, VEIN_DEPTH))
            veins = near if veins is None else cs.either(nt, veins, near)
        armour = cs.pick(nt, cs.both_of(nt, joints, veins), armour, ORE[4])
        return cs.pick(nt, cs.less(nt, cs.axis(nt, at, 0, absolute=True), BACK_SEAM), armour, STONE[3])
    return look


def ore_look(index: int):
    """A crystal face: its tone, growth bands one tone darker, a scatter of glints."""
    def look(nt, at):
        banded = cs.pick(nt, cs.stripes(nt, cs.axis(nt, at, 2), GROWTH_BANDS, GROWTH_SHARE), ORE[index], ORE[index - 1])
        return cs.pick(nt, cs.dots(nt, at, GLINT_CELLS, GLINT_SIZE, GLINT_SHARE), banded, ORE[-1])
    return look


def flat(tone):
    return lambda nt, at: cs.tone(nt, tuple(tone))


LOOKS = {
    "shell": plates(PLATES_SHELL, back_gap=False),
    "collar": plates(PLATES_COLLAR, back_gap=True),
    "under": flat(STONE[4]),
    "head": flat(STONE[5]),
    "brow": flat(STONE[7]),
    "leg": lambda nt, at: cs.pick(nt, cs.dots(nt, at, PORE_CELLS, PORE_SIZE, PORE_SHARE), STONE[6], STONE[5]),
    "joint": flat(STONE[7]),
    "antenna": flat(STONE[5]),
    "jaw_root": flat(BONE[3]),
    "jaw_tip": flat(BONE[4]),
    "claw": flat(BONE[3]),
    "eye": flat(CHAR["bands"][CHAR["style"]["energy_band"]]),
    "socket": flat(STONE[5]),
    **{f"ore_{index}": ore_look(index) for index in range(ORE_DARK, ORE_DARK + len(FACET_STEPS) + 2)},
}


if __name__ == "__main__":
    print("SOURCE_MODEL", json.dumps(build()))
