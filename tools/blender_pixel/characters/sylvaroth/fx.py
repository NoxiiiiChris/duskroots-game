"""Sylvaroth's self-modelled effects (runs inside Blender; geometry in fx_meshes.py, objects, rigs and keys in
creature_fx.py, materials in fx_materials.py).

Sizes in master metres (the figure stands ~2.67 m in the master). Every effect group stays within the
character.json "fx_triangles" budget (user 2026-09-30: 5-10k triangles per group). Rigged where the motion
needs it: root spikes (a bone chain that curls and sways), the shockwave (one bone per ground slab, a ring
bone that widens), the mound's roots, leaves (stem and tip flutter) and the swipe trails (a chain from the
head, so the tail unrolls). Rocks, thorns, spores and the pulse ring are rigid.

What is torn out of the ground (the spikes' ground clumps, the shockwave's slabs, the debris) wears the
ground's texture and keeps it as it moves; ground that stays in place (the shockwave's cracked ring, the
heaving mound) samples the ground where it is (user 2026-09-30). His own roots, thorns, spores, leaves,
trails and the pulse keep his bark, leaf and glow.
"""
from __future__ import annotations

import numpy as np

import creature_fx as cf
import fx_materials as fxm
import fx_meshes as fm
from creature_fx import FxModel

SPIKES = 5            # root spikes breaking out in a line in front of him
SPIKE_HEIGHT = (0.9, 1.1, 1.3, 1.5, 1.7)
SPIKE_RADIUS = (0.2, 0.22, 0.24, 0.26, 0.28)
SPIKE_BONES = 4
SHOCK_RADIUS = 0.5    # the shockwave's rest radius; clips widen it with the ring bone and the slab bones
SHOCK_SLABS = 16
SLAB_BONE_SPAN = (0.85, 1.15)  # a slab bone runs radially over this share of its slab's ring radius
PULSE_RADIUS = 1.0
MOUND_RADIUS = 1.05
MOUND_HEIGHT = 0.36
MOUND_ROOTS = 4
ROOT_BONES = 3
CONTROL_BONE_LENGTH = 0.3  # the upright ring / base control bones (m master)
DEBRIS = 8            # ground chunks; the first DEBRIS_FINE are the detailed large ones
DEBRIS_FINE = 4
DEBRIS_SIZE = (0.085, 0.06)
DEBRIS_STRETCH = (1.2, 1.0, 0.85)
THORNS = 8
THORN_RADIUS = 0.055  # thick enough to stay 2-3 px wide in the sprite
THORN_LENGTH = 0.62
SPORES = 8
SPORE_RADIUS = 0.08
LEAVES = 12
LEAF_LENGTH = 0.16
LEAF_WIDTH = 0.09
LEAF_BONES = ("Stem", "Tip")
ARC_RADIUS = 1.25     # swipe trail (m master), centred on the facing
ARC_DEG = 150
ARC_WIDTH = 0.34
ARC_THICKNESS = 0.05
ARC_BONES = 6


def _numbered(prefix: str, count: int) -> list[str]:
    return [f"{prefix}_{i + 1}" for i in range(count)]


SPIKE_NAMES = _numbered("Spike", SPIKES)
DEBRIS_NAMES = _numbered("Debris", DEBRIS)
THORN_NAMES = _numbered("Thorn", THORNS)
SPORE_NAMES = _numbered("Spore", SPORES)
LEAF_NAMES = _numbered("Leaf", LEAVES)
SPIKE_BONE_NAMES = [f"B{i + 1}" for i in range(SPIKE_BONES)]
SLAB_BONE_NAMES = _numbered("Slab", SHOCK_SLABS)
ARC_BONE_NAMES = [f"A{i + 1}" for i in range(ARC_BONES)]   # A1 at the head
ROOT_BONE_NAMES = [[f"Root{j + 1}_{i + 1}" for i in range(ROOT_BONES)] for j in range(MOUND_ROOTS)]


def _chain(points: np.ndarray, names: list[str], part: int, parent: str | None = None) -> list:
    """One bone per name following a polyline (evenly by point index), each parented to the one before."""
    if len(names) > len(points) - 1:
        raise ValueError(f"{len(names)} bones need at least {len(names) + 1} points, got {len(points)}")
    idx = np.linspace(0, len(points) - 1, len(names) + 1).round().astype(int)
    bones = []
    for i, name in enumerate(names):
        head, tail = points[idx[i]], points[idx[i + 1]]
        if np.linalg.norm(np.asarray(tail) - np.asarray(head)) < 1e-6:
            raise ValueError(f"bone {name} has no length")
        bones.append((name, tuple(head), tuple(tail), bones[-1][0] if bones else parent, part))
    return bones


def _control(name: str, part: int) -> tuple:
    return (name, (0.0, 0.0, 0.0), (0.0, 0.0, CONTROL_BONE_LENGTH), None, part)


def build(char: dict, root) -> dict[str, int]:
    """Every Sylvaroth FX object and the ground mask; returns the triangles per effect group."""
    bark, leaf = (fxm.flat_material(char, b) for b in ("bark", "leaf"))
    glow = fxm.glow_material(char)
    ground = fxm.ground_material(char)
    groups: dict[str, list[FxModel]] = {}

    def add(group: str, name: str, model: FxModel) -> None:
        cf.add_object(char, name, model, root)
        groups.setdefault(group, []).append(model)

    for i, name in enumerate(SPIKE_NAMES):
        geo = fm.Geo()
        spine = fm.root_spike(geo, SPIKE_HEIGHT[i], SPIKE_RADIUS[i], seed=11 + i)
        add("root spikes", name, FxModel(geo, [bark, glow, ground], _chain(spine, SPIKE_BONE_NAMES, 0)))

    geo = fm.Geo()
    slabs = fm.shock_ring(geo, SHOCK_RADIUS, SHOCK_SLABS, seed=5)
    bones = [_control("Ring", 0)]
    for k, (ang, rr) in enumerate(slabs):
        d = np.array((np.cos(ang), np.sin(ang), 0.0))
        bones.append((SLAB_BONE_NAMES[k], tuple(d * rr * SLAB_BONE_SPAN[0]), tuple(d * rr * SLAB_BONE_SPAN[1]),
                      None, k + 1))
    add("shockwave", "Shockwave", FxModel(geo, [ground, glow], bones, live_parts=frozenset({0})))

    geo = fm.Geo()
    fm.energy_ring(geo, PULSE_RADIUS)
    add("resonance pulse", "Pulse", FxModel(geo, [leaf, glow]))

    geo = fm.Geo()
    paths = fm.earth_mound(geo, MOUND_RADIUS, MOUND_HEIGHT, seed=9, roots=MOUND_ROOTS)
    bones = [_control("Base", 0)]
    for j, path in enumerate(paths):
        bones += _chain(path, ROOT_BONE_NAMES[j], j + 1, "Base")
    add("earth mound", "Mound", FxModel(geo, [ground, glow, bark], bones, live_parts=frozenset({0})))

    for i, name in enumerate(DEBRIS_NAMES):
        geo = fm.Geo()
        fine = i < DEBRIS_FINE
        fm.rock_part(geo, DEBRIS_SIZE[0 if fine else 1], 3 if fine else 2, 40 + i, (0.0, 0.0, 0.0), 0,
                     stretch=DEBRIS_STRETCH)
        add("debris", name, FxModel(geo, [ground]))

    for i, name in enumerate(THORN_NAMES):
        geo = fm.Geo()
        fm.thorn(geo, THORN_LENGTH, THORN_RADIUS, seed=60 + i)
        add("thorns", name, FxModel(geo, [bark, glow]))

    for i, name in enumerate(SPORE_NAMES):
        geo = fm.Geo()
        fm.spore(geo, SPORE_RADIUS * (1.0 + 0.2 * (i % 3)), seed=80 + i)
        add("spores", name, FxModel(geo, [leaf, glow]))

    for i, name in enumerate(LEAF_NAMES):
        geo = fm.Geo()
        midrib = fm.leaf(geo, LEAF_LENGTH, LEAF_WIDTH, seed=100 + i)
        add("leaves", name, FxModel(geo, [leaf], _chain(midrib, list(LEAF_BONES), 0)))

    for side in ("L", "R"):
        geo = fm.Geo()
        centre = fm.slash_blade(geo, ARC_RADIUS, ARC_DEG, ARC_WIDTH, ARC_THICKNESS, seed=7 if side == "L" else 8)
        # the chain runs from the head back to the tail, so scaling a bone collapses only the tail behind it
        add("swipe trails", f"Arc_{side}", FxModel(geo, [leaf, glow], _chain(centre[::-1], ARC_BONE_NAMES, 0)))

    cf.add_ground_mask(char)
    counts = cf.check_budget(char, groups)
    print("FX_TRIANGLES", counts)
    return counts
