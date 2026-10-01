# R1 — clean playable shell

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented`. Entry: [R0 handoff](R0-baseline.md) read;
external 4,445-file snapshot/restore verified, baseline regression passed.

Scope: neutral WorldRoot collision surface, no main-world fixture/Valley/farming
presenter construction, neutral Asset Lab stage, no interaction with removed
stations. Preserve all player/animation/shader/HUD/camera/menu assets and code
except composition/spawn and truthful menu text. Inventory UI/domain/schema
remain `Deprecated` until R2; their station actions are unavailable in R1.
No world generation, renderer migration, art production or user-save access.

Files: app/session composition, WorldRoot, Asset Lab, foundation/playable/art/
sprite/HUD/inventory transition tests and new clean-world source/tree/physics
tests. Rollback: R0 manifest plus isolated restore; compare scoped paths first.
Risks: removed geometry affected collision/occlusion assumptions; replace those
tests with empty traversal and an isolated test-only occluder. No hidden live
station authority. Keep reusable catalog/actor and 3D materials for Asset Lab
and the R3 spike; unused populated composition is excluded from live imports.

Test matrix: scene-tree allowlist, source import scan, bootstrap size/spawn/
collision, ground ray, traversal/edge/jump/landing, standalone occlusion,
invisible-action rejection, menus/save guard, preservation hashes, full
aggregate, graphical clean-day/night, motion and HUD, Asset Lab smoke.
Results are recorded below; R2 entry is permitted by this gate.

## Results and recovery boundary — 2026-09-11

Implemented: app → WorldRoot with one 52×48 ground/collision surface, bounded
spawn/traversal; Asset Lab → neutral isolated stage. All former world actions
are rejected at the session boundary, including direct calls/forged UI signals.
The deprecated inventory/domain remain solely for the next R2 excision.

Removed after import/data/test/tool usage scan: `valley.gd`, `sprite_showcase.gd`,
`farming_presenter.gd`, their three `.uid` companions and `sprite_fixtures.json`.
All seven are recoverable from the verified R0 external snapshot. No remaining
live preload/scene/tool consumer; test references only assert absence.
`valley.json` remains `Deprecated`, with documented 3D-source palette reference
in `game/art/3d/tools/dr/spec.py` and material docs; no game consumer. Registry
art, reusable actor/loader, 3D materials and Blender/bake sources are preserved
for Asset Lab/provenance and the R3 renderer comparison.

The R0 hash diff confirms unchanged main scene/editor rig, Player, active
quality_v5 sources/runtime/registry, shaders, HQ-v3 PNGs/fonts, camera constants,
postprocess and flashlight scripts. One deliberate HUD-source fix is recorded:
`configure()` built output before entering the tree, discarding its initial
layout request; an unresized startup could render a 0×0 HUD. The deferred viewport
connection now queues initial layout. Initial dimensions/exactly-one-layout
tests run before any resize/corner change. No HUD artwork was altered.

| Verification | Result |
|---|---|
| `python3 tools/check.py` | `PASS`: 9 Python, import, 5,483 Godot assertions and Asset Lab smoke |
| Foundation | `PASS`: 35; actual movement across former houses/banks, isolated occlusion and route/bounds |
| Clean world | `PASS`: 27 headless / 31 graphical; source/tree allowlist, collision/spawn/aim/jump/landing/corners, initial HUD |
| Session | `PASS`: 25; absent stations/plots, direct-call rejection, isolated save/load and overwrite guard |
| Inventory transition | `PASS`: 28; modal layout retained temporarily, all transfers disabled and forged signal rejected |
| Art / sprite / motion headless | `PASS`: 85 / 4,703 / 270 |
| HUD headless / graphical | `PASS`: 61 / 82 each at 960×600 and 1440×900 |
| Graphical motion | `PASS`: 272; player unchanged, clean-world captures |

Evidence: `artifacts/rebaseline/R1/logs/`, `motion/`, `hud/`, `title-day.png`,
`jump-day.png`, `gameplay-day.png`, `gameplay-night.png`. Day/night clean captures
were visually inspected: no houses/signs/plots/NPCs/animals/creatures, visible
player/HUD, night rift glow/light and flashlight. This is local Mac M4 graphical
evidence, not target-PC/human-art/multiplayer/export acceptance.

Failed intermediate tests were resolved, not suppressed: isolated review actor
needed a separate viewport to execute its light `_ready`; wall-idle regression
still assumed the removed house and now builds/removes its own test collider.
The first visual inspection exposed the HUD startup issue above; captures were
rerun after its fix. No phase-end engine errors or failing assertions remain.

Updated domain current-state/milestones/decisions/issues, global state/module
map, canonical paper/master/architecture, README and progress/validation logs.
R0 animation-register failures remain unchanged and separate. R3/R4 world,
runtime lighting/height renderer comparison, 2–4 real peers, target hardware,
export and release acceptance are `NOT_RUN`. No user save contents were opened
or modified; isolated test slots only. No subagents.

## R2 handoff

Evidence correction during R2: the initial clean-world regression still wrote
four top-level PNGs into R1 and refreshed those files on R2 source. Original
R1 visual review remains recorded in the task; those four mutable PNGs are not
immutable R1 provenance. R1 archived logs, HUD/motion folders and external source
snapshot remain intact. The runner now writes a latest path and the graphical
gate creates unique attempt directories with SHA-256 manifests; R2 evidence is
separate. Do not use refreshed top-level PNGs as original R1 captures.

Read this record and latest logs before changes. R2 removes the remaining bag,
modal branches/input, coupled world/farming/data/schema and inventory transport
fields; introduce a new minimal save schema/path without touching `hearth.json`.
Keep all current clean-world, player, HUD-startup and isolated wall coverage.
Backup R1 source/docs before the cross-layer excision. No renderer migration or
future resource ownership is authorized as an implicit compatibility shim.
