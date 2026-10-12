"""Erzknacker rock splinter master (runs inside Blender): the splinters its ground slam throws around it (user
2026-10-09: a self-modelled effect; the dust is the game's, in the ground's colour).

    Blender --background --factory-startup --python tools/blender_pixel/characters/erzknacker_splinter/build_master.py

Three faceted splinters of rock in one master, each on its own bone and shown by its own clip (fly_a, fly_b,
fly_c: the other two are scaled away), so the game throws a mix. Each tumbles a quarter turn per pose.
Modelled from triangles and built by creature_thrown.py (lit and coloured like the beetle, in its stone
ramp); rendered and exported by the usual tools.
"""
import json
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
sys.path.insert(0, str(TOOLS))
import creature_thrown  # noqa: E402
import fx_meshes as fm  # noqa: E402
from creature_fx import FxModel  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())
ROCK, BREAK = 0, 1      # material slots (fx_bands "rock", "break": the fresh fracture, one tone lighter)
# name: (size m, stretch (x, y along its flight, z), seed, facets, tumble = quarter turns per pose about (x, y, z))
SPLINTERS = {
    "a": (0.1, (0.5, 1.55, 0.42), 5, 9, (1, 0, 2)),          # a long shard (0.31 m)
    "b": (0.09, (0.8, 1.15, 0.6), 23, 8, (2, 1, 0)),         # a chunk (0.21 m)
    "c": (0.065, (0.42, 1.7, 0.36), 41, 10, (1, 2, 0)),      # a thin sliver (0.22 m)
}
ROCK_LEVEL = 1          # icosphere level: 80 triangles, coarse facets
ROCK_LUMPS = 0.22       # how far a splinter's surface bulges and dents
FLAT_EPS = 1e-12        # a degenerate triangle's normal is not divided by zero
BREAK_UP = 0.55         # facets whose normal points this far along the splinter's length show the fracture
HIDDEN = (0.0, 0.0, 0.0)
QUARTER = 90.0
POSES = 4
BONE_HALF = 0.05        # m: half a bone's length along the flight


def model() -> FxModel:
    geo = fm.Geo()
    bones = []
    for part, (name, (size, stretch, seed, facets, _)) in enumerate(SPLINTERS.items()):
        verts, tris = fm.faceted_rock(size, ROCK_LEVEL, seed, stretch, facets, lumps=ROCK_LUMPS)
        base = len(geo.verts)
        for v in verts:
            geo.vert(v, part)
        for a, b, c in tris:
            normal = np.cross(verts[b] - verts[a], verts[c] - verts[a])
            along = abs(normal[1]) / max(float(np.linalg.norm(normal)), FLAT_EPS)
            geo.tri(base + a, base + b, base + c, BREAK if along > BREAK_UP else ROCK, fm.FLAT)
        bones.append((name.upper(), (0.0, BONE_HALF, 0.0), (0.0, -BONE_HALF, 0.0), None, part))
    return FxModel(geo, ["rock", "break"], bones)


def fly(shown: str) -> list[dict]:
    """Splinter `shown` tumbling (its quarter turns per pose close the loop), the others scaled away ("_fixed":
    keyed as written, the pose style would clamp a zero scale)."""
    turns = SPLINTERS[shown][4]
    return [{"_fixed": True,
             **{name.upper(): ({"rot": tuple(QUARTER * t * i for t in turns)} if name == shown else {"scale": HIDDEN})
                for name in SPLINTERS}} for i in range(POSES)]


if __name__ == "__main__":
    clips = {CHAR["animations"][f"fly_{name}"]["action"]: fly(name) for name in SPLINTERS}
    print("THROWN_BUILD", json.dumps(creature_thrown.build(HERE, model(), clips)))
