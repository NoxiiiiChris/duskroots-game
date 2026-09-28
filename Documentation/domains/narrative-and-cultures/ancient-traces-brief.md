# Ancient trace props — brief for the Blender pixel pipeline

Status: `Review` (2026-09-26/27). Art: the user's Meshy model with all six
traces (`art/blender/props/ancient_traces/source/`, Git LFS; original and
style reference archived with SHA256SUMS in
`~/Desktop/Duskroot_Archive/source_models/2026-09-26_ancient_traces/`),
split per trace (`tools/blender_pixel/props/split_sources.py -- ancient_traces`)
and rendered by `tools/blender_pixel/props/world_props.py` into
`game/assets/runtime/world/props/ancient_traces/` (24 px/m, front view at the
game camera's elevation, normal maps `_n.png`). Look: the binding prop look C+
(2026-09-27; before: pack slate/moss/wood ramps via the retired
`ancient_traces.py`), glowing lava/violet veins keep fixed bright ramps. Heights (user):
root 2.4 m, footprint 1.8 m (upright block, as modelled), spiral 1.8 m,
vent 0.9 m, frozen 2.2 m, meteor 1.0 m. Interaction (user): E next to a
trace shows the next tier-1 line of its Ancient (`AncientTrace`,
`RiftTool.read_trace`); not dissolvable; the meteor is scenery. Scope: A3 teaser, alpha-plan §13.12 / §14.3. Canon:
[ancients.md](ancients.md). Pipeline: `docs/pipeline/` (queue item 4, the
static props). Placement is already implemented: `WorldRemnants.trace_candidate`
(≈ 1 site per 64 chunks, biome decides the kind) spawns a trace as soon as
a catalogue prop `trace_<kind>` exists in `game/assets/registry/biome_props.json`
(category `prop`, layer `main`, **empty `biomes`** so the scatter never picks it).

| Prop id | Ancient (force) | Biomes | Read at play zoom | Size / collision |
|---|---|---|---|---|
| `trace_root` | Sylvaroth (nature) | grass, grove, forest, swamp, magic | two giant root arches breaking out of the ground, bark older than any tree, moss and small flowers on top | ≈ 3 × 1.5 m, ≈ 1 m high; solid |
| `trace_footprint` | Gaiathyr (earth) | stone | a basalt slab with one enormous three-toed footprint pressed into it; faint amber mineral veins in the cracks | ≈ 2.5 × 2 m, flat (≤ 0.2 m); walkable, not solid |
| `trace_spiral` | Nerevyth (water) | beach (lake shores) | a water-worn standing stone with a deep spiral groove, wet sheen, tiny shells at the foot | ≈ 0.7 m wide, 1.4 m high; solid |
| `trace_vent` | Pyrathos (flame) | desert | a low cracked obsidian mound; ember light **only inside the cracks** (canon: fire inside, not on top) | ≈ 1.8 m wide, 0.6 m high; solid |
| `trace_frozen` | Iskariel (frost) | snow | a broken ruin pillar shard held inside a clear ice crystal, a flower preserved in the ice | ≈ 1 m wide, 1.3 m high; solid |
| `trace_meteor` | none (celestial decoration, Astravae hint) | any (rare share 10 %) | a dark star-iron shard in a small crater, faint violet veins | ≈ 2 m crater, shard 0.7 m; shard solid |

Rules: canon visual rules (organic, natural materials, no armour, no modern
structures, never a generic game crystal), world prop style and scale
(pack props), static (no animation; later glow via shader is fine). They
must read as **very old and much larger than the player's world**, never
as a monster part. Hashes, review and backup rules of AGENTS.md apply.

Review capture: `artifacts/a3-review/a3_traces.png` (`tests/capture_a3_review.gd`).
