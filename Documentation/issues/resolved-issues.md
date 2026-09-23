# Resolved issues

## ANIM-001 / COMBAT-001 — Default limb masks, jump torso and click route

- Date: 2026-09-10. Status: `Implemented`.
- Cause: E/W source leg masks cut one visible boot along a straight internal edge; incomplete far limbs
  lost width/shading and old jump torso scaling caused belly deformation;
  the app's punch branch was nested after the sit branch's return.
- Fix: same-view shaded limb completion, corrected boot ownership, rigid-sole
  deformation and new invariant-torso jumps; correctly
  reachable GUI-aware input route; one alternating hand per accepted start,
  lifecycle hooks, exact frame durations and grounded landing phases.
- Evidence: full-frame source review, synchronous 1×/2× playback, real-game
  viewport tests and captures in `artifacts/motion-v5/`.
- Scope/restore: [canonical integration](../domains/characters/animation-integration.md).
  Damage and hit checking remain planned; this does not resolve RPG-003.

## UI-001 / NARR-001 — objective route removal

- Date: 2026-09-07
- Domains: UI and input; narrative and cultures
- Milestone: M0
- Status: `Implemented`
- Severity: P1
- Actual cause: the previous playable path exposed tracked discovery/objective
  presentation that conflicts with the discovery-led direction.
- Fix: objective tracking and mandatory house routing were removed; physical
  signs remain untracked world dressing.
- Regression test: source/runtime inspection confirms no objective UI path.
- Remaining risk: future narrative work must not rebuild the removed route.

## ART-005 / UI-003 — HUD source and HQ-v3 presentation

- Date: 2026-09-08
- Domains: art and presentation; UI and input
- Milestone: HUD integration / M1 foundation
- Status: `Implemented`
- Severity: P0
- Fix: HQ-v3 assets, integer scaling, alpha clipping, fluid bars and responsive
  presentation are integrated.
- Regression test: current aggregate includes 59 HUD assertions and passes.
- Remaining risk: vitals values and player name remain placeholders;
  accessibility/target-device acceptance is separate.

## ART-006 — generated-character contract correction

- Date: 2026-09-08
- Domain: art and presentation
- Milestone: Asset M2/M3
- Status: `Implemented`
- Severity: P1
- Cause: single-south generation and parent-folder parsing produced incomplete
  directional evidence and poor anatomy.
- Fix: v2 binds all eight source views, explicit body/anatomy prompts and
  parent-folder direction parsing.
- Regression test: current asset-pipeline suite passes 61 assertions; the first
  corrected production candidate still requires human approval.
- Remaining risk: technical contract correction is not artistic acceptance.

Historical implementation fixes remain recorded in the existing execution and
project-state documentation rather than being duplicated here.
