"""The Firnhauer's bone scheme and its weight recipe, written into character.json rig_setup (pure Python).

    python3 tools/blender_pixel/characters/firnhauer/rig_scheme.py firnhauer|firnhauer_calf

The Meshy models carry no armature (the GLB faces -Y, +X is the model's left), so the rig is built from
`guide_points` (GLB world units, read off orthographic views and height slices of each model). Adult and
calf share one scheme (user 2026-10-25, the rig gate's design questions):
- COG on the ground below the body's pivot; PELVIS (back) and SPINE.1 (forward) from that one pivot, the
  girdles the planner turns (creature_reach.Legs); SPINE.2, SPINE.3 (the withers), NECK, HEAD.
- The trunk a 6-bone chain TRUNK.1-6 on HEAD and the folding SCOOP on its tip; JAW on HEAD; one bone per
  ear; the tail TAIL.1-3 on PELVIS. Both tusk pairs and the crystal crest have no bones: the tusks are bound
  rigidly to HEAD (tusk_weights.py), the crest rides the spine bones.
- Four IK legs of three bones (upper, lower and the foot on its control at the wrist or ankle), front legs on
  SPINE.1, hind legs on PELVIS; elbows bend back, knees forward (poles behind and in front).
The leg roots stand symmetric about the legs' middle; the feet stand where the model has them (its half
step), the stance (poses.py) squares them.

Weights (creature_rig.bind, the shared kit unchanged): every vertex starts on SPINE.1, then boxes hand their
vertices to bones by inverse distance (`weight_regions`, here in GLB units, written in master metres): the
body to the spine bones, the head, jaw, trunk, ears, tail and the four legs. The model is some 2700 loose
Meshy shells, so every share is a smooth function of position. What the boxes cannot part (the tusks pass
the trunk 2 to 5 cm apart) the creature's own tusk_weights.py fixes after the build.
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


def legs() -> list[dict]:
    out = []
    for key in LEG_KEYS:
        upper, lower, foot = leg_bones(key)
        out.append({"chain": [upper, lower], "foot": foot, "ik": f"IK_LEG_{key[0]}.{key[1]}",
                    "pole": f"POLE_LEG_{key[0]}.{key[1]}", "pole_offset": [0.0, POLE_SIDE[key[0]] * POLE_DISTANCE, 0.0]})
    return out


# ---------------------------------------------------------------- the models (GLB units)
def _leg(root, wrist, toe, mid_z: float, bend: float) -> dict:
    """A leg's joints: the middle joint on the line root -> wrist at height mid_z, moved `bend` along +Y (an
    elbow back, a knee forward with a negative bend) so the IK knows the way it folds."""
    t = (root[2] - mid_z) / (root[2] - wrist[2])
    mid = [root[i] + (wrist[i] - root[i]) * t for i in range(3)]
    mid[1] += bend
    return {"root": list(root), "mid": mid, "wrist": list(wrist), "toe": list(toe)}


MODELS = {
    "firnhauer": {
        "note": "adult: read off orthographic views of the GLB with a 0.025-unit grid and height slices of the "
                "legs (2026-10-25); the body's middle x -0.01, the head turned a little to its right (x -0.05)",
        # the source's ground centre (creature_master.import_body: centre of the lowest 3 %) and z0
        "ground_centre": [-0.0121, 0.0603, -0.6981],
        "points": {
            "pivot": [-0.012, 0.16, 0.04], "spine1_end": [-0.02, -0.18, 0.10], "spine2_end": [-0.03, -0.30, 0.18],
            "spine3_end": [-0.04, -0.37, 0.22], "head_base": [-0.05, -0.43, 0.20], "head_tip": [-0.065, -0.665, 0.15],
            "pelvis_end": [-0.02, 0.66, 0.02],
            "jaw_base": [-0.05, -0.47, 0.06], "jaw_tip": [-0.07, -0.60, -0.06],
            "ear_l_base": [0.09, -0.46, 0.37], "ear_l_tip": [0.21, -0.46, 0.25],
            "ear_r_base": [-0.19, -0.46, 0.37], "ear_r_tip": [-0.30, -0.46, 0.25],
            "trunk_0": [-0.08, -0.64, 0.06], "trunk_1": [-0.085, -0.665, -0.05], "trunk_2": [-0.09, -0.685, -0.16],
            "trunk_3": [-0.095, -0.705, -0.27], "trunk_4": [-0.118, -0.755, -0.37], "trunk_5": [-0.146, -0.80, -0.44],
            "trunk_6": [-0.16, -0.85, -0.48], "scoop_tip": [-0.17, -0.95, -0.465],
            "tail_0": [-0.08, 0.70, 0.02], "tail_1": [-0.08, 0.80, -0.09], "tail_2": [-0.08, 0.885, -0.19],
            "tail_3": [-0.085, 0.97, -0.30],
        },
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
            ([-0.20, -0.64, -0.14, 0.10, -0.48, 0.04], 0.03, ["JAW"], ["HEAD", "NECK"]),
            ([-0.30, -1.10, -0.70, 0.08, -0.62, 0.06], 0.03, [f"TRUNK.{k + 1}" for k in range(TRUNK_BONES)] + ["SCOOP"],
             None),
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
    },
}


# ---------------------------------------------------------------- writing
def master_scale(char: dict) -> float:
    """Master metres per GLB unit (creature_master.master_scale, without Blender)."""
    profile = json.loads((TOOLS / "profiles" / f"{char['profile']}.json").read_text())
    src = char["source_model"]
    return src["real_scale"] * (profile["ortho_scale"] / profile["logical_width"]) / src["game_pixel_size"]


def rig_setup(character: str, char: dict) -> dict:
    model = MODELS[character]
    s, (cx, cy, cz) = master_scale(char), model["ground_centre"]

    def box(b: list[float]) -> list[float]:
        return [round(s * (v - c), ROUND) for v, c in zip(b, (cx, cy, cz, cx, cy, cz))]

    points = dict(model["points"])
    for leg, joints in model["legs"].items():
        points.update({f"{leg}_{name}": [round(v, ROUND) for v in p] for name, p in joints.items()})
    regions = []
    for b, falloff, names, sources in model["regions"]:
        region = {"box": box(b), "falloff": round(s * falloff, ROUND)}
        region.update({"bone": names[0]} if len(names) == 1 else {"bones": names})
        if sources:
            region["from"] = sources
        regions.append(region)
    old = char.get("rig_setup", {})
    setup = {
        "note": "Own named rig from guide points (characters/firnhauer/rig_scheme.py writes this block: edit the "
                "scheme there, not here). " + model["note"] + ". Bones: COG on the ground; PELVIS and SPINE.1 "
                "from one pivot (the girdles), SPINE.2-3, NECK, HEAD with JAW, EAR.L/R and the trunk TRUNK.1-6 + "
                "SCOOP; TAIL.1-3 on PELVIS; legs upper + lower on IK, the foot on its control at the wrist / "
                "ankle, poles behind the elbows and in front of the knees. Weights: boxes by inverse distance "
                "(weight_regions, master m), the tusks bound to HEAD by tusk_weights.py.",
        "root_bone": "ROOT",
        "guide_points": points,
        "bones": bones(),
        "legs": legs(),
        "legs_note": "the order is the planner's limb order: FL, FR, HL, HR",
        "weight_map": {},
        "weight_default": "SPINE.1",
        "idw_power": IDW_POWER,
        "weight_regions": regions,
        "tusks": {"box": box(model["tusks"]["box"]), "blue_over_red": model["tusks"]["blue_over_red"],
                  "bone": "HEAD"},
        "source_ground_centre": model["ground_centre"],
        "pad_float": {limb: round(s * v, ROUND) for limb, v in model["pad_float"].items()},
        "pad_float_note": "master m each foot pad floats above the ground as modelled: the stance (poses.py) and "
                          "every planted foot stand that much lower, so each pad meets the ground",
    }
    for kept in ("plan", "ground_guards", "markers"):
        if kept in old:
            setup[kept] = old[kept]
    return setup


def main() -> None:
    character = sys.argv[1]
    path = TOOLS / "characters" / character / "character.json"
    text = path.read_text()
    char = json.loads(text)
    char["rig_setup"] = rig_setup(character, char)
    path.write_text(gait_specs.dump(char, text))
    print("RIG_SETUP_WRITTEN", path, len(char["rig_setup"]["bones"]), "bones")


if __name__ == "__main__":
    main()
