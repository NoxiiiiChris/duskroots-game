# Alpha A4.5 — Ledges, floors, furnishing (plan, 2026-09-28)

Branch `feature/a4.5-ledges-floors-furnishing` (from `main` @ `813d2a8e`).
Decisions: [alpha-plan §7.2](../plan/base-and-housing.md#72-a45-decisions-user-2026-09-28);
scope and exit criteria: alpha-plan §11. Mockups: `artifacts/a45-mockups/`
(Blender scene script kept in the session scratchpad, same pixel post as A4).
Status (2026-09-29): **built; merge into `main` approved by the user**
WP1–WP11 committed; `main`
and the props queue 4 branch (`claude/objective-jemison-7dd5ee`) merged in.
State and verification: [Build state](#build-state-2026-09-29) below.

## Starting point in the code (checked 2026-09-28)

- Terrain = one height per 0.5 m column (`TerrainEdits`, `TerrainEditAuthority`,
  `TerrainContourMesher`); overhangs cannot live there.
- Plates already exist per column **and bottom step** (`StructureLayer.plates`,
  `Vector3i(material, thickness ≤ 16, group)`), are stackable (a plate on a
  plate counts as supported), collide (`PhysicsLayers.STRUCTURES`) and have a
  support check (`StructureAuthority._supported`, `MAX_OVERHANG = 6` columns
  = 3 m). So upper-floor walls are possible as thick plates today; what is
  missing is targeting, tooling and looks.
- Pieces always stand on the **terrain** height of their footprint
  (`StructureAuthority._place`), never on a plate.
- `HousingRooms` knows one floor (floor = terrain height, roof = any plate
  ≥ 2 m above); the cutaway (`cutaway.gdshaderinc`, `StructurePresenter.set_cutaway`,
  `_build_cut_caps`) cuts one plane at floor + 1 m.
- Pad d-pad left is `tool_mode_prev`; G, Q, L3 and R3 were free
  (`gameplay/input_bindings.gd`).

## Work packages (build order)

1. **Plate data v2**: per plate a style (soft/hard) and a `natural` origin;
   `.dkst` VERSION 2 (v1 still loads). Partial dissolve of a plate (0.25 m
   steps from the top) with exact refund. Support 6 m (`MAX_OVERHANG = 12`).
2. **Higher-level targeting**: cursor ray against terrain **and** plates;
   strokes start on the hit surface; level lock (Q / R3, toggle, gold plane
   in the preview). Shape/Dissolve/templates on plate surfaces build or cut
   plate columns (routing terrain vs. plate cells per column); pieces stand
   on the highest surface under their footprint (terrain or plate top).
3. **Plate look B**: a plate mesher with the terrain look — soft rounded
   outline from the contour mesher's rules, stepped underside back to the
   support, material side textures and top outline; hard plates stay square.
   Budget: edit → visible ≤ ~100 ms, no frame > 16.7 ms.
4. **Natural overhangs**: deterministic from seed + natural field (no file
   until edited): ledges on ≥ 1.5 m cliffs, overhanging cliff edges, rare
   arches, rare floating islands (magic biome). Dissolving them records
   removal deltas like props; they yield stone (biome material on top).
5. **Floors**: `HousingRooms` per floor (floor = terrain or plate top,
   ceiling = next plate above); floors connect through stairs, ladder or
   openings, a connected floor inherits "home" from a door room; cellar
   (pit + ground-floor plate). Stairs piece (straight, 0.5 m steps, length
   from height, R rotates). Ladder piece + climb state (fails closed until
   the climb clip is approved). Core panel counts floors as rooms.
6. **Cutaway per floor (3A)**: cut plane = player floor + 1 m for camera-side
   walls, everything above the floor's ceiling hidden, far walls end at the
   ceiling; cut caps per floor. Cellar: camera-side terrain in front of the
   cellar drawn half-transparent (depth-rule style) instead of cut.
7. **Clips** (skill `duskroot-blender-sprites`): Rifthollow **climb** and
   **sleep**, stepped key poses, 8 directions where needed, user pose
   approval before integration; backups/hashes per AGENTS.md.
8. **Furnishing**: own ring (hold G / pad L3, only on the own plot); pieces
   bed, table, chair, shelf, rug, plant, picture, lamp, lantern (open) and
   crystal lamp, rift shelf (shape splinters); C+ props through
   `tools/blender_pixel/props/world_props.py` in four rotations. Bed: E to
   sleep until morning (co-op: all players), "rested" (full HP/energy),
   respawn at the last bed. Light: warm lamps/lanterns, element-tinted
   crystal lamp, real lights with a budget (Compatibility renderer light
   limits), hostile mobs avoid a small radius. Comfort per room from varied
   decoration → a few home-bonus steps, icon in the core panel.
9. **UI assets**: comfort icon/stages for the core panel, furnishing ring
   icons; GPT Image 2.5 prompts in `~/Desktop/Duskroot_GPT_UI_Assets/A4.5/`,
   code placeholders until reviewed.
10. **QOL package** (alpha-plan §15, user 2026-09-28): undo/redo of own
    strokes and placements as authority intents (refused when others built
    over it); pipette (middle click); material swap with 1:1 refund; live
    lasso dimensions, toggleable 0.5 m grid, range ring; plot chests feed
    building and fusion; quick-store (all except a minimum, into nearby
    chests); real pause in single player (clock, mobs, echo decay stop;
    co-op keeps running). Ask the §13.15 details before building each item.
11. **Verification at the end** (not per step): focused suites one by one
    with the 240 s watchdog (`test_structures` extended, new plate/floor
    tests, `test_no_inventory`), captures `game/tests/capture_a45_review.gd`
    → `artifacts/a45-review/`, checked at native and zoomed scale.

## Build state (2026-09-29)

| WP | Commit | State |
|---|---|---|
| 1+2 plate data v2, higher-level targeting, level lock | `6007d7ab` | built |
| 3+4 plate look B, natural rock forms | `cfe77ec0` | built (forms are own outcrops of natural plates, ~1 per 60×60 m) |
| 5 floors, stairs, rope ladder, fibre | `b5cc1bcc` | built |
| 6 cutaway per floor, cellar dither | `faa482c8` | built |
| 7 climb / climb exit / lie down / sleep / get up clips | `aafef0d9` | built, poses approved by the user (neutral style) |
| 8 furnishing, bed, ladder climbing, lights, comfort, splinters | `ee2253bc` | built; furniture still placeholder blocks (C+ look pending) |
| 9 UI assets | — | placeholder icons in `game/art/2d/ui/a45/`; GPT prompts in `~/Desktop/Duskroot_GPT_UI_Assets/A4.5/` |
| 10 QOL (undo/redo, pipette, swap, dimensions, grid, reach ring, chest supply, quick-store, pause) + file splits | `20d1ae28` | built |
| 11 verification | `8e96469c`, `f0a270dc`, `f2793d7d` | captures reviewed; suites deleted afterwards (see below) |
| Merges | `5f6ee753` (main: 1 m doors, mobs vs structures), `b483c234` (props queue 4) | door width ported into the split files |

Build-session decisions are recorded in alpha-plan §7.2/§15.1 and the
session log; the binding ones: undo 20 steps per session, refused when
another actor changed an affected column/plate, when the reverse material or
energy is missing, or when the step took a find (final); pipette middle click
/ pad LB+Y; swap as its own template (top N steps, 1:1 refund, no energy);
grid N / pad Back held; chests on the own plot feed building and fusion
(memory first, nearest chest next); quick-store keeps 20, "nearby" = 12 m on
the same plot; real pause only in the pause menu, single player; the focus
crystal sits centred over the selected cell.

### Verification (2026-09-28/29)

- Review captures `game/tests/capture_a45_review.gd` → `artifacts/a45-review/`
  (17 shots, 1280×800, checked at native and zoomed scale): natural form,
  house outside, stairs + soft overhang, ground floor day/night (lights),
  upper floor cutaway, cellar dither, climbing, asleep, radial with swap,
  swap preview, stroke dimensions, undo before/after, grid, reach ring with
  grey crystal, chest quick-store. The capture chooses a site without natural
  plates (a rock form inside the walls had opened the upper floor) and has a
  headless `probe` mode with room diagnostics.
- Fixed from the review: freed lights in `StructurePieces.update_lights`
  (per-frame script error), the quick-store caption now sits above the
  casket lid instead of over the clasp gem.
- Suites before deletion (after both merges, one by one, 240 s watchdog):
  `test_no_inventory` 33/33, `test_a45_structures` 72/72, `test_world_undo`
  35/35, `test_structures` 73/73, `test_mob_structures` 17/17,
  `test_world_props` 46/46, `test_terrain_edits` 67/67, `test_matter_memory`
  97/97. On 2026-09-29 the user had **all** suites deleted as partly
  outdated (`b0143833`); a new test (at most two runs) and a clean
  `tools/check.py` follow at the end of the next phase. `tools/check.py`
  still names the deleted suites until then.
- World start after the queue 4 merge: headless 6.9–7.5 s under load
  against the 10 s `START_DEADLINE_USEC`; windowed captures missed the
  deadline twice while the game ran in the editor (bootstrap fallback).

## Open (ask when reached, do not decide)

- Final UI art for the placeholder icons (GPT sheet 2).
- Balancing of comfort bonuses and furniture costs (start values in place).

Decided 2026-09-29 (alpha-plan §7.2 follow-ups; built on
`claude/inspiring-sammet-6288ba`): merge into `main` approved; furniture C+
first batch (bed, table, chair, lamp, four rotations, native-size stills for
approval) then the rest; world start: measure the cover builds during loading
first, defer them until `READY` if confirmed (deadline stays 10 s); cutaway
corner column is cut with the camera-side wall.

Follow-ups built 2026-09-29 (on `claude/inspiring-sammet-6288ba`, after the
A4.5 merge into `main` at `7e7a56f5`):

- Cutaway: the far corner columns are cut with the camera-side wall
  (`bc967c27`).
- World start: measured; ground-cover builds start at `READY`, nearest first
  (`337395d1`). The start stays worker-bound (contour mesher ~340 ms per
  chunk, not faster with more workers); the mesher speed-up moves to A4.7.
- Furniture batch 1 in C+ (bed on four posts, table, chair, 1.5 m floor
  lamp), `furniture_props.py` + `FurnitureSprites`; batch 2 and the chest
  (user references) are next.
- Prop stage `game/tests/capture_prop_stage.gd` (~3 s, size report) and the
  binding size rule: props at their rendered size (square texels), the
  Rifthollow frame 3.4 m, camera zoom 21 (14.5–24). Verified: prop stage
  factors 0.91–0.98 (before ~0.6), `capture_grass_props.gd` 59/59, one
  house capture (`artifacts/a45-review/final_*`).
- Creature sizes (user decisions, alpha-plan §7.2): fox ~0.9 m (juvenile
  0.63 m), moosling ~0.9 m, slimes 0.5 / 0.7 / 1.0 m, sprites square like
  props; wander pace, walk cycles, bodies, depth radii, contact shadows and
  the slime contact reach follow the size, flee/pounce/catch-up speeds and AI
  radii stay; finer creature texels until the A7 re-render; player attacks
  reach from the target's body edge. Verified: prop stage preset
  `creatures`, all six on target (0.51 / 0.69 / 1.00 / 0.89 / 0.90 /
  0.61 m); a world smoke run (9 slimes, 3 mooslings, a hop across 12
  chunks) without script errors.
- Ground cover: builds queued for a chunk are dropped when the chunk is
  evicted (they raised "previously freed" script errors after fast moves).
- Frame time (prop quads 1/cos(e) taller, measured 2026-09-29 in a forest at
  zoom 21, 1280x800, vsync off, A/B inside one run): ~12 ms per frame either
  way (difference < 0.1 ms, noise); ground cover ~0.7 ms, props ~0.3 ms; the
  rest is terrain, shadows and lighting. Scripts take ~0.7 ms: the frame is
  GPU-bound. Note for measurements on macOS: the app turns vsync back on
  from the settings, and a window in the background stops drawing.

## Swamp ground cover (2026-09-29, queue 4 continued)

Branch `claude/frosty-swirles-dd4173`. User decisions (asked one by one):
look B from three in-game mockups (sedge + cattail clumps), free spots where
water lies grown naturally (ponds/puddles free in every biome, the swamp's
wet texels free, 12 % clearings), reeds to the water's edge, liveliness
"sumpfig", reed bits plus drops, a tussock round every prop's foot on free
ground. Code: `GroundCover.STYLES` per texture set, `GroundCoverAtlas`
(painters), `GroundCoverProps` (stands, rims, tussocks), per-set materials
and particles in `GroundCoverField`; the cover shader uses the shared
`terrain_texel.gdshaderinc`. Tools: `capture_grass_props.gd` became
`capture_cover_props.gd` (`COVER_BIOMES`), new `capture_cover_looks.gd` and
`cover_spot.gd`. Verified: swamp 15/15, grass 59/59; frame time cover
on/off within noise. Details: `docs/pipeline/README.md` "Standing ground
cover and ground contact".

## Magic ground cover (2026-09-29, queue 4 continued)

User decisions: build now and review on a stage (the magic biome is not
generated yet), look C (free rift joints, pale violet glowing tips), a
little taller than the grass, blade bits plus glowing sparks. Code: magic
entry in `GroundCover.STYLES`, glow uniforms in `ground_cover.gdshader`,
`GroundCoverField.PARTICLES` table (bits, drops, sparks), review stand-in
`GroundCover.try_biome_as` + `cover_spot.gd show_as`. Verified: magic 18/18
on the stage (foot ≥ 97 %); Sonnet review, nits fixed. Next: snow, desert,
stone, volcano (new biome).

## Snow ground cover (2026-09-29, queue 4 continued)

User decisions: natural continuous snow instead of humps, hills via fBm
(look C), tracks that drift shut in 30 s, bursts on landing; the see-through
silhouette must not show feet through any cover; review tests start right
in the biome. Code: `GroundCoverLayer` (layer mesh, grid fBm), `ground_layer.gdshader`,
`GroundCoverTrail` (print map), prints/craters/bursts in `GroundCoverField`,
shared `ground_cover_actors.gdshaderinc`, silhouette floor in
`dr_character_occluded.gdshader` + `Player.set_cover_height`,
`GeneratedWorld.biome_point` / `App.developer_spawn_biome`. Verified: snow
34/34 props, swamp/grass regression runs, burst spawns on a 1.6 m drop,
frame time with/without snow within noise; build 18 → ~3–7 ms per
quadrant after optimising (machine under load). Sonnet review, findings
fixed (seams, false landings, time wrap, byte rounding, render pass kept
opaque to protect transparent effects). Open: cover inside player-built
structures (floors on covered ground) is not handled yet.

## Desert ground cover (2026-09-29, queue 4 continued)

User decisions: look A (thin sand ~5 cm with low waves, sparse dry straw
tufts in loose groups), tracks drift shut in 30 s. Code: a style may carry a
layer and tufts (`GroundCoverSnow` renamed `GroundCoverLayer`, surface and
mesh split, tufts rooted on the layer via `depth_at`; `ground_snow.gdshader`
renamed `ground_layer.gdshader`); tuft and layer materials split
(`material` / `layer_material` / `materials_of`); style keys `density`,
`tones`, `layer_shader`; particle kind `grains`; separate tuft trail and
layer print bookkeeping in `GroundCoverField`; stream cells carry no cover
(terrain session request). Verified: desert 31/31 and snow 34/34 props
(`capture_cover_props.gd`), three looks captured in the desert via
`capture_cover_looks.gd` (landing shot now timed). Open: cover inside
player-built structures (user: binding for all cover, next package).

## Cover and structures (2026-09-29, queue 4 continued)

User decision (binding for all cover): no cover through player-built
pieces, floors or rugs; it grows up to their edge, layers run down to the
ground against a structure ("Passt" on in-game shots). Code:
`StructureLayer.covers_ground` (solid pieces, plates, flat rug/echo),
`GroundCover.built_over` (the cover's reach above the ground, flush tops),
blocked layer vertices get depth 0, `GroundCoverField` treats actors on a
structure as outside the cover and regrows only the quadrants around
touched columns on structures_changed (`StructureLayer.touched_columns` /
`touched_chunks`, shared with the presenter; data-only changes regrow
nothing). `structure_layer.gd` grew past 600 lines: its region file format
moved to `StructureRegionCodec` (round-trip checked). Quadrant build
time without / with the test structures (machine under load from other
sessions): grass 4.1 / 4.2 ms, snow 8.7 / 9.1 ms, desert ~12 / ~15 ms;
structures are looked up only on the columns they stand on, the layer
samples per column instead of per vertex. Verified: `tests/capture_cover_structures.gd` in grass, snow and
desert (built / removed).

## Stone ground cover (2026-09-29, queue 4 continued)

User decisions: look A (moss cushions on the moss, gravel in the joints,
rare single pebbles), stiff + grey grains. Code: painters `moss` and
`gravel` (`GroundCoverAtlas`, per-kind `tones`), per-kind `on_tones` and
style `stray` (tile tone masks moved to `GroundCoverMasks`), `stiff` kinds
(instance custom w, `ground_cover.gdshader`). Natural pattern (user): world
moss field `terrain_moss.gdshaderinc` / `TerrainMoss` on the tops' texel
grid (`TerrainTexel`, the GDScript twin of `terrain_texel.gdshaderinc`),
a shared contract with the A4.7 terrain session, which paints the moss in
terrain_top.gdshader on a moss-free stone tile; moss cushions `on_moss`,
gravel `patch`; low props keep only the low moss cushions in their stand.
Verified: three looks captured in the stone biome; stone props via
`capture_cover_props.gd`, 48 of 50 pass (the foot band there is now capped
at the short cover's mean height, pebbles are lower than grass; bush 44 and
rock 20 keep a visible but patchy pebble ring); `capture_cover_structures.gd`
in stone (floor, fence, rug free; quadrant build about 3 ms, as grass).

After the A4.7 merge (2026-09-30): gravel on the natural rock tile's crack
tone `5f5d69`, moss cushions in the painted moss tones
(`TerrainPresenter.STONE_MOSS`, `GroundCoverAtlas` takes Colors as tones);
`GeneratedWorld.biome_point` allows one step of rise in its open
neighbourhood (v6 swamps have no level 7x7 patch, so the review tools fell
back to a grass stage). Verified on the real biomes: swamp 15/15 (mud banks
with reeds to the lake), grass 42/42, snow 34/34, desert 31/31, magic 18/18
(stage), stone 47/50 (patchy pebble rings as before).

## Old hanging rocks seated (2026-10-02, props queue)

The 17 rock sprites that `contour_seat.py` listed as hanging came from seven
source models whose real base lies 2.5-11.1 cm above the model's lowest point
(a loose splinter, pebble or leaf tip lifts the whole model at render time).
`world_props.py` got a seat step for rocks (`base_height`, `seat_in_ground`,
`SEAT_MIN_M` 2 cm, `SEAT_ROOT_M` 2 cm, `SEAT_MAX_M` 0.15 m; sink per sprite in
`provenance.json`), and `build --only` now keeps the catalogue's biome weights
and list order. The seven models were rebuilt with user approval (same ids,
backup `~/Desktop/Duskroot_Archive/2026-10-02_rocks_before_seat/`). Seat check
of all 210 rock and ruin sprites: 150 seated, 60 to check, 0 hang; of the 17:
13 seated, 4 to check (`bp_rock_49`, `bp_rock_52`, moss and swamp: leaves at
the rim). Prop stage size check passed (`capture_prop_stage.gd`, tag
`seated_rocks`: all seven models factor 1.00). Later results the same day:
the stone cover check (`capture_cover_props.gd`, `COVER_BIOMES=stone`) ran,
48 of 50 props pass (the three seated bare ones: `bp_crystal_18_bare` foot
97 %, `bp_crystal_50_bare` 90 %, `bp_rock_20_bare` 80 %); the two failures are
`bp_bush_44` (36 %, expected, it has left the game) and `bp_rock_05_bare` with
0 % foot (untouched; the capture shows no foot pixels were counted, which
looks like a measuring fault; a single re-run, `COVER_ONLY=bp_rock_05_bare`,
is a game start the user has not released: open). The owed paving capture
(`capture_cover_mobs.gd`, `COVER_BIOME=snow COVER_PAVING=1 COVER_KINDS=slime`)
ran and is fine: the paving lies bare in the snow, the player stands on it
unsunk, off the paving player and slime sink as before. Closed. User
decisions: `bp_bush_44` is replaced by a new self-modelled bush (built, see
the woodland set below); the tree rework follows right after, before the
basalt and slag props.
Details: `Documentation/domains/art-and-presentation/prop-and-ground-decisions.md`.

## Ten trees re-rendered with a new crown look (2026-10-02, props queue)

The old tree sprites took their tones from the props' nearly frontal sun, so
crowns read speckled, and the bark rule coloured the conifers' lower boughs
brown. New module `tools/blender_pixel/props/tree_look.py` (`LOOKS`,
`REWORKED`, `look_of`, `stylise`); `world_props.py` renders an extra light
pass `<name>_toplight` (`tree_look.TOP_LIGHT`, a sun from the upper left) for
a job with `"top_light"`. Look chosen by the user on mockups ("2 für Laub, 3
für Nadel"): broadleaf trees with clear light-on-top, dark-underneath clumps
and a wide five-tone ramp, conifers calmer with hardly any hue swing and no
bark rule. `bp_tree_00`, `01`, `02`, `03`, `04`, `08`, `09`, `10`, `17`, `18`
were rebuilt in place after the user approved all ten before/after sheets
("Passt soweit alles"); silhouette, size, anchor, normal map and catalogue
entries are unchanged (backup `~/Desktop/Duskroot_Archive/2026-10-02_trees_before_rework/`).
Prop stage size check of the ten (`bp_tree_00, 01, 02, 03, 04, 08, 09, 10,
17, 18`, `artifacts/prop-stage/trees_rework_a/b_*`): factor 1.00 to 1.02, all
ok. Not yet seen in the game. The remaining GLB trees stay unturned and
mirrored at random (user decision 2026-10-02: their models have a front only,
so they cannot be turned); forest composition was the second package (built
2026-10-03, see the last section of this log). Details:
`Documentation/domains/art-and-presentation/prop-and-ground-decisions.md`.

## Woodland set: self-modelled trees, stumps and the berry bush (2026-10-02, props queue)

Commit "props: self-modelled trees, stumps and the berry bush (woodland set)"
on `claude/reverent-stonebraker-7154da`, merged into main on 2026-10-02 on
the user's word (with the seated rocks and the ten re-rendered trees). The world props
branch is in main (51863444) and main was merged into this branch (3da6d9df);
its session reported its owed numbers: all runs passed, six of its 20 bare
rubble sprites have 55-64 % foot on stone (above the 50 % gate).

New prop set `woodland` (id prefix `wood_`): `tools/blender_pixel/props/tree_props.py`
(set tool) and `tree_models.py` (Blender models); 17 models (two slim
conifers, a young conifer, round broadleaf, oak, young broadleaf, birch, egg
tree, weeping tree, palm, two bare trees, three charred stumps, two berry
bushes), each in three turns (0, 120, 240 degrees, never mirrored; user
2026-10-02), 51 sprites in `game/assets/runtime/world/props/woodland/`, 51
catalogue entries (status review). Look decided by the user on two mockup
rounds (bark and leaf patterns, finer leaves, needle sprays; conifers show
their trunk), then "Ja, einbauen" on the real sprites. Biomes by the user's
decision (palm in the desert only, charred stumps in the ash fields at about
one prop in six). No triangle limit for trees (the largest model has about
28k). `bp_tree_05`, `15`, `16` and `bp_bush_44` are replaced and gone from the
game (backup `~/Desktop/Duskroot_Archive/2026-10-02_trees_05_15_16_bush_44_replaced/`);
existing worlds get partly different trees at the same spots.

Shared changes: `model_kit.py` part `limb` and `Kit.export(..., max_triangles)`;
`prop_sets.py` spec key `look` (top light pass, `tree_look.stylise`), trunk
collision for category tree, `depth_strength` per spec; `tree_look.py` options
`texture`, `bark_clusters`, `bark_tones`, `accents` (the ten reworked trees are
unchanged); `world_props.share_pack_weights`: every main-layer tree and bush of
a biome shares the pack's weight sum of its category (grass 55/51, grove 38/23,
magic 24/6, forest 46/21, swamp 27/24, snow 62/6, stone 22 trees, desert 23
trees), so the density per biome is unchanged and only the mix changed; the
ash fields' stumps carry their own weight (4 per turn, 36 together).

Checks without a game start: the catalogue loads headless with all 1018 props
(51 `wood_`, none of the four replaced); seat check `contour_seat.py --ids
wood_`: 51 sprites, 45 seated, 6 to check (five berry bush turns, one oak
turn), 0 hang (the berry bush was lowered until its lowest leaves reach the
ground; the first build hung 10-13 cm). Sonnet code review before the commit:
one blocker (the three turns of a prop shared one `biomes` dict, so the weight
split was lost), fixed and verified by the sums above; typing, named pattern
constants and stale comments fixed too.

Prop stage size check of the 17 new models (released by the user 2026-10-02):
one turn each, factor 1.01 for the fifteen trees and stumps, 1.04 and 1.05 for
the two berry bushes, all ok (results `artifacts/prop-stage/wood_a/b/c_sizes.txt`).
The remaining GLB trees cannot be turned: a review build rendered the 17 of
them at 0, 120 and 240 degrees (scratch only), and these relief models from
image-to-3D have a front only (flat slabs and wrongly coloured backs). User
decision 2026-10-02: they stay unturned and mirrored at random; the turn change
in `world_props.py` was not committed.

Open: game starts the user has not released (cover checks of the berry bush in
grass, forest and swamp, a look at the new trees in the game, the single re-run
for `bp_rock_05_bare`); forest composition (about seven cover props
per 16 m chunk in the green biomes now) as the second package (built
2026-10-03, see below); ash crystals
take the flame element with the next reviewed rock build (done 2026-10-04, see
"Magic rocks and flame crystals" below). Unchanged: recolour
the existing rocks to the ruins' stone, basalt and slag props and a basalt rock
set (mockups first), plants for stone, snow, desert and ash (built by its own
session, not in main yet), splitting
`game/scripts/world/cover/ground_cover.gd`, the magic cover check, A4.8's
moved-water captures.

## Forest composition: groves (2026-10-03, props queue)

Commit 63b5bc74 "props: forest composition, trees stand in groves with
clearings" on `claude/reverent-stonebraker-7154da`; merged into main on
2026-10-03 by fast-forward on the user's word (main at 5eaceda1; backup of the
old main `~/Desktop/Duskroot_Archive/2026-10-03_main_before_forest_composition_merge.bundle`);
dormant until the A4.8 branch is merged. Second package of the tree rework.
Decided by the user on 2026-10-03 ("So lassen"): the grove density stays as in
the chosen mockup (6-12 times the old tree count, no rocks inside stands),
looked at again in the game once A4.8 is in, then tuned if needed. Next in the
props queue: the basalt and slag prop mockups.

Trees of the main layer stand in groves with clearings between them: a seeded
two-octave value-noise field per world (`WorldGroves`, new
`game/scripts/world/props/world_groves.gd`, hash domain "groves"; octaves
`[1.0, 0.65]` and `[2.3, 0.35]`, smoothstep blend) and a per-biome style
`cell_m` / `cover`. `tools/tile_pack/catalog.py` (`GROVES`, `GROVE_OCTAVES`,
`GROVE_EDGE` 0.07, `grove_threshold`) computes the threshold as the field's
sampled quantile and writes `biomes.<b>.groves` and the top-level `grove_field`
into `game/assets/registry/biome_props.json`. `world_prop_scatter.gd` gains a
"grove" layer (6x6 grid per 16 m chunk, keys `grove:<chunk>/<gx>,<gy>`, hash
domain "props-grove"; trees in stands, bushes such as the berry bush in the
edge band); the main layer keeps only open ground (no main props, rocks
included, inside stands and edge bands), the cover layer keeps 1.5 m clear of
grove trees. `world_prop_catalog.gd` reads the new values (fails closed) and
gains `pick_kind`, `turns_of`, `model_of`.

User decisions 2026-10-03 (on mockups with options): forest and grove medium
groves (cell 24 m, cover 0.45), snow medium conifer stands (24 m, 0.4), grass,
swamp and magic small groups (14 m, 0.3), stone a few small groups (12 m,
0.15), desert and ash keep the scattered props; one main species per stand
(70 % of its trees, one of its three turns); only in new worlds, tied to the
A4.8 world format: active when `WorldDescriptor.GENERATOR_VERSION >= 4`
(`WorldGroves.FIRST_GENERATOR_VERSION`). Main is at 3, so groves stay dormant
until the A4.8 branch is merged; existing worlds keep their old scatter,
bit-identical with groves off.

Evidence without a game start: `game/tests/export_grove_scatter.gd` (headless,
seed 4242, 5x3 chunk strip, writes `artifacts/forest-composition/scatter_<biome>.json`)
and `tools/blender_pixel/props/grove_overview.py` (`overview_<biome>.png` with
the real sprites). Sonnet code review measured 400 chunks per biome, groves on
versus old: trees forest 728 to 6173, snow 784 to 5501, grass 604 to 3568,
stone 140 to 1694; rocks in the forest 1431 to 461 (no main props inside
stands). A point to watch in the in-game look and in the final performance
test before the alpha release (no performance work now, user rule 2026-09-30).

Open: the in-world look of the groves (after the A4.8 merge, or with a
released capture); berry bush cover checks, a look at the new trees in the
game, the `bp_rock_05_bare` re-run (game starts not released). Next in this
queue: basalt and slag props (mockups first), the rock recolour mockup, the
`ground_cover.gd` split, the magic cover check; ash crystals take the flame
element with the next rock build (done 2026-10-04, see below).

## Basalt and slag props: the volcanic set (2026-10-03/04, props queue)

Commit eac800dd1 on `claude/reverent-stonebraker-7154da`, then main merged in
(d979b62d6; the bare-biome plants are in main since 2026-10-04, the only
conflict was the `glow` docstring in `prop_sets.py`, the volcanic sprites are
byte-identical after the merge). Basalt yield commit 6c8e2e1c8. Merged into
main 2026-10-04 by fast-forward on the user's word (dated backup bundle of the
old main: `~/Desktop/Duskroot_Archive/2026-10-04_main_before_volcanic_set.bundle`).
Decisions of the user on the mockups (2026-10-03): all seven
candidates are built; basalt in Gaiathyr's FX tone `basalt` (84, 82, 96);
ember glow as on the mockup; the set replaces half of the ash fields' rocks at
unchanged density (volcanic weight 189 beside 190 of rocks and crystals;
charred stumps doubled to 8 per turn, `tree_props.ASH_WEIGHT`; 72 of 451).

New prop set `volcanic` (prefix `volc`): `tools/blender_pixel/props/volcanic_props.py`
with the Blender side `volcanic_models.py`, built on `model_kit.py` and
`prop_sets.py`. 21 sprites (seven models, three turns 0/120/240, never
mirrored) with normal maps, 9 glow masks and `provenance.json` in
`game/assets/runtime/world/props/volcanic/`; source in
`art/blender/props/volcanic/source/`; 21 `volc_*` registry entries (category
rock, ash only, status review), 1107 props in the registry now. Embers use the
`glow` spec (`glow_strength` 0.8) with the new option `"unlit": True` (flat
colour EMBER (255, 138, 40), unshaded). Seat check `contour_seat.py --ids
volc_`: 18 seated, 3 to check (the slag heap), 0 hang. Colliders: column
clusters and the cone solid, the heap not. A Sonnet code review found no
blocker; fixed: columns were not cut at the ground, the cone's vent floor was
open, magic numbers named, glow only on the ember props. Mockups and built
sheet: `artifacts/volcanic-props/`.

Checked without a game start: the catalogue loads headless (1107 props), the
seat check. Not done at that time (no game start released): prop stage size
check, cover check, in-game look, night glow. Done 2026-10-04 (see "Basalt rock
set for the ash fields' cliffs" below): the prop stage size check and the night
glow.

Decisions of 2026-10-04 (each asked with options): merge into main ("Ja, jetzt
in main"); dissolved basalt columns (the three basalt props) yield the material
basalt instead of stone, slag and all other rocks keep yielding stone
(6c8e2e1c8: optional catalogue field `matter`, validated with
`MaterialRegistry.buildable`, read by `MaterialRegistry.prop_yield` for
category rock; `prop_sets.py` spec key `matter`; 9 registry entries carry
`"matter": "basalt"`; checked headless: basalt entries yield `{"basalt": n}`,
slag `{"stone": n}`, 1107 props load without errors; a Sonnet review found no
consumer that assumes stone); glowing slag gets a quiet ember crackle and the
spatter cone a quiet vent hiss (decided, not generated and not wired yet, sound
backlog row updated); next in the props queue the rock recolour mockup (old
rocks in the ruins' stone tone, mockup first). Still open: whether basalt
columns also stand outside the ash fields (not asked again). Queue otherwise:
the rock recolour mockup, the `ground_cover.gd`
split, the magic cover check, ash crystals taking the flame element with the
next rock build, a basalt rock set for ash cliffs (roadmap item; built
2026-10-04, see the last entry), the open game-start checks (berry bush cover check, the new trees in the world,
`bp_rock_05_bare` re-run, groves in the world after A4.8).

## Old rocks in the ruins' stone tone (2026-10-04, props queue)

User decision on a mockup (`artifacts/rock-recolour/mockup_rock_recolour_v1.png`,
A today, B halfway, C the ruins' tone): "C: voller Ruinen-Ton", where the ruins
are blue-grey. The old rocks (`bp_rock_*`) and the stone of the snow crystal
rocks (`bp_crystal_*_snow`) take the ruins' blue-grey stone under the caps
moss, swamp and snow; sand (desert) and bare (stone, ash) keep
the game's stone tones. Built in commit 0205b69d0, approved ("Passt, jetzt in main") and merged into
main 2026-10-04 with the whole branch state by fast-forward ("Ja, alles in
main"). Main had moved first (the Rifthollow locomotion rework, 7469c1d3f), so
main was merged into the branch `claude/reverent-stonebraker-7154da` before
(merge commit 54b208d96, no conflicts). Backup bundle of the old main:
`~/Desktop/Duskroot_Archive/2026-10-04_main_before_rock_tones.bundle`.

Mechanism (`tools/blender_pixel/props/world_props.py`): `RUIN_STONE` (100, 114,
148) is the single source of the ruins' stone colour (`ruin_props.STONE` takes
it), `RUIN_STONE_CAPS` ("moss", "swamp", "snow"), `ruin_stone_ramp` (a grey
rock material keeps its luma and takes `RUIN_STONE`'s hue and saturation;
plants and crystal glints keep their own ramp) and `cool_stone_ramp` (the light
tone that keeps the cool hue, moved from `prop_sets.hewn_ramp`, which now
calls it; the ruins' ramps are unchanged, checked on 5011 colours). Build:
`world_props.py build --only <all rock objects>` (a render of all 51 rock
models, since the worktree had no cached passes), then `--post-only`. Result:
127 sprites rebuilt, colour only (alpha, normal maps, crystal masks, anchors
and the registry unchanged; `provenance.json` hashes updated). Two corrections
during the build: at equal HSV value the blue read darker than the mockup (now
equal luma), and the stone ramp's light tone turned teal on blue (now the
ruins' cool light tone). Check picture
`artifacts/rock-recolour/built_rocks_ruin_tone.png`. Backup of the old sprites:
`~/Desktop/Duskroot_Archive/2026-10-04_rocks_before_recolour/` (265 files +
SHA256SUMS).

Checks: a Sonnet review found nothing beyond two nits (fixed); the catalogue
loads headless (1107 props, 0 errors). No game start; the in-game look is open.

Further decisions of 2026-10-04: basalt columns stay in the ash fields only
("Nur in der Asche"; the open question is closed); the magic biome's rocks get
their own sprites in the ruins' tone with the violet moss cap ("Ja, mit
violettem Moos"; mockup `artifacts/rock-recolour/mockup_rocks_magic_v1.png`;
built the same day, see the next entry); the ash fields' crystal rocks take the
flame element (decided 2026-10-02, built the same day, see the next entry).
Queue otherwise: the `ground_cover.gd` split, the magic cover check, a basalt rock
set for ash cliffs (roadmap item), the open game-start checks (berry bush
cover check, the new trees in the world, `bp_rock_05_bare` re-run, groves in
the world after A4.8, the recoloured rocks in the world). Decisions in full:
[prop-and-ground-decisions.md](../domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-04--old-rocks-in-the-ruins-stone-tone-user-decisions).

## Magic rocks and flame crystals (2026-10-04, props queue)

Built in commit 18dfb4be1 on the branch `claude/reverent-stonebraker-7154da`
(merged into main 2026-10-04). User decision "Ja, mit
violettem Moos" on the mockup `artifacts/rock-recolour/mockup_rocks_magic_v1.png`
(built check picture `artifacts/rock-recolour/built_rocks_magic.png`): the magic
biome's rocks no longer share the stone biome's bare sprites. The three rocks it
scatters (`MAGIC_ROCKS` = 02, 20, 25) and the ten crystal rocks get their own
sprites under the magic cap: the ruins' blue-grey stone (`RUIN_STONE_CAPS` now
includes magic) with the ruins' violet moss cap (`CAPS["magic"]`, colour (98, 80,
163), cover 0.75). 13 new registry entries `bp_rock_{02,20,25}_magic` and
`bp_crystal_*_magic` (39 new sprite files with normal maps and crystal masks);
the 13 `*_bare` entries lose the magic biome. Weights unchanged (magic rocks 6,
magic crystals 10; stone and ash unchanged, 180 rocks + 10 crystals each).
Registry total 1120 props. Seat check of the new sprites: none hangs.

Ash crystals take flame (user decision 2026-10-02 "Flammen Element passt für
das Aschebiome und die Kristalle", applied now): the nine bare crystal rocks
with a mask carry `crystal_elements` `ash: flame` (through `BIOME_FORCE["ash"]`),
so in the ash fields their prisms are tinted and lit with the flame element
instead of staying untinted. This closes the open item "ash crystals take the
flame element with the next reviewed rock build".

Tool changes in `tools/blender_pixel/props/world_props.py`: `CRYSTAL_CAPS`,
`MAGIC_CAP`, `MAGIC_ROCKS`; crystals take their biomes from `CAPS` like rocks
(bare: stone; magic: magic; snow: snow); a partial build (`--only`) that holds
every prop of a category writes fresh weights for that category (before, a
partial build always kept the old `biomes` and `crystal_elements`); `RETIRED =
[44]`: the old bush model 44 (removed 2026-10-02) is excluded from the job list,
where a full build would have turned it into a rock. The line-up of
`game/tests/capture_props_review.gd` uses `bp_crystal_31_magic` for the magic
shot and adds `bp_crystal_31_bare` in ash.

Checks: a Sonnet review without blockers (two points fixed: a stale docstring
and the review line-up); the catalogue loads headless with 1120 props and 0
errors. No game start; the in-game look is open. Queue otherwise: nothing chosen
yet; open items stay: the `ground_cover.gd` split, the magic cover check, a
basalt rock set for ash cliffs, the slag sounds (to generate and wire), all
game-start checks (prop stage of the volcanic props, cover checks, the in-game
look of the trees, the groves after A4.8, the rocks' new tone). (The basalt rock
set for ash cliffs, listed here as open, was built the same day: see the next
entry.)
Decisions in full:
[prop-and-ground-decisions.md](../domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-04--old-rocks-in-the-ruins-stone-tone-user-decisions).

## Basalt rock set for the ash fields' cliffs and the volcanic prop stage (2026-10-04, props queue)

A terrain change, built in commit 4169300a9 and merged into main 2026-10-04 by
fast-forward on the user's word ("Gleich, nach Doku + Gedächtnis"); backup
bundle of the old main
`~/Desktop/Duskroot_Archive/2026-10-04_main_before_basalt_cliffs.bundle`. The
natural cliff walls of the ash fields take a rock set of their own, set 6
"basalt" (`TerrainCliffRelief.ROCK["ash"] = 6`, a seventh `ROCK_TONES` row
`908d9a 807e8c 6f6d7c 55535f 2a2933`, `TerrainCliffRock.SCALE` 1.5 like the
mountain set; `terrain_cliff.gdshader` `rock_tones[35]`). Before, ash walls used
the mountain stone set. On screen the basalt reads in the tones of the basalt
props and Gaiathyr's basalt columns; the palette is lighter than those sprite
colours because the scene's light darkens dark tones more than light ones
(measured on the stage: stone mid `8a8794` shows about (114, 100, 105)).

- **User decisions 2026-10-04** on the cliff-stage mockups
  `artifacts/cliff-stage/mockup_basalt_cliffs_v1.png` (A basalt tones on
  today's block form, B column form, C columns with glowing joints, C at
  night): **"A: Blockform"**, glowing joints **"Nein"**. The column form and the
  ember joints were built switchable for the mockups and removed again with
  their switches.
- **Fixed on the way:** ledges of ash cliffs showed the stone tile with green
  moss; a new cover set 9 "ash ground" (`ASH_COVER`, `GROUND["ash"]`, shader
  uniform `ash_cover`) shows the stone tile greyed and without moss, as
  `terrain_top.gdshader` shows the ash ground.
- **Tool:** `game/tests/capture_cliff_stage.gd` gains `--ash` (the whole stage
  becomes ash fields). Final captures `artifacts/cliff-stage/basalt_{mountain,
  lowland,low}.png`, regression `after_basalt_{mountain,lowland,desert}.png`
  (other biomes unchanged).
- **Checks:** cliff stage captures (game start released by the user for the
  cliff stage and the prop stage, 2026-10-04); a Sonnet review without findings
  beyond comment nits; geometry and collision unchanged (same form size as the
  mountain set, so stone and ash walls share their geometry). Not checked in a
  real world.
- **Prop stage of the volcanic props (released 2026-10-04):** the seven
  volcanic props read at factor 1.00 (the cone 1.01), all ok; the embers glow at
  night (`artifacts/prop-stage/volcanic_day.png`, `volcanic_night.png`,
  `volcanic_sizes.txt`). This closes the open "prop stage size check of the
  volcanic props".
- The user handed a terrain generation requirement to the A4.8 water look
  session at the same time; that session was told about this cliff change.
- Props queue paused on the user's word ("Pause"). Still open: the
  `ground_cover.gd` split, the magic cover check, the slag sounds (to generate
  and wire), the world checks (cover checks of the berry bush and the volcanic
  props, in-world look of the trees, the rocks' new tones, the basalt cliffs,
  the groves after A4.8) and the `bp_rock_05_bare` re-run.
Decisions in full:
[prop-and-ground-decisions.md](../domains/art-and-presentation/prop-and-ground-decisions.md#2026-10-04--basalt-rock-set-for-the-ash-fields-cliffs-user-decisions).
