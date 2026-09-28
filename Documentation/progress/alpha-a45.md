# Alpha A4.5 — Ledges, floors, furnishing (plan, 2026-09-28)

Branch `feature/a4.5-ledges-floors-furnishing` (from `main` @ `813d2a8e`).
Decisions: [alpha-plan §7.2](../alpha-plan.md#72-a45-decisions-user-2026-09-28);
scope and exit criteria: alpha-plan §11. Mockups: `artifacts/a45-mockups/`
(Blender scene script kept in the session scratchpad, same pixel post as A4).
Status: **decided, not built**. Nothing below is runtime evidence.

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

## Open (ask when reached, do not decide)

- Comfort steps and values; furniture costs (start values proposed with the
  build, the user balances).
- Look of the stairs piece and ladder (mockup before building).
- Exact climb/sleep key poses (user approval in the clip pass).
- QOL details (alpha-plan §13.15): undo depth, pad binding for the pipette,
  which chests feed building, quick-store minimum.
