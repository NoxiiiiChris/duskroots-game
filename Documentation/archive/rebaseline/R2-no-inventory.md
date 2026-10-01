# R2 — complete legacy inventory excision

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented`. Entry: R1 handoff and latest logs read;
5,483 Godot / 9 Python aggregate, graphics and clean-world gate pass.
R1 external snapshot:
`/Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-11_R1_01a09102`
(4,445 SHA-256 files). R0 continues to preserve removed historical sources.

## Scope and contract

Remove session Bag/Scrim/layout/focus/item callbacks, InputMap action and every
bag-only app/HUD/flashlight branch. Remove inventory/farming domain scripts and
legacy farming definitions; retain clock/weather and player presentation.
Minimal schema 3 contains clock/calendar/seed/revision and bounded player
records, not plots/items/resources. New default path:
`user://duskroot/saves/rebaseline-v3.json`. The protected original
`user://duskroot/saves/hearth.json` and its generations are never opened or
written; schema 1/2 encountered at an explicitly selected non-protected path
is incompatible, not silently migrated. No player-position persistence is
claimed before the R3 address contract; load uses the collision-ready spawn.

Retain transport sender binding, bounded JSON, epoch/sequence/rate/private-state
protections, but remove all old action payloads. No new resource-ownership shim
or playable multiplayer is introduced. M3 defines a new ownership ADR.
Remove item-icon adapters only after real consumers are audited; registry/source
art itself remains available to isolated Asset Lab/provenance.

## Risk, recovery and validation

Cross-layer source replacements affect world/session/schema, save envelope,
transport, inputs, UI and tests. Restore verified R1 copies into an external
directory first, then compare scoped changes; never restore over the live
checkout wholesale or touch user saves. Focused tests replace obsolete farming/
transfer/modal assertions with strict field/input/UI absence, clock/authority
negative cases, new save roundtrip/corruption/interrupted-write/backups,
explicit schema incompatibility and synthetic old-file preservation. Retain
sprite/wall/clean-world/motion/HUD regressions and real graphical captures.
Run focused tests, import, aggregate, graphics, dead-code audit and synchronize
domain/global documentation before R3.

## Evidence checkpoint (2026-09-11)

Source and focused tests PASS: new schema/world 39 assertions; save envelope,
incompatibility and synthetic preservation 48; inventory absence 33; transport
32. Final aggregate after test-harness changes PASS:
9 Python and 5,413 Godot assertions plus import and
Asset Lab smoke. Numerical counts describe assertions, not product acceptance.

Real graphics: clean-world 31 PASS, HUD 82 PASS each at 960×600 / 1440×900 in
`artifacts/rebaseline/R2/graphics-mskt0gjf`. Motion there failed before completion.
Final motion attempt `artifacts/rebaseline/R2/graphics-y_i98f5h` PASS:
272 checks, zero failures, 77 fresh evidence files including graphical.json.
Each attempt has its own logs and SHA-256 capture map; no stale report is used.
Day/night clean captures, side-walk, sleep and grounded landing were actually
viewed. They show preserved player/HUD, empty ground, night glow/flashlight;
this is integration review, not new all-frame human artwork approval.

Intermediate failures: missing SceneMultiplayer root_path surfaced when real
loopback tests were enabled; fixed at transport ready. Tests were corrected
for removed bag inputs, protocol version 2 and instance-method probes. Three
motion attempts ended early; instrumented output proved WM_CLOSE_REQUEST.
The user confirmed manually closing the test window. Rerunning to autonomous
completion passed without engine leaks. The graphics runner now requires a
completion marker and fresh report, and motion explicitly reports early exit.
No production app close handling was suppressed or altered for the test.

Final gate: `Implemented`; R3 may begin. Five additional isolated audit-helper
safety tests PASS. No subagents. Loaded: canonical guidance, R1 handoff,
UI/farming/persistence/multiplayer/testing/character domains and direct source/
test consumers. Unrelated product implementations and actual user saves were
not loaded. Domain/current-state/issue/progress records were synchronized;
the complete R0–R4 transition and product M0–M8 remain unfinished.

Actual engine: Godot 4.5.2, local macOS Compatibility renderer. Four ENet peers
in one process prove only the focused transport boundary, not M7 real-device
co-op. Target hardware, exported build, reconnect/product multiplayer,
architecture-v2 IDs and new world content remain NOT_RUN / Planned.

## Change and dead-code map

- Removed inventory/farming .gd + .uid, unused asset catalog .gd + .uid,
  farming.json; replaced obsolete farming/inventory tests with new contracts.
  Editor orphan test UIDs are absent after import. Original files are in R1
  snapshot; no broad source-art or registry deletion occurred.
- World/session/schema/save/transport now have no item/stack/slot/storage or
  farm state. Session/menu/HUD/flashlight no longer branch on bag visibility;
  I is unbound. Registry loader item-icon adapters had no surviving consumer
  and were removed; generic actor/atlas support stays for Asset Lab.
- New tests cover source/scenes/InputMap/APIs/UI absence, exact schema keys,
  rejection of legacy fields/versions, replay/authority and negative saves.
  Restoring legacy farming functionality is intentionally deferred to M3's
  new resource-ownership ADR, not a hidden compatibility subsystem.
- Protected hearth.json and its backup variants are denied before file open,
  even through equivalent globalized paths. Existing actual user-save bytes
  were deliberately not read; non-mutation is evidenced by the denial path
  and isolated synthetic tests, not a fabricated real-save hash comparison.

Moosling prerequisite audit is separate from R2 runtime. Its external snapshot
and [M4 contract](../../domains/characters/moosling-integration-contract.md) add no
entity, asset activation or bootstrap content. Old generic visual REVIEW and
new source/raster semantic gates remain explicit.
