"""The Firnhauer's self-modelled effects (runs inside Blender; geometry in fx_meshes.py, objects, rigs and keys in
creature_fx.py, materials in fx_materials.py, the motions per key pose in fx_clips.py). The calf builds the
snow shower's snow at its size (scale).

Sizes in master metres for the adult (2.6 m at the shoulder; 1.69 master m per game m), large enough to read at
the mob density (the first renders' pieces were lost in a few pixels, 2026-10-29). Rigged only where the
motion needs it: the stomp's shockwave (a ring bone that widens, a bone per snow slab). What is torn out of the
ground (clumps, the slabs, the spikes' foot clumps, the crack star's heaved ring) wears the ground's texture;
the shockwave's cracked ring and the crack star sample the ground where they lie. The ice (spikes, splinters,
crystals, the crust) renders in the "ice" marker band and wears its look colour in the post, its alternate
facets and every crack glow in the energy band; carried snow is the "snow" band, the frost cloud and the snow
powder are soft ("frost", "powder"; character.json fx_looks / fx_soft), the snow dust takes the ground's dust
tone (fx_ground dust).
"""
from __future__ import annotations

import math

import numpy as np

import creature_fx as cf
import fx_clips as fc
import fx_materials as fxm
import fx_meshes as fm
from creature_fx import FxModel

CLUMP_SIZE = (0.32, 0.22)       # the first CLUMP_FINE clumps are the large detailed ones
CLUMP_FINE = 4
CLUMP_STRETCH = (1.2, 1.0, 0.8)
DUST_RADIUS = 0.8
CRACK_RADIUS = 1.6
CRACK_RAYS = 9
SPIKE_RADIUS = (0.24, 0.27, 0.3, 0.33, 0.36)
SPLINTER_LENGTH, SPLINTER_RADIUS = 0.45, 0.1
FROST_RADIUS = 0.75
GLINT_LENGTH, GLINT_RADIUS = 0.2, 0.055
CRUST_RADIUS = 2.0
SNOW_SIZE = (0.2, 0.15)         # the first SNOW_FINE balls are the larger ones
SNOW_FINE = 4
POWDER_RADIUS = 0.7
SLAB_BONE_SPAN = (0.85, 1.15)   # a slab bone runs radially over this share of its slab's ring radius
CONTROL_BONE_LENGTH = 0.3


def build(char: dict, root, scale: float = 1.0, clips: tuple | None = None) -> dict[str, int]:
    """Every FX object the given clips use (all of fx_clips.CLIPS by default) at `scale` of the adult's size,
    and the ground mask; returns the triangles per effect group."""
    clips = clips or tuple(fc.CLIPS)
    wanted = {name for clip in clips for name in fc.CLIPS[clip][1]}
    ice, snow, frost, powder, dust = (fxm.flat_material(char, b) for b in ("ice", "snow", "frost", "powder", "dust"))
    glow = fxm.glow_material(char)
    ground = fxm.ground_material(char) if char.get("fx_ground") else None
    groups: dict[str, list[FxModel]] = {}

    def add(group: str, name: str, model: FxModel) -> None:
        if name in wanted:
            cf.add_object(char, name, model, root)
            groups.setdefault(group, []).append(model)

    if fc.SHOCK in wanted:
        geo = fm.Geo()
        slabs = fm.shock_ring(geo, fc.SHOCK_REST * scale, fc.SHOCK_SLABS, seed=5)
        bones = [(fc.RING_BONE, (0.0, 0.0, 0.0), (0.0, 0.0, CONTROL_BONE_LENGTH * scale), None, 0)]
        for k, (ang, rr) in enumerate(slabs):
            d = np.array((math.cos(ang), math.sin(ang), 0.0))
            bones.append((fc.SLAB_BONES[k], tuple(d * rr * SLAB_BONE_SPAN[0]), tuple(d * rr * SLAB_BONE_SPAN[1]),
                          None, k + 1))
        add("shockwave", fc.SHOCK, FxModel(geo, [ground, glow], bones, live_parts=frozenset({0})))
    geo = fm.Geo()
    fm.crack_star(geo, CRACK_RADIUS * scale, CRACK_RAYS, seed=21)
    add("crack star", fc.CRACK, FxModel(geo, [ground, glow], live_parts=frozenset({0})))
    for i, name in enumerate(fc.CLUMPS):
        geo = fm.Geo()
        fine = i < CLUMP_FINE
        fm.rock_part(geo, CLUMP_SIZE[0 if fine else 1] * scale, 3 if fine else 2, 40 + i, (0.0, 0.0, 0.0), 0,
                     stretch=CLUMP_STRETCH)
        add("clumps", name, FxModel(geo, [ground]))
    for i, name in enumerate(fc.DUST):
        geo = fm.Geo()
        fm.dust_puff(geo, DUST_RADIUS * scale, seed=60 + i)
        add("snow dust", name, FxModel(geo, [dust]))
    for i, name in enumerate(fc.SPIKES):
        geo = fm.Geo()
        fm.ice_spike(geo, fc.SPIKE_HEIGHTS[i] * scale, SPIKE_RADIUS[i] * scale, seed=70 + i)
        add("ice spikes", name, FxModel(geo, [ice, glow, ground]))
    for i, name in enumerate(fc.SPLINTERS):
        geo = fm.Geo()
        fm.crystal_shard(geo, SPLINTER_LENGTH * scale * (0.8 + 0.2 * (i % 3)), SPLINTER_RADIUS * scale, seed=80 + i)
        add("splinters", name, FxModel(geo, [ice, glow]))
    for i, name in enumerate(fc.FROST):
        geo = fm.Geo()
        fm.dust_puff(geo, FROST_RADIUS * scale, seed=100 + i)
        add("frost cloud", name, FxModel(geo, [frost]))
    for i, name in enumerate(fc.GLINTS):
        geo = fm.Geo()
        fm.crystal_shard(geo, GLINT_LENGTH * scale, GLINT_RADIUS * scale, seed=120 + i)
        add("frost crystals", name, FxModel(geo, [ice, glow]))
    geo = fm.Geo()
    fm.frost_sheet(geo, CRUST_RADIUS * scale, seed=31)
    add("ice crust", fc.CRUST, FxModel(geo, [ice, glow]))
    for i, name in enumerate(fc.SNOW):
        geo = fm.Geo()
        fine = i < SNOW_FINE
        fm.rock_part(geo, SNOW_SIZE[0 if fine else 1] * scale, 2, 140 + i, (0.0, 0.0, 0.0), 0, facets=5)
        add("snow", name, FxModel(geo, [snow]))
    for i, name in enumerate(fc.POWDER):
        geo = fm.Geo()
        fm.dust_puff(geo, POWDER_RADIUS * scale, seed=160 + i)
        add("snow powder", name, FxModel(geo, [powder]))
    cf.add_ground_mask(char)
    counts = cf.check_budget(char, groups)
    print("FX_TRIANGLES", counts)
    return counts

