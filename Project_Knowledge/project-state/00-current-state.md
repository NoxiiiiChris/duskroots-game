# Current state — 2026-09-30

The binding plan is the roadmap
[alpha-plan.md](../../Documentation/alpha-plan.md), restructured with the user
on 2026-09-30: it is generated from `Documentation/roadmap/roadmap.json` by
`tools/roadmap/build_roadmap.py`; the decisions and specifications behind it
live in `Documentation/plan/` (section numbers of the former single-file plan
kept); the former plan and the retired Codex-era plans, specifications,
prompts and logs are archived in
[Documentation/archive/](../../Documentation/archive/README.md). The user's
page with notes is `~/Desktop/Duskroot-Roadmap.html`.

Release path (user 2026-09-30): the closed Playtest A9 (private builds,
target Spring 2027), then the only performance test, then the alpha release
(Steam Playtest app, date open).

- Done: A1 to A4.5; A4.7 terrain v6 merged on 2026-09-30 (`c68c8cdc`) and
  closed by the user the same day
  ([alpha-a47-terrain.md](../../Documentation/progress/alpha-a47-terrain.md)).
  Also in `main`: the fragment mobs with lava on the stream system
  (`8ae9bd6d`, [fragment-mobs.md](../../Documentation/progress/fragment-mobs.md)),
  their A8 sounds, the audio system, the Dämmerkodex review build, the
  terrain job-queue fix (evicted chunks drop their waiting jobs, `aea234f1`),
  the shared Blender master-builder modules (`ac8787c1`) and the Rifthollow
  animation package: 31 clips (turn, transitions, strike combo, idle
  variants, gestures, sits) with `PlayerClips`, `PlayerSeat`, `PlayerStrike`
  and 32 sound events, approved by the user and merged on 2026-09-30
  (`6fc8e782`, [docs/pipeline/README.md](../../docs/pipeline/README.md#rifthollow-clips-2026-09-30-integrated)).
- Also in `main` (branch `feature/rifthollow-movement`, tested and approved
  by the user and merged on 2026-10-01): nine Rifthollow movement clips (wade,
  wade idle, trudge at 85 % speed, stagger with pixel stars, knockback, a
  back-fall death that dissolves into rift pixels, respawn, breaststroke swim
  and treading water with the underwater body tinted), `WorldGait`,
  `PlayerFate`, `PlayerBodyFx`, `PlayerAirPoses` and five sound events
  ([docs/pipeline/README.md](../../docs/pipeline/README.md#rifthollow-movement-clips-2026-10-01-integrated)).
  Deep water stays closed. Scheduled by the user on 2026-10-01 (roadmap,
  creatures track): cliff drops with fall damage in A4.8, the movement
  package (swimming, ledge pull-up, glide) after the A4.8 merge and before
  A5, the respawn screen in A5, the pull-up and glide unlocks in A6.
- In progress: Sylvaroth on the Ancient test stage (promo/dev only, never in
  normal play): layered runtime export, `AncientActor` script API for the TikTok
  captures, `--stage=ancient` grass-biome stage, 17 sound events; branch
  `feature/sylvaroth-integration`, awaiting the user's merge OK
  ([docs/pipeline/README.md](../../docs/pipeline/README.md#sylvaroth-in-the-game-test-stage-and-script-api-branch-featuresylvaroth-integration-2026-09-3010-01)).
- In progress: A4.8 depth, water and caves (the former A4.6 is its part 4),
  branch `claude/jovial-lamarr-218ce6`.
- In review, not merged: world props batch 1 (ruins and nature fillers,
  including the magic variants): self-modelled Blender props, ruin sites and
  scattered groups, plants on the cover layer; built on branch
  `claude/funny-meitner-fd2c73` (2026-10-02), the user's in-game review of
  the density comes before any merge
  ([world-props-batch1.md](../../Documentation/progress/world-props-batch1.md)).
- Next: A4.9, the rest of the magic and ash biomes (mockups first).
- Performance: no checks during development; findings for the final test in
  [performance.md](../../Documentation/progress/performance.md).
- Tests: the old suites were deleted on 2026-09-29 by the user's decision;
  `tools/check.py` runs the Godot import, the file audits, the roadmap check
  and `game/tests/test_terrain_v6.gd` (41 checks); each phase adds the tests
  that guard it.

Older state (2026-09-23 and before): [history/2026-09-23/00-current-state.md](history/2026-09-23/00-current-state.md).
