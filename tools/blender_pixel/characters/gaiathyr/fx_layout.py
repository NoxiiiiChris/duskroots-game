"""Names and sizes of Gaiathyr's effect objects (pure Python), shared by the clips that move them and fx.py,
which builds them. Sizes in master metres (the figure stands ~2.67 m in the master, 0.444 master m per game m).
"""
from __future__ import annotations

from clip_motion import shockwave

GROUND = 0.03                               # effects lying on the ground sit this high above it (no z-fight)


def _numbered(prefix: str, count: int) -> list[str]:
    return [f"{prefix}_{i + 1}" for i in range(count)]


# torn out of the ground (they wear it)
DEBRIS_NAMES = _numbered("Debris", 12)      # ground chunks; the first DEBRIS_LARGE are the big detailed ones
DEBRIS_LARGE = 4
SHOCKWAVE = "Shockwave"                     # a cracked ground ring with slabs that burst up round it
SHOCK_RADIUS = 1.4                          # its rest radius (it sets the slabs' size); clips widen it
SHOCK_SLABS = 14
SLAB_BONE_NAMES = _numbered("Slab", SHOCK_SLABS)
RING_BONE = "Ring"
MOUND = "Mound"                             # the heaved ground he rises out of and sinks into
MOUND_RADIUS = 1.5
MOUND_HEIGHT = 0.42
CRACK_NAMES = _numbered("Crack", 3)         # crack stars a fist leaves
CRACK_RADIUS = 0.62
BOULDER = "Boulder"                         # the rock he tears out and throws
BOULDER_SIZE = 0.62
PLATE_NAMES = _numbered("Plate", 6)         # slabs of ground thrust up round him (rock shell)
PLATE_SIZE = (0.72, 0.28, 1.55)             # half width, thickness, height
DUST_NAMES = _numbered("Dust", 8)           # angular dust clouds in the ground's colours
DUST_RADIUS = 0.55

# his own matter
PILLAR_NAMES = _numbered("Pillar", 5)       # basalt columns breaking out in a line
PILLAR_HEIGHT = (1.15, 1.45, 1.75, 2.0, 2.3)
PILLAR_RADIUS = (0.32, 0.35, 0.38, 0.41, 0.44)
SHARD_NAMES = _numbered("Shard", 12)        # amber crystal shards
SHARD_LENGTH = 0.62
SHARD_RADIUS = 0.095
PULSE = "Pulse"                             # the amber light ring
PULSE_RADIUS = 1.0
PULSE_THICKNESS = 0.45                      # its bands against Sylvaroth's ring (it grows far wider)
CHIP_NAMES = _numbered("Chip", 6)           # stone chips that fly off his body
CHIP_SIZE = 0.09


def shock(t: float, t0: float, radius: float, life: float, centre: tuple) -> dict:
    """His shockwave from t0 for `life` s, widened to `radius` (clip_motion.shockwave)."""
    return shockwave(SHOCKWAVE, RING_BONE, SLAB_BONE_NAMES, SHOCK_RADIUS, t, t0, radius, life, centre)
