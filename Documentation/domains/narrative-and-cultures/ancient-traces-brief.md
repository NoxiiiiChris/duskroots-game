# Ancient trace props — brief for the Blender pixel pipeline

Status: `Requested` (user decision 2026-09-26: traces are built as real
props through the Blender pixel pipeline, like trees and rocks; the
procedural mockup `artifacts/a3-mockups/traces_zoom9.png` was rejected as
off-style). Scope: A3 teaser, alpha-plan §13.12 / §14.3. Canon:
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

Open (ask the user when the art lands): whether traces can be dissolved,
interacted with (E: show a tier-1 line) or are pure scenery.
