# Alpha A1–A3 follow-up — 2026-09-26

Kept in its own file: every alpha phase keeps its own log here. The
Codex-era validation log has no entries after 2026-09-23; the main checkout's
old uncommitted register and log edits were discarded on 2026-09-30 by the
user's decision (backup:
`~/Desktop/Duskroot_Archive/2026-09-30_main_local_changes_before_cleanup`).

## Register reconciliation

The binding plan is `Documentation/alpha-plan.md` (A1–A3 merged into
`main`). Several register rows below predate it; their current state (no
ID is closed here, the user owns acceptance):

- `PLAYER-001` / `UI-004`: `PlayerVitalsState` exists and persists per
  player; the HUD binds health, rift energy and stamina from it
  (`duskroot_hud.gd` refresh). Status in practice: **Implemented**
  (test_hud, test_session_state); balance stays open.
- `RPG-001`: the rift tool (A2) with Shape/Dissolve/Fight, energy costs
  and the matter memory (A3) exist; energy tree and element abilities
  are A6. **Partially Implemented**.
- `ENTITY-001` / `ENTITY-002`: `Entity`, `PlayerEntity` (level, XP,
  element) exist (test_entity_foundation). **Implemented** for the Alpha
  scope.
- `MOB-001` / `MOB-002`: Moosling (Blender rebuild, `ba99f42b`) and
  Slime v3 run in the world (test_moosling_companion; `test_slime_combat` was removed completely on 2026-09-27 at the user's request, it kept failing).
  Catching is A7.
- `INVENTORY-001`: the resource-ownership ADR asked for is
  `domains/persistence/adr-resource-ownership.md` (A3); test_no_inventory
  still passes.
- Open from A1–A3: A1 flood mouth still shows the natural beach edge
  ("sand bar", user to judge); A2 Element/Bind modes are locked
  placeholders (A6/A7); A3 Ancient trace props wait for their art (Meshy
  prompt `Documentation/prompts/meshy-ancient-trace-props.md`) and the
  trace interaction question (dissolvable / E line / scenery).
- Suite baseline: see [Full suite baseline](#full-suite-baseline-after-the-a3-merge) below (30/30).

## Full suite baseline (after the A3 merge)

- Branch `claude/keen-mclean-95618b` = `main` `f6471a72` plus the fixes
  below; every `game/tests/test_*.gd` run one by one (headless, 240 s
  watchdog). Result after fixes: **30/30 suites pass**.
- Fixed: `test_duskroot_transport` expected the private player record to
  hold exactly revision/vitals/entity; since A3 it also carries the
  owner's `matter` memory (sent only to that player). `test_hud` "clicks
  over passive HUD": the rift tool claims RMB for its radial since A2, so
  the probe now runs with the tool disabled (the HUD itself never
  swallowed the click).
- Timing flakes under a busy machine (pass on rerun, 202/0 and 18/0):
  `test_generated_world` start deadline, `test_moosling_companion`
  starter-Moosling readiness.
- The former legacy failure `test_playable_duskroot` (19/0) passes now;
  `test_slime_combat` was removed completely (user 2026-09-27). Soak: 60 s, 138.7 fps
  average, 0 failures.
- Rift tool evidence: `artifacts/a3-review/a3_*.png` (incl. the new
  dissolve ghost `a3_dissolve_preview.png`).
