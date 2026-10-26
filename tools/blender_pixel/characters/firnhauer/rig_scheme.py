"""The Firnhauer's bone scheme and its weight recipe, written into character.json rig_setup (pure Python).

    python3 tools/blender_pixel/characters/firnhauer/rig_scheme.py firnhauer|firnhauer_calf [--rig meshy|guide]

Two rigs of one bone scheme (the scheme: user 2026-10-25, the rig gate's design questions):
- "meshy" (the base since 2026-10-26, user): the user's Meshy smart rigs of our own GLB exports. Their
  skeleton and weights carry the spine, the shoulder blades, the legs and the tail; head, jaw, ears, the
  6-bone trunk with its scoop and the rigid tusks are ours (Meshy has one bone for head and upper trunk, and
  no tusk, jaw or, on the adult, ear bones).
- "guide" (rig v1, kept as the fallback): our own guide points on the raw Meshy model without armature.
The scheme:
- COG on the ground below the body's pivot; PELVIS (back) and SPINE.1 (forward) from that one pivot, the
  girdles the planner turns (creature_reach.Legs); SPINE.2, SPINE.3 (the withers), NECK, HEAD.
- The trunk a 6-bone chain TRUNK.1-6 on HEAD and the folding SCOOP on its tip; JAW on HEAD; one bone per
  ear; the tail TAIL.1-3 on PELVIS. Both tusk pairs and the crystal crest have no bones: the tusks are bound
  rigidly to HEAD (tusk_weights.py), the crest rides the spine bones.
- Four IK legs of three bones (upper, lower and the foot on its control at the wrist or ankle), front legs on
  SPINE.1, hind legs on PELVIS; elbows bend back, knees forward (poles behind and in front).
The feet stand where the model has them (its half step); the stance (poses.py) squares them.

Weights (creature_rig.bind, the shared kit unchanged): "guide" starts every vertex on SPINE.1 and hands boxes
to bones by inverse distance; "meshy" maps the smart rig's groups to our bones (`weight_map`, the spine's by
inverse distance) and then uses the same boxes for the head's parts only (`weight_regions`, written here in
GLB units of the "guide" source and moved onto the smart rig's GLB). The model is some 2700 loose Meshy
shells, so every share is a smooth function of position. What the boxes cannot part (the tusks pass the trunk
2 to 5 cm apart) the creature's own tusk_weights.py fixes after the build.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
sys.path.insert(0, str(TOOLS))
import gait_specs  # noqa: E402

ROUND = 4
IDW_POWER = 3.0
POLE_DISTANCE = 0.8          # master m a pole stands behind an elbow or in front of a knee
LEG_KEYS = ("FL", "FR", "HL", "HR")   # the planner's limb order (rig_setup.legs, feet_m)
TRUNK_BONES = 6

# ---------------------------------------------------------------- the scheme
SPINE = [  # name, head guide, tail guide, parent
    ("PELVIS", "pivot", "pelvis_end", "COG"),
    ("SPINE.1", "pivot", "spine1_end", "COG"),
    ("SPINE.2", "spine1_end", "spine2_end", "SPINE.1"),
    ("SPINE.3", "spine2_end", "spine3_end", "SPINE.2"),
    ("NECK", "spine3_end", "head_base", "SPINE.3"),
    ("HEAD", "head_base", "head_tip", "NECK"),
    ("JAW", "jaw_base", "jaw_tip", "HEAD"),
    ("EAR.L", "ear_l_base", "ear_l_tip", "HEAD"),
    ("EAR.R", "ear_r_base", "ear_r_tip", "HEAD"),
    *[(f"TRUNK.{k + 1}", f"trunk_{k}", f"trunk_{k + 1}", "HEAD" if k == 0 else f"TRUNK.{k}")
      for k in range(TRUNK_BONES)],
    ("SCOOP", f"trunk_{TRUNK_BONES}", "scoop_tip", f"TRUNK.{TRUNK_BONES}"),
    ("TAIL.1", "tail_0", "tail_1", "PELVIS"),
    ("TAIL.2", "tail_1", "tail_2", "TAIL.1"),
    ("TAIL.3", "tail_2", "tail_3", "TAIL.2"),
]
GIRDLE = {"F": "SPINE.1", "H": "PELVIS"}
POLE_SIDE = {"F": 1.0, "H": -1.0}    # +Y: behind (the front leg's elbow bends back), -Y: in front (the knee)


def leg_bones(key: str) -> tuple[str, str, str]:
    end, side = key[0], key[1]
    return tuple(f"LEG_{end}_{part}.{side}" for part in ("UPPER", "LOWER", "FOOT"))


def bones() -> list[list]:
    out = [["COG", {"ground": "pivot"}, "pivot", "ROOT", False]]
    out += [[name, head, tail, parent, True] for name, head, tail, parent in SPINE]
    for key in LEG_KEYS:
        upper, lower, foot = leg_bones(key)
        g = key.lower()
        out += [[upper, f"{g}_root", f"{g}_mid", GIRDLE[key[0]], True],
                [lower, f"{g}_mid", f"{g}_wrist", upper, True],
                [foot, f"{g}_wrist", f"{g}_toe", lower, True]]
    return out


def stance_shift(plan: dict | None) -> dict[str, float]:
    """Per leg, master m along +Y (back) its foot moves from the rig's rest into the squared stance (poses.py
    squared_feet: under the middle of its girdle's roots); 0 before the plan is measured."""
    if not plan:
        return {key: 0.0 for key in LEG_KEYS}
    middle: dict[str, list[float]] = {}
    for limb in plan["limbs"]:
        middle.setdefault(limb["girdle"], []).append(limb["root"][1])
    return {limb["name"]: sum(middle[limb["girdle"]]) / len(middle[limb["girdle"]]) - limb["paw"][1]
            for limb in plan["limbs"]}


def legs(plan: dict | None = None) -> list[dict]:
    """The IK legs. Each pole stands POLE_DISTANCE behind the elbow (in front of the knee) as the leg stands
    in the squared stance, not in the model's half step: a pole left at the half step's knee lies on the way
    of the foot's stride, and the knee swings out sideways where the foot passes it (the right fore leg in
    the walk, 2026-10-26)."""
    shift = stance_shift(plan)
    out = []
    for key in LEG_KEYS:
        upper, lower, foot = leg_bones(key)
        pole_y = round(POLE_SIDE[key[0]] * POLE_DISTANCE + shift[key], ROUND)
        out.append({"chain": [upper, lower], "foot": foot, "ik": f"IK_LEG_{key[0]}.{key[1]}",
                    "pole": f"POLE_LEG_{key[0]}.{key[1]}", "pole_offset": [0.0, pole_y, 0.0]})
    return out


# ---------------------------------------------------------------- the models (GLB units)
def _leg(root, wrist, toe, mid_z: float, bend: float) -> dict:
    """A leg's joints: the middle joint on the line root -> wrist at height mid_z, moved `bend` along +Y (an
    elbow back, a knee forward with a negative bend) so the IK knows the way it folds."""
    t = (root[2] - mid_z) / (root[2] - wrist[2])
    mid = [root[i] + (wrist[i] - root[i]) * t for i in range(3)]
    mid[1] += bend
    return {"root": list(root), "mid": mid, "wrist": list(wrist), "toe": list(toe)}


TRUNK_CHAIN = [f"TRUNK.{k + 1}" for k in range(TRUNK_BONES)] + ["SCOOP"]


def _trunk(points: dict, radius: float, tip_box: list[float], fin_back: float, root_above: float = 0.04) -> list[tuple]:
    """The trunk's weight regions: one box round each segment of the trunk's middle line (its points `radius`
    wide; the root's box reaches `root_above` up into the face and lets HEAD compete there) and one round the
    scoop. A single box round the whole trunk took the cheeks and the tusks' sockets beside its root along,
    and a swinging trunk tore them out as a wedge. The Meshy trunk carries a fin down its back from the root
    (the lip under it, part of the trunk's own shells): the upper three boxes reach `fin_back` behind the middle
    line so the fin rides the trunk alone (shared with the jaw and the neck it was drawn out to a long wedge)."""
    line = [points[f"trunk_{k}"] for k in range(TRUNK_BONES + 1)]
    regions = []
    for k, (a, b) in enumerate(zip(line, line[1:])):
        lo = [min(a[0], b[0]) - radius, min(a[1], b[1]) - radius, min(a[2], b[2])]
        hi = [max(a[0], b[0]) + radius, max(a[1], b[1]) + (fin_back if k < 3 else radius),
              max(a[2], b[2]) + (root_above if k == 0 else 0.0)]
        regions.append(([round(v, ROUND) for v in lo + hi], 0.015, (["HEAD"] if k == 0 else []) + TRUNK_CHAIN, None))
    regions.append((tip_box, 0.015, TRUNK_CHAIN, None))
    return regions


# guide points in GLB units
ADULT_POINTS = {
    "pivot": [-0.012, 0.16, 0.04], "spine1_end": [-0.02, -0.18, 0.10], "spine2_end": [-0.03, -0.30, 0.18],
    "spine3_end": [-0.04, -0.37, 0.22], "head_base": [-0.05, -0.43, 0.20], "head_tip": [-0.065, -0.665, 0.15],
    "pelvis_end": [-0.02, 0.66, 0.02],
    "jaw_base": [-0.07, -0.50, 0.0], "jaw_tip": [-0.08, -0.47, -0.23],
    "ear_l_base": [0.09, -0.46, 0.37], "ear_l_tip": [0.21, -0.46, 0.25],
    "ear_r_base": [-0.19, -0.46, 0.37], "ear_r_tip": [-0.30, -0.46, 0.25],
    "trunk_0": [-0.08, -0.64, 0.06], "trunk_1": [-0.085, -0.665, -0.05], "trunk_2": [-0.09, -0.685, -0.16],
    "trunk_3": [-0.095, -0.705, -0.27], "trunk_4": [-0.118, -0.755, -0.37], "trunk_5": [-0.146, -0.80, -0.44],
    "trunk_6": [-0.16, -0.85, -0.48], "scoop_tip": [-0.17, -0.95, -0.465],
    "tail_0": [-0.08, 0.70, 0.02], "tail_1": [-0.08, 0.80, -0.09], "tail_2": [-0.08, 0.885, -0.19],
    "tail_3": [-0.085, 0.97, -0.30],
}

CALF_POINTS = {
    "pivot": [0.0, 0.04, 0.12], "spine1_end": [-0.01, -0.30, 0.20], "spine2_end": [-0.02, -0.42, 0.26],
    "spine3_end": [-0.04, -0.50, 0.29], "head_base": [-0.06, -0.55, 0.27], "head_tip": [-0.17, -0.83, 0.20],
    "pelvis_end": [-0.01, 0.58, 0.08],
    "jaw_base": [-0.08, -0.62, 0.06], "jaw_tip": [-0.14, -0.76, -0.06],
    "ear_l_base": [0.10, -0.57, 0.42], "ear_l_tip": [0.22, -0.57, 0.28],
    "ear_r_base": [-0.25, -0.57, 0.42], "ear_r_tip": [-0.36, -0.55, 0.28],
    "trunk_0": [-0.17, -0.80, 0.07], "trunk_1": [-0.17, -0.835, -0.02], "trunk_2": [-0.18, -0.845, -0.10],
    "trunk_3": [-0.19, -0.86, -0.18], "trunk_4": [-0.20, -0.88, -0.25], "trunk_5": [-0.21, -0.905, -0.31],
    "trunk_6": [-0.215, -0.93, -0.36], "scoop_tip": [-0.22, -1.0, -0.38],
    "tail_0": [-0.06, 0.62, 0.06], "tail_1": [-0.065, 0.73, -0.03], "tail_2": [-0.07, 0.84, -0.12],
    "tail_3": [-0.075, 0.96, -0.23],
}


FACE = ["HEAD", "NECK", "JAW"]                      # weight probes: the face beside the trunk's root
BODY = ["PELVIS", "SPINE.*", "NECK"]


MODELS = {
    "firnhauer": {
        "note": "adult: read off orthographic views of the GLB with a 0.025-unit grid and height slices of the "
                "legs (2026-10-25); the body's middle x -0.01, the head turned a little to its right (x -0.05)",
        # the source's ground centre (creature_master.import_body: centre of the lowest 3 %) and z0
        "ground_centre": [-0.0121, 0.0603, -0.6981],
        "points": ADULT_POINTS,
        "legs": {
            "fl": _leg([0.25, -0.22, 0.06], [0.265, -0.085, -0.52], [0.285, -0.25, -0.67], -0.25, 0.03),
            "fr": _leg([-0.27, -0.22, 0.06], [-0.285, -0.35, -0.52], [-0.305, -0.53, -0.67], -0.25, 0.03),
            "hl": _leg([0.19, 0.53, 0.0], [0.18, 0.48, -0.54], [0.21, 0.36, -0.67], -0.29, -0.03),
            "hr": _leg([-0.225, 0.53, 0.0], [-0.215, 0.58, -0.54], [-0.24, 0.45, -0.67], -0.29, -0.03),
        },
        # [box x0 y0 z0 x1 y1 z1, falloff, bones, from] in GLB units, applied in this order
        "regions": [
            ([-2, -2, -2, 2, 2, 2], 0.0, ["PELVIS", "SPINE.1", "SPINE.2", "SPINE.3", "NECK"], None),
            ([-2, -2, -0.12, 2, -0.40, 2], 0.06, ["NECK", "HEAD"], None),
            ([-0.40, -1.10, -0.40, 0.20, -0.55, -0.12], 0.03, ["HEAD"], None),   # the face below the trunk's root
            *_trunk(ADULT_POINTS, 0.075, [-0.27, -0.98, -0.57, -0.06, -0.72, -0.40], 0.15),
            # the fin's tip, back to where it ends, rides the trunk's root alone
            ([-0.16, -0.62, -0.32, 0.0, -0.44, -0.04], 0.015, ["TRUNK.1", "TRUNK.2", "TRUNK.3"], None),
            # the chin behind the fin
            ([-0.17, -0.50, -0.30, 0.01, -0.40, -0.02], 0.02, ["JAW"], ["HEAD", "NECK", "SPINE.3"]),
            ([0.08, -0.54, 0.18, 0.30, -0.38, 0.44], 0.025, ["EAR.L"], ["HEAD", "NECK", "SPINE.3"]),
            ([-0.34, -0.54, 0.18, -0.17, -0.38, 0.44], 0.025, ["EAR.R"], ["HEAD", "NECK", "SPINE.3"]),
            ([-0.25, 0.72, -0.45, 0.12, 1.1, 0.12], 0.04, ["TAIL.1", "TAIL.2", "TAIL.3"], None),
            ([0.12, -0.32, -0.75, 0.48, 0.08, -0.15], 0.08, list(leg_bones("FL")), None),
            ([-0.48, -0.58, -0.75, -0.14, -0.18, -0.15], 0.08, list(leg_bones("FR")), None),
            ([0.06, 0.32, -0.75, 0.42, 0.74, -0.15], 0.08, list(leg_bones("HL")), None),
            ([-0.45, 0.38, -0.75, -0.08, 0.78, -0.15], 0.08, list(leg_bones("HR")), None),
            # the foot pads stand on their controls alone: a sole shared with the lower leg lifts off the
            # ground as soon as the leg slants
            *[(box[:2] + [-0.75] + box[3:5] + [-0.60], 0.05, [leg_bones(key)[2]], list(leg_bones(key)))
              for key, box in (("FL", [0.12, -0.32, 0, 0.48, 0.08]), ("FR", [-0.48, -0.58, 0, -0.14, -0.18]),
                               ("HL", [0.06, 0.32, 0, 0.42, 0.74]), ("HR", [-0.45, 0.38, 0, -0.08, 0.78]))],
        ],
        # the tusks: ice-coloured shells (base colour blue minus red >= blue_over_red, per shell) inside the box
        "tusks": {"box": [-0.40, -1.10, -0.40, 0.25, -0.50, 0.20], "blue_over_red": 0.25},
        # how far each foot pad's lowest point floats above the model's ground (GLB units, measured on the source)
        "pad_float": {"FL": 0.0, "FR": 0.0046, "HL": 0.0112, "HR": 0.0113},
        # weight probes: vertices of the mesh in the master (master m; the mesh stands the same in both rigs)
        "probes": [("cheek_r", [-0.6765, -2.6725, 2.7344], FACE),
                   ("cheek_l", [0.3298, -2.7511, 2.6244], FACE),
                   ("trunk_mid", [-0.1845, -3.2341, 1.8045], ["TRUNK.*"]),
                   ("trunk_tip", [-0.6109, -4.0445, 1.0505], ["SCOOP", "TRUNK.6"]),
                   ("ear_l", [0.8747, -2.1379, 3.8088], ["EAR.L"]),
                   ("ear_r", [-0.7613, -1.9347, 4.1405], ["EAR.R"]),
                   ("tail_tip", [-0.2669, 3.6342, 1.5795], ["TAIL.3"]),
                   ("crest_back", [-0.1313, -0.0929, 4.9281], BODY),
                   ("pad_fl", [0.8872, -0.5107, 0.0746], ["LEG_F_FOOT.L"]),
                   ("pad_fr", [-0.8394, -1.6571, 0.058], ["LEG_F_FOOT.R"]),
                   ("pad_hl", [1.1104, 1.8799, 0.0567], ["LEG_H_FOOT.L"]),
                   ("pad_hr", [-1.2054, 2.1412, 0.0557], ["LEG_H_FOOT.R"])],
    },
    "firnhauer_calf": {
        "note": "calf: read off orthographic views of the calf GLB with a 0.05-unit grid and height slices of the "
                "legs (2026-10-25); the legs' middle x 0.0, the body's x -0.04, the head turned to its right "
                "(the trunk at x -0.2); a big head on a short neck, short tusk stubs, a short trunk",
        "ground_centre": [0.0, 0.055, -0.715],
        "points": CALF_POINTS,
        "legs": {
            "fl": _leg([0.26, -0.34, 0.10], [0.30, -0.28, -0.55], [0.31, -0.40, -0.69], -0.27, 0.03),
            "fr": _leg([-0.26, -0.34, 0.10], [-0.295, -0.40, -0.55], [-0.305, -0.55, -0.69], -0.27, 0.03),
            "hl": _leg([0.22, 0.42, 0.02], [0.23, 0.355, -0.56], [0.23, 0.21, -0.69], -0.31, -0.03),
            "hr": _leg([-0.24, 0.42, 0.02], [-0.25, 0.49, -0.56], [-0.26, 0.36, -0.69], -0.31, -0.03),
        },
        "regions": [
            ([-2, -2, -2, 2, 2, 2], 0.0, ["PELVIS", "SPINE.1", "SPINE.2", "SPINE.3", "NECK"], None),
            ([-2, -2, -0.12, 2, -0.50, 2], 0.06, ["NECK", "HEAD"], None),
            ([-0.45, -1.10, -0.30, 0.15, -0.65, -0.12], 0.03, ["HEAD"], None),   # the face below the trunk's root
            *_trunk(CALF_POINTS, 0.1, [-0.35, -1.02, -0.46, -0.12, -0.78, -0.24], 0.06),
            ([-0.22, -0.78, -0.14, -0.06, -0.64, 0.0], 0.02, ["JAW"], ["HEAD", "NECK"]),
            ([0.08, -0.66, 0.15, 0.30, -0.48, 0.48], 0.025, ["EAR.L"], ["HEAD", "NECK", "SPINE.3"]),
            ([-0.42, -0.66, 0.15, -0.22, -0.46, 0.48], 0.025, ["EAR.R"], ["HEAD", "NECK", "SPINE.3"]),
            ([-0.25, 0.62, -0.45, 0.12, 1.1, 0.15], 0.04, ["TAIL.1", "TAIL.2", "TAIL.3"], None),
            ([0.12, -0.48, -0.75, 0.50, 0.0, -0.20], 0.08, list(leg_bones("FL")), None),
            ([-0.50, -0.62, -0.75, -0.12, -0.14, -0.20], 0.08, list(leg_bones("FR")), None),
            ([0.06, 0.12, -0.75, 0.42, 0.58, -0.20], 0.08, list(leg_bones("HL")), None),
            ([-0.44, 0.28, -0.75, -0.06, 0.74, -0.20], 0.08, list(leg_bones("HR")), None),
            *[(box[:2] + [-0.75] + box[3:5] + [-0.62], 0.05, [leg_bones(key)[2]], list(leg_bones(key)))
              for key, box in (("FL", [0.12, -0.48, 0, 0.50, 0.0]), ("FR", [-0.50, -0.62, 0, -0.12, -0.14]),
                               ("HL", [0.06, 0.12, 0, 0.42, 0.58]), ("HR", [-0.44, 0.28, 0, -0.06, 0.74]))],
        ],
        "tusks": {"box": [-0.45, -1.05, -0.25, 0.10, -0.65, 0.12], "blue_over_red": 0.2},
        "pad_float": {"FL": 0.0044, "FR": 0.0039, "HL": 0.0, "HR": 0.0048},
        # weight probes: vertices of the mesh in the master (master m; the mesh stands the same in both rigs)
        "probes": [("cheek_r", [-0.5504, -1.4307, 1.1719], FACE),
                   ("cheek_l", [-0.001, -1.3961, 1.1651], FACE),
                   ("trunk_mid", [-0.3011, -1.5648, 0.9074], ["TRUNK.*"]),
                   ("trunk_tip", [-0.3155, -1.7437, 0.6079], ["SCOOP", "TRUNK.6"]),
                   ("ear_l", [0.3843, -1.0134, 1.6391], ["EAR.L"]),
                   ("ear_r", [-0.4209, -1.0911, 1.6468], ["EAR.R"]),
                   ("tail_tip", [-0.1159, 1.5289, 0.8276], ["TAIL.3"]),
                   ("crest_back", [-0.0372, -0.112, 2.162], BODY),
                   ("pad_fl", [0.3274, -0.4836, 0.0103], ["LEG_F_FOOT.L"]),
                   ("pad_fr", [-0.3728, -0.6319, 0.0084], ["LEG_F_FOOT.R"]),
                   ("pad_hl", [0.2647, 0.5727, 0.0101], ["LEG_H_FOOT.L"]),
                   ("pad_hr", [-0.293, 0.8419, 0.0134], ["LEG_H_FOOT.R"])],
    },
}


# ---------------------------------------------------------------- the Meshy smart rigs (user 2026-10-26)
# the smart rig's weights carry the body; the head parts and the rigid foot pads are ours. Its trunk groups go
# to HEAD (our boxes along the trunk part it), an ear takes from every bone it lies on (the smart rig gave the
# adult's right ear to the spine)
HEAD_PARTS = {"HEAD", "JAW", "EAR.L", "EAR.R", "SCOOP", *TRUNK_CHAIN}
SPINE_TO_HEAD = ["HEAD", "NECK", "SPINE.1", "SPINE.2", "SPINE.3"]
TAIL_PARTS = {"TAIL.1", "TAIL.2", "TAIL.3"}     # the smart rigs leave the tail's root on the pelvis: our tail box,
TAIL_FROM = ["PELVIS", "TAIL.1", "TAIL.2", "TAIL.3"]   # which leaves the hind legs' rump to the legs
# weight_smooth.py: only the shells in rigid_boxes are evened out (they ride as one piece). Smoothing the skin's
# large shells along their edges (some 30 on the adult: trunk, face) parted face shells from each other and drew
# dark cracks across the face in look C+, and it did not ease the stress poses' stretch: no smoothing passes.
WEIGHT_SMOOTH = {"iterations": 0, "factor": 0.5}
SMART_RIG_DROP = ["Icosphere", "SmartRigArmature"]   # the importer's bone shape and the armature


def _legs_from(bones_by_leg: dict) -> dict:
    """Leg joints from smart-rig bones: {leg: (upper, lower, foot_first, foot_last)}."""
    return {leg: {"root": f"{u}.head", "mid": f"{u}.tail", "wrist": f"{lo}.tail", "toe": f"{last}.tail"}
            for leg, (u, lo, _, last) in bones_by_leg.items()}


def _leg_map(bones_by_leg: dict) -> dict:
    out = {}
    for leg, (u, lo, first, last) in bones_by_leg.items():
        upper, lower, foot = leg_bones(leg.upper())
        out.update({u: upper, lo: lower, first: foot, last: foot})
    return out


ADULT_LEGS = {"fl": ("Bone_027", "Bone_026", "Bone_025", "Bone_024"), "fr": ("Bone_032", "Bone_031", "Bone_030", "Bone_029"),
              "hl": ("Bone_016", "Bone_015", "Bone_014", "Bone_013"), "hr": ("Bone_020", "Bone_019", "Bone_018", "Bone_017")}
CALF_LEGS = {"fl": ("Bone_033", "Bone_032", "Bone_031", "Bone_030"), "fr": ("Bone_038", "Bone_037", "Bone_036", "Bone_035"),
             "hl": ("Bone_015", "Bone_014", "Bone_013", "Bone_012"), "hr": ("Bone_019", "Bone_018", "Bone_017", "Bone_016")}

MESHY = {
    "firnhauer": {
        "source": {"file": "art/blender/creatures/firnhauer/source/firnhauer_adult_smartrig_source.glb",
                   "sha256": "44692408f9131f03ced6f24130f07f14485d7913b981ba1988e9054c2e3e35f9",
                   "object": "firnhauer_adult", "drop_objects": SMART_RIG_DROP, "real_scale": 1.95866,
                   "scale_note": "metres per GLB unit: Meshy scaled our export (real metres) to 1.7 units high; every "
                                 "vertex is a vertex of firnhauer_adult_source.glb x 1.21767 + 0.85 up (matched "
                                 "2026-10-26, 0.01 mm), so 2.385 / 1.21767"},
        "transform": (1.21767, 0.85),         # this GLB = the guide source x k, z + dz
        "points": {"pivot": "Bone_012.tail", "spine1_end": {"mix": ["Bone_011.head", "Bone_011.tail", 0.53]},
                   "spine2_end": "Bone_010.head", "spine3_end": "Bone_023.head", "head_base": "Bone_023.tail",
                   "pelvis_end": "Bone_000.head", "tail_0": "Bone_008.head", "tail_1": "Bone_008.tail",
                   "tail_2": "Bone_007.tail", "tail_3": "Bone_004.tail"},
        "legs": ADULT_LEGS,
        "smooth_min_extent": 1.0,             # master m (60 cm): shells up to this size may ride rigid
        "weight_map": {**{b: "_idw" for b in ("Bone_000", "Bone_001", "Bone_003", "Bone_002", "Bone_012", "Bone_011",
                                              "Bone_010", "Bone_009")},
                       "Bone_028": "SPINE.1", "Bone_033": "SPINE.1", "Bone_023": "NECK", "Bone_022": "HEAD",
                       "Bone_021": "HEAD", "Bone_008": "TAIL.1", "Bone_007": "TAIL.2", "Bone_006": "TAIL.3",
                       "Bone_005": "TAIL.3", "Bone_004": "TAIL.3", **_leg_map(ADULT_LEGS)},
    },
    "firnhauer_calf": {
        "source": {"file": "art/blender/creatures/firnhauer/source/firnhauer_calf_smartrig_source.glb",
                   "sha256": "8489f3995d99f3b5b0c852db805e9be72ef892dbe0a7614b246b5f15fcfb3bb0",
                   "object": "firnhauer_calf", "drop_objects": SMART_RIG_DROP, "real_scale": 0.83274,
                   "scale_note": "metres per GLB unit: Meshy scaled our export (real metres) to 1.7 units high; every "
                                 "vertex is a vertex of firnhauer_calf_source.glb x 1.18885 + 0.85 up (matched "
                                 "2026-10-26), so 0.99 / 1.18885"},
        "transform": (1.18885, 0.85),
        "points": {"spine3_end": "Bone_029.head", "head_base": "Bone_029.tail", "tail_0": "Bone_008.head",
                   "tail_1": "Bone_008.tail", "tail_2": "Bone_007.tail", "tail_3": "Bone_004.tail"},
        "legs": CALF_LEGS,
        "smooth_min_extent": 0.42,            # master m: the adult's at the calf's size
        # fur cards the smart rig hung across two bones, torn in the stance: the belly's middle between the hind
        # legs (both thighs) and the tail's root (tail and thigh)
        "rigid_boxes": [[-0.10, 0.0, -0.45, 0.08, 0.30, -0.15], [-0.25, 0.60, -0.20, 0.10, 0.82, 0.12]],
        "weight_map": {**{b: "_idw" for b in ("Bone_000", "Bone_001", "Bone_003", "Bone_002", "Bone_011", "Bone_010",
                                              "Bone_009")},
                       "Bone_034": "SPINE.1", "Bone_039": "SPINE.1", "Bone_029": "NECK", "Bone_028": "HEAD",
                       "Bone_027": "HEAD", "Bone_026": "TRUNK.4", "Bone_025": "TRUNK.5", "Bone_024": "TRUNK.6",
                       "Bone_021": "EAR.L", "Bone_020": "EAR.L", "Bone_023": "EAR.R", "Bone_022": "EAR.R",
                       "Bone_008": "TAIL.1", "Bone_007": "TAIL.2", "Bone_006": "TAIL.3", "Bone_005": "TAIL.3",
                       "Bone_004": "TAIL.3", **_leg_map(CALF_LEGS)},
    },
}
GUIDE_SOURCES = {
    "firnhauer": {"file": "art/blender/creatures/firnhauer/source/firnhauer_adult_source.glb",
                  "sha256": "1ba3955652ad240622163ea90fb1f76500f7ff14da94c4579e544ec8b0fb5eb9", "object": "Mesh_0",
                  "drop_objects": [], "real_scale": 2.385,
                  "scale_note": "metres per GLB unit: 2.6 m at the shoulder (user) / 1.09 GLB units, the fur's top over "
                                "the front legs measured on a side view with 0.1-unit lines (2026-10-25); the crystal "
                                "crest reaches 1.396 units (3.33 m)"},
    "firnhauer_calf": {"file": "art/blender/creatures/firnhauer/source/firnhauer_calf_source.glb",
                       "sha256": "755babb9c71140c7ad8ff10c79203703f210f899655b7664143cbb6b4e31c63b",
                       "object": "Mesh_0", "drop_objects": [], "real_scale": 0.99,
                       "scale_note": "metres per GLB unit: 1.1 m at the shoulder (user) / 1.11 GLB units, the fur's top "
                                     "over the front legs measured on a side view with 0.1-unit lines (2026-10-25); the "
                                     "crest reaches 1.43 units (1.42 m)"},
}


def _moved(v: list[float], k: float, dz: float) -> list[float]:
    return [round(v[0] * k, ROUND), round(v[1] * k, ROUND), round(v[2] * k + dz, ROUND)]


def _moved_box(b: list[float], k: float, dz: float) -> list[float]:
    return _moved(b[:3], k, dz) + _moved(b[3:], k, dz)


def meshy_model(character: str) -> dict:
    """The "meshy" rig: the guide model moved onto the smart rig's GLB, its spine, legs and tail on the smart
    rig's joints, only the head parts' boxes kept (the smart rig's weights carry the rest)."""
    base, rig = MODELS[character], MESHY[character]
    k, dz = rig["transform"]
    points = {name: _moved(p, k, dz) for name, p in base["points"].items()}
    points.update(rig["points"])
    for leg, joints in _legs_from(rig["legs"]).items():
        points.update({f"{leg}_{name}": ref for name, ref in joints.items()})
    regions = [(_moved_box(b, k, dz), round(falloff * k, ROUND), names,
                SPINE_TO_HEAD if names[0].startswith("EAR") else TAIL_FROM if names[0] in TAIL_PARTS else sources)
               for b, falloff, names, sources in base["regions"]
               if set(names) <= HEAD_PARTS | TAIL_PARTS or (len(names) == 1 and "_FOOT." in names[0])]
    regions += [(_moved_box(b, k, dz), round(falloff * k, ROUND), names, sources)
                for b, falloff, names, sources in rig.get("regions", [])]
    return {"note": base["note"] + f"; moved onto the Meshy smart rig (x {k}, z + {dz})",
            "ground_centre": _moved(base["ground_centre"], k, dz), "points": points, "legs": {},
            "regions": regions, "tusks": {**base["tusks"], "box": _moved_box(base["tusks"]["box"], k, dz)},
            "pad_float": {limb: round(v * k, ROUND) for limb, v in base["pad_float"].items()},
            "probes": base["probes"],
            "weight_map": rig["weight_map"], "source": rig["source"],
            "weight_smooth": {"min_extent": rig["smooth_min_extent"], **WEIGHT_SMOOTH,
                              "rigid_boxes": [_moved_box(b, k, dz) for b in rig.get("rigid_boxes", [])]}}


# ---------------------------------------------------------------- writing
def master_scale(char: dict) -> float:
    """Master metres per GLB unit (creature_master.master_scale, without Blender)."""
    profile = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    src = char["source_model"]
    return src["real_scale"] * (profile["ortho_scale"] / profile["logical_width"]) / src["game_pixel_size"]


def rig_setup(character: str, char: dict, rig: str) -> dict:
    """rig_setup for the rig "meshy" or "guide"; char["source_model"] must already be that rig's source."""
    model = meshy_model(character) if rig == "meshy" else MODELS[character]
    s, (cx, cy, cz) = master_scale(char), model["ground_centre"]

    def box(b: list[float]) -> list[float]:
        return [round(s * (v - c), ROUND) for v, c in zip(b, (cx, cy, cz, cx, cy, cz))]

    points = dict(model["points"])
    for leg, joints in model["legs"].items():
        points.update({f"{leg}_{name}": [round(v, ROUND) for v in p] for name, p in joints.items()})
    refs = {name: p for name, p in points.items() if not isinstance(p, list)}   # smart-rig joints
    points = {name: p for name, p in points.items() if isinstance(p, list)}

    def joint(ref):
        if isinstance(ref, dict):
            return {key: joint(v) for key, v in ref.items()}
        return refs.get(ref, ref) if isinstance(ref, str) else ref
    regions = []
    for b, falloff, names, sources in model["regions"]:
        region = {"box": box(b), "falloff": round(s * falloff, ROUND)}
        region.update({"bone": names[0]} if len(names) == 1 else {"bones": names})
        if sources:
            region["from"] = sources
        regions.append(region)
    old = char.get("rig_setup", {})
    how = ("on the Meshy smart rig's joints (spine, legs, tail) and guide points (head, jaw, ears, trunk)"
           if rig == "meshy" else "from guide points")
    weights = ("the smart rig's groups mapped (weight_map, the spine by inverse distance), then boxes for the "
               "head parts by inverse distance" if rig == "meshy" else "boxes by inverse distance")
    setup = {
        "scheme": rig,
        "note": f"Own named rig {how} (characters/firnhauer/rig_scheme.py writes this block: edit the "
                "scheme there, not here). " + model["note"] + ". Bones: COG on the ground; PELVIS and SPINE.1 "
                "from one pivot (the girdles), SPINE.2-3, NECK, HEAD with JAW, EAR.L/R and the trunk TRUNK.1-6 + "
                "SCOOP; TAIL.1-3 on PELVIS; legs upper + lower on IK, the foot on its control at the wrist / "
                f"ankle, poles behind the elbows and in front of the knees. Weights: {weights} "
                "(weight_regions, master m), the tusks bound to HEAD by tusk_weights.py.",
        "root_bone": "ROOT",
        "guide_points": points,
        "bones": [[name, joint(head), joint(tail), parent, deform] for name, head, tail, parent, deform in bones()],
        "legs": legs(old.get("plan") if old.get("scheme", "guide") == rig else None),
        "legs_note": "the order is the planner's limb order: FL, FR, HL, HR",
        "weight_map": model.get("weight_map", {}),
        "weight_default": "SPINE.1",
        "idw_bones": ["PELVIS", "SPINE.1", "SPINE.2", "SPINE.3"],
        "idw_power": IDW_POWER,
        "weight_regions": regions,
        "tusks": {"box": box(model["tusks"]["box"]), "blue_over_red": model["tusks"]["blue_over_red"],
                  "bone": "HEAD"},
        **({"weight_smooth": {**model["weight_smooth"],
                              "rigid_boxes": [box(b) for b in model["weight_smooth"]["rigid_boxes"]]}}
           if "weight_smooth" in model else {}),
        "source_ground_centre": model["ground_centre"],
        "pad_float": {limb: round(s * v, ROUND) for limb, v in model["pad_float"].items()},
        "weight_probes": [{"name": name, "at": at, "bones": allowed} for name, at, allowed in model["probes"]],
        "weight_probes_note": "rig_check.py: the vertex at each point (rest pose, master m) must ride one of the "
                              "bones (* = any bone of that name's start)",
        "pad_float_note": "master m each foot pad floats above the ground as modelled: the stance (poses.py) and "
                          "every planted foot stand that much lower, so each pad meets the ground",
    }
    # the mesh stands the same in the master in both rigs, so the ground guards (points on head and trunk) hold;
    # the legs' plan is measured again on another rig
    for kept in ("plan", "ground_guards", "markers"):
        if kept in old and not (kept == "plan" and old.get("scheme", "guide") != rig):
            setup[kept] = old[kept]
    return setup


def source_model(character: str, char: dict, rig: str) -> dict:
    """char["source_model"] with the rig's own GLB (file, sha256, object, dropped objects, real scale)."""
    src = MESHY[character]["source"] if rig == "meshy" else GUIDE_SOURCES[character]
    return {**char["source_model"], **src}


def main() -> None:
    character = sys.argv[1]
    rig = sys.argv[sys.argv.index("--rig") + 1] if "--rig" in sys.argv else "meshy"
    if rig not in ("meshy", "guide"):
        raise SystemExit(f"unknown rig {rig!r}: meshy or guide")
    path = TOOLS / "characters" / character / "character.json"
    text = path.read_text()
    char = json.loads(text)
    char["source_model"] = source_model(character, char, rig)
    char["rig_setup"] = rig_setup(character, char, rig)
    path.write_text(gait_specs.dump(char, text))
    print("RIG_SETUP_WRITTEN", path, len(char["rig_setup"]["bones"]), "bones")


if __name__ == "__main__":
    main()
