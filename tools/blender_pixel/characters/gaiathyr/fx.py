"""Gaiathyr's self-modelled effects (runs inside Blender; geometry in fx_meshes.py, objects, rigs and keys in
creature_fx.py, materials in fx_materials.py, names and sizes in fx_layout.py).

What is torn out of the ground wears the ground and keeps its texture as it moves: debris, the shockwave's
slabs, the boulder, the slabs of the rock shell, the rubble at a column's foot; ground that stays in place
(the shockwave's cracked ring, the mound, the crack stars) samples the ground where it is. Dust clouds are
flat-shaded lumps in a marker colour that the pixel post turns into the ground's own dust tone
(character.json fx_ground "dust"). His own matter keeps its materials: basalt columns, amber crystal shards,
stone chips, and the amber glow of seams, cracks and the light ring.

No polygon limit (user 2026-10-02), built efficiently: about 25k triangles for all effect objects together,
most of them in the shockwave ring, the mound and the light ring. Only the shockwave is rigged (a ring bone
that widens, one bone per slab); everything else moves as a whole.
"""
from __future__ import annotations

import bpy
import numpy as np

import creature_fx as cf
import fx_layout as fxl
import fx_materials as fxm
import fx_meshes as fm
from clip_motion import varied
from creature_fx import FxModel

CONTROL_BONE_LENGTH = 0.3       # the upright ring control bone (m master)
SLAB_BONE_SPAN = (0.85, 1.15)   # a slab bone runs radially over this share of its slab's ring radius
DEBRIS_SIZE = (0.2, 0.12)       # the large detailed chunks and the small ones
DEBRIS_STRETCH = (1.2, 1.0, 0.85)
CRACK_RAYS = 9
BOULDER_STRETCH, BOULDER_FACETS = (1.15, 1.0, 0.9), 9
CHIP_STRETCH, CHIP_FACETS = (1.3, 1.0, 0.7), 5
CHIP_SIZES = (0.8, 1.2)         # the chips' sizes by turns (shares of fx_layout.CHIP_SIZE)
# every object's own random shape: its group's seed plus its number in the group
SEEDS = {"mound": 9, "shock": 5, "crack": 20, "debris": 40, "boulder": 77, "plate": 90, "dust": 110, "pillar": 130,
         "shard": 150, "chip": 170}


def build(char: dict, root: bpy.types.Object) -> dict[str, int]:
    """Every Gaiathyr FX object and the ground mask; returns the triangles per effect group."""
    basalt, crystal, stone, dust = (fxm.flat_material(char, b) for b in ("basalt", "crystal", "stone", "dust"))
    glow = fxm.glow_material(char)
    ground = fxm.ground_material(char)
    groups: dict[str, list[FxModel]] = {}

    def add(group: str, name: str, model: FxModel) -> None:
        cf.add_object(char, name, model, root)
        groups.setdefault(group, []).append(model)

    for i, name in enumerate(fxl.DEBRIS_NAMES):
        geo = fm.Geo()
        large = i < fxl.DEBRIS_LARGE
        fm.rock_part(geo, DEBRIS_SIZE[0 if large else 1], 2 if large else 1, SEEDS["debris"] + i, (0.0, 0.0, 0.0), 0,
                     stretch=DEBRIS_STRETCH)
        add("debris", name, FxModel(geo, [ground]))

    geo = fm.Geo()
    slabs = fm.shock_ring(geo, fxl.SHOCK_RADIUS, fxl.SHOCK_SLABS, seed=SEEDS["shock"])
    bones = [(fxl.RING_BONE, (0.0, 0.0, 0.0), (0.0, 0.0, CONTROL_BONE_LENGTH), None, 0)]
    for k, (ang, rr) in enumerate(slabs):
        d = np.array((np.cos(ang), np.sin(ang), 0.0))
        bones.append((fxl.SLAB_BONE_NAMES[k], tuple(d * rr * SLAB_BONE_SPAN[0]), tuple(d * rr * SLAB_BONE_SPAN[1]),
                      None, k + 1))
    add("shockwave", fxl.SHOCKWAVE, FxModel(geo, [ground, glow], bones, live_parts=frozenset({0})))

    geo = fm.Geo()
    fm.earth_mound(geo, fxl.MOUND_RADIUS, fxl.MOUND_HEIGHT, seed=SEEDS["mound"], roots=0)
    add("mound", fxl.MOUND, FxModel(geo, [ground], live_parts=frozenset({0})))

    for i, name in enumerate(fxl.CRACK_NAMES):
        geo = fm.Geo()
        fm.crack_star(geo, fxl.CRACK_RADIUS, CRACK_RAYS, seed=SEEDS["crack"] + i)
        add("crack stars", name, FxModel(geo, [ground, glow], live_parts=frozenset({0})))

    geo = fm.Geo()
    fm.rock_part(geo, fxl.BOULDER_SIZE, 3, SEEDS["boulder"], (0.0, 0.0, 0.0), 0, stretch=BOULDER_STRETCH,
                 facets=BOULDER_FACETS)
    add("boulder", fxl.BOULDER, FxModel(geo, [ground]))

    for i, name in enumerate(fxl.PLATE_NAMES):
        geo = fm.Geo()
        fm.ground_slab(geo, fxl.PLATE_SIZE[0], fxl.PLATE_SIZE[1], fxl.PLATE_SIZE[2], seed=SEEDS["plate"] + i)
        add("shell plates", name, FxModel(geo, [ground]))

    for i, name in enumerate(fxl.DUST_NAMES):
        geo = fm.Geo()
        fm.dust_puff(geo, fxl.DUST_RADIUS, seed=SEEDS["dust"] + i)
        add("dust", name, FxModel(geo, [dust]))

    for i, name in enumerate(fxl.PILLAR_NAMES):
        geo = fm.Geo()
        fm.basalt_column(geo, fxl.PILLAR_HEIGHT[i], fxl.PILLAR_RADIUS[i], seed=SEEDS["pillar"] + i)
        add("basalt columns", name, FxModel(geo, [basalt, glow, ground]))

    for i, name in enumerate(fxl.SHARD_NAMES):
        geo = fm.Geo()
        fm.crystal_shard(geo, fxl.SHARD_LENGTH * varied(i), fxl.SHARD_RADIUS, seed=SEEDS["shard"] + i)
        add("crystal shards", name, FxModel(geo, [crystal, glow]))

    geo = fm.Geo()
    fm.energy_ring(geo, fxl.PULSE_RADIUS, fxl.PULSE_THICKNESS)
    add("light ring", fxl.PULSE, FxModel(geo, [crystal, glow]))

    for i, name in enumerate(fxl.CHIP_NAMES):
        geo = fm.Geo()
        fm.rock_part(geo, fxl.CHIP_SIZE * CHIP_SIZES[i % len(CHIP_SIZES)], 1, SEEDS["chip"] + i, (0.0, 0.0, 0.0), 0,
                     stretch=CHIP_STRETCH, facets=CHIP_FACETS)
        add("stone chips", name, FxModel(geo, [stone]))

    cf.add_ground_mask(char)
    counts = cf.check_budget(char, groups)
    print("FX_TRIANGLES", counts, "total", sum(counts.values()))
    return counts
