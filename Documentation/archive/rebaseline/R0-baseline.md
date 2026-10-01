# R0 — preservation baseline and R1 handoff

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented`. Evidence date: 2026-09-11. No gameplay changes in R0.

## Entry, scope and exclusions

Read the canonical paper, master prompt, development contract, transition plan,
migration matrix, architecture/milestones, required project-state and progress
files, animation-pipeline README/validation, and characters, world-generation,
world-building, UI/input, persistence and testing/performance domain records.
R0 establishes removal dependencies, preservation evidence and reversible
source restoration. It does not implement R1-R4 or approve sprite artwork.
No subagents, paid services, sprite modifications or new dependencies.

## Removal and preservation map

| Path / real consumer | R1 / R2 disposition |
|---|---|
| `game/scenes/main.tscn` → `presentation/app.gd` → `valley.gd` → `data/valley.json` | R1 replace instantiated terrain, houses, signs, paths, bridge, props and colliders with neutral WorldRoot; replace spawn lookup |
| `assets/asset_lab.gd` → Valley | R1 isolated neutral preview stage; preserve registry review tool |
| app → `sprite_showcase.gd` → `data/sprite_fixtures.json` → reusable sprite actor/catalog | R1 remove main-world fixture constructor and actor list; retain reusable actor/catalog for Asset Lab |
| app → `duskroot_session.gd` → `farming_presenter.gd` | R1 remove instantiated soil/crop/highlight nodes and selection/refresh calls; no invisible interaction stations |
| session → `duskroot_world.gd` → `farming_system.gd` / `inventory_system.gd` / `data/farming.json` | R2 remove coupled legacy domain, slots/stacks, player inventory and shared storage; M3 replacement requires ownership ADR |
| session Bag/Scrim → item icons/catalog, focus and transfer callbacks | R2 remove UI and sole-consumer icon paths after usage audit |
| Input Bindings → inventory; app/HUD/flashlight/showcase modal branches | R2 remove action and all bag-only branches, preserve menu/lab input gates |
| world → `gameplay/save_schema.gd` → `persistence/save_system.gd` | R2 new minimal schema/path, reject legacy data; preserve checksum, bounds, atomic write and backup behavior |
| `networking/duskroot_transport.gd` → world intents/private snapshots | R2 eliminate inventory/storage payloads; M7 real-peer acceptance remains separate |
| foundation/playable/art/HUD/sprite/inventory/transport tests and `tools/check.py` | Replace obsolete assertions with empty-world, input/UI absence and save-safety behavior, not silent coverage deletion |
| Player → registry `duskroot_default` quality_v5, weighted SpriteFrames, physics, facing/jump/punch lifecycle | Preserve source and all active pixels; validate actual input and grounded behavior |
| Player shader/light, camera, postprocess, flashlight, HQ-v3 HUD, Rubik/Pixelify, menus and Animation Lab | Preserve with source hashes, full aggregate and graphical checks |

Audit included definition/import/preload, scene/data references, callback and
InputMap consumers, save schema, transport keys and test/tool call sites.
Nothing was deleted in R0. Deprecated world tests still exercise legacy behavior
and are not evidence of clean-world completion.

## Snapshot and tested recovery

Snapshot outside Godot imports:
`/Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-11_R0_01a09102`.
`manifest.json` records 4,445 SHA-256 inputs, including runtime scripts/scenes/
data/tests, active character sources/runtime, shaders, fonts, HQ-v3 UI, registry,
canonical docs and historical logs/captures. Preservation hashes are not art
approval. Snapshot capture and isolated restore both `PASS`, all 4,445 files.

From the Farming root:

```sh
python3 tools/rebaseline_snapshot.py verify /Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-11_R0_01a09102
python3 tools/rebaseline_snapshot.py restore-test /Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-11_R0_01a09102
python3 tools/rebaseline_snapshot.py diff /Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-11_R0_01a09102
python3 -m unittest discover -s tools -p test_rebaseline_snapshot.py -v
```

Recovery API `restore(snapshot, new_destination)` in the snapshot tool refuses
existing/project destinations, corrupt input, traversal and symlinks. Restore
into a new external directory first; compare the reported changed paths before
explicitly restoring scoped runtime files. Never copy the entire snapshot over
the live checkout: docs and unrelated newer work must be preserved.

Legacy save boundary: `user://duskroot/saves/hearth.json`, `.bak1`, `.bak2`,
`.tmp`. No such save contents were opened, copied, changed or deleted. Runtime
menu availability performs existence checks only; tests use isolated fixtures.

## Fresh verification

| Evidence | Outcome |
|---|---|
| Snapshot behavior/negative unit tests | `PASS`, 6 tests |
| `python3 tools/check.py` | `PASS`, 9 Python tests, Godot import, 5,438 Godot assertions, Asset Lab smoke |
| Graphical motion `--capture-motion` | `PASS`, 272 checks, zero failures |
| Graphical HUD `--visual`, 960×600 and 1440×900 | `PASS`, 84 checks each, zero failures |
| Register `verify_skills.py` | `FAIL`, 66 links checked, 723 reference entries, 582 failures: 581 missing files and main-scene hash mismatch |

Artifacts: `artifacts/rebaseline/R0/logs/`, `motion/graphical.json`, `motion/`
captures, `hud/` captures and `reference-verification.json`. Graphical tests ran
on this Mac Apple M4, Godot 4.5.2 Compatibility/OpenGL Metal. The project feature
tag says 4.6; import currently passes on 4.5.2, not proof of cross-version export.
Visual inspection of 960/1440 night HUD and east-walk capture confirms visible
player/rift outline, HUD and the legacy populated valley before removal. This
is sampled visual review, not human approval of every sprite/frame.

## Carried risks and R1 entry

Historical animation-register PASS prose is superseded by this fresh FAIL.
Keep `ANIM-TOOL-001` partial adapter coverage separate; do not regenerate missing
authoring files or bless hashes to hide the discrepancy. Follow-up: before any
future reference-dependent animation authoring/integration; no sprite work is
needed to remove world fixtures. R1 checks protected active asset hashes instead.

Real multiplayer (2–4 peers), target-PC/Steam Deck performance, exported build,
all-direction human art acceptance and all architecture-v2 runtime acceptance
remain `NOT_RUN`; implementation/status is `Planned` or `Unknown`, not blocked
by this local baseline. R1 may start using the verified backup, preserving the
player/HUD/render chain and replacing obsolete populated-world regressions.
