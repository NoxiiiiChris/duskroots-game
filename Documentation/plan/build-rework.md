# Build rework (A4.8 part 8): technical design and what is built

Draft of 2026-10-18 (build rework session local_a89dac83), on the user's word
of that day: preparatory work without game code while the cave waters are
built ("Nur Vorarbeiten ohne Code"). The binding decisions are the user's of
2026-10-17: [rift-tool.md §4.3](rift-tool.md) and the roadmap's A4.8 decision
"Global build rework". The house kit (phase A4.85,
[base-and-housing.md §7.3](base-and-housing.md)) appears here only where part
8 must leave room for it. Packages 1 to 5c and 7 are built (2026-10-20 to
2026-10-24 on `feature/a48-build-rework`, §3) and in `main` since 2026-10-24;
package 6 (the band, placing, breaking, the previews) and 4b (the break's
terrain op) are built on the same branch (2026-10-25/26, §3) and in `main`
since 2026-10-26 (`d5f6b2560`).

Labels: **READ** (from the code at `fbbc63d3a`, with anchors under
`game/scripts/`), **PROPOSED** (this design), **DECIDED** (the user's answers
of 2026-10-18 to its open points, §6), **BUILT** (as the packages made it,
§3; where a built section names no change, the design held). The inventory
behind it is two explorer reads of 2026-10-18, checked against the code by
the orchestrator; Codex's control read (§5) changed §2 and §3.

## 1. Where building stands (READ)

### 1.1 Units and stores

- A column is 0.5 m, a step 0.25 m; levels are absolute steps from -64 to 192
  (`world/terrain_edits.gd:22-29`). The terrain keeps one top per column and
  the built material runs over it (`terrain_edits.gd:72-77`), in regions
  `r.<rx>.<ry>.dked`.
- Hollows (tunnels): per column `[floor, ceiling, ...]` spans in steps, at least
  `ROOF` = 2 steps of ground between spans and under the top, a dug hollow
  `HEIGHT` = 10 steps, at most 16 spans; `carved` merges spans closer than
  `ROOF`, `settled` breaks through a thinner roof (`world/terrain_hollows.gd:24-29,
  112-151`). The data takes any span height; the op always digs `floor` to
  `floor + HEIGHT` (`world/terrain_hollow_ops.gd:60`).
- Structures: a plate is `Vector4i(material, thickness 1..16, group, flags
  SOFT|NATURAL)` at the key `(x, bottom, z)`, several per column
  (`world/structure_layer.gd:27, 76-80`); a piece is a record of seven keys
  with `rot` 0..3 (`world/structure_region_codec.gd:101`,
  `structure_layer.gd:73`). Region files `s.<rx>.<ry>.dkst` VERSION 2;
  version 1 files are read and converted in memory and written as version 2
  when their region is next written; only changed regions are written
  (`structure_region_codec.gd:12-14, 86-94`, `structure_layer.gd:504-538`).
  The decoder checks plate flags against the shared `StructureLayer.FLAGS`
  (`structure_region_codec.gd:90`). A 0.5 m block already fits one plate of
  thickness 2.
- Terrain, hollows and structures are committed together (`RegionCommit`,
  `world/region_commit.gd:28-90`).

### 1.2 The authority

- Structure intents run `GeneratedWorld.submit_structure` ->
  `StructureAuthority.submit` (`world/structure_authority.gd:234-253`), schema
  `world/structure_intent_schema.gd:20-75`, gate `world/intent_gate.gd:18-31`.
  An accepted structure result carries the water re-solve only
  (`structure_authority.gd:650-653`); terrain results carry their own rebuilds,
  props and matter (`generated_world.gd:425-434, 478-487`).
- `runs(column)` is the terrain run plus the plates, merged; it knows no
  hollow (`structure_authority.gd:186-198`). `surface()` builds on it
  (`:205-217`).
- The plates op refuses a plate below the column's top
  (`world/structure_plate_ops.gd:29`), so nothing can be built in a tunnel.
  Support: a breadth-first walk through the stroke's own cells up to
  `MAX_OVERHANG` = 12 columns; `_held` answers 0 (resting on terrain, the
  highest piece top or a plate), 1 (beside terrain or a plate) or -1
  (`structure_plate_ops.gd:64-101`). A cell beside any plate counts as held,
  so the 6 m rule binds one stroke, not a bridge built cell by cell.
- Terrain edits may not touch a column whose ground carries a solid piece,
  at any height (`terrain_locked`, `structure_authority.gd:608-611`). A `cut`
  on a column under lake or stream water scoops the water and keeps the bed
  (A3 rule, `world/terrain_edit_authority.gd:247-250`).
- Underground: `builds.underground` means "in a cave" (`world/generated_world.gd:163`);
  the core is refused there (`structure_authority.gd:376`). Gable and hip
  roofs reach the authority as plain plate cells (`gameplay/rift_tool_stroke.gd:275`)
  and are refused only by the wheel (`gameplay/rift_tool_wheel.gd:70`).
- Costs: a plate costs one unit of its material per step and column and comes
  back whole; a Shift click takes a plate's whole group for free
  (`structure_plate_ops.gd:43-55`, `structure_authority.gd:526-550`).
  Dissolving natural ground is a terrain `set` with the fit `cut` and costs
  rift energy per step (`terrain_edit_authority.gd:574`,
  `gameplay/base_controller.gd:90-95`).

### 1.3 The tool

- Keys (`gameplay/input_bindings.gd`): left button use, right button next
  layer, mouse wheel entries, middle button pipette, Tab next mode, `[ ]`
  height steps (default 2), H soft/hard, R rotate, Q level lock, Shift whole
  group, G matter list, F fusion, Ctrl/Cmd+Z/Y undo/redo. Pad: RT use, LT next
  mode, d-pad left/right entries and up/down layers, L3 held matter list, LB
  chord, rotate and whole group, R3 level lock, RB sprint, B cancel, Back held
  Rissgeflecht (`input_bindings.gd:52-77`). No tool action is rebindable
  (`settings/settings_schema.gd:27`). While a stroke is drawn, right click,
  Esc and pad B drop it (`gameplay/rift_tool.gd:238-241`).
- The wheel's Bauen has the layers work, template, material, builds and
  furnish (`gameplay/mode_wheel.gd:24`), filled by `RiftToolWheel.sync`
  (`rift_tool_wheel.gd:50-60`). Builds: core, door, window, fence, chest,
  plate, gable roof, hip roof, stairs, ladder; furnishing: eleven kinds on the
  own plot (`gameplay/rift_tool.gd:57-69`, `structure_layer.gd:66`). The
  template "swap" re-materials the top steps in place (qol.md §15.1).
- Aim: the ray meets ground and structures (Graben also cliffs); a terrain hit
  names the column behind the face and its top, never the air side
  (`gameplay/rift_tool_aim.gd:37-39, 141-155`). Under a tunnel roof Shape and
  Dissolve get no target (`rift_tool_aim.gd:124-125, 150-152`).
- Previews are StandardMaterial3D ghosts without the cave cut
  (`gameplay/rift_tool_preview.gd:44-50`).
- One stroke is one undo step; `WorldUndo` keeps 20 steps per actor and
  journals terrain, hollows, plates and pieces (`world/world_undo.gd:20,
  63-65, 84-101`). Its check refuses to bring back a plate or piece below the
  column's top and checks a closing hollow only for its roof, not for what
  stands in the volume that turns solid again (`world_undo.gd:156-203`). No
  test covers plate or piece undo.

### 1.4 Looks, collision and views

- A structure chunk is one merged ArrayMesh with a surface per material and
  two static bodies: plates on STRUCTURES, pieces on STRUCTURES|PIECES
  (`world/structure_presenter.gd:103-134`, `world/structure_boxes.gd:78-84`).
  A change rebuilds the touched chunks and their neighbours at once
  (`structure_presenter.gd:47-87`).
- Plate surfaces are StandardMaterial3D with the terrain's textures
  (`world/structure_looks.gd:113-150`): no cave memory and no cave cut; the
  home cutaway cuts plates as CPU geometry with real caps
  (`world/plate_look.gd:189-192`, `world/structure_cutaway.gd:51-83, 158-206`).
  Pieces are merged boxes, furniture sprites and glow, flat and outline
  materials (`world/structure_pieces.gd`).
- The built-terrain shaders `terrain_material_top` and `terrain_side` include
  `cutaway.gdshaderinc` and `cave_memory.gdshaderinc` and read an edge
  distance from UV2 and a foot shade from COLOR
  (`world/terrain_material_top.gdshader:3-4, 24-27`).
- The cave memory is a raster of 1 m per cave whose values only rise
  (`world/cave_memory.gd:26-91`).

### 1.5 Neighbours

- Water: a surface course treats a plate or a damming piece on the ground step
  as HIGH and runs round it without a pond (`structure_layer.gd:338-345`,
  `world/terrain_water.gd:370-379`). Tunnel places take the hollow's floor
  and never read structures (`world/terrain_water_places.gd:38-42`), so "in a
  tunnel the water flows on through built things" already holds; the joins
  between a tunnel and the top still read `water.height`
  (`terrain_water_places.gd:70-106`).
- Props refuse a column with a plate at any height
  (`world/world_prop_field.gd:235, 262, 318`); the ground cover already reads
  plates by interval (`world/cover/ground_cover.gd:379-405`).
- Rooms: a floor is the terrain or a plate top, a ceiling only a plate, a wall
  a run reaching 2 m (`world/housing_rooms.gd:84-121`): a tunnel's rock
  ceiling makes no room.
- The player steps up to 0.55 m (`gameplay/player_step.gd:20`), so every block
  is walkable without a new movement.

### 1.6 File sizes

Over the ~600-line rule: `structure_authority.gd` 657,
`terrain_edit_authority.gd` 608. At the edge: `rift_tool.gd` 597,
`presentation/mode_wheel_hud.gd` 592, `generated_world.gd` 591.

BUILT: package 1 moved piece placement into `StructurePieceOps` and the column
materials into `TerrainMatter`; on 2026-10-24 `structure_authority.gd` has 514
lines and `terrain_edit_authority.gd` 478.
`generated_world.gd` reached 606 with package 5c (the structures' admission,
§2.9) and was split before the merge into `main` (user 2026-10-24): its edit
intents and the reload of the saved edits went into `WorldEditing` (static
functions over the world; the public entry points stay as one-line
delegates), 552 lines. `rift_tool.gd` and `mode_wheel_hud.gd` were split
with package 6 (step 1, `9b94fe9ca`: `RiftToolInput`, `ModeWheelDiscs`,
`ModeWheelTexts`); after 6d they have 526 and 520 lines.

## 2. The design (PROPOSED)

### 2.1 One address for a face

The press is read once into a **face anchor**: the column behind the face,
the face (up, down, or one of the four sides), its band `[low, high)` in
steps and what it belongs to (natural top, natural side, hollow floor,
ceiling or wall, plate, piece, water). Placing uses the air side (above a top,
the neighbour beside a side face at the band); breaking uses the column
behind. Side faces are cut into 0.5 m bands counted from the bottom of the run
they belong to, as in the concept (`tools/ui_concepts/build_rework/stage.js:237`).
Preview, cost and intent read the same anchor (Codex 2026-10-17, concept 6
and 7). The aim adds the cliff layer for building, as Graben does, and a
hollow's faces become targets under a tunnel roof. A pure helper split out of
`RiftToolAim` computes it; the authority re-derives what the anchor implies
(final cells, shape and direction, rock above, protection, staleness, reach,
support, occupants, costs) and never trusts the client's result.

BUILT (package 6a, `4da5f5131`): `FaceAnchor`, pure data over a `BuildSpace`.
Its owner comes from the collider (ground, a plate, a piece by the `PIECES`
layer; an echo without collider by the old 3 x 3 rule). A top places on it
and breaks `[top - 2, top)`, a ceiling hangs a block under it, a side face
places beside it at its band. A face whose air side lies in its own column (a
stair's riser, a slope) is that cell's top. The ground's collision follows
contours, so a ground hit takes its column's run within `CONTOUR_SLACK` (two
steps) or gives no anchor (Codex 2026-10-25). `RiftToolAim` adds the cliff
layer in Bauen and a hollow's faces under a tunnel roof. A face met from
behind is read from the ray's side (`RiftToolAim.facing`, 2026-10-26): cave
and hollow wall collision is wound toward the rock.

### 2.2 The catalogue

`BuildCatalogue`, a typed class of constant data like `MaterialRegistry`,
names every entry of the band by a stable namespaced id: `block:<material>`
for each buildable material known and in stock (as today's material layer),
`shape:half`, `shape:stair`, `shape:slope` (they take the last chosen block's
material, as in the concept, `works.js:5-41`), `piece:<kind>` (core, door,
window, fence, chest, stairs and ladder; §6.1), `furn:<kind>` (own plot only,
dimmed elsewhere as today) and `tool:dig`. The swap goes (§6.7). It also
names each entry's icon, label and
stock source, which the wheel and its HUD read instead of their layer
dispatch. A4.85 adds `tool:hammer`, `tool:roof_brush` and the kit's pieces,
whose definitions (meshes, sockets, tiers) are Resources registered under the
same ids; culture pieces and per-village-kind blueprint sets
(villages-and-npcs.md §2.4, §3) take ids of their own. Saves store ids only.

Pattern (godot-prompter `resource-pattern`): constant data for part 8, because
the entries add no assets, run headless and load nothing in play; Resources
are kept for the kit's pieces, which carry meshes. Rejected: Resource files for
the block entries (they would copy `MaterialRegistry` and add loads) and JSON
(no types).

BUILT (package 6a, `4da5f5131`): `BuildCatalogue` as designed, with each
entry's form (thickness and shape), material, piece, name, disc and cell
cost. Furniture stays in the band off the own plot, dimmed, and a turn passes
over it. The plate and the gable and hip roofs left the band, and the
material swap went with the templates: the structure op `swap`, the terrain
op `swap` (4b) and their matter. The shapes are in the band from the start,
and drawing no longer discovers them (user 2026-10-25). A shape remnant find
gives a matter cache instead, and the learned shapes stay in the save,
unread. The shapes' own discs (`shape_half`, `shape_stair`, `shape_slope`,
sheet W8, icons v7) replaced the stand-ins on 2026-10-26 (ability-icons.md
§9).

### 2.3 Records

- A full block is a plate of thickness 2, a half block thickness 1: no format
  change (Codex 2026-10-18, 1).
- Stair step and slope get two new plate flag fields: the shape (none, stair,
  slope) and its direction 0..3 like a piece's `rot` (the step and the slope
  rise away from the figure, fixed when placed). A shaped plate is always two
  steps thick; a swap keeps its shape, a break takes it whole.
- `StructureRegionCodec` goes to VERSION 3 with VERSIONS [1, 2, 3]. Each
  version gets its own frozen mask of allowed flag bits (version 2 stays
  SOFT|NATURAL), so widening `StructureLayer.FLAGS` never lets a version 2
  file carry shapes; version 3 also checks shape, direction and thickness
  together (Codex 2026-10-18, 2). The readers of versions 1 and 2 stay. As
  today, a region is written in the current version only when it changed;
  untouched regions stay on disk as they are.
- A shaped block counts as solid over its thickness in every occupancy query
  (support, rooms, water); its look, collision, occlusion and cut follow the
  shape (§2.9).
- New materials are appended to `MaterialRegistry.IDS` (positional, append
  only) and `BUILDABLE`. A region holding one cannot be read by an older
  build, whatever its version: compatibility runs forward only.

Pattern (godot-prompter `save-load`): a version field with a reader per
version, the current version written only for changed regions (as version 1
to 2 today). Rejected: the skill's forward migration on load, because the save
rule forbids converting a player's saves silently, and a lowest-version writer,
which buys nothing once a new material locks older builds out anyway.

### 2.4 Placing

- Placing stays the plates op with cells `[x, z, bottom, thickness, shape,
  dir]`; the schema validates the new fields. A held and dragged left click
  sends one intent with every cell passed at the start band: one undo step,
  as strokes are today.
- A block may lie in a hollow: it must lie in air (§2.6) instead of above the
  column's top (`structure_plate_ops.gd:29`); the burial check stays on its
  own.
- Support asks the occupancy query with explicit contacts (Codex 2026-10-18,
  8): a cell rests on anything solid directly under its band (terrain run,
  plate, piece span), or hangs under a plate directly above it; it is held
  from the side by anything solid beside its band; a stroke's own cells pass
  support on only where they touch (beside each other at an overlapping band,
  or stacked). The highest-only `piece_top` gives way to the piece spans of
  the band. The 6 m count stays as today, through one stroke (§6.4): a
  dragged row ends 12 columns from its support, a clicked block holds beside
  any block.
- Cost: one unit of the material per step and column, as plates today (a
  block costs two).

BUILT (package 4, `34bd5abce`: plates in air and support through the
occupancy query; package 6a, `4da5f5131`: the gesture). A left click places
the entry on the aimed face. A held drag paints a row at the start band
(`RiftToolStroke.row_cells`): one plates intent with every cell, one undo
step. A stair step or a slope rises away from the figure along the dominant
axis (`FaceAnchor.away`), on a single cell and along a row. Pieces and
furniture stand on the floor under the air cell, which the authority finds;
the preview asks the same. Stairs and a ladder with nothing to reach are
refused as `no_landing`, with no rise as a fallback (user 2026-10-25).

### 2.5 Breaking

A held right click breaks the anchor under the cursor, a drag every anchor it
passes at the start band. The gesture becomes at most one terrain intent and
one structure intent inside one undo step, as strokes route their columns to
both authorities today (`gameplay/rift_tool_stroke.gd:173-200`); a single
click always belongs to one authority. Each authority validates its part and
answers through its existing result path (terrain: rebuilds, props, matter;
structures: rebuilds, refunds); the water is solved once after the step's last
change (Codex 2026-10-18, 15).

- **A placed block or plate** (structure intent `break`): the band `[low,
  high)` leaves the plate; a thicker plate splits into what lies below and
  above it, both keeping material, group and flags. Each step costs rift
  energy as a plate step does today, and the material comes back whole
  (§6.5).
- **A piece**: removed and refunded as today.
- **A natural top band** (terrain intent, a new `break` key next to `set`, not
  `cut`): the column's top falls to the band's low step; matter and rift energy
  as Dissolve today; then `settled` opens any hollow left with less than
  `ROOF` over it, as Graben's break-through does.
- **Water**: a band under lake or stream water is not broken; the click scoops
  the water as Dissolve does today and the bed stays (A3 rule), so water stays
  a material the player can gather. SUPERSEDED by package 8 (user 2026-10-27):
  a right click breaks the bed under water too, Shift + right click scoops.
- **A natural side band below the top** (a niche): a hollow span `[low, high)`
  through a new hollow key with an explicit floor and ceiling instead of
  `floor + HEIGHT` (`terrain_hollow_ops.gd:60`, schema
  `terrain_edit_authority.gd:577`). `carved` joins it with spans closer than
  `ROOF`, `settled` lets a roof thinner than `ROOF` fall (the top drops to the
  niche's floor), and the mouth cuts the terrain wall as a tunnel mouth does
  (`terrain_hollow_ops.gd:117-138`). The charge and the yield count the solid
  really removed, the merged separators and every cascading break-through
  included (Codex 2026-10-18, 5).
- **Inside a hollow**: the floor carves `[floor - 2, floor]`, the ceiling
  `[ceiling, ceiling + 2]`, a wall a niche in the neighbouring column.
- **Locks by interval**: the band a solid piece stands on stays locked; other
  bands of that column may be broken (today the whole column is locked:
  `terrain_locked`). Plates may be undercut, nothing collapses later (user).
- Caves keep their yield cap (at most 2 m per column), plots stay protected,
  and the props on a broken column go with it, all as Dissolve today.
- Short spans: a niche is not a corridor. The ground queries keep their
  meaning for a body (`WorldGround.hollow_at`, `ground_below`, `span_at`), and
  package 4 tests a niche beside, over and under a corridor and next to a
  body's feet (`TunnelDepth` follows only the first overlapping neighbour
  span, `world/tunnel_depth.gd:30, 45`; Codex 2026-10-18, 6).

BUILT (6a `4da5f5131`, 4b `9cc17ce54`, 6b `135c0fb33`):

- A held right click (the pad's LT, once per pull) breaks the aimed face
  (`RiftToolBreak.plan`). An echo or a piece is removed and refunded, a
  plate's band is cut (structure `cut` in `[low, high)`, the plate split) and
  the ground goes through the terrain op `break`.
- The terrain op `break` (4b, `TerrainHollowOps`) takes one band `[x, z, low,
  high]` per column by the hollow's rule. A band under the top is a niche or
  deepens a hollow. A band reaching the top takes it: the top falls to the
  band's low step, a roof left thinner than `ROOF` breaks through, and the
  props on a broken top go with it. Under lake or stream water the bed stays
  and the band scoops the water (A3). The removed volume is charged and
  yielded, capped in a cave, and the span limit is checked on what the
  break-through leaves (Codex).
- Locks by interval (4b): a break keeps plot protection and every floor a
  solid piece stands on (`TerrainHollowOps.takes_floor`). A `set` cut asks
  the same instead of the whole column's lock, so the ground over a tunnel
  that holds a chest may be lowered. Raising and levelling keep the column's
  lock.
- A right drag (6b) breaks a row at the start band (`RiftTool.break_path`,
  `RiftToolBreak.plan_row`). Every column with a plate in the band joins one
  structure `cut` and every column with ground one terrain `break`; pieces
  and echoes go only by a single click. It is one undo step, and a row speaks
  one refusal. SUPERSEDED by the hold of package 8 (the row drag is gone).
- One water solve per gesture (6b): `TerrainEditAuthority.hold_flow` and
  `release_flow` (through `WorldEditing.hold_water` and `release_water`) keep
  the flow's columns while both parts are submitted and solve them once
  afterwards.

BUILT, package 8 "build feel" (user 2026-10-27, look and play test approved
2026-10-29; `ecd3b4241` to `07a74a5fc`):

- Faces by the normal (`FaceAnchor`, H1): a hit on a natural wall takes the
  rock column round it with air toward the ray, so building and breaking into
  cliff walls works as on blocks; a diagonal corner beside an open side and a
  hit on a column's edge anchor too (look sweep 2026-10-27).
- The projection (H2, `BuildProjection`, `dr_world_build_projection.gdshader`):
  the aimed face's square on its own plane, teal, amber or red, rebuilt from
  the depth texture and hidden only by what stands nearer outside the face's
  own cells; on a wall exactly as on a block (user 2026-10-27). The ghost is
  drawn without a depth test, hidden outside each cell's own space, its gold
  rim seen through rock; the crystal stands upright before the face.
- Read-only checks (H3, `StructureAuthority.check`, `TerrainEditAuthority.check`)
  give the preview its verdict; red only for refusals. The reasons' glyphs wait
  for icon art (v9).
- Hold (H4, `RiftToolHold`): a held right click breaks on and on, every cell
  the aim moves onto, at most one each 0.18 s, waiting while the aimed chunk
  is rebuilt (`WorldEditing.settling`); one undo step (`WorldUndo` gesture)
  and one water solve. Only the first accepted cell confirms with the tool's
  cue, the rest sound with their own break (user 2026-10-29).
- Under water (H5): a right click breaks the bed, Shift + right click (pad
  LB + LT) scoops (terrain op `scoop`, `TerrainScoop`: the water above the
  aimed cell's waterline, a tunnel ceiling's water from the air cell below it,
  open ponds too).
- Hot path (H6): the aim reuses its query and caches the anchor by the exact
  hit; previews compare fields (`RiftToolSeen`) instead of building keys.

### 2.6 One occupancy query and one prospective check

`BuildSpace` (new, pure data, headless) answers for a column: the solid runs
(the terrain run with the hollow spans cut out, then the plates with their
kind and shape, then the solid pieces' spans), whether a band is air, the
floor under and the ceiling over a height, and whether a column lies under
rock. It reads either the world as it is or a step's prospective state, so
placing, breaking, undo and redo all check the state they would leave.

Every consumer moves to it in one package (Codex 2026-10-18, 7), or keeps
the column top on purpose with a note:

- authority: `runs`, `surface`, `top_material`, `rise_for`, `_place_rising`,
  `_place`, `_lintel`, `piece_top`, `terrain_locked`, `terrain_ceiling`
  (`structure_authority.gd:190, 221, 268, 287, 318, 466, 497, 608`);
- plates: placing, `_held`, `_supported`, carving (`structure_plate_ops.gd:29,
  69, 109`);
- rooms: `_boundary`, `_ceiling`, `_links`, `floor_at`, `rooms_in`
  (`housing_rooms.gd:84-133`);
- tool: aim and pick, the stroke's filter, routing, swap and rise, the
  preview's surfaces, grid and ring (`gameplay/rift_tool_aim.gd:184, 197`,
  `rift_tool_pick.gd:35`, `rift_tool_stroke.gd:31, 181, 194, 209, 218, 363`,
  `rift_tool_preview.gd:283, 296, 307, 397, 439`);
- undo (`world_undo.gd:156-203`), death echoes (`world/structure_supply.gd:91`),
  `PlateLook`'s support and occlusion (`plate_look.gd:84, 170`), footstep
  material and colour (`presentation/audio/ground_surface.gd:38`,
  `presentation/footfalls.gd:206`), wall queries (`world/world_ground.gd:131`);
- water joins at tunnel mouths (`terrain_water_places.gd:70, 77, 104`);
- props: they refuse a plate at any height today; they then refuse only a
  plate on the ground step (`world_prop_field.gd:235, 262, 318`).

**Undo** (Codex 2026-10-18, 14): the check runs on the prospective state, so
a plate or piece inside a hollow comes back, and a hollow that closes again is
refused while a structure, a body's place or a buried piece lies in the volume
turning solid. One step journals every split plate key, every mouth hardened,
the props and the matter and energy deltas.

**Rooms**: in a surface tunnel a hollow's rock ceiling counts as a ceiling and
its rock as walls, and hollow floors are candidate floors (user: surface
tunnels count as surface). Caves keep neither core nor home
(`builds.underground` keeps meaning "in a cave").

**Roof refusal** (Codex 2026-10-18, 16): today's gable and hip roofs are plain
plate cells, so no authority can tell them apart. They leave the band with
part 8 (§6.1); the kit's roofs of A4.85 are records of their own kind, which
the authority refuses under rock (a cave world, or a hollow ceiling or ground
above any of their columns). Flat plates and blocks stay allowed (user).

### 2.7 Water, cover, props, tunnels

- Water keeps its rules: on the surface a block on the ground routes a course
  round it, in a tunnel the water flows through it. Tests: a block on a stream
  bed (the course goes round, no pond), a block in a flooded tunnel (the water
  stays), a block at a tunnel mouth (the join is solved on purpose).
- The ground cover is not drawn under a block on the ground (it reads plates
  by interval already).
- The chunk cache (performance.md section 8, rule 11): niches are hollows,
  which already travel in the mesher's windows
  (`world/chunk_runtime_coordinator.gd:110`); blocks are structures, no mesher
  input.

### 2.8 Cave memory and the cut

- Plates and blocks get a **structure shader** of their own under
  `res://art/shaders/world/`: it keeps today's textures and box UVs and
  includes `cutaway.gdshaderinc` and `cave_memory.gdshaderinc`, so the memory
  grey, the cave cut and the Riss-Sog come with it (Codex 2026-10-18, 10). One
  cached ShaderMaterial per material key replaces the StandardMaterial3D of
  `StructureLooks`.
- The home cutaway stays CPU geometry with its real caps and whole collision;
  the shader's discard serves the cave view and the Riss-Sog only, and the two
  are tested together (Codex 2026-10-18, 11).
- Pieces: merged boxes take the structure shader; furniture sprites, glow,
  flat and outline materials and the lights each get the cut and the memory
  on their own path (the world piece shaders of `WorldPieces` where they fit).
  The finds (ore veins, crystals, fungi) are props and get the memory call in
  their piece shaders.
- Meaning: as for the ground, what stands now at a remembered place is drawn
  grey; the raster keeps places, not pictures (Codex 2026-10-17, concept 11).
- Rejected: drawing plates with the built-terrain shaders. It is feasible but
  needs a new attribute contract (edge distance in UV2, tone and foot shade in
  COLOR) and ties the blocks to the terrain shaders the A8.5 look work is
  changing.

BUILT (packages 5a to 5c, 2026-10-21 to 2026-10-24, looks approved by the
user 2026-10-23; changed by the user's word of 2026-10-21 that nothing hides
the player on a see-through raster):

- `dr_world_structure.gdshaderinc` keeps the StandardMaterial3D look (pattern
  or pack tile on box UVs, tint, the natural plates' scale) in three forms
  (lit, glass, unshaded); `StructureLooks.material` gives one ShaderMaterial
  per key through `TerrainCastShaders` (the twins with a cut, both forms in
  the warm-up), and the structure entries left `GeneratedLooks`. The shader
  discards for the cave view, the depth and tunnel views and the Riss-Sog;
  the lit forms take the memory grey.
- No see-through raster (user 2026-10-21): the depth view and the tunnel
  window (5.5 m round the feet) hide with a hard edge and the cellar's half
  raster is gone; the Riss-Sog's raster and the memory's stepped rim stay.
  `DepthCutaway.band_hides` is the one CPU form of both views (the tool's
  rays, `CutawayPieces`).
- A cellar is cut like a room (`StructureCutaway`): over the ground in front
  of it out to `cellar_reach` (the view ray from its floor, at most the depth
  view's 16 m), with caps and its doors clipped. The caps follow the ground
  with its hollows (`caps_in` over `BuildSpace.ground_runs`), lie in each
  chunk's root (`CutCaps`, §2.9) and are rebuilt with a terrain swap under the
  cut (`ground_swapped`, from `TerrainRebuilds`' swap job).
- Every piece keeps its collision in a cut (`StructurePieces._collide` before
  the cut is asked; doors and windows keep their own paths): a view never
  changes what bodies meet.
- Rift cores, matter echoes and a plot's pylons follow `CutawayPieces`; cave
  finds (the lit world piece shader) and built furniture (the prop sprite
  shader) take the memory grey.
- Tests: `test_build_looks.gd`, `test_structure_cutaway.gd`,
  `test_cave_view_leftovers.gd`; review tool `capture_build_looks.gd`.

### 2.9 Looks, collision and jobs

- Full and half blocks go through `PlateLook` as plates do, merged per chunk
  and material. Shaped blocks get their own geometry and are kept out of the
  slab rows that merge collision; occlusion and the CPU cut learn the shapes
  and the hollows (`plate_look.gd:25, 79, 84, 116-119, 189`; Codex
  2026-10-18, 3).
- A stair step collides as two boxes (the front half one step, the back half
  two); a slope as a sloped prism, so walking up it is smooth (the step-up of
  0.55 m would also carry the player over a box).
- Performance, section 8 (Codex 2026-10-18, 12): the structure shader is a
  spatial shader file in a warmed folder (rule 1) and registers its shadow twin
  through `TerrainCastShaders.give` (rule 6); every new StandardMaterial3D
  combination is listed in `GeneratedLooks` (rule 2). First residency,
  cutaway rebuilds and edits queue through `WorldJobs` (rule 7) in bounded
  stages, because `WorldJobs` checks its budget only between calls
  (`world/world_jobs.gd:68`); a chunk's new visuals and collision swap in
  together.

BUILT (package 3, 2026-10-20; package 5c, 2026-10-24):

- Shapes: a stair step is drawn and collides as two boxes, a slope as a wedge
  (its faces wound as Godot's front faces) colliding as a convex hull
  (`StructureBoxes.face`, `collide_hull`); both stay out of the slab rows and
  out of their neighbours' cover.
- A structure chunk is built off the tree item by item (`StructureChunkBuild`:
  the plates, one collision row, one piece, one light cluster, one row of the
  cut's caps, one surface per step), each step until `SLICE_USEC`, a third of
  `WorldJobs.FRAME_BUDGET_USEC`. Its new root (looks, bodies, caps in
  `CutCaps`, lights) swaps in whole, and the old root leaves the tree in the
  same call. `StructurePresenter` requests a build for first residency, an
  edit, a door's swing, a reload and a cut change through
  `world.queue_job("structures", key, …)`; a continuation goes first, a newer
  request discards a build on its way, an eviction frees it.
- Residency waits for the structures: `StructurePresenter.admit` runs in
  `GeneratedWorld`'s visual job right after the terrain's body is staged,
  `_settled_chunk` holds the collision check back while the chunk's build is
  on its way (so `chunk_resident` comes after its structures), and `_detach`
  calls `evicted`.
- A new cut swaps all its chunks and its shader globals in one job
  (`rebuild_together`; `set_room(room, at_once)` swaps at once when the world
  leaves the screen): the screen never shows half a cut. `cancel_together`
  re-requests the builds a cancelled batch parked.
- An edit rebuilds the chunks within `LOOK_REACH` (`MAX_OVERHANG + 2` columns)
  of its touched columns, an undo's whole chunks with the ring round them
  (`StructureLayer.touched_chunks` went); `rebuild_all` requests every
  resident chunk, so a reload also reaches a chunk that had no root.
- A door's build waits while the door swings (`held`) and completes when the
  swing's timer ends; a terrain swap under a shown cut rebuilds that chunk's
  caps in the call (`recap`, to the cut the root was built to).
- Lamps built off the tree stay in the light list; `lights_moved` picks the
  eight nearest again at a swap.
- Tests: `test_structure_chunks.gd`, `test_structure_cutaway.gd`,
  `test_build_shapes.gd`.

### 2.10 Input and the band

- Bauen gets one list, the band; its layers go, the other modes keep theirs.
  `RiftToolWheel.sync` fills the band from the catalogue; the wheel's action,
  apply, pick and saved state, and the HUD's icons, names and stock follow the
  catalogue instead of the layers (Codex 2026-10-18, 13).
- Left click places (a drag paints a row at the start band), right click
  breaks (a drag breaks a row), the mouse wheel turns the band, Tab switches
  the mode, the middle button picks the aimed block's material into the band
  (as Minecraft's pick block), Esc or pad B drops a stroke, Ctrl/Cmd+Z/Y undo
  and redo, G the matter list, F fusion, R rotates furniture and pieces.
- In Bauen right click no longer drops a stroke or switches a layer; a release
  after Esc is consumed. The wheel's height handling, the key hints, the pad
  chords and the layer assertions of `test_mode_wheel.gd` change with it
  (`rift_tool.gd:238, 284`, `rift_tool_wheel.gd:90, 130`,
  `rift_tool_pick.gd:53`, `presentation/mode_wheel_hud.gd:376, 428`).
- Today's other keys of Bauen go (§6.2): the Q lock and its pad R3, H, Shift's
  whole group and the pad's LB for it; `[ ]` and the pad's LB + d-pad up and
  down serve Graben's width and slope only.
- Pad (§6.3): RT places, LT breaks in Bauen and holds the Rissschild in Kampf
  (the twin of the right mouse button); the mode switch moves from LT to d-pad
  up and the layer switch to d-pad down, in every mode and forward only, as
  Tab and right click are on the keyboard.
- Files: `input_bindings.gd`, `rift_tool_wheel.gd`, `mode_wheel.gd`,
  `mode_wheel_hud.gd` (592 lines, split first) and `rift_tool.gd` (597, split
  first). Spells v1 holds none of them (its answer of 2026-10-18); its
  Rissschild is held through `RiftToolMagic.press` / `let_go` on `tool_use`,
  so the pad's LT only has to reach that path. The ults session
  (`feature/spells-ults`) adds an ult key in `input_bindings.gd` and
  `rift_tool.gd`: whichever lands second merges the other first.
- Physics, movement and the input outside Bauen stay as they are; fight's
  right click (the Rissschild, combat.md) is not touched.

Pattern (godot-prompter `input-handling`): semantic actions consumed once in
the tool's input handler (after the UI), the mode deciding what the second
button does; a stroke is press, aim polled while held, release. Rejected:
raw mouse button checks per mode and a second action bound to the same
button, which could consume one press twice.

BUILT (package 6 step 1, `9b94fe9ca`: the splits `RiftToolInput`,
`ModeWheelDiscs` and `ModeWheelTexts`, no behaviour change; package 6a,
`4da5f5131`, which took in the planned 6c). Bauen holds the band
(`ModeWheel.BAND`, filled by `RiftToolWheel` from the catalogue). The
second button is the action `tool_second`: right mouse, or the pad's LT once
per pull (`RiftToolInput.hold` heals a held state that missed its release).
It breaks in Bauen, switches the layer in Magie and is left free in Kampf. The
pad switches the mode on d-pad up and the layer on d-pad down; LB + d-pad up
and down set Graben's width and slope only. `tool_style`, `tool_level_lock`
and `tool_whole` are gone with their keys. The middle button picks into the
band (`RiftToolPick`): a piece or furniture its entry and rotation, a plate
its block or shape, the ground the block of its material.

### 2.11 Previews and the HUD

- The ghost shows the block or the row on the aimed face; a break outlines
  the band; red when the material is short (as today).
- Everything the tool draws in the world gets the cut (the rule of the
  Riss-Sog leftovers): the ghosts and Graben's preview move from
  StandardMaterial3D to a piece shader with the cut, or follow
  `CutawayPieces`.
- Little text: the status line shows cost and stock only (§4.2, row "Status
  and cost").

BUILT (6a `4da5f5131`: the HUD; 6d `49624d521`: the ghosts). The HUD reads
the band. Bauen has no layer chain, no height gauge and no stroke height, and
while placing it shows cost and stock and the keys that drop a row. The ghost
shaders `dr_world_ghost` (depth-tested) and `dr_world_ghost_through` (drawn
through the ground) on `dr_world_ghost.gdshaderinc` replace the
StandardMaterial3D ghosts in their vertex colour and alpha. They are cut per
fragment by `cutaway_discards`, as the structures are, and draw the block,
row, piece and break ghosts, Graben's track, the grid and the reach ring.
`RenderWarmup` draws them ahead (performance.md section 8, rule 1), and the
two "rift ghost" entries left `GeneratedLooks` (rule 2). A stair step's and
a slope's ghost shows its shape (`PlateLook`'s stair boxes and slope faces),
rising away from the figure. A break outlines the band in every column the
plan takes. Review: `capture_build_looks.gd --stage=tool` (block, shapes,
row, break, break row, Graben on the surface) and `--stage=cave_tool`
(Graben in a cave corridor) in `artifacts/build_rework/`, and
`capture_mode_wheel.gd` for the band in the HUD; both approved by the user
on 2026-10-26 ("passt so"). In tall grass a ghost stays faint, because it is
depth-tested behind the grass cover, and Graben's preview in a cave corridor
hides behind the near wall; the user kept both as they are.

### 2.12 What is built already

Every built piece, plate and roof lid keeps loading, drawing and breaking
(with its refund). Door, window, stairs, ladder, fence and chest stay entries
of the band until the kit of A4.85 replaces them; the plate and the gable and
hip roofs leave the band with part 8 (§6.1).

### 2.13 Ores

- Four buildable materials are appended, one per ore (§6.6): `copper_block`,
  `iron_block` and `silver_block` (DE Kupferblock, Eisenblock, Silberblock)
  from two of their ore each, and `dusk_stone` (Dämmerstein) from Dämmererz
  and crystal stone; fusion recipes 2 -> 1 like the planks. Each gets its look
  (`MaterialLooks` palette and pattern), its icon
  `mat_<id>` through the `duskroot-icons` skill (sheets approved by the user)
  and a place sound family (noted for the phase end's audio check).
- The Dämmerstein's veins cast real light: one light per lit cluster inside
  the existing budget (the eight lights nearest the player,
  base-and-housing.md §7.2 row "Lights", and the effect light budget), read
  on the renderer before the merge (user).

BUILT (package 7, 2026-10-24, `19c60ab3a`; committed without a Codex verdict
on the user's word, Codex reads it afterwards):

- `MaterialRegistry` appends the four after `whirl_core_star`, buildable, with
  their fusion recipes; their names in `ui.json`.
- Looks (approved by the user on the close-up 2026-10-23): `MaterialLooks`
  palettes and 16 px patterns, copper plates with verdigris seams, riveted
  iron with rust, polished silver with a shine, dark stone with violet veins.
- The veins glow and pulse in hard steps (user 2026-10-23):
  `MaterialLooks.GLOWS` and `glow_mask` (the pattern's accent pixels), the lit
  structure shader's `glow_mask` and `glow` (zero for every other material, so
  no new shader variant), `StructureLooks.pulse` six steps three times a
  second, driven by the presenter once a frame from the clock.
- The light: `StructureChunkBuild` lights each cluster of touching Dämmerstein
  blocks with one unshadowed OmniLight in the veins' colour 0.5 m over its top
  (a stage of the build), through `StructurePieces.add_light` (the lamps' path
  too), pulsing with the glow inside the eight-nearest budget; approved by the
  user on the renderer in the cave capture (2026-10-24).
- After Codex's read of the package (2026-10-24, follow-up `deda0cef5`): a block
  lights over the steps the home's cut leaves drawn (`PlateLook.drawn_steps`:
  a stair step or a slope cut through stays dark, a block cut through lights
  at the cut), and a cluster grows `GlowClusters.GROW_BLOCKS` blocks per item
  of the build's step, its blocks indexed by step so a tall column costs no
  more per block. A cluster across a chunk border is lit, and is a light
  island, once per chunk part (user 2026-10-24: the parts of a large build
  each light for themselves, at the cost of a light slot per extra part).
- Each cluster is also a light island like a lamp (user 2026-10-24, in the
  follow-up `deda0cef5`): `StructureAuthority.light_islands` takes one per
  cluster within a chunk at `LIGHT_RADIUS` (hostile mobs keep 4 m away, the
  cold does not reach it), worked out again only when the chunk's plates
  change. `GlowClusters` grows the clusters for both, the light and the
  island; `MaterialRegistry.LIGHT_CASTING` names the materials that cast
  light (their look's glow strength stays `MaterialLooks.GLOWS`).
- Icons (`duskroot-icons`): `mat_copper_block`, `mat_iron_block`,
  `mat_silver_block`, `mat_dusk_stone` from sheets M6 and M7, picked and
  approved by the user; masters and runtime atlas v6 (ability-icons.md §9).
- The place sounds wait for the phase end's audio check.
- Tests: `test_ore_blocks.gd` (indices, recipes and unique pairs, names, a
  build round trip with the matter back, glow mask and pulse, one light and
  one light island per cluster, the home's cut, a large cluster over several
  items, a chunk border); review tool `capture_build_looks.gd` (the surface row, the
  close-up `surface_ores`, a Dämmerstein pillar in the cave).

### 2.14 Multiplayer

Intents carry anchors and cells; the authority re-derives occupancy, support,
shapes, rock above and costs from them (§2.1); records stay serialisable and
nothing lives only on a client. Undo stays per actor.

## 3. Packages (PROPOSED order, one commit each with its tests)

Codex moved the contracts and the undo ahead of the mutations and the shape
records next to their presentation (Codex 2026-10-18, 17).

1. **Splits** without behaviour change: `structure_authority.gd`,
   `terrain_edit_authority.gd`, `rift_tool.gd`; the existing tests.
2. **Space and undo**: `BuildSpace` with the prospective state, every consumer
   of §2.6, the pure face-anchor helper, the undo check on the prospective
   state. Tests: several spans and headroom, plates and pieces in a tunnel,
   undo and redo round trips (the first plate and piece undo test), rooms
   under rock.
3. **Shapes**: the flag fields, codec version 3 with frozen masks, the shaped
   geometry, collision, occlusion and CPU cut in `PlateLook`. Tests: round
   trips of versions 1, 2 and 3, a damaged file, shape bits refused in
   version 2, shaped collision.
4. **Authority**: placing in hollows with the support contacts, the break
   gesture (plate split, top, niche, hollow faces, break-through, the scoop),
   locks by interval, the routing of the gesture's two intents, core and home
   in surface tunnels. Tests per refusal and per break kind, the niche cases
   of §2.5, undo of each.
5. **Looks and memory**: the structure shader with the cut and the memory, its
   shadow twin, the warm-up and `GeneratedLooks`, pieces and finds, the
   bounded `WorldJobs` stages. Captures for the user.
6. **Input, band, previews**: `BuildCatalogue`, the wheel's band, the
   bindings, the face aim, ghosts with the cut, the HUD. Tests:
   `test_mode_wheel` and a stroke test.
7. **Ores**: materials, recipes, looks, icons, the Dämmerstein's light.
   Tests: unique recipe pairs, buildable round trip.

Then the docs in one pass and the phase end's audio check.

BUILT on `feature/a48-build-rework`, each with its tests in the suite and a
Codex gate pass unless named; up to package 7 in `main` since 2026-10-24,
package 6 and 4b built 2026-10-25/26 and in `main` since 2026-10-26 (`d5f6b2560`) (the user's order of
2026-10-23: 7 before 6, and 6 only once `feature/spells-v1` and
`feature/spells-ults` are in `main`, since both change `rift_tool.gd`,
`rift_tool_wheel.gd`, `mode_wheel.gd` and `mode_wheel_hud.gd`):

| Package | Commit | What it made |
|---|---|---|
| 1 Splits | `386f0a6be` | `StructurePieceOps`, `TerrainMatter` (static, no behaviour change); `rift_tool.gd` waits for 6 |
| 2 Space and undo | `b4c7223eb` | `BuildSpace` (ground minus hollows plus plates and solid pieces, a prospective view); `WorldUndo` checks the state a step leaves; pieces never reach into rock, stairs and ladders never climb through a tunnel's ceiling |
| 3 Shapes | `1111422c6` | stair step and slope in two flag fields, codec version 3 reading 1 to 3 with frozen masks (§2.9 BUILT) |
| 4 Authority | `34bd5abce` | plates in air, support through the occupancy query, hollow targets that name their ceiling (niche, floor lowered, ceiling raised), plot protection per column (`guarded`), no hollow under a solid piece (`bears`), rooms under tunnel rock |
| 5a Looks and memory | `0bef1dc9d` | the structure shaders (§2.8 BUILT) |
| – No see-through raster | `a5af58c91`, `5ad844644` | the user's word of 2026-10-21 (§2.8 BUILT); committed without a Codex verdict on the user's word, Codex's two blockers fixed in the follow-up |
| 5b Pieces and finds | `51f332566` | cores, echoes and pylons follow the cuts; finds and furniture take the memory grey |
| 5c Jobs | `9e6455110` | structure chunks through `WorldJobs` (§2.9 BUILT) |
| 7 Ores | `19c60ab3a`, `deda0cef5` | §2.13 BUILT; committed without a Codex verdict on the user's word, Codex's three majors and a minor fixed in the follow-up (Codex pass), the Dämmerstein a light island |
| – Split before the merge | `33b864289` | `generated_world.gd`'s edit intents and reload into `WorldEditing` (§1.6 BUILT) |
| 6 step 1 Splits | `9b94fe9ca` | `RiftToolInput`, `ModeWheelDiscs`, `ModeWheelTexts` (no behaviour change) |
| 6a Band, placing, breaking | `4da5f5131` | §2.1, §2.2, §2.4, §2.5 (on today's ops) and §2.10 BUILT; the pad part of 6c pulled in after Codex's block (6c needs no commit of its own) |
| 4b The break's terrain op | `9cc17ce54` | terrain op `break`, locks by interval (§2.5 BUILT) |
| 6b Breaking a row | `135c0fb33` | the right drag, one water solve per gesture (§2.5 BUILT) |
| 6d Ghosts with the cut | `49624d521` | §2.11 BUILT |
| 6d Back faces, shape discs | `8d3c97dd2`, `f75988f9d` | `RiftToolAim.facing` (§2.1 BUILT), the review stages `tool` and `cave_tool`; the shapes' discs, icons v7 |
| – Audio check | `a5261e6ec` | blocks sound in the material their edit took or gave back, the copper, iron and silver blocks as metal, the swap's sound removed (sfx-backlog.md) |

## 4. Risks and what must hold

- **Saves**: the readers of versions 1 and 2 stay; nothing is converted; a
  damaged region still fails the world closed.
- **Performance, section 8**: rules 1, 2, 6, 7 and 11 as in §2.9 and §2.7.
- **The cut**: every new drawing in the world (block looks, ghosts, the
  Dämmerstein's glow) follows the cave view and the Riss-Sog.
- **Physics and movement**: only new collision shapes in the world; the
  player's step-up and the mobs' footing (they read collision,
  `entities/mobs/mob_footing.gd:27`) stay unchanged.
- **No half state**: every consumer of §2.6 learns the hollows in one package.
- **Splits** come before a file grows past ~600 lines.
- **Other sessions' files**: the look probe session works in
  `terrain_side.gdshader`, `terrain_top.gdshader` and `terrain_cliff.gdshader`
  (A8.5 look work, 2026-10-18), the ults session in `input_bindings.gd` and
  `rift_tool.gd` (package 1 splits the latter); each package reads the board
  first.

## 5. Codex's control read (2026-10-18)

`codex exec -m gpt-6.1-sol`, read-only, against this draft and the code at
`fbbc63d3a`; seventeen findings, the blockers checked in the code by the
orchestrator. Confirmed: blocks as thickness-2 plates without a format
change; niches fit the hollow storage and its `ROOF` rule; the chunk cache
already carries hollows. Taken over: frozen flag masks per codec version and
no lowest-version writer (§2.3); shapes in collision, occlusion and the CPU
cut (§2.9); breaking ground as its own key, not `cut`, the scoop kept, locks
by interval, the real removed volume charged (§2.5); the complete consumer
list of the occupancy query and the props' false refusal (§2.6); explicit
support contacts (§2.4); undo on the prospective state (§2.6); one result
path per authority and one water solve per step (§2.5); roofs need an
identity before an authority can refuse them (§2.6); a structure shader of
its own instead of the terrain shaders (§2.8); bounded `WorldJobs` stages and
the twins and warm-up registered (§2.9); the band's full reach into the
wheel, HUD and tests (§2.10); the new package order (§3). Codex also read
"support as today" as the per-stroke count; the user kept it so (§6.4).

## 6. The user's answers (DECIDED, 2026-10-18, AskUserQuestion)

| # | Topic | Decision |
|---|---|---|
| 1 | Old house pieces | **Stay in the band until A4.85**: door, window, stairs, ladder, fence and chest remain entries until the kit replaces them, so a home with a door can still be built; the plate and the gable and hip roofs leave with part 8, because the lasso that drew them goes. What is built keeps loading |
| 2 | Today's other keys of Bauen | **Cleared up**: the Q lock goes (a row keeps its start band, side faces bridge gaps), H goes (blocks are cubes; natural ground keeps its style), `[ ]` serve Graben only, Shift's whole group goes (one block per click, a drag for a row) |
| 3 | Pad | **LT breaks** in Bauen and holds the Rissschild in Kampf, the twin of the right mouse button; the mode switch moves from LT to **d-pad up** and the layer switch to **d-pad down**, in every mode |
| 4 | Support | **As today**: the 6 m count runs through one stroke; a dragged row ends 6 m from its support, a block clicked beside another always holds (a bridge built block by block never ends, as in Minecraft or Terraria) |
| 5 | Breaking a placed block | **Rift energy as today**: each step costs as a plate step does; the material comes back whole. Natural ground costs as Dissolve does |
| 6 | Ore blocks | **2 ore -> 1 block**: copper block, iron block and silver block from two of their ore each (like planks from wood); the Dämmerstein from Dämmererz and crystal stone |
| 7 | Material swap | **Goes** with the templates: breaking and placing again replaces it (supersedes qol.md §15.1 row "Material swap" for Bauen) |
