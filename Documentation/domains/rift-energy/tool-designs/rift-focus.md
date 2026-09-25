# Rift focus — the rift tool (A2)

Status: `Implemented` (first pass, 2026-09-25) — awaiting the user's visual review.
Decisions: [alpha-plan §4.1](../../../alpha-plan.md). Runtime: `game/scripts/gameplay/rift_tool.gd`,
`game/scripts/presentation/rift_fx.gd`, `game/scripts/presentation/rift_tool_hud.gd`, shaders
`game/art/shaders/fx/rift_focus.gdshader` and `rift_slash.gdshader`.

| Field | Record |
|---|---|
| `EnergyToolId` | `rift_focus` |
| Purpose and verbs | One tool with five modes: **Shape** (raise terrain), **Dissolve** (lower terrain), **Fight** (element slash, replaces the punch), **Element** (A6, locked) and **Bind** (A7, locked). Shape and Dissolve draw **Line** (hold and drag), **Area** (drag, release; soft = ellipse, hard = rectangle) or **Body** (area plus 0.25 m steps picked before release) |
| Energy source | Rift energy of the player (`PlayerVitalsState.rift_energy`); a full pool ≈ 150 dissolved column steps or ≈ 40 slashes; refills in 60 s after a 1 s pause. Shape is free until the matter memory (A3) hooks into `TerrainEditAuthority.cost_check` |
| Silhouette | A small floating octahedron crystal (0.34 m tall core) with three orbiting chips, hovering beside the player's hand (camera-right, 1 m up, slow bob). No change to the character sprite |
| Construction | Procedural meshes: `RiftFx.octahedron` (core and chips), flat ribbons for the beam (arced toward the target) and the slash (crescent swept 150° around the player, storm zigzags like lightning) |
| Shader stages | Focus: unshaded, three tone bands plus a dark outline by facing, slow pulse. Ribbon: texel-quantised UV grid, 4×4 Bayer dither, crescent profile with bright outer rim, reveal/fade over 0.3 s; element traits: flame tongues, frost splinters, storm sparks, shadow veils, nature leaf segments, light glow |
| Colours | Base teal; the player's element recolours core, mid and edge tones (`RiftFx.STYLES`). Sun, Moon and Star reuse their origin element's form in their own colours until A6 |
| Animation / flow | Crystal spins, chips orbit; the dashed beam travels while Shape/Dissolve is held; the slash reveals along its arc and dithers away |
| Interaction volume | Terrain: the brush footprint (disc 1–8 columns, areas up to 1024 columns, within 10 m); gold outline preview at the columns' heights. Fight: 1.6 m arc of ±70° toward the cursor, 22 damage, 0.35 s cooldown |
| Authority | Terrain changes are `TerrainEditAuthority` intents (range, bounds, props, occupancy, stale/duplicate, rate, cost). Slash energy is spent through `DuskrootWorld.spend_rift_energy`; hits through `MobDirector.hit_arc` |
| Input | Mouse: LMB use, RMB hold radial, 1–5 mode, `[` `]` size (Body: height, also the wheel while drawing), H soft/hard. Controller: RT use, LT radial, d-pad left/right mode, up/down size, right stick aims (the d-pad no longer moves) |
| UI | Hybrid: mode strip bottom centre (gem on the active mode, locked modes dimmed), status line (form · size · style · height), radial at the cursor with Line/Area/Body, soft/hard, smaller/larger |
| Fallback | Unshaded shaders only; no screen-space effects; works in the Compatibility renderer |
| Performance | One ImmediateMesh preview and one beam ribbon rebuilt per frame while in use; slashes are short-lived single meshes |
| Accessibility | Modes differ by glyph and label, not colour alone; the brush outline is gold on every biome; rejection reasons are shown as text |
| Evidence | Review captures: `artifacts/a2-review/` (to be produced) |
| Validation | `test_terrain_edits` (areas, bodies, cost hook), `test_slime_combat` (slashes defeat a slime and cost energy) |
| Known issues / open | Element and Bind modes are locked placeholders; slash variants for Sun/Moon/Star (A6); matter costs for Shape (A3); final crystal proportions after the user's review |
