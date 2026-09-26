# Rift focus — the rift tool (A2)

Status: `Implemented` (revised 2026-09-26 after the user's first test) — awaiting the user's review.
Decisions: [alpha-plan §4.1](../../../alpha-plan.md). Runtime: `game/scripts/gameplay/rift_tool.gd`,
`game/scripts/presentation/rift_fx.gd`, `game/scripts/presentation/rift_tool_hud.gd`, shaders
`game/art/shaders/fx/rift_focus.gdshader` and `rift_slash.gdshader`.

| Field | Record |
|---|---|
| `EnergyToolId` | `rift_focus` |
| Purpose and verbs | One tool with five modes: **Shape** (raise terrain), **Dissolve** (lower terrain), **Fight** (element slash, replaces the punch), **Element** (A6, locked) and **Bind** (A7, locked). Shape and Dissolve draw a **lasso on the 0.5 m column grid** (a closed loop fills its inside); on release the cells go to one flat target level = start height + N × 0.25 m (Shape fills only, Dissolve cuts only). Templates: Free, Stairs, Ramp, Level (both ways), Wall, Pillar |
| Energy source | Rift energy of the player (`PlayerVitalsState.rift_energy`); a full pool ≈ 150 dissolved column steps or ≈ 80 slashes; refills in 60 s after a 1 s pause. Since A3, building costs material only (1 unit per column step, trimmed in stroke order to what the memory holds); dissolving a prop or rift remnant costs ≈ 4 steps of energy; scooping lake water costs 1 step per unit |
| Silhouette | A small floating octahedron crystal (0.34 m tall core) with three orbiting chips, hanging exactly at the mouse cursor in Shape/Dissolve (0.9 m above the ground hit, moved along the camera ray so it projects onto the pointer); beside the hand in Fight. No change to the character sprite |
| Construction | Procedural meshes: `RiftFx.octahedron` (core and chips), flat ribbons for the beam (arced toward the target) and the slash (crescent swept 150° around the player, earth edges jagged like broken rock) |
| Shader stages | Focus: unshaded, three tone bands plus a dark outline by facing, slow pulse. Ribbon: texel-quantised UV grid, 4×4 Bayer dither, crescent profile with bright outer rim, reveal/fade over 0.3 s; element traits: flame tongues, frost splinters, water veils, earth rock segments (jagged), nature leaf segments; palette v2 2026-09-26 replaced storm/shadow/light |
| Colours | Base teal; the player's element recolours core, mid and edge tones (`RiftFx.STYLES`). Sun, Moon and Star keep provisional forms in their own colours until A6 |
| Animation / flow | Crystal spins, chips orbit; the dashed beam travels while Shape/Dissolve is held; the slash plays as 5 hard frames (constant interpolation) along its arc |
| Interaction volume | Terrain: stroke cells (up to 1024 columns, every one within 10 m); pixel-grid preview (light fill, gold outline) at the target heights. Fight: 2.4 m arc of ±70° toward the cursor, 22 damage, 0.35 s cooldown |
| Authority | Terrain changes are `TerrainEditAuthority` intents (range, bounds, props, occupancy, stale/duplicate, rate, cost). Slash energy is spent through `DuskrootWorld.spend_rift_energy`; hits through `MobDirector.hit_arc` |
| Input | Mouse: LMB use, RMB hold radial (inner ring templates, outer ring building material), 1–5 mode, `[` `]` height (also the wheel while drawing), H soft/hard, F fusion panel. Controller: RT use, LT radial, d-pad left/right mode, up/down height, right stick aims (the d-pad no longer moves), Back fusion panel |
| UI | Hybrid: mode strip bottom centre (gem on the active mode, locked modes dimmed), status line (template · height · style), radial of templates at the cursor with the height in its centre. A3: matter memory list (icon + amount, flashing gains) above the HUD, material ring on the radial, undiscovered templates shown as "?", need/have while drawing (red preview when short), fusion panel (F) |
| Fallback | Unshaded shaders only; no screen-space effects; works in the Compatibility renderer |
| Performance | One ImmediateMesh preview and one beam ribbon per frame while in use; terrain rebuilds run per cell on the worker pool with a flat fast path for covered cells (70–95 ms release → visible, measured 2026-09-26) |
| Accessibility | Modes differ by glyph and label, not colour alone; the brush outline is gold on every biome; rejection reasons are shown as text |
| Evidence | Review captures: `artifacts/a2-review/a2r_*.png` (`tests/capture_a2_review.gd`); A3: `artifacts/a3-review/a3_*.png` (`tests/capture_a3_review.gd`), material-look mockup `artifacts/a3-mockups/material_looks.png` |
| Validation | `test_terrain_edits` (areas, lasso fill/level, cost hook), `test_matter_memory` (A3: yields, layers, partial builds, props, water, fusion, shape discovery, save/reopen, latency), `test_slime_combat` (slashes defeat a slime and cost energy) |
| Known issues / open | Element and Bind modes are locked placeholders; slash variants for Sun/Moon/Star (A6); Ancient traces in rift remnants (teaser, other session); remnant rarity (1 per 48 chunks) to confirm; final crystal proportions after the user's review |
