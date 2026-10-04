# Validation — 2026-10-03

- A4.5 review captures (`game/tests/capture_a45_review.gd`, 17 shots in
  `artifacts/a45-review/`) checked at native and zoomed scale on 2026-09-29.
- Last suite results before the deletion (A4.5 branch after both merges,
  one by one with a 240 s watchdog): no_inventory 33/33, a45_structures
  72/72, world_undo 35/35, structures 73/73, mob_structures 17/17,
  world_props 46/46, terrain_edits 67/67, matter_memory 97/97.
- The old test suites were deleted on 2026-09-29. At the A4.7 phase end
  (2026-09-30, `98b7122d`, branch `claude/intelligent-rhodes-d40d41`)
  `tools/check.py` was rebuilt lean: Godot import, the file audits and the
  new `game/tests/test_terrain_v6.gd`; it guards the terrain only, each later
  phase adds its own tests.
- A4.7 (2026-09-29): generator v6 maps for seeds 1-3
  (`capture_terrain_overview.gd`), in-game cliff shots for seeds 1-2
  (`capture_terrain_spots.gd`, no script errors after the float64 fix) and
  the cliff stage (`capture_cliff_stage.gd`) reviewed by the user; mesher
  time with the rock walls measured headless over 25 chunks: mountain mean
  207 -> 224 ms per chunk (worst 344 -> 440 ms), lowland 175 -> 181 ms;
  generator v6 6 ms per chunk state. Sonnet code review done, findings
  fixed or listed as follow-ups.
  Digging on the new terrain was not verified yet at that point (verified
  later, see alpha-a47-terrain.md "Digging on the new terrain").
- A4.7 connected water (2026-09-29, `eeb117e9`): stage dig verify 91 cells /
  0 differences; world start 7.5-8.5 s against the 10 s deadline (machine
  loaded by other sessions' renders); captures of a waterfall on seed 1 by
  day and at night. Mountains/landmarks (`d6b4b362`): reachability survey on
  seeds 1-3 (41 / 55 / 67 % within 30 m), `capture_landmarks.gd`; user
  approved the landmark look. Both packages had a Sonnet review, findings
  fixed. The performance check followed at the phase end (see below).
- A4.7 phase end, stone moss and water rework (2026-09-30, `98b7122d`,
  `9bb5c66b`, `de0b88f9`, `12c50c40`): `test_terrain_v6` 41/41 checks green
  (headless, seeds 1-3: determinism, edit limit, open spawn, streams
  downhill with plunge pools and end basins, no dry cell level with a
  neighbouring bed, mouths kept, streams reach lakes); world start ~4.1 s
  (deadline 10 s); mesher near mouths and falls 113-223 ms per chunk (debug
  build, the usual range); ground-cover cost of the new clearing about +1-2
  ms per 8 m quadrant (mean grass 2.7 -> 4.5 ms, mountain 2.9 -> 3.9, mouth
  4.6 -> 5.2); captures of mouths in desert, forest and swamp, a stone
  channel at lake level, the waterfall, puddles and grass. The user approved
  the water ("Sieht gut aus") and the stone moss ("Passt so"). The
  performance check followed (below); the stone moss shader's cost moved to
  the final test before the alpha release. Details:
  [alpha-a47-terrain.md](../../Documentation/progress/alpha-a47-terrain.md).
- Plants for the bare biomes (2026-10-04, with main merged in): the
  whole-set flora build passes the cover guard and leaves every existing
  flora sprite byte-identical; prop stage size check factor 1.00 to 1.02 for
  all 17 models; cover check snow 4 of 4, desert 5 of 5, ash 4 of 4, stone 3
  of 4 (dwarf heath at 50 %; accepted by the user for leafy plants); six of
  the eight cactus sprites seated, two borderline (upper quartile 4.9 cm);
  `tools/check.py` passes. The densities doubled afterwards (four table
  values) were not run again in the game
  ([bare-biome-plants.md](../../Documentation/progress/bare-biome-plants.md)).
- World props batch 1, ruins and nature fillers (2026-10-02, branch
  `claude/funny-meitner-fd2c73`, uncommitted at the time of writing):
  - Prop stage size check (`capture_prop_stage.gd`, presets `ruins`,
    `ruins_gate`, `ruins_walls`, `ruins_turns`, `flora`): factor 0.99 to 1.01
    for every tested ruin and plant (the player reads 1.75 m).
  - In the real game (seed 1, `capture_ruin_sites.gd`): all four site layouts
    and three groups stand; the gate passage is free and its legs solid
    (collision probe) in grass, desert, snow and stone; no cover grows
    through the plaza in grass, desert, snow and stone
    (`capture_cover_props.gd`).
  - Survey over seeds 1, 2, 3 on a 1.4 km square (`capture_ruin_sites.gd
    --stats`): 19 to 21 standing sites of 23 to 26 ruin regions (about one
    site per 325 m), 36 to 67 groups on a 656 m square (about one per 100 m).
  - Stage captures (`--stage=<biome>`) for grass, desert, snow, stone,
    swamp, ash and magic: every layout stands, the gate probe reads passage
    free, leg blocked in each.
  - Cover check of the ruins' first turns per biome
    (`capture_cover_props.gd`): grass, snow, desert, ash and swamp pass, no
    cover grows through the plaza (0 to 1 %); in stone three rubble pieces
    failed (foot 30 to 45 %) and were then seated in the ground: seat check
    `contour_seat.py --ids ruin_rubble --strict` exits 0 (140 of 140
    SEATED).
  - Three Sonnet code reviews, findings fixed.
  - After the rubble seat and the hum: the stone cover check of all 20 bare rubble variants and the plaza passes
    (foot 55 to 89 %, through 0 %; before the seat three failed at 30 to 45 %),
    the rubble's first turns and the plaza pass in grass, snow, desert, ash and
    swamp (foot 86 to 100 %), the prop stage reads factor 1.01 for the rubble,
    arch, gate and both blue magic flowers, and in the real game (seed 1) the
    hum loop runs at the gate site and at no other site or group.
  - Stone steps on the plaza (2026-10-02): headless check on the gate site
    in grass and in snow: `GroundSurface.at` is stone on the whole paved
    disc (centre and eight rim points), the biome's surface 1 m outside it,
    and the ground's own again when the plaza is hidden; the stone step and
    body events build. Grass, snow and swamp: plain gait and speed factor
    1.0 on the plaza (trudge and 0.85 beside it in snow and swamp), stone
    puff colours on it.
  - Known cost, left for the final performance test: the search for a
    site's ground reads a few hundred terrain cells on the main thread once
    per site (measured 45 to 110 ms under machine load, cached afterwards).
- A4.5 follow-ups (2026-09-29): prop stage `capture_prop_stage.gd` presets
  `furniture` and `world` on factor 1 ± 0.15, `creatures` on the target
  heights (0.51 / 0.69 / 1.00 / 0.89 / 0.90 / 0.61 m);
  `capture_grass_props.gd` 59/59 after the row-scale change; world start
  measured 3.2–4.0 s (deadline 10 s).
- 2026-09-30 A4.7 phase-end performance check (quiet machine, merged with
  main):
  - World start 3.1-3.8 s.
  - Mesher 212-478 ms per chunk (editor build, worker threads).
  - Cover 2.4-5.4 ms per quadrant.
  - **Frame time 18-21 ms at 1280x800**, so the 60 fps floor is missed.
    Shadows cost ~8 ms and the 3D view renders ~7 M pixels. A dedicated
    performance session follows (user decision). Details:
    Documentation/progress/alpha-a47-terrain.md, "Phase-end performance
    check".
  - Same day, first measurements of the performance session (no game
    change): a 1280x800 window renders 1280x800 pixels (the ~7 M came from an
    enlarged window); frame time is resolution-independent (640x400 to
    2560x1600: 16.8-17.4 ms); the shadow atlas size dominates the shadow
    cost; the main thread waits 68-76 % of a frame in the GL timestamp
    query. Then the user deferred performance to a final test before the
    alpha release (no performance checks during development: frame rate,
    edit latency, world start). Details:
    Documentation/progress/performance.md.
- 2026-09-30 terrain job queue fix (`fix/terrain-job-eviction`): a scratch
  SceneTree script outside the repo (real app, seed 1; the player hopped
  10 m every 30 physics frames to (277, 6.25, 343) and back, 2-3 rounds,
  160-240 hops; optional extra main-thread load per frame lets the job
  queue lag as on a busy machine).
  - Before the fix: no errors without extra load (queue peak 14-31 jobs).
    With 40 ms extra load per frame: 17 freed lambda captures and 7 script
    errors (`attach_floor(null)`, `attach_sides(null)`). With 80 ms: 142-249
    freed captures, 155-260 script errors, 4 terrain bodies the runtime no
    longer tracked, and the world fell back with "Stale collision
    completion" (2 of 2 runs).
  - After the fix, same script: 0 freed captures, 0 script errors, 0
    untracked bodies, world READY in every run (headless and windowed
    without extra load, headless with 40 and 80 ms extra load).
  - The one error line left in these runs ("16 resources still in use at
    exit") comes from the scratch script quitting with the world open; it
    appears before and after the fix. Under other sessions' machine load
    (load average ~15 on 10 cores) the 10 s start fail-safe tripped on some
    first attempts, before and after the fix alike; those runs were
    repeated.
- 2026-10-02 locomotion rework, shared foundation + Moosling (branch
  `claude/charming-yalow-d31da3`, `76d1353b`; approved by the user):
  - Planner self-check clean: no slide in any clip, clips meet, loops close,
    stops end on the rest spots. Exported motion data: a planted foot drifts at
    most 0.1 mm in all 46 travel clips.
  - After the final re-render only `turn_left` and `turn_right` changed
    against the frames the user approved (a code-review finding: the head kept
    turning through the turn clips; fixed; the user approved the two
    corrected clips on 2026-10-02); the other 49 clips are hash-identical.
  - Scenario run in the real game on the grass stage (start, curve, trot,
    sprint, back, reversal by a hop turn, flee, stop, calm turns in steps)
    without errors, also after merging `main` into the branch.
  - Prop stage "creatures": day image pixel-identical to the baseline before
    the package, night identical except the player's pulsing glow (channel
    difference 1), no differing pixel in the Moosling's columns. Headless
    import without script errors.
  - Code review by Sonnet (two reviewers: GDScript, Python); findings fixed
    before the commit (among them: lava look-ahead too short for the sprint, a
    shared pose dict mutated by the turn clips, dead code, duplicated helpers).
    `python3 tools/check.py` passed after merging `main` into the branch
    (Godot import, the file audits, terrain v6: 41 checks, 0 failures); it has
    no locomotion test of its own.
- 2026-10-02/03 Gaiathyr phase 1 (approved by the user 2026-10-03, in main):
  - `gaits.check()` clean: no planted limb slides inside a clip, where two
    clips meet or where a loop closes; stops end on the rest spots.
  - Motion data (`creature_motion.py` on the master): with the travel applied a
    planted limb drifts at most 0.09 mm (master) in all 17 travel clips.
  - Reach check (`creature_limbs.py`) passes for all 882 poses.
  - Identity of the approved characters after the shared changes: Sylvaroth's
    master rebuilt with the changed tools is identical to the committed master
    (48 meshes with weights, 22 armatures, 5 materials, 74 objects, 137
    actions) and all his action keys are identical; the Moosling's 48 planned
    clips sample identically. Checked again after the code review's fixes
    (same results).
  - Code review by Sonnet of the package: five clip defects fixed (chest drum
    beats moved onto the beat so every beat has its own landing pose; the fist
    combo's third blow lifts from where the fists lay and the clip ends with
    both fists on their rest spots; the fists step back after emerging instead
    of sliding; the crystal shards' buried tips are masked), duplicated code
    lifted into the shared modules, re-export shims removed.
  - Pixel review of every clip (contact sheets of the posted frames, 2026-10-03):
    dust clouds made soft and earth-coloured, the boulder's landing brought
    inside the FX canvas (a check of every FX frame finds no content on the
    canvas edge); Sylvaroth's C+ post with the changed `creature_cplus.py` is
    identical to the old one (224 frames, stance and slam on grass and snow).
  - Not done in phase 1: the runtime export, `AncientActor`, ground contact,
    blows and sounds (phase 2, below).
- 2026-10-04 Gaiathyr phase 2 (branch `claude/peaceful-shaw-dea9e4`, merged into main 2026-10-04):
  - A headless scratch check on the stage (deleted afterwards), 0 faults: spawn
    from v1, four ground contacts with weights 10/10/7/7, every gait walked east,
    south and north-east and arrived, planted limbs within the stride fit, turns
    of 45 / 90 / 135 degrees, every clip's blows dealt, the dents of slam, leap
    and boulder throw accepted by the terrain authority, the leap carries him,
    flinch / stagger / no reaction in the rock shell, every cue one of his sound
    ids, Sylvaroth spawns and walks as before.
  - Stage glade (user decision 2026-10-04: 11 m for Gaiathyr, 6.5 m for the
    others, `App.developer_ancient`): checked headless, he walks 9 m east
    without a stop.
  - Size check `capture_prop_stage.gd -- ancients`: Gaiathyr 5.80 m (target 6),
    Sylvaroth 6.58 m as before. Stage captures: sheets for all 39 clips (night and
    noon), strides, contact, blows for 12 clips; the user confirmed glow and light.
  - `tools/check.py` was not run (no test suites for this area). Sonnet code
    review of the integration diff: no bugs, two small fixes applied.
  - Not done in phase 1 (phase 2, own session): runtime
    export, `AncientActor` on the test stage, ground contact, blows with test
    values, sounds.
- 2026-10-03 locomotion rework, Rifthollow (runtime v2; commit `54157882`,
  branch `claude/practical-vaughan-4f0ada`; approved by the user 2026-10-03,
  merged into main 2026-10-04):
  - Measured in the game (scenario, grass stage): a standing foot stays within
    4 mm walking straight, in stops, turns on the spot and the hop in motion;
    on diagonals it moves 29 mm per step (sprites rendered at 25 degrees, the
    physics walks the true diagonal: unavoidable with the physics untouched);
    a 45 degree turn moves it at most 50 mm (under 3 px); a change into the
    run 38 mm. Wading seen in the generated world (wade, change to walk,
    stop). Trudging not seen in the game (the snow did not load in time on the
    busy machine); its clips pass every plan check.
  - Exported data: `godot_export.py` refuses data in which a planted foot
    drifts more than 0.5 mm; the review page checks every row for a planted
    foot that moves (`gait_review` `_row_drift`); `gaits.check()` refuses a
    pose out of the legs' reach. The Moosling's planned poses are
    byte-identical after the planner changes (fingerprint checked).
  - 65 planned clips, 104 poses, runtime v2 with 2048 frames and 824
    directional clips; 42 approved keyed clips (1216 frames) bit-identical to
    v1 (hash compare against the v1 provenance). Prop stage "creatures": day
    pixel-identical to the baseline before the package, night only the
    player's pulsing glow (channel difference 1).
  - Code review by Sonnet before the commit; findings fixed: the swim gait
    froze the stride (it now rests), a one-shot clip hung when the key turned
    away from its way, a missing stop guard, duplicated octant helpers, dead
    code. The swim fix is checked by review only (deep water is parked).
  - After merging `main` into the branch (2026-10-04, Gaiathyr's planner
    changes): the planned motions of the Rifthollow, the Moosling and
    Gaiathyr sample identically before and after, all three `gaits.check()`
    clean; the static checks of `tools/check.py` pass, its Godot part was not
    run (no engine in the worktree; no game tests until the user's play test,
    user 2026-10-04).
- 2026-10-04 Rifthollow runtime v3 (6-pose walk, run and trudge beside the
  4-pose gaits, an open choice):
  - `gaits.check()` clean for all 115 planned clips; the 65 clips of v2 plan
    identically (poses, travel, lead and beats hashed before and after).
  - All 2048 frames of v2 are bit-identical in v3 (sha256 per file), 824 new
    frames; the motion data of the v2 clips is identical; render QA passed
    for every new clip; the export's planted-foot drift check and the review
    page's row check pass.
  - Headless Godot import without script errors. Sonnet code review: no bug,
    no path on which a 6-pose gait name reaches code that expects a player
    state, the 4-pose path unchanged with the switch off.
  - Not seen in the game (no game tests until the user's play test).
- 2026-10-04 locomotion rework, Fadenfuchs (runtime v2; branch
  `claude/great-mclaren-a7a115`; approved by the user 2026-10-04, not yet
  merged into main):
  - `gaits.check()` clean (40 planned clips, 173 poses, all 100 ms);
    `creature_rig.ik_misses` measures in Blender that every leg's tip is on
    its paw control in every planned pose; the exported feet data: a planted
    paw drifts at most 0.15 mm in all travel clips of the adult and the
    juvenile. Before the tail wave was added, the nine keyed clips rendered
    hash-identical to v1 from the rebuilt master (536 frames); the planned
    motions of Moosling, Rifthollow and Gaiathyr sample identically after the
    planner changes (fingerprint checked).
  - New headless `game/tests/test_fadenfuchs_gaits.gd` (adult and juvenile
    led over flat ground outside a world) passes: paces match the gait table,
    only planned clips in the walk, gait changes use their own clips, a
    reversal in flight is the hop turn, the sit ends, the pounce leaps and
    ends. Sonnet code review done and its findings fixed.
  - Not seen in the game (no Godot window in this package, user decision
    2026-10-04: no prop-stage baseline, no captures). Open for the user's play
    test: the walk in the generated world, the trot on wander legs, the
    pounce's stepped leap, the hop turn out of a rest, landings on steps, the
    one pivot against the old standing position.

Older state (2026-09-23 and before): [history/2026-09-23/06-validation-status.md](history/2026-09-23/06-validation-status.md).
