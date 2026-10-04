# A4.8 water look: open review findings

Sonnet review of the work package "the water look" (2026-10-04). The package
was committed as work in progress for a session handover; none of these
findings is addressed yet. The next session decides which to fix, fixes them,
reruns `test_water_model.gd`, `test_terrain_v6.gd` and `test_water_fit.gd`,
and deletes this file with that commit.

REVIEW "A4.8 water look" (read-only; nothing run, nothing changed). Paths relative to the worktree; line numbers are working-tree lines unless marked "(diff)".

## BUGS (logic)

1. game/scripts/world/generated_world.gd:460-462 (+ 388-389) – fill/drain plan is consumed by the wrong swap. `_fills`/`_drains` are read when the swap job runs, not when the rebuild is launched. If a second edit arrives while the first edit's rebuild is in flight (normal when brushing), the first swap takes the plan of the second edit and erases it. The mesh of that swap does not hold the new water yet. The later swap, which does hold it, gets an empty plan, so the water pops in with no fill, and the drain overlay is built from the wrong mesh. Fix: take and erase `_fills[key]`/`_drains[key]` in `_launch_rebuilds` (~line 417) and store them in the `_rebuilds[key]` dict next to `window`/`flows`. The swap lambda then uses `job.fill`/`job.drain`.

2. game/scripts/world/terrain_water.gd:206-212 (diff 1078-1083) + 493 + terrain_water_course.gd:201-208 – `meets[column]` stores a level, but lava sources are re-queued only when the *set* of water columns changes (`_differing` compares keys only). If a pool rises or falls without gaining or losing columns, the lava source is not re-solved and `meets[column]` keeps a stale level. The state then differs from a fresh `solve_all` (the `_fresh` check in test_water_model.gd compares `meets`), so the result depends on edit order. A second problem is in `_add` (line 493): when two sources mark one column, `meets[column]` is whichever was added last. After the later one is dropped, its value stays while the other source still marks the column. Fix: either do not store a level (the steam height can come from `columns[column].x` or the ground at presentation time), or also compare values in the re-enqueue condition and recompute `meets` from `_meet_marks`.

3. game/scripts/world/terrain_presenter.gd:129-138 (`lava_material`) – silent truncation to MAX_MEETS=8, taken from the sorted *window* columns. The window includes the EDIT_MARGIN=8 columns around the chunk (chunk_runtime_coordinator.gd:19). Columns of neighbouring chunks that sort first can use up the 8 slots, so the chunk's own meeting points get no crust. A trench several columns wide also easily produces more than 8 points. Fix: sort or select by distance to the chunk (or filter to the chunk plus a small margin). Consider cell-level clustering, or raise the cap and add a check that logs when it is exceeded.

4. game/scripts/world/generated_world.gd (`reload_edits`, ~line 529) – `water.solve_all()` runs with no `_fills.clear()`/`_drains.clear()`. Entries left over from before the reload animate on the next swap. Fix: clear both there.

## RULE VIOLATIONS

5. Search before building – game/tests/capture_start.gd:1-18. A third copy of the "hold off START_DEADLINE" loop (also in tests/capture_ancient_stage.gd:105 and the promo clip). tests/cover_spot.gd already has `start_in`, `go` and a ready-wait, and capture_streams.gd now preloads CoverSpot as well. Fix: add `wait_ready` to CoverSpot, or point the ancient stage and promo tools at the new helper. The new script has no `class_name`. That matches the preload convention of cover_spot.gd, so it is a nit.

6. Duplicate code in shaders. The "sheet<=0.5 ... water_fill_sink ... VERTEX.y -=; world_pos.y -=" block (terrain_stream.gdshader:~53-58, terrain_lava.gdshader:~144-148, terrain_water.gdshader vertex) and the two-line `texel` + `water_fill_hidden` discard are copied three times. Fix: put a `water_fill_lower(inout vec3 vertex, inout vec3 world_pos)` helper in terrain_water_fill.gdshaderinc. In terrain_lava.gdshader:187 `px` repeats `texel` from line 161; reuse it.

7. Duplicate with WaterfallSpray – game/scripts/world/meet_steam.gd:1-98. It copies the pattern of waterfall_spray.gd: ACTIVE_METRES 26.0, PX_PER_METRE 24.0, LIFT, static quad/gradient builders, `local_coords=false`, the group switch. Fix: share a small base or helper (or at least a shared PX_PER_METRE and ACTIVE constant). There is also no cap: one CPUParticles3D with 14 puffs per meeting *column*, so a wide meet gives dozens of emitters. Fix: merge emitters per 2 m cell (or per run of columns) and cap per chunk.

8. Magic numbers in the new shader include – terrain_water_surface.gdshaderinc: noise weights 0.6/0.4 and the second layer's drift direction vec2(0.4,-1.0) (lines ~105-106 of the file), and the alphas 0.95 (glint), 0.9 (foam), 0.6 (rim), 1.0. terrain_stream.gdshader repeats foam 0.9 / glint 0.9 / alpha 0.85 inline. Fix: uniforms or named consts (glint_alpha, foam_alpha, rim_alpha, ripple_mix, ripple_drift_dir).

9. File size – game/scripts/world/generated_world.gd is exactly 600 lines, the CLAUDE.md limit. terrain_water.gd is 563 and terrain_presenter.gd 550, close. `_plan_fill`/`_hand`/`_fills`/`_drains` could move to a small class (e.g. a WaterFillQueue) to bring generated_world.gd well below 600.

## CLEANUP

10. game/scripts/world/terrain_presenter.gd:118 – `lake_material(kind, depths, origin)` now serves only "ice". `kind` is always "ice" and the name says "lake". Fix: rename to `ice_material(depths, origin)` and drop `kind`. Update the call at ~line 519 and the "lake_material" wording in comments. Also the chunk's "water" shore field is still computed for every chunk (chunk_runtime_coordinator.gd:116 `out["water"] = TerrainShore.distances`) although only ice reads it. Compute it only where ice exists, or confirm that is intended (see UNCERTAINTIES).

11. Stale comment – game/scripts/world/terrain_shore.gdshaderinc:1-4 says the shore field is "for the water and ice shaders' deep tones". Water no longer includes it (terrain_water.gdshader). Fix: "for the ice shader".

12. Stale docs – Documentation/plan/visual-finish.md:176 still says lightning "extends `terrain_puddle.gdshader`" (file deleted). Documentation/plan/world.md:107 is a history row, fine. Also check tools/code_graph/doc_layer/*.json for the deleted names after the doc refresh.

13. game/scripts/world/terrain_presenter.gd:25 – `WATER_SURFACE_METRES` is unused (declared in HEAD too, so not from this package). Delete it while the area is touched.

14. game/scripts/world/water_fill.gd:161-166 (`drain`) – no early return on `plan.is_empty()`. It allocates a 32x32 Image and an ImageTexture on every swap (`_mask` runs first, then returns {}). Fix: `if plan.is_empty(): return` first. Line 172 hard-codes `Mesh.PRIMITIVE_TRIANGLES`; use `old.surface_get_primitive_type(index)`. Line 243-246 (`_finish`): `if _temporary!=null: _copies.clear()` is redundant, because the next lines return early and the node is freed anyway.

15. game/scripts/world/terrain_presenter.gd:429-431 – `_origin(...)` is computed twice in `swap`. Compute `origin` once at the top.

16. game/scripts/world/chunk_runtime_coordinator.gd:99 – the fallback dict `{"columns":{},"dry":{}}` lacks `"meets":{}`. This is harmless because of `.get`, but it is inconsistent with `window()`.

17. game/scripts/presentation/audio/liquid_sounds.gd (`_courses`, diff 33-44) – it iterates all `world.water.columns` on every spot refresh, so cost grows with edited water. It also adds a spot for model columns that lie on generated stream cells which the cell scan already added, so a diverted course along a generator stream gets two loops at the same place. Fix: skip cells already in `found.stream`, or index the model's columns by cell.

18. game/scripts/world/cover/ground_cover.gd:478-481 – the comment says "not in a pond (an oasis ..., a frozen pond ...)". `GroundCoverClear.in_pool` also clears puddles. Fix: say "pond or puddle".

19. game/tests/capture_depths.gd (`_show`, diff 1964-1969) – a 4-number list becomes a Vector4, never a Color with alpha, and 3 numbers become a Color, so vec3 versus colour is ambiguous. `--looks=` with a missing or invalid file gives `null as Dictionary` and a script error. Fix: document it or guard it.

20. game/scripts/world/terrain_water.gd header (diff 1011) – a single over-long line after the rewrap ("... lava ends on the columns another source's water holds. Water runs downhill, so ..."). Rewrap it.

21. game/scripts/world/terrain_water.gd:295 `contested()` is public API used only by tests. Acceptable, but say "tests only" in the doc or move it to the test helper.

## NITS

22. terrain_water.gdshader fragment (diff 1288): `water_depth(texture(depth_texture,...))` runs for pool decals and is then overwritten by `depth = shore * pool_slope`. Compute it only in the `else` case.

23. terrain_presenter.gd `_pool` (diff 803): `pool_slope` is set on every pool decal, but the "frozen" ones use the ice shader, which does not declare it. Harmless, but set it only for water looks.

24. terrain_presenter.gd `MURKY_POND`/`POOL_SLOPES` values and terrain_lava.gdshader `meets[8]` mirror `MAX_MEETS` by hand. Add a "keep in sync" note on both sides.

## CHECKED AND FINE

- No leftover references to terrain_pond, terrain_puddle, terrain_water_glint, drift_dir, drift_texels, shallow_metres, flow_texels, tone_wobble, CLEAR_POND or POND_LOOKS in game/ or tools/ (only the two doc lines above plus history/progress rows).
- No GDScript sets a uniform that no longer exists. The shared water material is addressed by "water" in `_show` and `pool_material`. Per-chunk lake data stays only for ice (`shore_field`, `chunk_origin` still declared there).
- Uniforms declared in terrain_water_surface.gdshaderinc are all used; `sun_direction` and `night_factor` exist in project.godot. Includes come after terrain_texel.gdshaderinc in all five shaders (bayer4, terrain_hash and terrain_value_noise are defined there). `plate_edge(vec2,out vec2)` in the lava shader matches its new use.
- WaterFill lifetime: `stop()` clears the surface overrides *before* the mesh swap and removes the node before `queue_free`. Drain nodes have `_visual == null` and are guarded in `_finish`. `attach()` frees an unused node. `Dictionary.merge` without overwrite correctly keeps fresh entries over the running plan. Mask delay, `fill_max_delay` and `fill_max_rise` are consistent between GDScript and shader. The drain direction is correct (`1-run`, sink = rise*run). Pool, shore and dry-cell handling in `plan()`/`drained()` read correctly.
- TerrainWater bookkeeping: `before` records the pre-update value on the first `_compose` of a column (null included). `dry_before` records the previous state in `_set_dry`. `update()` and `solve_all()` clear them, so a load fills nothing (tested). `meets` add/drop keeps `_meet_marks` and `meets` in step. There is no dependency cycle: water courses never read lava columns; the lava-ends-on-water rule is bounded by RESOLVE_ROUNDS. `window()` and `_note` include `meets`. The model does not depend on presentation, and `before`/`dry_before` are pure diff data.
- No second `water.update` between two `_schedule` calls (edit, undo and structure paths each make one `flow()` call), so one update's diff is not lost.
- Typing: the new scripts (WaterFill, MeetSteam) have `class_name` and typed signatures, members and returns. Comments are English and describe the code as it is (apart from the items above).
- `TerrainPools.open_water`/`NO_PUDDLES`/`_chance` logic is consistent with `world_gait.gd` (frozen ponds are walked on).
- `_attach_steam` and the `_attach_spray` pattern: a replace only when `meets` changed, which is the same approach as `falls`.
- MeetSteam is registered in WindParticles.LOCAL_EMITTERS, so emitting switches on near the focus.

## UNCERTAINTIES

- Whether `hint_depth_texture` reads correctly with `depth_draw_opaque` in the GL Compatibility transparent pass on all targets. This can only be judged on screen. `water_depth()` assumes an orthographic camera, where w is 1, and a [0,1] depth range.
- Whether the shore-field computation in `chunk_runtime_coordinator.gd:116` should be limited to ice (see item 10). This depends on whether ice-only use is final.
- Seam behaviour: the plan is split per chunk by *column ownership* (`_hand`), but the water mesh of a chunk also covers EDIT_MARGIN columns of its neighbours. A fill can therefore show at a chunk seam with no animation on one side. Visual check needed.
- `Dictionary ==` on the `meets` window in `_attach_steam` relies on value equality (the same pattern as `falls` and `flows`, so presumably fine).
- Setting `pool_slope` (an instance uniform) on instances whose shader does not declare it was not verified in Godot 4.5. It is probably silently ignored.
- I did not run the tests or the game, so the claims about `test_water_model.gd` (`_meet`, fresh equals stepped) are from reading only.
