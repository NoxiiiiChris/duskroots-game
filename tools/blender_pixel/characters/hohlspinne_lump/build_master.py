"""Hohlspinne web lump master (runs inside Blender): the lump of thread the Hohlspinne flings from its
spinnerets (user 2026-10-09: it slows the player for 2 s; its own small Blender object like the ice shard).

    Blender --background --factory-startup --python tools/blender_pixel/characters/hohlspinne_lump/build_master.py

A lumpy ball of wound silk with thread wraps round it and loose threads trailing behind; it flies toward -Y,
turns about its flight and its loose ends wave. Modelled from triangles and built by creature_thrown.py (lit
and coloured like the spider, in its mark key ramp); rendered and exported by the usual tools.
"""
import json
import math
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
CORE, SILK, THREAD = 0, 1, 2        # material slots (fx_bands "core", "silk", "thread": dark to light)
BALL = 0.11                         # m: the ball's radius (about 16 px across)
BALL_STRETCH = (1.0, 1.12, 0.94)    # a little longer along its flight
BALL_LUMPS = 0.1                    # shallow: the wraps stand proud of the core all round
WRAPS = 10                          # threads wound round it like a ball of yarn: the dark core shows between them
WRAP_TILT, WRAP_TURN = 67.0, 137.5  # deg from one wrap to the next (about X, about Z): they cross everywhere
WRAP_RADIUS = 1.05                  # of the ball's radius: the wraps lie on its lumps
WRAP_THICK = 0.022                  # m: a wrap shows as a line of two pixels
WRAP_POINTS = 18
# the loose silk behind it: (x, z) on the ball's back, sideways lean deg, radius at the ball / at the tip, length.
# A thread under three pixels renders as outline only, so the tail is one thick tapering strand and two thin ones.
STRANDS = ((0.0, 0.0, 0.0, 0.06, 0.014, 0.32), (0.05, 0.035, 24.0, 0.026, 0.01, 0.24),
           (-0.05, -0.025, -20.0, 0.026, 0.01, 0.22))
STRAND_WAVE = 0.035                 # m its middle swings out of line
STRAND_WAVES = 1.5                  # half waves along a strand
STRAND_PHASE = 1.7                  # rad from one strand's wave to the next one's
STRAND_ROOT = 0.7                   # of the ball's radius: where the strands leave its back
STRAND_SAG = 0.03                   # m a strand's tip hangs below its root
BALL_SEED, BALL_LEVEL = 11, 2       # the ball's lumps; icosphere level (320 triangles)
SPIN_HALF = 0.06                    # m: half the spin bone's length along the flight
STRAND_POINTS = 9
SPIN_STEP = 90.0                    # deg the lump turns about its flight from pose to pose
SWING = (16.0, 12.0)                # deg a loose thread swings sideways / up and down
SPIN_BONE = "SPIN"
POSES = 4


def _wrap(tilt: float, turn: float) -> list[np.ndarray]:
    """A ring round the ball, tilted and turned (degrees)."""
    ct, st, cz, sz = (math.cos(math.radians(tilt)), math.sin(math.radians(tilt)),
                      math.cos(math.radians(turn)), math.sin(math.radians(turn)))
    ring = []
    for k in range(WRAP_POINTS):
        a = fm.TAU * k / WRAP_POINTS
        x, y, z = math.cos(a), math.sin(a) * ct, math.sin(a) * st
        point = np.array((x * cz - y * sz, x * sz + y * cz, z)) * BALL * WRAP_RADIUS
        ring.append(point * np.array(BALL_STRETCH))
    return ring


def _strand(x: float, z: float, lean: float, length: float, phase: float) -> list[np.ndarray]:
    """A loose thread from the ball's back (+Y), leaning sideways, with a soft wave."""
    start = np.array((x, BALL * STRAND_ROOT, z))
    along = np.array((math.sin(math.radians(lean)), math.cos(math.radians(lean)), 0.0))
    side = np.array((along[1], -along[0], 0.0))
    return [start + along * length * u + side * STRAND_WAVE * math.sin(math.pi * STRAND_WAVES * u + phase) * u
            + np.array((0.0, 0.0, -STRAND_SAG * u * u)) for u in np.linspace(0.0, 1.0, STRAND_POINTS)]


def model() -> FxModel:
    geo = fm.Geo()
    verts, tris = fm.faceted_rock(BALL, BALL_LEVEL, seed=BALL_SEED, stretch=BALL_STRETCH, facets=0,
                                  lumps=BALL_LUMPS)
    geo.mesh_part(verts, tris, CORE, fm.SMOOTH, 0)
    for k in range(WRAPS):
        fm.tube(geo, _wrap(WRAP_TILT * k, WRAP_TURN * k), lambda u: WRAP_THICK, 5, part=0,
                mat=lambda u, a, k=k: THREAD if k % 2 else SILK, closed=True)
    bones = [(SPIN_BONE, (0.0, SPIN_HALF, 0.0), (0.0, -SPIN_HALF, 0.0), None, 0)]
    for k, (x, z, lean, thick, thin, length) in enumerate(STRANDS):
        path = _strand(x, z, lean, length, phase=STRAND_PHASE * k)
        fm.tube(geo, path, lambda u, thick=thick, thin=thin: thick + (thin - thick) * u, 6, part=1 + k,
                mat=lambda u, a: THREAD, cap=False)
        bones.append((f"STRAND_{k}", tuple(path[0]), tuple(path[-1]), SPIN_BONE, 1 + k))
    return FxModel(geo, ["core", "silk", "thread"], bones)


def fly() -> list[dict]:
    """The lump a quarter turn further per pose, its loose threads swinging one after the other."""
    poses = []
    for i in range(POSES):
        pose = {SPIN_BONE: {"rot": (0.0, SPIN_STEP * i, 0.0)}}
        for k in range(len(STRANDS)):
            a = fm.TAU * (i / POSES + k / len(STRANDS))
            pose[f"STRAND_{k}"] = {"rot": (SWING[1] * math.cos(a), 0.0, SWING[0] * math.sin(a))}
        poses.append(pose)
    return poses


if __name__ == "__main__":
    print("THROWN_BUILD", json.dumps(creature_thrown.build(HERE, model(), {CHAR["animations"]["fly"]["action"]: fly()})))
