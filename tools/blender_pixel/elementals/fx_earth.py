"""The earth elemental's effect objects (runs inside Blender; geometry in fx_meshes.py, objects, rigs and
keys in creature_fx.py, materials in fx_materials.py, names and sizes in fx_earth_motion.py).

Modelled from triangles (user 2026-09-30). What is torn out of the ground wears the ground and keeps its
texture as it moves (debris, the shock ring's slabs, the shell's slabs, the rubble at a column's foot);
ground that stays in place samples the ground where it is (the shock ring, the crack stars). Dust
clouds are lumps in a marker colour that the post turns into the ground's dust tone. Its own matter:
the columns' rock, amber splinters, glowing seams and the pulse.
"""
from __future__ import annotations

import bpy
import numpy as np

import creature_fx as cf
import fx_materials as fxm
import fx_meshes as fm
from creature_fx import FxModel
from elementals import fx_earth_motion as fx

CONTROL_BONE = 0.3              # the upright ring control bone (m master)
SLAB_BONE_SPAN = (0.85, 1.15)   # a slab bone runs radially over this share of its slab's ring radius
DEBRIS_STRETCH = (1.2, 1.0, 0.85)
CRACK_RAYS = 7
# The rock column: a shaft broken into segments (each a little narrower and turned, so every joint is a
# ledge with a lit edge over a dark gap), rust layers as thin bands, shorter shafts crowding round its
# foot, amber crystals growing out of it, rubble of the ground at its foot.
COLUMN_SEGMENTS = (0.34, 0.27, 0.22, 0.17)     # the main shaft's segments as shares of its height, from the foot
COLUMN_TAPER, COLUMN_TURN = 0.9, 0.22           # each segment's width against the one below; its turn (radians)
JOINT_GAP, JOINT_INSET = 0.018, 0.82            # the dark gap between two segments (share of the height), its width
RUST_BAND, RUST_PROUD = 0.03, 1.05              # a rust layer's height (share of the height) and how far it stands out
SIDE_SHAFTS = ((0.6, 0.55), (2.5, 0.42), (4.4, 0.66))      # (angle, height share) of the shafts round the foot
COLUMN_CRYSTALS = ((1.2, 0.62, 0.3, 50.0), (3.6, 0.8, 0.24, 40.0), (5.3, 0.4, 0.2, 58.0), (0.2, 1.0, 0.27, 12.0))   # angle, height share, length share, lean
COLUMN_RUBBLE = 5
ROCK, GLOW, GROUND, RUST, AMBER = range(5)
SEEDS = {"shock": 4, "crack": 21, "debris": 43, "plate": 91, "dust": 113, "column": 131, "shard": 151}


def _shaft(geo: fm.Geo, rng, at: tuple, radius: float, height: float, segments: tuple, turn: float) -> None:
    """A shaft of stacked six-sided segments with dark gaps and rust bands between them."""
    z, total = at[2], sum(segments)
    for index, share in enumerate(segments):
        tall = height * share / total
        last = index == len(segments) - 1
        slant = tuple(rng.uniform(-0.3, 0.3, size=2)) if last else tuple(rng.uniform(-0.06, 0.06, size=2))
        off = (at[0] + rng.uniform(-0.06, 0.06) * radius, at[1] + rng.uniform(-0.06, 0.06) * radius, z)
        fm._prism(geo, off, radius, tall - JOINT_GAP * height, turn, slant, ROCK, 0)
        if not last:
            fm._prism(geo, (off[0], off[1], z + tall - JOINT_GAP * height * 1.5), radius * JOINT_INSET, JOINT_GAP * height * 2.0, turn, (0.0, 0.0), ROCK, 0)
        if index % 2 == 0 and not last:
            fm._prism(geo, (off[0], off[1], z + tall * 0.45), radius * RUST_PROUD, RUST_BAND * height, turn, (0.0, 0.0), RUST, 0)
        z += tall
        radius *= COLUMN_TAPER
        turn += COLUMN_TURN


def rock_column(geo: fm.Geo, height: float, radius: float, seed: int) -> None:
    """The earth elemental's rock column (see the constants above). Materials: rock, glow, ground, rust, amber."""
    rng = np.random.default_rng(seed)
    turn = rng.uniform(0.0, fm.TAU / 6.0)
    _shaft(geo, rng, (0.0, 0.0, 0.0), radius * 0.6, height, COLUMN_SEGMENTS, turn)
    for angle, share in SIDE_SHAFTS:
        reach = radius * 0.78
        _shaft(geo, rng, (reach * np.cos(angle), reach * np.sin(angle), 0.0), radius * 0.4, height * share, (0.6, 0.4), angle)
    for angle, at, length, lean in COLUMN_CRYSTALS:
        shard = fm.Geo()
        fm.crystal_shard(shard, height * length, radius * 0.16, seed=seed * 7 + int(angle * 10))
        tilt = np.radians(lean)
        verts = np.asarray(shard.verts)
        out = np.stack([verts[:, 0] * np.cos(tilt) + verts[:, 2] * np.sin(tilt), verts[:, 1], -verts[:, 0] * np.sin(tilt) + verts[:, 2] * np.cos(tilt)], 1)
        out = np.stack([out[:, 0] * np.cos(angle) - out[:, 1] * np.sin(angle), out[:, 0] * np.sin(angle) + out[:, 1] * np.cos(angle), out[:, 2]], 1)
        foot = np.array((radius * 0.42 * np.cos(angle) * (0.0 if at >= 1.0 else 1.0), radius * 0.42 * np.sin(angle) * (0.0 if at >= 1.0 else 1.0), height * at * 0.92))
        for mat in (0, 1):
            tris = [tri for tri, m in zip(shard.tris, shard.mats) if m == mat]
            geo.mesh_part(out + foot, tris, AMBER if mat == 0 else GLOW, fm.FLAT, 0)
    for j in range(COLUMN_RUBBLE):
        angle = fm.TAU * (j + rng.random()) / COLUMN_RUBBLE
        reach = radius * rng.uniform(1.15, 1.4)
        fm.rock_part(geo, radius * rng.uniform(0.2, 0.3), 1, seed * 17 + j, (reach * np.cos(angle), reach * np.sin(angle), 0.03), GROUND, 0,
                     stretch=(1.2, 1.0, 0.7), facets=5)


def build(char: dict, root: bpy.types.Object, metres: float) -> dict[str, int]:
    """Every effect object and the ground mask (`metres` master metres per source metre); returns the
    triangles per group."""
    rock, rust, crystal, dust = (fxm.flat_material(char, band) for band in ("rock", "rust", "crystal", "dust"))
    glow = fxm.glow_material(char)
    ground = fxm.ground_material(char)
    groups: dict[str, list[FxModel]] = {}

    def add(group: str, name: str, model: FxModel) -> None:
        cf.add_object(char, name, model, root)
        groups.setdefault(group, []).append(model)

    for i, name in enumerate(fx.DEBRIS):
        geo = fm.Geo()
        large = i < fx.DEBRIS_LARGE
        fm.rock_part(geo, fx.DEBRIS_SIZE[0 if large else 1] * metres, 2 if large else 1, SEEDS["debris"] + i, (0.0, 0.0, 0.0), 0,
                     stretch=DEBRIS_STRETCH)
        add("debris", name, FxModel(geo, [ground]))

    geo = fm.Geo()
    slabs = fm.shock_ring(geo, fx.SHOCK_RADIUS * metres, fx.SHOCK_SLABS, seed=SEEDS["shock"])
    bones = [(fx.RING_BONE, (0.0, 0.0, 0.0), (0.0, 0.0, CONTROL_BONE), None, 0)]
    for k, (angle, reach) in enumerate(slabs):
        way = np.array((np.cos(angle), np.sin(angle), 0.0))
        bones.append((fx.SLAB_BONES[k], tuple(way * reach * SLAB_BONE_SPAN[0]), tuple(way * reach * SLAB_BONE_SPAN[1]), None, k + 1))
    add("shock ring", fx.SHOCK, FxModel(geo, [ground, glow], bones, live_parts=frozenset({0})))

    for i, name in enumerate(fx.CRACKS):
        geo = fm.Geo()
        fm.crack_star(geo, fx.CRACK_RADIUS * metres, CRACK_RAYS, seed=SEEDS["crack"] + i)
        add("crack stars", name, FxModel(geo, [ground, glow], live_parts=frozenset({0})))

    half, thick, height = (v * metres for v in fx.PLATE_SIZE)
    for i, name in enumerate(fx.PLATES):
        geo = fm.Geo()
        fm.ground_slab(geo, half, thick, height, seed=SEEDS["plate"] + i)
        add("shell slabs", name, FxModel(geo, [ground]))

    for i, name in enumerate(fx.DUST):
        geo = fm.Geo()
        fm.dust_puff(geo, fx.DUST_RADIUS * metres, seed=SEEDS["dust"] + i)
        add("dust", name, FxModel(geo, [dust]))

    geo = fm.Geo()
    rock_column(geo, fx.COLUMN_HEIGHT * metres, fx.COLUMN_RADIUS * metres, seed=SEEDS["column"])
    add("column", fx.COLUMN, FxModel(geo, [rock, glow, ground, rust, crystal]))

    geo = fm.Geo()
    fm.crystal_shard(geo, fx.SHARD_LENGTH * metres, fx.SHARD_RADIUS * metres, seed=SEEDS["shard"])
    add("splinter", fx.SHARD, FxModel(geo, [crystal, glow]))

    geo = fm.Geo()
    fm.energy_ring(geo, fx.PULSE_RADIUS * metres, 1.0)
    add("pulse", fx.PULSE, FxModel(geo, [crystal, glow]))

    cf.add_ground_mask(char)
    counts = cf.check_budget(char, groups)
    print("FX_TRIANGLES", counts, "total", sum(counts.values()))
    return counts
