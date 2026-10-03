# Validation — 2026-10-02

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
  - Not done in phase 1 (phase 2, own session): runtime
    export, `AncientActor` on the test stage, ground contact, blows with test
    values, sounds.

Older state (2026-09-23 and before): [history/2026-09-23/06-validation-status.md](history/2026-09-23/06-validation-status.md).
