# MeshyAI prompts: Ancient trace props (A3 teaser)

Status: `Prompt ready` (user request 2026-09-26). Brief and canon:
[ancient-traces-brief.md](../domains/narrative-and-cultures/ancient-traces-brief.md).
Target: Meshy **Text to 3D** → GLB → Blender pixel pipeline (`docs/pipeline/`),
where the props are rendered as static pixel sprites. The Meshy model is
never used directly in the game, so detail beyond the silhouette and the
large colour zones is lost anyway. Clear shapes and flat material zones
matter more than fine texture.

## Settings (Meshy web UI)

- Mode: Text to 3D, newest model. Art style: realistic (not cartoon/voxel),
  PBR on, format GLB.
- Topology: triangle, medium polycount (≈ 30–50 k for the whole sheet). The
  pipeline decimates anyway.
- Symmetry: off.
- Costs: ≈ 20 credits preview + 10 texture per run, check in the UI.

## Prompt A: all six on one base (as requested)

Meshy keeps prompts to ≈ 600 characters. This one fits:

```
Six separate ancient nature relic props in a straight row on a flat grey display plane, evenly spaced, not touching: 1 two huge mossy tree-root arches breaking from soil; 2 flat basalt slab with a giant three-toed footprint, thin amber veins; 3 water-worn standing stone with deep spiral groove, tiny shells; 4 low cracked obsidian mound, orange ember glow only inside cracks; 5 broken stone pillar shard frozen in clear ice with a flower inside; 6 dark iron meteorite shard in small crater, faint violet veins. Weathered, very old, natural materials, stylized game props
```

Negative/avoid (if the UI offers a field): `characters, creatures, skulls, armor, weapons, buildings, modern objects, glowing gem crystals, text, pedestal ornaments`

## Prompt B: one per object (fallback)

Six objects in one generation often lose detail or merge into each
other. If run A is unclear, generate each object on its own:

1. `trace_root`: `Two giant ancient tree-root arches breaking out of the ground, bark older than any tree, thick moss and tiny white flowers on top, weathered, stylized game prop, isolated`
2. `trace_footprint`: `Flat cracked basalt slab with one enormous three-toed footprint pressed deep into it, faint amber mineral veins in the cracks, very old, stylized game prop, isolated`
3. `trace_spiral`: `Water-worn standing stone with a deep carved spiral groove, wet dark sheen, tiny sea shells at its foot, very old, stylized game prop, isolated`
4. `trace_vent`: `Low cracked obsidian mound, warm orange ember light glowing only deep inside the cracks, no flames on top, very old, stylized game prop, isolated`
5. `trace_frozen`: `Broken ancient stone pillar shard encased in a clear natural ice block, a single small flower preserved inside the ice, stylized game prop, isolated`
6. `trace_meteor`: `Dark star-iron meteorite shard half buried in a small shallow crater, faint violet veins, very old, stylized game prop, isolated`

## Target proportions (in Blender, not Meshy)

| Prop | Size in game |
|---|---|
| trace_root | ≈ 3 × 1.5 m, ≈ 1 m high |
| trace_footprint | ≈ 2.5 × 2 m, ≤ 0.2 m high (walkable) |
| trace_spiral | ≈ 0.7 m wide, 1.4 m high |
| trace_vent | ≈ 1.8 m wide, 0.6 m high |
| trace_frozen | ≈ 1 m wide, 1.3 m high |
| trace_meteor | crater ≈ 2 m, shard 0.7 m |

Meshy scales freely; the scale is set in Blender. Separating the objects
of prompt A (Blender: Separate by loose parts) also happens there. Once the
GLB is on the Desktop, I take over the import, pipeline, review and
catalogue entries (`trace_<kind>`, empty `biomes`).
