"""Measure the rig points a planned locomotion works with on a built master (runs inside Blender).

    Blender --background <master.blend> --python tools/blender_pixel/plan_measure.py -- <creature> <limb names> [--write]

`limb names`: one per entry of character.json `rig_setup.legs`, comma separated (the planner's limb order
and the order of `feet_m`). Prints `rig_setup.plan` as creature_rig.plan_faults reads it (per limb its
foot control, the root of its chain, the chain's stretched length, its pole and the girdle bone it hangs
on; the girdles' pivot and the COG's foot) and how far each leg is stretched at rest; --write stores it
in character.json (in the file's own JSON style) and keeps the plan's `note`. Run it after a rig change, before planning gaits: the
build then refuses a rig that differs from the plan.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import bpy

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import gait_specs  # noqa: E402
ROUND = 4       # decimals (0.1 mm): creature_rig.PLAN_EPS allows 1.5 mm


def measure(rig: bpy.types.Object, setup: dict, names: list[str]) -> tuple[dict, dict]:
    """The plan and, per limb, the share of its length a leg is stretched at rest."""
    bones = rig.data.bones
    point = lambda v: [round(c, ROUND) for c in v]
    limbs, stretch = [], {}
    for name, leg in zip(names, setup["legs"], strict=True):
        chain = leg["chain"]
        length = sum(bones[b].length for b in chain)
        root, paw = bones[chain[0]].head_local, bones[leg["ik"]].head_local
        limbs.append({"name": name, "paw": point(paw), "root": point(root), "length": round(length, ROUND),
                      "pole": point(bones[leg["pole"]].head_local), "girdle": bones[chain[0]].parent.name})
        stretch[name] = round((paw - root).length / length, 3)
    girdles = {limb["girdle"] for limb in limbs}
    pivots = {tuple(point(bones[g].head_local)) for g in girdles}
    if len(pivots) != 1:
        raise ValueError(f"the girdle bones {sorted(girdles)} do not share one pivot: {sorted(pivots)}")
    tail = [round(bones[n].length, ROUND) for n in sorted(b.name for b in bones if b.name.startswith("TAIL."))]
    return {"limbs": limbs, "pivot": list(pivots.pop()), "cog": point(bones["COG"].head_local), "tail": tail}, stretch


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:]
    creature, names = argv[0], argv[1].split(",")
    path = TOOLS / "characters" / creature / "character.json"
    text = path.read_text()
    char = json.loads(text)
    plan, stretch = measure(bpy.data.objects[char["rig"]], char["rig_setup"], names)
    print("PLAN", json.dumps(plan))
    print("STRETCH_AT_REST", json.dumps(stretch))
    if "--write" in argv:
        note = char["rig_setup"].get("plan", {}).get("note")
        char["rig_setup"]["plan"] = {**({"note": note} if note else {}), **plan}
        path.write_text(gait_specs.dump(char, text))
        print("PLAN_WRITTEN", path)


if __name__ == "__main__":
    main()
