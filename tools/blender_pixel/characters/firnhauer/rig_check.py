"""Check a Firnhauer master's rig on its own poses (runs inside Blender on the saved master, no render).

    Blender --background <master.blend> --python tools/blender_pixel/characters/firnhauer/rig_check.py -- <creature>

- weights: every vertex has a group; every weight probe of rig_setup.weight_probes (a point in the rest pose,
  master m, within PROBE_REACH of the mesh) lies on a vertex whose strongest bone is one the probe allows (the trunk takes neither the cheeks
  nor the tusks' sockets, the ears, tail and feet ride their own bones); every tusk shell rides HEAD alone;
- feet: in every pose of every gate clip a planted foot (its control on the stance's ground height) touches the
  ground, its pad's lowest point within FOOT_EPS;
- ground: no part sinks below the ground by more than GROUND_EPS in any pose (creature_ground.lowest);
- stretch: no edge grows beyond STRETCH_MAX times its rest length in the stance (a sliver drawn out of the
  skin, a seam torn open between two bones; every clip stands on it); the stress poses (parts at their limits)
  are reported as WARN lines with their worst edge, to be judged on the rendered frames.
Prints CHECK lines and RIG_CHECK <n> faults; exits 1 when there is a fault.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
sys.path.insert(0, str(TOOLS))
import creature_ground  # noqa: E402
import creature_rig  # noqa: E402

FOOT_EPS = 0.01        # master m a planted pad may hover or sink (under a pixel: 0.0133 m)
GROUND_EPS = 0.03      # master m any part may sink below the ground (creature_ground's default)
STRETCH_MAX = 2.0      # an edge of the mesh may grow to this many times its rest length in a pose (more: torn skin)
STRETCH_MIN_REST = 0.004   # master m: edges shorter than this at rest are left out (their ratio is noise)
PROBE_REACH = 0.005    # master m a weight probe may lie from its vertex (farther: the mesh moved, the probe checks nothing)
GATE_CLIPS = ("stance", "rig_stress")


def _dominant(body) -> tuple[np.ndarray, list[str]]:
    names = [g.name for g in body.vertex_groups]
    dom = np.full(len(body.data.vertices), -1)
    for v in body.data.vertices:
        if v.groups:
            dom[v.index] = max(v.groups, key=lambda g: g.weight).group
    return dom, names


def check(creature: str) -> list[str]:
    char = json.loads((TOOLS / "characters" / creature / "character.json").read_text())
    setup = char["rig_setup"]
    rig = bpy.data.objects[char["rig"]]
    body = bpy.data.objects[f"{char['prefix']}_GEO_body"]
    faults = []
    rest = np.array([v.co[:] for v in body.data.vertices])
    dom, names = _dominant(body)
    if (dom < 0).any():
        faults.append(f"weights: {int((dom < 0).sum())} vertices without a group")
    for probe in setup.get("weight_probes", []):
        dist = np.linalg.norm(rest - np.array(probe["at"]), axis=1)
        i = int(dist.argmin())
        bone = names[dom[i]] if dom[i] >= 0 else "-"
        ok = any(bone == b or (b.endswith("*") and bone.startswith(b[:-1])) for b in probe["bones"])
        print("CHECK probe", probe["name"], bone, f"{dist[i]:.3f} m off", "ok" if ok else "FAULT")
        if dist[i] > PROBE_REACH:
            faults.append(f"probe {probe['name']}: {dist[i]:.3f} m from the mesh, it checks nothing")
        if not ok:
            faults.append(f"probe {probe['name']}: rides {bone}, allowed {probe['bones']}")
    sys.path.insert(0, str(HERE))
    import tusk_weights  # noqa: E402
    shells = tusk_weights.tusk_vertices(char, body)
    head = body.vertex_groups[setup["tusks"]["bone"]].index
    foreign = [i for i in shells if any(g.group != head and g.weight > 0.0 for g in body.data.vertices[i].groups)]
    print("CHECK tusks", len(shells), "vertices,", len(foreign), "with another bone")
    if foreign:
        faults.append(f"tusks: {len(foreign)} tusk vertices ride another bone than {setup['tusks']['bone']}")

    edges = np.empty(len(body.data.edges) * 2, dtype=np.int64)
    body.data.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)
    rest_len = np.linalg.norm(rest[edges[:, 0]] - rest[edges[:, 1]], axis=1)
    edges, rest_len = edges[rest_len > STRETCH_MIN_REST], rest_len[rest_len > STRETCH_MIN_REST]
    feet = [leg["foot"] for leg in setup["legs"]]
    pads = {foot: np.nonzero(dom == names.index(foot))[0] for foot in feet}
    meshes = [body]
    scene = bpy.context.scene
    for clip in GATE_CLIPS:
        spec = char["animations"][clip]
        creature_rig.show_action(rig, bpy.data.actions[spec["action"]])
        for k, frame in enumerate(spec["sample_frames"]):
            scene.frame_set(frame)
            posed = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
            mesh = posed.to_mesh()
            co = np.empty(len(mesh.vertices) * 3)
            mesh.vertices.foreach_get("co", co)
            posed.to_mesh_clear()
            co = co.reshape(-1, 3)
            what = f"{clip} {spec['frame_semantics'][k]}"
            for leg, foot in zip(setup["legs"], feet):
                planted = rig.pose.bones[leg["ik"]].location[2] <= -setup["pad_float"][_limb(leg)] + 1e-6
                low = float(co[pads[foot], 2].min())
                if planted and abs(low) > FOOT_EPS:
                    faults.append(f"{what}: {foot} planted but its pad stands at {low:+.3f} m")
            ratio = np.linalg.norm(co[edges[:, 0]] - co[edges[:, 1]], axis=1) / rest_len
            worst = int(ratio.argmax())
            torn = int((ratio > STRETCH_MAX).sum())
            a = int(edges[worst, 0])
            print("CHECK stretch", what, f"max {ratio[worst]:.2f}", names[dom[a]], [round(float(v), 3) for v in rest[a]],
                  torn, "edges over", STRETCH_MAX)
            if torn:
                note = (f"{what}: {torn} edges stretched over {STRETCH_MAX}x, worst {ratio[worst]:.2f}x at "
                        f"{names[dom[a]]} {[round(float(v), 3) for v in rest[a]]}")
                if clip == "stance":
                    faults.append(note)
                else:
                    print("WARN", note)
            height, part = creature_ground.lowest(meshes)
            print("CHECK pose", what, f"lowest {height:+.3f}", part)
            if height < -GROUND_EPS:
                faults.append(f"{what}: {part} {height:.3f} m below the ground")
    return faults


def _limb(leg: dict) -> str:
    """FL, FR, HL or HR of a rig_setup.legs entry (its IK control IK_LEG_<F|H>.<L|R>)."""
    end, side = leg["ik"].split("_")[-1].split(".")
    return end + side


if __name__ == "__main__":
    found = check(sys.argv[sys.argv.index("--") + 1])
    for fault in found:
        print("FAULT", fault)
    print("RIG_CHECK", len(found), "faults")
    sys.exit(1 if found else 0)
