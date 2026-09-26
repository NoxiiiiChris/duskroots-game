# Validation log

## 2026-09-26 — Alpha A1–A3 full suite baseline (after the A3 merge)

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
- The former legacy failures `test_slime_combat` (16/0) and
  `test_playable_duskroot` (19/0) pass now. Soak: 60 s, 138.7 fps
  average, 0 failures.
- Rift tool evidence: `artifacts/a3-review/a3_*.png` (incl. the new
  dissolve ghost `a3_dissolve_preview.png`).

## 2026-09-23 — Item-8 direction-batch correction

- Official API reference confirms `direction-set` needs exactly one input,
  accepts optional size, forbids a prompt, and produces eight outputs. It does
  not promise that SSE index order identifies directions.
- The prior item-8 refusal check is superseded by the user decision and new
  adapter code; correction-specific focused checks are recorded in the latest
  handoff and current validation status.
- No live provider request, credit preflight, asset generation, Godot run or
  milestone promotion occurred. Item 9 remains `NEXT`.

## 2026-09-23 — Sprite-Fusion migration item 8

- Official API/agent/operation/input/SSE documentation checked on 2026-09-23:
  `POST /generate` streams SSE; `direction-set` yields eight views.
- Focused offline check 1 `PASS`: complete South PNG SHA-256 matched the frozen
  baseline, cardinal `edit` dry-run returned a non-promotable plan, and
  `direction-set` exited with the expected refusal.
- Scoped check 2 `PASS`: adapter syntax and sole provider write path, exactly
  20 chronological items (1–8 complete, item 9 only `NEXT`), status routes,
  frozen registry/reference/R4 files and both full `quality_v5` trees agree.
  The first attempt named the source tree incorrectly in the check harness;
  only that check was rerun after correcting the path. No project defect was
  found. No broad regression, `tools/check.py`, Godot, credits or provider
  request ran.
- Item 9 is the sole `NEXT`; no asset or milestone status was promoted.

## 2026-09-22 — Sprite-Fusion migration item 7

- Item 7 skill-contract work is complete; item 8 is the sole `NEXT`.
- Completion checks budget: `2/2`; no broad regression or `tools/check.py`.
- `PASS 1/2`: four skill frontmatters and two JSON templates parse; future
  N/S/E/W, full-reference and legacy approval boundaries are present. The
  packaged validator lacked Python `yaml`; installed Ruby YAML/JSON supplied
  equivalent read-only validation. One test-only search anchor was corrected
  and only this check was repeated.
- `PASS 2/2`: exactly items 1–7 complete and item 8 `NEXT`; 11 status routes,
  383 local links and the one new handoff agree. Fourteen baseline file
  hashes, both complete `quality_v5` trees, the reference register, three
  complete South inputs and unique script UIDs match; player selector stays
  `duskroot_default`. Adapter and world-asset skill remain absent. The first
  attempt had a case-sensitive harness anchor; the next exposed a missing
  explicit NEXT sentence in this log, which was repaired before only this
  check was repeated.
- `NOT_RUN`: Godot, import, graphics, aggregate/regression, Sprite Fusion,
  PixelLab and all other external/paid API operations.

## 2026-09-21 — Sprite-Fusion migration item 6

- Completion checks budget: `2/2`; no separate regression phase and no
  `tools/check.py` run.
- `PASS 1/2`: the canonical plan has exactly 20 items, exactly items 1–6
  complete and only item 7 `NEXT`. M0–M8/R4/W0–W3 wording preserves the data,
  admission, lifecycle, streaming, collision, save and acceptance boundaries;
  the four-cardinal future target, preserved active `quality_v5` evidence and
  isolated R4 repair boundary agree across their canonical surfaces.
- `PASS 2/2`: exactly one item-6 entry exists in each required progress,
  validation and handoff surface; routers/statuses agree. The registry, both
  active/source `quality_v5` trees, reference register, three complete South
  inputs, 13 frozen technical-slice sources and six associated UIDs match the
  item-1 baseline.
- No failed check or rerun occurred.
- `NOT_RUN`: Godot, import, graphics, aggregate/regression, Sprite Fusion,
  PixelLab and every other external/paid API operation.

## 2026-09-20 — Sprite-Fusion migration item 5

- Completion checks used: `2/2`; no separate regression phase and no
  `tools/check.py` run.
- `PASS 1/2`: `DOC-04`, `DOC-05`, `DOC-06`, `DOC-10` and `DOC-13` use the
  binding sprite-driven spatial 2.5D terminology, distinguish spatial technical
  infrastructure and retained diagnostics from production art, and preserve
  the per-animation frame/timing/phase/loop rule.
- `PASS 2/2`: exact 20-item chronology has items 1–5 complete and only item 6
  `NEXT`; routers/status/handoff agree; R0/R1/R2 stay `Implemented` and R3/R4
  `Partially Implemented`. Registry selector/hash, `quality_v5` runtime/source
  trees, reference register, three complete South inputs and all frozen
  technical-slice sources match the baseline.
- Check 1 was repeated only after correcting three line-wrap-sensitive search
  literals. Check 2 was repeated only after adding the missing explicit R0–R4
  sentence to the project-state router and making the status harness
  wording-tolerant. No runtime/source/asset defect was found.
- `NOT_RUN`: Godot, import, graphics, aggregate/regression, Sprite Fusion and
  every other external/paid API operation.

## 2026-09-20 — Sprite-Fusion migration item 4

- Completion checks used: `2/2`; no separate regression phase and no
  `tools/check.py` run.
- `PASS 1/2`: 65 unique inventory rows cover documentation,
  runtime/presentation, provider/asset/skill/registry and import/UID surfaces;
  every row has one exact classification and later owner. Live legacy-tree,
  registry, import and UID counts match, no gameplay scene/runtime script
  references a legacy exported GLB, and no Meshy implementation exists.
- `PASS 2/2`: the 20-item plan retains exactly items 1–4 complete and only
  item 5 as `NEXT`; routed status preserves R0/R1/R2 `Implemented` and R3/R4
  `Partially Implemented`. Active registry/`quality_v5`, reference-register,
  three byte-identical complete South inputs and frozen technical-slice source
  hashes match the baseline.
- Check 1's first attempt exercised `rg -h` as help rather than no-filename;
  only the harness was corrected. Check 2 repaired only the milestone log's
  missing inventory link and the baseline's invalid 60-character `main.tscn`
  hash; the verified source hash is
  `cf90311dd1a8af8abf461e3d7529de5060924f333350d3a5286665e62837b45f`.
- `NOT_RUN`: Godot, import, graphics, aggregate/regression, Sprite Fusion and
  every other external/paid API operation.

## 2026-09-20 — Sprite-Fusion migration item 3

- Completion checks used: `2/2`; no separate regression phase and no
  `tools/check.py` run.
- `PASS 1/2`: the accepted global architecture decision contains the complete
  sprite-driven 2.5D/default-2D, Sprite-Fusion, static-direction and technical-
  proxy boundaries; all four affected domain decision files and all four
  current routers link to its existing canonical anchor.
- `PASS 2/2`: the canonical plan retains exactly 20 ordered items, with exactly
  items 1–3 complete and only item 4 marked `NEXT`; scoped status/problem
  surfaces retain R0/R1/R2 `Implemented`, R3/R4 `Partially Implemented`, the
  complete Idle/South Rifthollow reference hash and the individual-animation
  frame/timing rule.
- The first execution of each check aborted on a line-wrap-sensitive `rg`
  literal. Diagnosis showed the required content was present; only the harness
  was corrected and only the affected check was repeated once. No project
  content defect or failed product behavior was observed.
- `NOT_RUN`: Godot, import, graphics, aggregate/regression, Sprite Fusion and
  every other external/paid API operation.

## 2026-09-20 — Sprite-Fusion migration item 2

- `PASS 1/2`: the in-project specification is byte-identical to the supplied
  download (SHA-256
  `131d62059331a055937e7e17dd02a9f6258499fc1cfc8d98bf7229efd2795789`);
  all three required router links are present.
- `PASS 2/2`: the canonical plan retains 20 ordered items, with exactly items
  1–2 complete and only item 3 marked `NEXT`; scoped status/problem content
  retains R0/R1/R2 `Implemented` and R3/R4 `Partially Implemented`.
- No failed check or rerun occurred.
- `NOT_RUN`: Godot, import, graphics, aggregate/regression, Sprite Fusion and
  every other external/paid API operation.

## 2026-09-20 — Sprite-Fusion migration item 1

- `PASS 1/2`: frozen registry, active `quality_v5` runtime/source trees,
  complete Idle/South Rifthollow reference, R4 source files and retained result
  statuses match the documented SHA-256 baseline.
- `PASS 2/2`: the canonical clean-world plan contains exactly 20 ordered
  migration items (only item 1 complete, item 2 next); scoped status content
  and relative links are consistent.
- Each check was repeated only to repair its read-only harness: a reserved zsh
  `path` variable and then a case/Markdown-line-wrap-sensitive literal. No
  project file or product behavior failed those harness attempts.
- `NOT_RUN`: Godot, import, graphics, aggregate/regression, Sprite Fusion and
  every other external/paid API operation.

## 2026-09-12 — Entity/Mob documentation rebaseline

Validation scope is documentation-only. No aggregate, Godot runtime, asset
import, graphical, multiplayer or target-hardware test is required or claimed.
Focused checks: `PASS` across 163 scoped Markdown files with zero broken
relative links. Searches found no active stale “M4 or M6” role, per-phase
aggregate requirement or obsolete Moosling fresh-general-art gate. Required
issue IDs are present. Entity, PlayerEntity, Moosling and Slime runtime tests
remain `NOT_RUN` and `Planned`.

## 2026-09-12 — Request Envelope v1 completed bounded checkpoint

Isolated immutable typed Envelope exact5/7/4 preserves the complete Ledger and
generator snapshots and emits only started tickets in lexical order. Canonical
seed/config/world/generator/ticket/coordinate binding and full-field reconstruction;
no new generation execution or worker/production/save effect. Private local Ledger
validation explicitly accepted: immediate-step semantics, not historical origin,
wire deserialization, authenticity or authority. Public bootstrap/Epoch1 comparison;
full test replays require complete input histories. Synthetic epochs prove only
local validity. Freeze17 leaves every earlier contract/source/test/UID/golden intact.

Oracle1 PASS46 chains/258 full snapshots/638 requests+2synthetic epoch fixtures.
Import1 session30134 Exit0/3.464s. Focused1 terminal Exit0/0.542s was compile FAIL;
93/0 partial count is NOT PASS. Original source/log preserved. Coordinator approved
ONLY one Dictionary annotation and Focused2: session59778 Exit0,5,922/0 PASS7.541s.
Audit1 session78758 Exit1 was external helper false positive: direct-call scan
missed sort_custom(_ticket_before). Original verifier/tooltrace retained; no
redirected Audit1 log existed, exported excerpt is explicitly a tooltrace excerpt.
Coordinator approved ONLY callable-reference counting plus Audit2, Exit0/3.575s.
No source/test/UID/runner/golden repair for this audit. Actual pre-aggregate hashes
and verifier PASS were written BEFORE runUTC20:08:25. No unconditional continuation
after failed audit, no fabricated pre-run evidence or unauthorized retry.

Exactly ONE Aggregate1 session82313 Exit0: **136,420 Godot /27 Python PASS**,
29.393s Python/430.585s whole run; import/Asset Lab smoke PASS.
New Envelope5,922/0 and frozen Ledger6,840/0 included;90s/Suite unchanged.
Source unchanged since Focused2 and throughout aggregate.25,998 current entries;
25,993/25,994 old entries unchanged, only runner+1 suite and4 new source/test/UIDs,
zero deletions.74 tracked R4 hashes=73 source/test/UID plus separately audited runner.
17 frozen contracts,69 old algorithm/source/test/UID hashes,37 acceptance rows
and Shell decisions/eight phase suffixes preserved. No production caller or
proven dead code removed. WORLD-008 and all earlier failures stay open/retained.

R3/R4 remain partial; HEIGHT-01/LIGHT-01 FAIL, fullGEN-01/03,TERRAIN-02,ART-03
NOT_RUN. Checker4/receiver24 deferred; world art Planned0/500,MooslingM4.
All Shell runtime after acceptedR4/M2, multiplayerM7,hardware/exportM8.
No R3 graphics/animation/asset/physics/input/camera/Save work. Aggregate and static
PASS do not establish visual/traversal/streaming/save/multiplayer/hardware/export
or human acceptance. Per-file recovery only against newer legitimate work.
Checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-envelope-v1-20260912-215509/`.

Coordinator changed the next package after Goalclosure and BEFORE successor
creation in response to the user request for visible progress. The isolated
Result-Batch micro-successor is superseded; NONE was created. Exactly one next
read-only task: Duskroots R4 – sichtbarer Welt-Vertical-Slice. Plan the coherent
Seed/Config/Envelope -> bounded synchronous generation -> validated results ->
existing ChunkManager admission/lifecycle -> WorldRoot -> visible deterministic
terrain -> player starts on a loaded area. Necessary data contracts are internal
parts of this one slice, not further one-contract session endpoints. First
read-only Decision Point BEFORE Goal/files/tests: exact runtime/fail-closed
admission/budgets/threading/render bridge/spawn-readiness/tests/performance/rollback.
Freeze18; no inventory/houses/NPCs/mobs/assets/save/multiplayer/Shell-menu/WORLD-008
incidental fix or R3 overtesting. External archival AFTER completed FINAL and
fresh release remain prerequisites. This writer performs no runtime integration.
[Complete contract and retained attempts](../rebaseline/R4-chunk-generation-request-envelope-v1.md).

## 2026-09-12 — Request Envelope v1 focused checkpoint

Exact5/7/4 Envelope/generator/request schema; immutable copies, canonical uint64
seed, complete unchanged Ledger, started-only lexical rows and request SHA256.
Public generator identity reconstruction only; no new generation execution.
Accepted private LOCAL Ledger-step validation, no history/authenticity/wire claim.
Independent oracle46 chains/258 complete snapshots/638 requests+2synthetic epochs.
Import1 Exit0/3.464s. Focused1 Exit0/0.542s was FAIL due to source Variant-inference
compile error;93/0 partial count is not PASS. Original source/log retained.
Coordinator authorized exact one-line Dictionary annotation and only Focused2:
5,922 checks/0 failures,Exit0/7.541s. No golden change or unauthorized retry.
True preflight/pre-import/pre-focus/pre-focus2 manifests retained outside game.
Fresh preservation25,998 source entries,17 frozen contracts,69 old source hashes;
only old runner+1 suite and4 new source/test/UIDs.37 acceptance rows and Shell
preserved. WORLD-008 remains open; no R3 graphics/animation/runtime/save impact.
Aggregate NOT_RUN pending separately successful terminal pre-Aggregate audit.
Goal active through terminal checkpoint; no FINAL or Goalcompletion claimed here.
[Contract and retained attempts](../rebaseline/R4-chunk-generation-request-envelope-v1.md).

## 2026-09-12 — Immutable Request Ledger v1 completed

Ledger-v1 pure data implementation and bounded local reconstruction PASS.
Focused1 6,840/0 in5.155s; exactly Aggregate1 Exit0:130,498 Godot/27Python PASS,
29.296s Python/420.829s entire run;90s/Suite unchanged.29 complete independent
chains/241 steps plus2 synthetic epoch fixtures. No Godot failure/retry.
All16 old contracts and old algorithms/goldens/UIDs unchanged; only runner+1
and4 new source/test/UIDs.37 acceptance rows/Shell/animation preserved.
Oracle1 coverage FAIL plus authorized one-fixture Oracle2 PASS, and preparatory
runner-hash audit FAIL plus honest during-aggregate checkpoint are retained;
no pre-aggregate manifest claimed. No runtime/authority/persistence integration.
WORLD-008 and R3 deferral remain open. Next only coordinator-selected request
Envelope-v1 after this terminal Goal checkpoint and external single-writer gates.
[Complete contract, attempts and evidence](../rebaseline/R4-chunk-request-ledger-v1.md).

## 2026-09-12 — Immutable Request Ledger v1 focused checkpoint

Pure typed12-field bootstrap/advance with stable kept tickets, epochs1..2147483647,
current declarative events and one nonrecursive previous checkpoint. Full public
reconstruction of both Streaming sources and current partitions; accepted LOCAL
provenance boundary, no authenticity/history replay/wire/save/authority claim.
Active subset requests, max_live_chunks bound; started-only jobs_per_frame.
29 independent full Integer/SHA256 chains,241 steps plus2 synthetic epoch fixtures.
Import1 session91510 Exit0/3.241s; Focused1 session49464 Exit0:
6,840 checks/0 failures in5.155s. Exactly Aggregate1 session35685 now pending;
unchanged90s/Suite. No Godot failure or retry. Oracle1 Exit1 (missing resolved_evicted
coverage) retained; coordinator allowed only Teleport resident(0,0)->(1,0) and
Oracle2. Oracle2 PASS:8 prior-active -> resident/resolved/evict cases, all counters
positive. Original oracle/goldens/error and exact correction retained externally.
All16 earlier R4 contracts/sources/UIDs/goldens frozen; only old source change is
runner+1 suite and4 new source/test/UIDs. WORLD-008 remains open and untouched.
37 acceptance rows/R3 deferral/animation/Shell/production/save boundaries unchanged.
Checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-ledger-v1-20260912-213306/`.
No aggregate result, FINAL or Goalcompletion is claimed in this focused entry.
[Contract](../rebaseline/R4-chunk-request-ledger-v1.md).

## 2026-09-12 — Request Transition Plan v1 completed bounded checkpoint

Implemented pure non-chainable10-field comparison over one validated Batch and
one current StreamingPlan. Equal world/config identity AND full typstrict config;
resolved/keep/cancel lexical, new/deferred by current-center numeric Batch priority.
Only new requests consume jobs_per_frame; no global in-flight-capacity claim.
Both complete sources retained, fully reconstructed through public APIs;
invalid sources/partitions/provenance fail closed and deep isolation is tested.
299 independent complete Integer/SHA256 fixtures:294 valid/5 incompatible.
Coverage includes104 keep+new-over-budget cases,76 resolved-but-evicted cases,
38 resolved-outside-required retained cases,5 cases with all3 old partitions,
all jobs1..8 and domain extremes. No worker/queue/token/real cancellation effect.
Import1 session8307 Exit0/3.686s; Focused1 session72978 Exit0:
**9,402 checks/0 failures in9.980s**. Exactly ONE necessary Aggregate1 session72408
Exit0: **123,658 Godot/27 Python PASS**, 29.230s Python/415.539s whole run.
Import and Asset Lab smoke PASS; unchanged90s/Suite. No failed own run or retry.

All15 earlier R4 contracts/algorithms/sources/UIDs/goldens unchanged. Only existing
source change is runner+1 suite;4 new source/test/UID files, zero deletions or
production consumers/dependencies.25,985/25,986 old source entries unchanged;
25,990 current entries/66 R4 hashes. Shell decisions/eight phase suffixes and
legitimate user work preserved. WORLD-008 stays open; old Batch/Streaming/
MacroRegion failed-attempt histories remain frozen and are not reinterpreted.
37 acceptance rows unchanged; R3/R4 partial, HEIGHT-01/LIGHT-01 FAIL;
fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN; checker4/receiver24 deferred. No R3 graphics,
animation/Shell runtime/content/generation/production/save access. Art Planned0/500,
MooslingM4; all Shell runtime after acceptedR4/M2, multiplayerM7/hardware-exportM8.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-transition-plan-v1-20260912-211444/`.
Next only coordinator-selected immutable Chunk-Request-Ledger v1 in ONE read-only
waiting successor after this Goal complete; external archival AFTER completed
FINAL and fresh sole-writer release required before its work. No ledger code here.
[Exact contract/evidence](../rebaseline/R4-chunk-request-transition-plan-v1.md).


## 2026-09-12 — Request Transition Plan focused checkpoint

Pure non-chainable10-field comparison over a fully validated Batch and current
StreamingPlan; same world/config identity AND full typstrict config equality.
Old selected partitions resolved/keep/cancel lexical; new/deferred follow current
center numeric priority, new-only jobs_per_frame budget. Full unchanged snapshots,
public source reconstruction, deep isolation; no ongoing ledger or runtime effect.
299 complete independent Integer/SHA256 fixtures:294 valid/5 incompatible.
Import1 session8307 Exit0/3.686s; Focused1 session72978 Exit0:
9,402 checks/0 failures in9.980s. No retry or failed attempt. Exactly one necessary
Aggregate1 session72408 running with unchanged90s/Suite; no result claimed yet.
All15 old contracts and old sources/UIDs/goldens unchanged; only runner+1 suite
and4 new source/test/UID files. WORLD-008 remains open and unmodified.37 acceptance
rows and R3/animation/Shell/production/save boundaries unchanged.
[Exact contract/evidence](../rebaseline/R4-chunk-request-transition-plan-v1.md).


## 2026-09-12 — Request Batch Plan v1 completed bounded checkpoint

Implemented pure typed6-field request partition over one fully validated
StreamingPlan, full12-field source snapshot and public source reconstruction.
Priority ascending Chebyshev/Manhattan/numeric x/y; selected bounded by existing
jobs_per_frame, deferred complete. No scheduling, admission or production edge.
319 independent complete fixtures:316 valid Integer/SHA256 source/batch goldens
and3 negative Config integer-cell inputs. Import1 session85857 Exit0/3.245s;
Focused3 session96648 Exit0: **11,977 checks/0 failures in2.435s**.
Exactly ONE necessary Aggregate1 session49741 Exit0: **114,256 Godot/27 Python
PASS**, 29.241s Python, 405.546s whole run. Import/Asset Lab smoke PASS;
unchanged90s per-suite limit. No additional runtime run after this checkpoint.

Retained failures: Focused1 session96489 Exit1:11,977 checks/5 failures/2.419s.
Three new integer-cell fixtures were wrongly classified valid; two typed-array
fault injections failed before mutation, emitting engine errors and two FAILs.
Authorized Diagnostic2 Exit0/0.193s proves Config rejects INT1/2/4 but accepts
FLOAT1.0/2.0/4.0. Exactly authorized correction changed only those3 new expected
results to rejection and2 test injections to whole untyped[1] arrays; all316
valid complete goldens unchanged. New production source unchanged since Import1.
WORLD-008 is an open separate Config-contract finding with correction Planned;
no old Config/contract/identity/golden or previous acceptance was changed.

All14 earlier R4 contracts/algorithms/sources/UIDs/goldens frozen. Only old-source
change: runner+1 suite;4 new source/test/UID files; no deletion/dependency/production
consumer.25,981/25,982 old source entries unchanged;25,986 current entries and
62 R4 hashes. Shell decisions/eight phase suffixes and legitimate user work
preserved. R3/R4 partial;37 acceptance rows unchanged. Checker4/receiver24 deferred,
HEIGHT-01/LIGHT-01 FAIL; fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN. No R3 graphics,
animation, Shell runtime, terrain/content, generation or user-save access.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-batch-plan-v1-20260912-205720/`.
Next only coordinator-selected pure Chunk-Request-Transitionplan v1 in one
read-only successor after Goal closure and completed FINAL, terminal operations,
external archival AFTER FINAL and fresh sole-writer release. No transition code here.
[Exact contract/evidence](../rebaseline/R4-chunk-request-batch-plan-v1.md).



## 2026-09-12 — Request Batch Plan focused checkpoint

Six-field typed pure Batch over exactly one validated StreamingPlan, full source
provenance and public reconstruction; numeric Chebyshev/Manhattan/x/y ordering
and exact bounded selected/deferred partition. No scheduling or runtime hookup.
319 complete independent fixtures:316 valid full source/batch Integer/SHA256
goldens,3 negative integer-cell Config regressions. Import1 session85857 Exit0
3.245s; Focused1 session96489 Exit1,11,977 checks/5 failures in2.419s retained.
Authorized Diagnostic2 Exit0/0.193s confirms existing integer-cell rejection.
Only3 new expectations reclassified negative and2 test injections replaced with
whole untyped lists;316 valid goldens and new production source unchanged.
Authorized Focused3 session96648 Exit0:11,977 checks/0 failures in2.435s.
One necessary aggregate pending, unchanged90s/Suite. WORLD-008 is recorded for
separate future correction, not fixed. All14 old contracts frozen; all37
acceptance rows and R3/animation/Shell/production/save boundaries unchanged.
[Exact contract/evidence](../rebaseline/R4-chunk-request-batch-plan-v1.md).


## 2026-09-12 — Request Batch Plan first focused attempt FAIL

Import1 session85857 Exit0/3.245s. Focused1 session96489 Exit1 in2.419s:
11,977 checks/5 failures. The first316 complete source/batch goldens showed no
mismatch. Three additional integer-cell_metres1/2/4 fixtures failed at source
creation/validity; exact existing Config behavior needs bounded diagnosis.
Two malformed-element injections into typed Array[String] were rejected by
Godot before changing the snapshot, leaving the tested batch valid; these test
injections caused engine errors and two assertions. No Batch source defect is
established. Initial oracle/goldens/test/source and full failed log retained in
external request-batch checkpoint. Coordinator contacted for exactly one bounded
diagnostic and conditional new-fixture-only correction plus one focused retry.
No retry or aggregate has run. All fourteen earlier R4 contracts/sources/goldens
remain frozen. Source/validation not yet accepted; runtime integration absent.
[Contract](../rebaseline/R4-chunk-request-batch-plan-v1.md).

## 2026-09-12 — Chunk-Streaming Target Plan v1 completed bounded checkpoint

Implemented pure typed deterministic target sets from validated config/world/
center/residents, exact12-field provenance, Chebyshev clipping/hysteresis and
strict resident plus retain-union-required capacity. Full reconstruction validates
all derived lists and hashes; caller/output/factory snapshots are isolated.
473 complete independent Integer/SHA256 goldens (449 valid/24 rejected).
Import1 session96727 Exit0/3.273s; Focused3 session32877 Exit0:
**29,478 checks/0 failures in1.213s**. Exactly one necessary Aggregate1
session70048 Exit0: **102,279 Godot/27 Python PASS**, 29.422s Python,
403.154s entire run, import and Asset Lab smoke PASS. Unchanged90s
per-suite limit. No further runtime run after this checkpoint.

Failures retained: Focused1 session98008 Exit1/29,478 checks/2,023 failures,
1.248s; coordinator-authorized Diagnostic2 session89444 same failures/Exit1,
1.237s. Proven new oracle error normalized Float1.0/2.0/4.0 contrary to existing
Config identity JSON; only337 new config_identity/plan_key pairs corrected.
One negative fixture incorrectly rejected numeric ASCII world "1"; now positive.
Initial complete goldens/test/source, both FAIL logs and exact correction audit
retained. New implementation source unchanged since Import1; no prior golden edit.

All13 previous R4 contracts/sources/UIDs/goldens frozen. Only one old-source edit:
runner+1 suite, plus4 new source/test/UIDs; no deletion or production caller.
Shell decisions/phase sections and legitimate animation/skills preserved.
R3/R4 remain Partially Implemented;37 acceptance rows unchanged; four checker
pixels/24 Compatibility receiver errors deferred. No R3 graphics, Shell runtime,
animation, assets/content, production streaming/generation or user-save access.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-streaming-plan-v1-20260912-203735/`.
Next only coordinator-selected pure Chunk-Request-Batchplan v1 in ONE waiting
successor after completed FINAL/Goal, terminal operations, external archival
AFTER FINAL and fresh sole-writer release. No batch implementation here.
[Exact contract/evidence](../rebaseline/R4-chunk-streaming-plan-v1.md).

## 2026-09-12 — Chunk-Streaming Target Plan v1 focused checkpoint

Pure typed bounded operational plan implemented; exact12-field schema and
world-key/capacity/edge decisions accepted before edits. Required/request and
resident retain/evict use clipped Chebyshev active/unload radii and hysteresis.
Both resident and final-target capacity fail closed. No lifecycle/production
attachment, generation, terrain, save, R3 graphics, animation or Shell runtime.
Import1 PASS3.273s. Focused1 FAIL29,478/2,023 in1.248s; authorized Diagnostic2
same FAIL in1.237s identified new oracle float JSON and numeric-world fixture
errors. Only new oracle/fixture corrected; production source unchanged.
Focused3 PASS29,478/0 in1.213s,473 full independent goldens. Both failed attempts
and original goldens retained. Necessary single aggregate and final audits pending.
All13 earlier R4 contracts/goldens frozen; R3/R4 remain Partially Implemented,
all37 acceptance rows unchanged. Shell runtime remains after acceptedR4/M2.
[Exact contract/evidence](../rebaseline/R4-chunk-streaming-plan-v1.md).

## 2026-09-12 — RegionDescriptor-v1 completed bounded checkpoint

Implemented pure typed64-cell RegionDescriptor with full fresh MacroRegion-v1
parent, nominal containment and valid-domain intersection. Schema and I/P encoding
were coordinator-approved before source changes; bounded Goal set. No contents,
production attachment, private parent API, new dependency or old algorithm edit.
Import1 session68475 Exit0/3.451s; Focused1 session39657 Exit0:
**15,067 checks/0 failures in6.472s**.654 complete independent Integer/SHA256
goldens;299 frozen MacroRegion oracle outputs independently reconstructed exactly.
All4 chunks/5 cell sizes, 4x4 nominal tiling across negative/full macros, X/Y
seams, extremes/clipping, parent/seed/config/world/version, reverse reconstruction,
dictionary order, domain/global-RNG and caller/result/private mutation isolation.
Hostile/unsupported input and forged parent/region coordinates fail closed.
Exactly one necessary Aggregate1 session85755 Exit0: **72,801 Godot/27
Python PASS**, 29.255s Python/401.993s entire run. Import and
Asset Lab smoke PASS. Unchanged90s per-suite limit; no retry or failed own
runtime attempt. Import1, Focused1 and Aggregate1 are terminal.
Twelve prior R4 contracts and old sources preserved; runner+1 suite and4 new
source/test/UID files only. Shell decisions/phase gates and legitimate animation
baseline retained. R3/R4 remain Partially Implemented, all37 acceptance rows
unchanged; four checker pixels/24 receiver errors deferred. No R3 graphics,
Shell runtime, animation, user-save access, assets or production world work.
External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-region-v1-20260912-202055/`.

Next only coordinator-selected bounded Chunk-Streaming Target Plan v1, pure
data required/request/retain/evict sets under active/unload Chebyshev radii.
No implementation here; successor waits for FINAL/Goal/terminal/external archival
and fresh release. Full exact next scope is in the Region contract and handoff.

[Contract and exact evidence](../rebaseline/R4-region-v1-decision.md).

## 2026-09-12 — MacroRegion-v1 bounded checkpoint

Implemented `MacroRegionDescriptor`: pure typed mapping of a validated ground
WorldAddress/ChunkCoord to the existing256-cell macro lattice, nominal and clipped
half-open integer bounds. Coordinator accepted the decision before source edits.
Keys bind full generator/config provenance under independent `macro-region`;
they are NOT persistent spatial WorldDescriptor/Save identities. No contents,
sampling, contours, production consumer or new dependency.

Import1 Exit0; Focused3 **8,871 checks/0 failures in1.193s**. Exactly one
Aggregate1 (session50500) **Exit0:57,734 Godot/27 Python PASS** (29.313s Python,
395.13s whole run), import and Asset Lab smoke included.
299 full independent integer/SHA256 oracle fixtures; all4 chunk sizes/5 cell
sizes, negatives/seams/extremes/clipping, every chosen chunk's5,440 cells,
config/seed/world/version, order/reconstruction and domain/mutation isolation.

Failures retained: Focused1 rejected invalid fixture289 then hit harness null
access; owned process safely terminated, exit-15/36.77s. Coordinator-authorized
Diagnostic2 Exit1/8,862 checks/2 failures/1.11s identified TYPE_INT cell_metres=1
rejected by existing Config. Only this new fixture changed to valid Float1.0;
normal Focused3 passed. Initial oracle/goldens and both logs retained. A later
static preservation script initially compared unsorted JSON keys; corrected
sorting confirms only fixture289 changed, without source/oracle changes.

All eleven previous R4 documents/algorithms/sources/UIDs/goldens preserved.
One runner suite registration, four new source/test/UID files, no deletion.
No R3 graphics, Shell runtime, animation or user-save access. R3/R4 remain
Partially Implemented; all37 acceptance rows unchanged; world art Planned0/500,
MooslingM4, Shell after acceptedR4/M2, multiplayerM7, hardware/exportM8.
Next only coordinator-selected64-cell RegionDescriptor-v1 in a fresh gated
read-only successor; no contour statistics or region contents. Final preservation
and links are recorded in the external checkpoint and current contract.
[Exact contract, attempts and next gate](../rebaseline/R4-macroregion-v1-decision.md).

## 2026-09-12 — bounded R4 two-start count checkpoint

Implemented isolated `r4-two-start-counts-v1`: one complete canonical
TwoStart query is reconstructed exactly once and fully compared with frozen
Incidence._exact before counting. Each supplied hoplayer has two lexical
start-bound integer single counts and one tie count. Each existing row counts
once; zero-hop1/1/0 and empty suffix0/0/0. Entire source query and existing
keys preserved, query-bound summary identity. Max16 existing cells, no new
traversal/graph/region or production. All TEN earlier contracts/sources/UIDs/
goldens byte-identical; source algorithms and all earlier assertions unchanged.

Import1 session16674 Exit0. Focused1 session19126 **21,842/21,842 PASS**, Exit0,
real46.52s/user45.90s/sys0.43s, measured before regression under unchanged90s.
Aggregate1 session57630 **Exit0:48,863 Godot /27 Python PASS** (29.302s Python,
394.61s whole run); import and Asset Lab smoke PASS. Exactly one necessary
aggregate, no retry or failed own test. Earlier TwoStart aggregate1 timeout and
coordinator-authorized aggregate2 remain preserved historical evidence.
Frozen hierarchy117/contours228/connectivity364/incidence371/components608/
composition1124/four-patch1130/adjacency1495/hop-distance6165/two-start9270 unchanged.

Independent Python Counter over frozen complete integer/Fraction/SHA256 plus
Floyd-Warshall query outputs produces620 COMPLETE summary outputs; no engine
result is used as its own oracle.13positions/both decompositions, all62 valid
unordered pairs per decomposition at0/1/2/3/15,144 tied rows and12 maxlimit queries
omitting unreachable supplied segments. Full source/output/projection hashes,
explicit bins, integer counts/sums/zero-hop/empty suffixes agree. Negative,
N/S and E/W seams, far and all signed domain boundaries, equality/coincident/
empty inputs; all16 integer limits, start swap through upstream query, deep
Dictionary order, fresh reconstruction and RNG/factory/caller/result isolation.
All24 cell orders on each of4leaves in both partitions are coupled into48
reconstructions, not an exhaustive Cartesian product. Hostile outer/nested/query/
start/limit/layer/identity/type, dangling/duplicate/forged/mixed observations,
and genuinely unreachable modified observations reject. No natural single-
segment or strict-saddle fixture claimed; previous classifiers remain frozen.

Preservation:25,965/25,966 prior source entries unchanged; tools/check.py only
adds one suite. Four new source/test/UID files, zero deletions. All25,970 source
entries unchanged across aggregate. All TEN old R4 contract documents and
algorithms/UIDs/goldens preserved,46 final R4 source/UID/runner hashes.
Shell decisions and existing phase sections unchanged; animation/skills,
quality_v5/body-rift/HQ-v3/input/physics/camera and protected saves preserved.
Source/caller review: only focused test calls Counts; one TwoStart.query plus
full exact comparison before bounded counting; no production edge. No old
source deletion or new dependency. WorldAddress/Surface/TileDescriptor/
SurfaceConnector semantics remain unchanged; contour counts grant no travel.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-start-counts-20260912-194101/`:
228 verified before copies; source-before/pre-aggregate-source/source-after-tests/
source-current, predecessor/final hashes, acceptance rows, counts-oracle.py/json,
goldens.gd.txt, import1/focused1/aggregate1 logs/results, caller-audit/source-review,
runner/documentation diffs, changed-docs, final verifier/report and successor prompt.
Recovery is individual-file only, never whole-checkout restore or user-save access.

Context: actual bootstrap/AI/rebaseline/matrix/status/issues/latest FINAL/Shell,
world-generation/building/testing and all frozen source contracts/callers read.
Initial combined outputs exceeded budgets; relevant contracts subsequently read
in portions; large goldens inspected as structured data. Data/ absent. No
subagents: narrow module, independent full numerical oracle and separate reasoning
review. Unrelated art/animation authoring/MCP domains not loaded.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred without probe/repeat/repair.
World art Planned0/500, MooslingM4. ALL Shell runtime including Settings Planned
after accepted R4/M2; multiplayerM7, hardware/exportM8. No assets/entities/
resources/inventory/animation, production generation/worker/streaming/load/save/
rebase, unsampled bilinear fields/slopes/water, collision/navigation, organic
visuals, human, live peer, hardware/export or full GEN/TERRAIN/R4 acceptance.

All own import/focused/aggregate operations terminal; no background job,
subagent or monitor. Final static verification and Goal closure precede exactly
one read-only waiting successor and external archival AFTER completed FINAL.
Coordinator explicitly ends contour-statistics microslices after Counts;
next is the bounded semantic MacroRegion-v1 contract, never an invented size
or identity and never a new graph/region-expansion/production package.
[Contract and next package](../rebaseline/R4-contour-two-start-counts-v1.md).

## 2026-09-12 — bounded R4 two-start checkpoint

Implemented isolated `r4-two-start-v1`: exactly two distinct regular starts,
one fully reconstructed/validated adjacency envelope, max16 supplied cells and
strict integer limit0..15. One Adjacency.index call plus frozen full _exact
comparison precedes traversal. Both minimum distances and ALL equal nearest
starts are retained, lexical; full source/context and both decompositions
preserved. No selected path, orientation, geometry, closure or production.

Focused1 and final Focused3 **9,270/9,270 PASS**, Exit0. Independent Python integer/Fraction/SHA256
source goldens plus all-pairs Floyd-Warshall generate620 COMPLETE outputs at
13 positions/both decompositions, all62 valid unordered pairs per decomposition
at0/1/2/3/15. Explicit layers/full-output/source/projection hashes agree.
144 tied rows and12 max-limit queries omitting unreachable supplied segments.
N/S and E/W seams, negative multiple groups, equality/coincident/empty, far
addresses and all four signed domain crossings; every leaf permutation in both
partitions, pair/source rebuilding, deep Dictionary order, four chunk sizes/
domain corners, all integer limits0..15, RNG/query and factory/caller/result/
start-array isolation. Hostile forged/dangling/duplicate/mixed inputs fail
closed even at0 or in unreachable observations. Start swap preserves independent full output. Final exact-byte Focused3 took
71.33s (user70.62/sys0.51), below unchanged90s. Focused2 took71.40s.
No natural single-segment or strict saddle fixture claimed; a conditional single-segment assertion is not exercised by the far fixture. Frozen exhaustive classifiers remain unchanged.

Coordinator-authorized aggregate2 **Exit0: 27,021 Godot /27 Python PASS**
(29.403s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608, composition1124,
four-patch1130, adjacency1495 and hop-distance6165 unchanged. Import1 session20396,
focused1 session34398, focused2 session23755, focused3 1500, failed aggregate1 session83105
and aggregate2 80188 terminal. No background job,
subagent or monitor. Aggregate1 Exit1 timed out on the new suite at the unchanged90s runner limit;
no PASS for that attempt. The runner does not persist timeout partial stdout;
the timeout diagnostic and full passing focused1 log remain. Final focused2
removes redundant second queries: swapped inputs directly match independent
complete goldens. All620 goldens/coverage and runner90s preserved; all assertions retained, including the unexecuted single-segment scaffold. No algorithm repair or golden/threshold change.
Coordinator explicitly authorized exactly one justified aggregate retry. Bootstrap combined reads exceeded output budgets; relevant contracts
were reread in portions, large golden literal excluded from later source reads.
Data/ absent. Attempts retained; no failed output or prior log overwritten.

Preservation:25,961/25,962 prior source entries unchanged; only tools/check.py
adds one suite. Four new source/test/UID files, zero deletions. All25,966 source
entries unchanged across final aggregate. All NINE earlier R4 contract documents,
sources/UIDs/goldens byte-identical; authorized animation/skills and Shell baseline
preserved. Only focused tests call TwoStart. Actual WorldAddress/Surface/
TileDescriptor/SurfaceConnector callers remain existing data/diagnostic paths;
no second world model or travel/readiness claim. No old source deletion.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-start-20260912-191356/`:
223 verified before copies, source-before/pre-aggregate/source-after-tests/
source-current and predecessor/final hashes, acceptance rows, complete oracle
JSON/script, goldens.gd.txt, import/all three focused/both aggregate logs, attempts, source-review/
caller-audit, runner/documentation diffs, changed-docs and final verifier/report.
Recovery is individual-file only; no whole-checkout restore or protected saves.
No subagents: bounded single-module work with independent full numerical oracle
and separate reasoning review. Unrelated domains, animation skills and MCPs
were not loaded; actual bootstrap/Shell/world-building/generation/testing and
source contracts/callers supplied the relevant context.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred without probe/repeat/repair.
World art Planned0/500, Moosling M4. ALL Shell runtime including Settings stays
Planned after accepted R4/M2; multiplayer M7, hardware/export M8.
No assets/entities/resources/inventory/animation, production worker/streaming/
load/save/rebase, unsampled bilinear fields/slopes/water, collision/navigation,
organic visuals, human, live peer, target-hardware or full GEN/TERRAIN/R4 acceptance.
[Contract and next package](../rebaseline/R4-contour-two-start-v1.md).

## 2026-09-12 — bounded R4 hop-distance checkpoint

Implemented isolated `r4-hop-distance-v1`: one fully validated adjacency
source, max16 supplied cells, an existing regular start and strict integer
limit0..15. Exactly one Adjacency.index reconstruction plus complete frozen
_exact comparison precedes breadth-first traversal. Full source and all context
remain unchanged. Minimum-distance layers are lexical with exact zero-hop and
empty suffix behavior; identity binds index/start/limit. No selected path,
orientation, geometry, closure, global coverage or production attachment.

Focused-1 **6,165/6,165 PASS**, Exit0. Independent Python integer/Fraction/SHA256
source goldens plus all-pairs Floyd-Warshall produce350 COMPLETE query outputs
at13 positions/both decompositions, all35 existing starts at limits0/1/2/3/15.
Full source/output/projection hashes and explicit layers agree. N/S and E/W
seams, negative multiple groups, equally distant neighbors, unreachable supplied
groups, real equality, far addresses and all four signed domain crossings;
empty/coincident and empty corners reject invented starts. Every leaf-cell
permutation in both decompositions, pair/source reconstruction, Dictionary order,
four chunk sizes/domain corners, all integer limits0..15, RNG/query and factory/
caller/result isolation; hostile forged/dangling/duplicate/mixed inputs rejected,
including forged unreachable observations at limit0. No natural strict saddle
fixture claimed; existing exhaustive classifiers/goldens remain unchanged.

Exactly one required aggregate-1 **Exit0:17,751 Godot /27 Python PASS**
(29.396s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608, composition1124,
four-patch1130, adjacency1495 all unchanged. Import1 session91554, focused1
session71354 and aggregate1 session99638 are terminal. No background job,
subagent or monitor. No Godot test failure/retry or algorithm/golden repair.
Pre-run static review corrected only the new copied suite label before tests;
a read-only helper lookup used a missing filename then found verify-final.py
via rg. Both details retained in attempts.txt; no old runner rule was weakened.

Preservation:25,957/25,958 existing entries unchanged; only tools/check.py adds
one suite. Four new source/test/UID files, zero deletions. All25,962 final source
entries stayed unchanged across aggregate. All EIGHT prior contract documents,
sources/UIDs and goldens byte-identical; authorized animation/skills and Shell
planning preserved. Only focused tests call HopDistance; one Adjacency.index
validation adds no sample/halo/production consumer. WorldAddress, Surface,
TileDescriptor and SurfaceConnector callers remain existing semantic/data or
diagnostic paths; no second world model, travel or readiness claim.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-hop-distance-20260912-185558/`:
216 verified before copies; source-before/pre-aggregate/source-after-tests
manifests; complete independent oracle JSON/script, import/focused/aggregate logs,
attempts, source-review/caller-audit, runner/documentation diffs and final verifier.
Recovery is individual-file only; no whole-checkout restore or protected saves.
No subagents: bounded module with independent full numerical oracle and separate
reasoning review; unrelated domains, animation authoring and MCPs not loaded.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures deferred with no graphics/threshold run.
World art Planned0/500; Moosling M4. All Shell runtime including Settings remains
Planned after accepted R4/M2; M7 multiplayer, M8 hardware/export. No assets,
entities/resources/inventory, animation, production worker/load/save/rebase,
unsampled bilinear interior/slopes/water, collision/navigation, organic visual,
human, runtime soak, real peer, target-hardware or export acceptance.
[Contract and next package](../rebaseline/R4-contour-hop-distance-v1.md).

## 2026-09-12 — bounded R4 adjacency checkpoint

Implemented isolated `r4-adjacency-v1` over exactly ONE fully validated
four-patch-v1 envelope, max 16 supplied cells. Full source retained; exact original
segment/endpoint/owner and leaf/square membership references, direct symmetric
shared-endpoint adjacency, observed degrees. Canonical index agrees across both
pair decompositions; full sources remain distinct. All seven prior contracts,
sources and independent goldens frozen. No global closure/termination or geometry.

Focused-1 **1,495/1,495 PASS**, Exit0. Independent Python integer/Fraction/SHA256
oracle produces 26 COMPLETE outputs for 13 positions / both decompositions.
Pairwise segment endpoint intersections independently check engine point-index
lookup. Five-segment/four-link case rejects transitive clique; multiple groups at
negative region seam, both seam axes, actual equality context, coincident/empty,
far coordinates and all four signed domain crossings. Every leaf-cell permutation
in both decompositions, source/pair reconstruction order, deep Dictionary order,
four chunk sizes/domain corners, RNG/query and caller/factory/result isolation;
forged/dangling/duplicate/mixed/hostile nested observations rejected.
No natural strict saddle fixture claimed; frozen exhaustive classifiers retained.

Exactly one required aggregate-1 **Exit0: 11,586 Godot / 27 Python PASS**;
import/Asset Lab smoke PASS. Prior hierarchy117, contours228, connectivity364,
incidence371, components608, composition1124, four-patch1130 unchanged; adjacency1495.
No graphical/checker/backend, production worker/load/save/rebase, runtime soak,
visual/human, multiplayer, target-hardware or export acceptance.

Retained helper failures: oracle attempt1 Exit1 used a prefix split that matched
a nested source string, causing SyntaxError before evaluation. New external
adapter corrected to newline-anchored split; initial helper retained. Runner
registration helper attempt1 Exit1 StopIteration used an incomplete line match;
no runner mutation occurred until corrected. No Godot test failure or retry,
source-algorithm repair, old golden or threshold change. Import-1 Exit0.

Preservation: 25,953/25,954 existing entries unchanged; only tools/check.py gains
one suite. Four new source/test/UID files; zero deleted. All seven prior contract
documents/source/goldens and authorized animation/skills/Shell baseline preserved.
Only focused tests consume Adjacency; exactly one FourPatch.compose validates
at most16 supplied cells. No new samples/halo, alternate world model, production
consumer or SurfaceConnector travel. Independent review in source-review.txt;
caller-audit.txt retains source references. No subagents: narrow module and
independent full numerical oracle with separate focused reasoning review.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-adjacency-20260912-184003/`;
211 verified before copies, manifests, oracle/complete JSON, import/focused/
aggregate logs, retained helper attempts, caller/review and final hashes.
Per-file recovery only; no whole-checkout restore or protected user-save access.
R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All37 acceptance rows
unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures stay deferred, world art Planned0/500,
Moosling M4. All Shell runtime including Settings stays Planned after accepted
R4/M2; M7 multiplayer, M8 hardware/export. No entities/resources/inventory/assets,
animation or production attachment; data proves no unsampled bilinear interiors,
slopes/water, collision/navigation, organic visuals or full R4 acceptance.
[Contract and next package](../rebaseline/R4-contour-adjacency-v1.md).

## 2026-09-12 — bounded R4 four-patch composition checkpoint

Implemented isolated `r4-four-patch-v1`: exactly two validated composition-v1
pairs containing four full 2x2 leaves in one 4x4 square, max 16 supplied cells.
Both complete pairs and nested sources remain unchanged. Separate point context
and leaf-member equivalence are independent of the two legal pair decompositions;
keys bind exact square coverage, never global curves. Six prior contracts,
implementations and goldens remain frozen.

Focused-2 **1,130/1,130 PASS**, Exit0. Independent Python integer/Fraction/SHA256
and pairwise member union-find produced 26 complete envelopes for 13 positions,
both decompositions. Actual inter-pair N/S and E/W joins, two distinct groups
at a negative region seam, real unresolved equality, coincident/empty records,
far coordinates and actual crossings at all four signed domain boundaries.
All leaf-cell permutations in both partitions, pair/source order, Dictionary
insertion, fresh reconstruction, four chunk sizes, corner extremes, random/query
and caller/factory/result isolation, hostile nested envelopes and invalid tilings.
No natural strict saddle fixture claimed; frozen exhaustive upstream tests remain.

Retained attempt: focused-1 had a GDScript parse error from an inferred Variant
in the new test (local p); explicit Dictionary annotation fixed the test only.
The engine returned Exit0 despite parse failure: log inspection rejected that run.
No assertions executed there, no PASS. Import-1 Exit0; focused-2 completed normally.
No algorithm/terrain/threshold/prior-golden change or unrecorded test retry.

Required aggregate-1 **Exit0, 10,091 Godot /27 Python PASS**, import/Asset Lab
smoke PASS. Frozen hierarchy117, contours228, connectivity364, incidence371,
components608, composition1124; new four-patch1130. No graphical/checker/backend
run, production worker/load/save/rebase, visual/human, multiplayer, hardware/export
or fresh runtime-soak acceptance. Aggregate details/logs retained externally.

Preservation:25,949/25,950 existing entries unchanged; only tools/check.py gains
one suite. Four new source/test/UID files, zero deleted. All six prior contracts
and source/goldens byte-identical, authorized animation/skills and Shell planning
preserved. No production consumer: focused test -> FourPatch -> Composition
exactly twice; context reads only supplied 16 levels/address validity. No enlarged
Incidence.assemble, new samples/halo, SurfaceConnector travel or second world model.
No dead-code deletion or protected user-save access. No subagents: bounded module,
independent full numerical oracle and separate focused reasoning review.

External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-four-patch-20260912-182432/`;
206 verified before copies, source manifests, full oracle outputs, import/focused/
aggregate logs, caller/source review and final hashes. Per-file recovery only.
R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels / 24 receiver errors stay deferred; world art Planned 0/500,
Moosling M4. Shell runtime including Settings remains Planned after accepted R4/M2;
M7 multiplayer, M8 hardware/export. No entities/resources/inventory/assets,
animation or production attachment; no unsampled-field/geometry/closure proof.
[Contract and next package](../rebaseline/R4-contour-four-patch-v1.md).


Final-verifier attempt1 was safely interrupted: an external audit helper
reloaded a manifest per path. The retained helper was corrected to load once;
no project source/test/golden changed. Parent Exit0 is not verifier PASS.

## 2026-09-12 — bounded R4 two-patch composition checkpoint

Implemented isolated `r4-composition-v1`: exactly two side-adjacent full 2x2
component patches, at most eight supplied cells. Strict full-envelope validation,
original sources/ownership unchanged, separate interface context and pair-scoped
member equivalence. No new samples/halo, global closure/termination or geometry.
All five predecessor contracts, implementations and independent goldens frozen.

Focused-1 **1,124/1,124 PASS**, Exit0. Fourteen complete independent Python
integer/Fraction/SHA256 goldens use member union-find, independently of engine
stack traversal. Actual N/S and E/W joins; two distinct joined groups at negative
region seam; real unresolved interface equality; coincident/empty observations;
far coordinates and actual crossings at all four signed domain edges. All source
cell permutations, reversed pair order/dictionary insertion, four chunk sizes,
reconstruction, random/query/factory/caller/result isolation and hostile inputs.
No natural strict saddle composition fixture claimed; upstream exhaustive
classification tests remain unchanged. No saddle/equality resolution.

Exactly one required aggregate-1 **Exit0, 8,961 Godot /27 Python PASS**
(29.263 s Python); import and Asset Lab smoke PASS. Frozen hierarchy117,
contours228, connectivity364, incidence371, components608; composition1124.
No graphical/checker/backend/threshold run, production worker/streaming/rebase/
loading/save, multiplayer, hardware/export, visual or human acceptance.

Retained oracle attempts: initial candidate labels did not prove emptiness or
boundary crossing. Bounded searches found an actual empty pair and south crossing;
the first explicit all-boundaries assertion failed for the north candidate.
Retained search1 script, then searched at most 256 north positions to find an
actual crossing. No terrain/source/threshold/prior golden changes. Import-1,
focused-1 and aggregate-1 all completed successfully without a Godot test retry.

Preservation: 25,945/25,946 existing entries unchanged; sole existing source edit
is one tools/check.py suite registration. Four new source/test/UID files, zero
deletions. The baseline additionally covers 24 existing animation-pipeline docs.
All five prior contract documents and source/goldens byte-identical; authorized
animation/skills and completed Application-Shell planning preserved. No protected
user-save access. Only the focused test consumes Composition; bounded Components
validation and supplied-context helper reuse add no production caller.

External checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-two-patch-20260912-180921/`;
205 verified before copies, source manifests, oracle/search attempts and complete
JSON outputs, import/focused/aggregate logs, caller review/diffs and final hashes.
Individual-file recovery only, never whole-checkout restore. No subagents: one
bounded module with an independent numerical/reference algorithm sufficed.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels and 24 receiver failures remain deferred. World art Planned
0/500, Moosling M4, CQ-02–08/CQ-06 and Shell risks unchanged. All Shell runtime
including Settings remains Planned after accepted R4/M2; M7 multiplayer, M8 export.
[Contract and exact next package](../rebaseline/R4-contour-composition-v1.md).

## 2026-09-12 — bounded R4 component membership checkpoint

Implemented isolated `r4-components-v1`: membership over one fully validated
incidence-v1 patch, maximum four cells. Full source/owners/unresolved observations
remain unchanged. Context point references and IDs are patch-scoped; no global
closure/termination, geometry or production attachment.

Focused-2 **608/608 PASS**. Fourteen independent complete Python integer/Fraction/
SHA256 goldens, including two nonempty disconnected components at (-1022,-257),
N/S and E/W seams, real unresolved neighbor, empty/coincident/equal-corner cases,
far coordinates and all four signed outer-domain crossings. Four partition sizes,
all cell permutations, fresh reconstruction, dictionary insertion order,
random-domain/query order, factory/input/result isolation and hostile inputs pass.
No natural strict saddle fixture is claimed; unchanged upstream exhaustive
classification tests remain its bounded evidence.

Required aggregate-1 **exit 0; 7,837 Godot / 27 Python PASS** (29.311 s Python),
import/Asset Lab smoke PASS. Frozen hierarchy 117, contours 228, connectivity 364,
incidence 371; components 608, all zero failures. No graphical/checker/backend
run, production worker/load/save/rebase, visual/human, hardware/export or real
multiplayer acceptance.

Retained attempts: first Python oracle used list coordinates where the frozen
oracle requires hashable tuples; fixed only the new adapter. First bounded
multiple-component search found none; targeted region-seam search found the
actual fixture, without source/threshold changes. Focused-1 failed compilation
(component_key needed explicit String type); safely stopped, Exit130. Added
that type annotation only; focused-2 and aggregate-1 then passed. No golden or
existing runner weakened. Initial import exited 0; the focused compile failure
is not concealed by that import result.

Preservation: 25,917/25,918 existing source/art/tool/skill entries unchanged;
only tools/check.py gains one suite. Four new source/UID files; no deletion.
All four predecessor contract documents and source/goldens unchanged. Authorized
animation and Application-Shell documentation preserved. Caller audit: only
focused tests consume Components; it alone adds a bounded Incidence.assemble
consumer. No production/SurfaceConnector/WorldChunkState attachment.
Checkpoint/evidence: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-components-20260912-175113/`;
134 verified initial copies, source manifests, independent oracle, attempts,
caller audit and final hashes. Individual-file recovery only; no user saves.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged. Full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures stay deferred. World art Planned 0/500,
Moosling M4, CQ-02–08/CQ-06 and Shell risks unchanged; Shell runtime post-R4/M2.
No subagents; one bounded source module fit a single implementation/review pass.
[Contract, evidence and next package](../rebaseline/R4-contour-components-v1.md).

## 2026-09-12 — Application-shell documentation gate

Status: specification integration `Implemented`; all new runtime `Planned`.
Evidence class: static Markdown/source-call-chain inspection only.
First static check: **PASS**, 27 edited documents, 214 local links including
33 heading links, zero missing targets/anchors or invalid Status-column values.
Final full-file check: **PASS**, 30 edited Markdown documents, 304 local links
including 35 heading links, zero missing targets/anchors or invalid Status-column
values. UI-008/UI-009/DOC-APP-001 each have exactly one detailed issue record.
The v2 matrix retains exactly 37 distinct acceptance IDs. Scoped diff/phase
review found no source, asset, skill or runtime configuration edit.

Scoped consistency review: Settings core/runtime remains post-R4/M2;
multiplayer M7, hardware/export M8. Existing root/menu design and save boundary
remain binding. Source-backed UI-008/UI-009 and DOC-APP-001 distinguish observed
gaps, documentation correction and unknown runtime qualification. M0 specification
completion does not close M0/M2. No R5/M9, independent roadmap or new v2 ID.

Runtime tests, Godot/import, device/audio/display/controller/Retina tests,
performance, soak, export and all new load/config failure cases: **NOT_RUN**.
Reason: this grant is documentation-only. No fresh runtime/visual/human/peer
acceptance is claimed; historical aggregate totals are not rerun here.
R3 checker/receiver failures, CQ-03/06/07 and engine compatibility remain open.
Source path/runtime reads support findings, not executed reproductions.

### Complete changed-file report

Only the following existing Markdown files are within this slice; no source,
asset, skill, save or project configuration edits:
- [Documentation/domains/ui-and-input/decisions.md](../domains/ui-and-input/decisions.md)
- [Documentation/domains/ui-and-input/README.md](../domains/ui-and-input/README.md)
- [Documentation/domains/ui-and-input/current-state.md](../domains/ui-and-input/current-state.md)
- [Documentation/domains/ui-and-input/milestones.md](../domains/ui-and-input/milestones.md)
- [Documentation/domains/ui-and-input/known-issues.md](../domains/ui-and-input/known-issues.md)
- [Documentation/domains/ui-and-input/world-selection-contract.md](../domains/ui-and-input/world-selection-contract.md)
- [Documentation/domains/persistence/README.md](../domains/persistence/README.md)
- [Documentation/domains/persistence/current-state.md](../domains/persistence/current-state.md)
- [Documentation/domains/persistence/milestones.md](../domains/persistence/milestones.md)
- [Documentation/domains/world-generation/milestones.md](../domains/world-generation/milestones.md)
- [Documentation/domains/art-and-presentation/milestones.md](../domains/art-and-presentation/milestones.md)
- [Documentation/domains/testing-and-performance/milestones.md](../domains/testing-and-performance/milestones.md)
- [Documentation/rebaseline-clean-world-plan.md](../rebaseline-clean-world-plan.md)
- [Documentation/milestones.md](../milestones.md)
- [Documentation/architecture.md](../architecture.md)
- [Farming_Game_Master_Prompt.md](../../Farming_Game_Master_Prompt.md)
- [Duskroots_Technical_Design_Paper.md](../../Duskroots_Technical_Design_Paper.md)
- [Documentation/ai-development-contract.md](../ai-development-contract.md)
- [Tests/README.md](../../Tests/README.md)
- [Documentation/issues/open-issues.md](../issues/open-issues.md)
- [Project_Knowledge/project-state/03-open-work.md](../../Project_Knowledge/project-state/03-open-work.md)
- [Project_Knowledge/project-state/05-integration-map.md](../../Project_Knowledge/project-state/05-integration-map.md)
- [Project_Knowledge/project-state/06-validation-status.md](../../Project_Knowledge/project-state/06-validation-status.md)
- [Project_Knowledge/project-state/07-milestone-status.md](../../Project_Knowledge/project-state/07-milestone-status.md)
- [Project_Knowledge/project-state/08-issue-overview.md](../../Project_Knowledge/project-state/08-issue-overview.md)
- [Documentation/progress/development-log.md](../progress/development-log.md)
- [Documentation/progress/milestone-log.md](../progress/milestone-log.md)
- [Documentation/progress/validation-log.md](../progress/validation-log.md)
- [Documentation/progress/session-handoffs.md](../progress/session-handoffs.md)
- [Documentation/progress/CHANGELOG.md](../progress/CHANGELOG.md)

No new files, runtime processes or subagents. The three documentation checks
(Markdown links/headings, status/phase terminology, scoped diff review) require
no Godot and write no check artifacts. The source requirement's hash is recorded
in UI/input decisions; the full attachment is not copied into the repository.

## 2026-09-12 — bounded R4 incidence assembly checkpoint

Finalization clarification: aggregate-4 and the immediate 25,917-entry unchanged
hash check are time-bound technical evidence. A later independent animation
user turn changed three animation SKILL.md files and added moosling_refine.py;
this writer paused finalization without another test or edit until coordinator
release after completed FINAL at 1789226930. Final current baseline: **25,918
entries**, separately preserved in resumed-3-source-before.json. All **18 tested
R4 source/UID/runner hashes remain identical** to aggregate-4. The exact four
foreign path deltas are in final-foreign-delta.json; no R4-relevant source change,
so no further aggregate was run. Foreign art/skill work is not R4 output or
approval. Final current preservation is separate from the earlier timed run.

Implemented separate `r4-incidence-v1` for existing connectivity envelopes in
singleton, adjacent-pair or full 2x2 patches only. Strict bounded validation,
shared corner/edge/endpoint observations, distinct cell-owned segments and
explicit patch/domain/unresolved-neighbor context. No closure/termination,
saddle/equality resolution, competing world model or production attachment.
All three frozen source contracts and independent goldens remain unchanged.

Final focused evidence: **371/371 PASS** and nine independent complete Python
integer/Fraction/SHA256 envelope goldens. Nonempty N/S and E/W seams (1/3, 7/10),
real unresolved equality neighbor, exact equal corner/coincident observations,
far and four signed outer-domain crossings, all four partition sizes, all
permutations/fresh reverse reconstruction, random/mutation isolation and strict
invalid/duplicate/foreign/inconsistent records are covered. Saddle classification
retains the unchanged upstream suite; no naturally occurring strict saddle
assembly fixture is claimed. No global curve, bilinear-interior or geometry proof.

Final `python3 tools/check.py` **exit 0, 7,229 Godot / 27 Python PASS**
(28.725 s Python), import/Asset Lab smoke PASS. Frozen hierarchy 117/117,
contours 228/228 and connectivity 364/364 PASS; new incidence 371/371 PASS.
No R3 graphical/checker/backend/threshold run. No multiplayer/hardware/export,
visual/human, production loading/streaming/rebase/persistence acceptance.

Attempts retained: focused-1 371 checks/1 FAIL (typed Array rejected the intended
negative mutation; test corrected to a wrong integer), focused-2 371/371 PASS;
aggregate.log and aggregate-3.log controlled Exit143 due detected concurrent
user-authorized Slime work; aggregate-2 Exit1 because the new suite's completion
print did not match the runner format, despite 371 PASS. Only that print line was
corrected; no runner weakening. aggregate-4 is the completed final evidence.

Writer stopped all mutations twice, left all foreign operations/files untouched,
and resumed only on explicit coordinator release after each real Slime FINAL.
The final post-Slime/Moosling/skill baseline has **25,917 unchanged entries**.
Separate foreign changes are not R4 work or art approval. The only R4 source
changes are a new module/test and UIDs plus one tools/check.py registration.
No other existing R4/world/player/input/HUD/physics source changed; no user saves
accessed. All three previous canonical contract documents are byte-identical.

External checkpoint/evidence:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-incidence-20260912-164259/`.
Initial 118 verified copies and 24,237 hashes; resumed baselines/copies, all
attempts, independent oracle, caller audit and final preservation/hashes retained.
R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Four checker pixels/24 receiver failures stay deferred. World art Planned 0/500,
Moosling M4 and CQ-02–08/CQ-06 provenance risks remain unchanged.
No subagents: bounded module and existing contracts fit one review pass.
[Contract, boundaries and exact next package](../rebaseline/R4-contour-incidence-v1.md).

## 2026-09-12 — bounded R4 regular-cell connectivity checkpoint

Implemented `r4-connectivity-v1`: strict regular-cell edge intersections form
undirected, cell-owned segments using existing source point/address keys.
All equality cases and alternating saddles explicitly emit no segments and
remain unresolved. Both prior v1 sources/independent goldens stay unchanged.
No SurfaceConnector, WorldChunkState, renderer, physics or production attachment.

Focused first 357/357 PASS; final 364/364 PASS after explicit vertical seam and
real endpoint/coincident rejection cases. No failed attempt. Independent Python
identity/full-envelope oracle, all 16 binary masks, all 65 equality-containing
ternary patterns, 17-level bound, positive/negative/far/extreme seams/corners at
four chunk sizes, reverse/fresh reconstruction, random/mutation isolation and
invalid inputs pass. Two pure-data threads equal serial output; this is not a
production worker, streaming, load/save or rebase test.

Required `python3 tools/check.py`: exit 0, **6,858 Godot / 27 Python PASS**
(29.161 s Python), import and Asset Lab smoke PASS. Frozen hierarchy 117/117 and
contour source 228/228 PASS. No graphics/checker/backend/threshold experiment.
24,217/24,218 prior source/art/tool hashes unchanged; only tools/check.py gains
one suite. Four new source/UID files. No source deletion, asset/player/HUD/input/
physics change or user-save access. Ten predecessor hashes verified before edits;
14 final hashes and source/caller audit retained externally with 115 before
copies and both focused attempts in
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-connectivity-20260912-162631/`.

R0–R2 Implemented; R3/R4 and M0/M1 Partially Implemented. All 37 acceptance rows
unchanged; full GEN-01/03, TERRAIN-02 and ART-03 NOT_RUN; HEIGHT-01/LIGHT-01 FAIL.
Saddle/equality resolution, cross-cell curve assembly, geometry/collision,
production lifecycle/persistence, organic/visual/human, multiplayer/hardware/
export gates remain open. Four checker pixels and 24 receiver errors stay
user-deferred; world art Planned 0/500, Moosling M4 and CQ-02–08/CQ-06 unchanged.
No subagents: one bounded pure-data module did not justify delegation.
[Versioned contract, ownership, entry/exit and evidence](../rebaseline/R4-contour-connectivity-v1.md).

## 2026-09-12 — bounded R4 terrain edge / contour checkpoint

Implemented `r4-contours-v1`: existing integer samples -> canonical shared
edge/corner ownership -> 250-mm contour masks and reduced rational sample
intersections -> existing addressed TileDescriptor data in an isolated envelope.
No WorldChunkState attachment, surface/connector changes or production caller.
Frozen r4-hierarchy-v1 source, identity/chunk and height goldens are unchanged.

Focused first 223/223 PASS; final 228/228 PASS after independent full-envelope
hash, real seam-crossing, endpoint and coincident-interval checks were added.
Required python3 tools/check.py exit 0: **6,494 Godot / 27 Python PASS**
(28.779 s Python), import and Asset Lab smoke PASS. No failed attempts.
All contour masks, negative levels, exact equality, unresolved saddles,
8/16/32/64-cell positive/negative/far/outermost borders, four-cell corner
ownership, fresh-instance/reverse order, random/mutation isolation, invalid
inputs and two data-test threads versus serial are covered. This is not a
production worker/load/save/rebase test. No graphics/checker run occurred.

Preservation: 24,213 of 24,214 existing source/art/tool files unchanged;
only tools/check.py gains one suite. New module/test + their two engine UIDs.
No source deletion, user-save access, asset mutation, input/physics/HUD change
or subagent. External before copies, old logs, Python oracle, attempts and
preservation are in `/Users/christiandreger/Desktop/Duskroot_Backups/r4-contours-20260912-161119/`.

R0–R2 Implemented; R3/R4 Partially Implemented. All 37 acceptance rows unchanged;
full GEN-01/03/TERRAIN-02 and ART-03 NOT_RUN, HEIGHT-01/LIGHT-01 FAIL.
Saddle/equality connectivity, connected contours, collision/organic visuals,
production lifecycle/persistence, hardware, multiplayer/export/human gates
remain open. Four checker flips and 24 receiver failures stay user-deferred.
World art Planned 0/500, Moosling M4, CQ-02–08/CQ-06 provenance risks unchanged.
[Versioned contract, entry/exit and evidence](../rebaseline/R4-terrain-contours-v1.md).

## 2026-09-12 — first R4 hierarchical data checkpoint

Implemented isolated macro/region integer height generation into existing
WorldChunkState/Surface/TileDescriptor; no production caller. R4 becomes
Partially Implemented, R3 remains partial. Focused 117/117 PASS; required
python3 tools/check.py exit 0, **6,266 Godot / 27 Python PASS** (28.673 s Python),
import and Asset Lab smoke PASS. Initial canonical-oracle sorting failure
retained and corrected independently; no terrain threshold or code workaround.

Two test threads match serial output; frozen identity/chunk and six Python
height goldens, negative/distant coordinates, 8/16/32/64-cell borders/order,
invalid inputs and mutation/random isolation pass. This is data evidence only;
full GEN-01/03, TERRAIN-02, streaming/save/rebase/renderer remain NOT_RUN.
No checker graphics, world content, assets or user saves were touched.
24,208 of 24,210 pre-existing source/art/tool entries unchanged; intentional
existing edits only world_chunk_state.gd and tools/check.py; four new source/UID
files. No deletions, production generator consumer or subagent. All 37
acceptance IDs/outcomes unchanged. World art 0/500 and Moosling M4 unchanged.
[Contract, attempts and preservation](../rebaseline/R4-hierarchical-data-v1.md).

## 2026-09-12 — checker evidence retained; user defers visual risks for R4 data work

Opt-in test-only cause instrumentation retained the original 18-offset failure.
Final Forward+ graphics-pgm4dtfp and Compatibility graphics-eg8t2cjt: 532 checks /
original 3 failures each; 155 hashes each, all new calibration/pose/restoration
checks pass. Independent full-image/float-bit replay locates exactly four checker
boundary flips. GPU precision-stage attribution remains Unknown; no repair.
Initial parse and Compatibility byte-transport failures retained. Final aggregate
exit 0: 6,149 Godot / 27 Python PASS, import/Asset Lab smoke. No production changes.

Explicit user priority change ends further pixel/backend/threshold experiments.
R3 remains Partially Implemented; four checker pixels and 24 separate receiver
errors remain unaccepted release risks. Independent content-free R4 pure-data
hierarchical generation is now authorized; R4 remains Planned until implemented.
The writer rotates before that domain change. No world art (0/500), entities,
inventory, renderer activation, R3 acceptance or full ART-03 PASS.
[Evidence](../rebaseline/R3-checker-cause-isolation.md) and
[binding exception / R4 entry-exit](../rebaseline/R3-render-deferral-R4-data-entry.md).


## 2026-09-12 — combined moving-raster/subtle-curve diagnostic

One shared test fixture reuses existing assets and curve/projection modules.
Focused Forward+ and Compatibility: 136 checks / 3 raster failures each; full
Forward+ spike: 558 / same 3, no additional errors. 25/25/131 capture/report
hashes verified. Marker error <=0.186384px, fixed negative controls, unchanged
near-field collision and exact restoration pass. Four checker pixels exceed
the unchanged equality threshold; root cause Unknown. Initial alias parse
failure is retained. Final aggregate exit 0: 6,149 Godot / 27 Python PASS, import/Asset Lab smoke.
R0–R2 Implemented, R3 Partially Implemented, R4/art Planned; no production
mutation, full ART-03 closure or asset count increase.
[Source contract, attempts and next slice](../rebaseline/R3-combined-curve-raster.md).

## 2026-09-12 — Compatibility qualification and rotation boundary

Full subtle-profile spike: 422 checks / 24 FAIL, exit 1, exactly the historical
receiver failure labels; no additional errors. 107 capture hashes verified.
Both backend runs retain 724 traversal samples/zero floor misses. All 4,118
source/art/tool hashes unchanged. R3 remains partial; no R4, art production or
full ART-03 closure. Three verification slices completed; rotate before new work.
[Evidence and next bounded package](../rebaseline/R3-successor-qualification-2026-09-12.md).

## 2026-09-12 — Forward+ subtle-profile full spike

422 checks, zero failures, exit 0; 107 capture hashes verified. Native curve
capture inspected, no production art/human acceptance. R3 remains partial;
Compatibility and full ART-03 remain open.
[Exact evidence](../rebaseline/R3-successor-qualification-2026-09-12.md).

## 2026-09-12 — final current-source combined regression PASS

Executed python3 tools/check.py once: 27 Python tests in 30.068 s, 6,149 Godot checks, import and Asset Lab smoke PASS, exit 0. Final CQ-01 guard included. No new graphical/human/hardware/multiplayer/export evidence.
[Evidence](../rebaseline/R3-successor-qualification-2026-09-12.md).

## 2026-09-12 — CQ-01 tests, final-combined gap and writer handoff

Integrated asset checker PASS: 26 Python, 62 Godot and Asset Lab smoke.
Aggregate completed PASS: 26 Python, 6,149 Godot, import/Asset Lab smoke. Its
Python process loaded before the last source-change guard/test addition.
Final focused promotion suite: **18 PASS / 9.333s**, including that addition.
Final combined 27 Python rerun NOT_RUN; successor's exact first safe step.
Actual process exit and twelve before/after write faults recover in isolated
synthetic repositories. 3,962 protected hashes including registry/style remain
unchanged; no production journal/lock or live promotion. No new GPU, soak,
hardware, multiplayer, export, Windows or power-loss test.
[Exact hashes, commands, paths and rotation boundary](../rebaseline/session-handoff-2026-09-12.md).

## 2026-09-12 — subtle curve and documentation consolidation

Aggregate: **6,149 Godot / 9 Python PASS**, import/Asset Lab smoke; curve math
124, projection 209, headless spike 96. Focused curve graphics PASS 76 each on
Mobile, Forward+ and Compatibility; ten verified evidence files per attempt.
Full Mobile spike **422 PASS**, 107 verified files. No full Forward+ or
Compatibility rerun after tuning; 24 earlier Compatibility receiver failures
remain open. [Attempts and boundaries](../rebaseline/R3-curve-presentation.md).

External pre-change capture/isolated restore: 4,554 files PASS. Five prior
state-page bodies retained in a Deprecated archive. Sol audit is static-only;
its failure-injection, soak and approval findings are not closed by this run.
Fresh preservation comparison: all 3,959 protected player/source/HUD/shader/
project-setting hashes unchanged. Archived bodies match their originals after
link rebasing (5/5); five current pages shrink from 1,236 to 395 lines before
the final validation-note update. All 37 acceptance IDs remain in the same order.
Final scoped link check: 28 Markdown files, 237 local links, zero missing targets.
No production curve activation, art promotion, user-save access, real co-op,
target-hardware or export test.

## 2026-09-11 — curve GPU proof and held-input recovery

Fresh complete aggregate: 6,132 Godot / 9 Python PASS, editor import and Asset
Lab smoke; curve math 107, headless spike 96, projection math 209. All 3,959
selected R0 baseline hashes remain unchanged. Among 95 pre-curve runtime
files only the two test-only spike files changed; the curve module/shader are
new additions, with no production app/save/network consumer.

Final Mobile `graphics-4sfvwlwl` and Forward+ `graphics-mwta_bc6` each PASS
404 checks; Compatibility `graphics-jqz5bvwp` has exactly 24 known receiver
failures and no others. All 107 files per attempt hash-verified. Curve marker
error at most 0.110779 px, seven interior probes at most 0.003922 RGB delta;
flat/restored environment images are bitwise equal. All backends retain 724
traversal samples and zero floor misses, including eight forced input releases.
Forward+ also recovered one actual external missing-action tick.
[Method, failed attempts and limitations](../rebaseline/R3-curve-presentation.md).

Final scoped documentation validation: 35 Markdown files, 183 local links,
zero missing targets and exactly 37 unique acceptance IDs. Final Forward+
flat/curved captures inspected; the diagnostic is not production art approval.
No subagents used. Root paper/master/Goal art rules were already consistent
with the retained 3D tool/magic exception and required no semantic rewrite.

## 2026-09-11 — raster candidate GPU/math evidence

Fresh aggregate PASS: 6,017 Godot / 9 Python, import and Asset Lab smoke;
projection suite 209 PASS. Final Mobile/Forward+ spike: 338 PASS each;
Compatibility: 338 checks / 24 known receiver failures. Attempts
`graphics-q9ngod9j`, `graphics-rt7fb96i`, `graphics-ck2w3hil`; all 98 archived
files per run verified by SHA-256. Eighteen aligned candidate comparisons have
exact RGB equality, raw controls total 7,019 changed-pixel occurrences.
Player input/follow retains floor contact; maximum correction 0.490366 px.
[Method and boundaries](../rebaseline/R3-render-backend-decision.md).

Preservation: 93 existing runtime source/scene/data/registry/settings files
match the previous shadow checkpoint; 3,959 selected R0 hashes unchanged.
Full ART-03 remains NOT_RUN for combined production camera/effects/curve/rebase
behavior. No target-hardware, performance, export or human art acceptance.

Final scoped documentation check: 55 Markdown files, 194 local links, zero
missing targets and 37 stable unique acceptance IDs. Final Forward+ native,
2× diagonal and player-follow captures inspected; no production art approval.
The previous shadow checkpoint predates the new projection class/probe/tests;
recover it only into a new external directory and preserve these newer files
when comparing any selective live restore. No destructive recovery performed.

## 2026-09-11 — LIGHT-02/03/04 measured GPU regressions

Mobile (`graphics-sn2vcofw`) and Forward+ (`graphics-49g8hcbc`) each PASS 249
graphical spike checks. Compatibility (`graphics-0jglops4`) retains exactly
24 known receiver failures; new caster/roof cases pass. Each has 55 fresh
hash-verified files. Three measured extents are 1.85/3.25/4.65 m at tower
heights 1.4/2.8/4.2 m; offscreen/roof probes preserve positive shadow contrast,
with no-shadow controls and invariant collision rays. Selected Forward+ images
reviewed, not production art approved. [Method and failures](../rebaseline/R3-render-backend-decision.md).

Fresh aggregate PASS: 5,808 Godot / 9 Python plus import/Asset Lab smoke.
Headless spike 88 PASS; GPU-only helper correctly remains NOT_RUN there.
No main-world/player/HUD/production shader/backend or user-save edits.

Recovery checkpoint `rebaseline_2026-09-11_R3_shadow_checkpoint_01a09102`
under the external Duskroot_Backups directory: 4,537-file capture and isolated
restore PASS. 3,959 selected R0 hashes unchanged. Scoped docs: 55 Markdown
files / 183 local links, no missing targets; all 37 unique acceptance IDs remain.

## 2026-09-11 — complete Mobile/Forward+ preservation runs

Both explicit overrides PASS all five suites: clean 31, HUD 82×2, motion 272,
spike 139 = 606 checks per backend. Each produced 136 fresh PNG/JSON files,
all SHA-256 verified. Attempts `graphics-xyzsbjmk` and `graphics-wmevczlb`;
sampled images reviewed, 3,959 R0 baseline files unchanged. No production
renderer/art/save changes. [Evidence and unclosed gates](../rebaseline/R3-render-backend-decision.md).
No source change in this checkpoint: the preceding aggregate remains 5,808
Godot / 9 Python; it was not rerun solely for Markdown changes. Scoped doc
validation after evidence updates: 55 Markdown files, 174 local links with no
missing target and 37 unique stable acceptance IDs.

## 2026-09-11 — world-asset requirements are not production evidence

The [new programme](../asset-pipeline/world-asset-production.md) is `Planned`.
Fresh inventory/model verification, generation, pixel/duplicate/style QA,
shader profiles, real-Godot/human acceptance, reproduction skill and promotion
are `NOT_RUN`; existing registry eligibility and exact model availability are
`Unknown`. The 500/first-100 requirements are documentation evidence only.
No R3/R4 or product acceptance ID is closed by this documentation update.

Post-consolidation validation: 130 scoped canonical Markdown files and 238
local links checked with zero broken targets. `python3 tools/check.py` exited 0:
9 Python tests, Godot import, Asset Lab smoke and 5,808 fresh Godot checks PASS.
This proves baseline preservation only. GPT Image 2.0 provider access,
generation, the first-100 review, the reproduction skill, 500-object acceptance,
shader visual/performance review and runtime consumer validation remain
`NOT_RUN`.

## 2026-09-11 — R3 addressed interaction

Strict intent/local transaction suite: 121 PASS. Headless spike: 88 PASS.
Mobile/Metal graphical spike: 139 PASS, 27 fresh files at
`artifacts/rebaseline/R3/graphics-r964n1t2`; sprite feedback captures reviewed.
Full aggregate: 5,808 Godot / 9 Python plus import/Asset Lab smoke PASS.
Preservation: 3,959 selected R0 hashes unchanged. Camera/floor/sight rays,
wrong level/tool/obstruction, unchanged rejected state and replay are covered.
HEIGHT-02 local diagnostic PASS; no production save/network/normal input hook.
[Contract, limits and exact source map](../rebaseline/R3-interaction-contract.md).

## 2026-09-11 — R3 backend and continuous traversal regression

Forward+/Metal (`graphics-f3t27lr7`) and Mobile/Metal (`graphics-46tl_qt9`)
each pass 118 graphical checks with 23 fresh files. Configured Compatibility
(`graphics-v8ox7rnx`) fails all 24 fixed light/height pixel comparisons.
Eight player walks pass with zero floor misses over 724 samples. The
[backend qualification](../rebaseline/R3-render-backend-decision.md) records
thresholds, source diagnosis, exact scope and unexecuted acceptance.

Fresh aggregate: 9 Python / 5,670 Godot, import and Asset Lab smoke PASS;
six snapshot safety tests PASS. Summing only the current command list avoids
counting historical orphan logs. The immutable R2 snapshot totals 5,413;
typed R3 before the 71-check spike totals 5,599. Earlier handwritten totals
were 100 too high; corrected docs retain unchanged raw evidence. The runner
now validates per-suite completion markers and prints the fresh total itself.

No production backend, player/HUD asset or protected save changed. R3 remains
Partially Implemented; full graphics/backend, interaction, curve, performance,
target-hardware, multiplayer and release acceptance remain open.

## 2026-09-11 — isolated render comparison and explicit visual failure

Render-spike focused headless: 47 PASS. Local graphics attempts
`graphics-tsq7d59g` and `graphics-kkmmpw2_` under `artifacts/rebaseline/R3/`
each PASS the harness with 15 fresh files. Direct overview review: initial
alignment/lighting defects; fixed test-only camera/light controls align A/B
views, but triangular 2D lighting/shadow artifacts persist. Visual acceptance
FAIL; no complete HEIGHT/LIGHT/ART, target-hardware, multiplayer, export or
production pixel-art acceptance. User-confirmed mandatory 2D world objects
and real-3D energy-tool/magic exception are documentation evidence only.
[R3 handoff](../rebaseline/R3-world-substrate.md) owns exact scope and limits.

Documentation check: 107 scoped Markdown files, 170 local links, no missing
targets, 37 unique acceptance IDs. An initial ad-hoc regex omitted DUN-01..04;
corrected counting passes without changing any ID or acceptance row.

## 2026-09-11 — R3 typed substrate checkpoint and post-R4 UI contract

R3 `Partially Implemented`: strict config/seed/int64 address conversion,
surface/connector/tile/chunk data and bounded token lifecycle now exist;
WorldRoot still renders the empty fallback. Focused 186 assertions PASS;
full aggregate 9 Python / 5,599 Godot plus import/Asset Lab smoke PASS. Clean
real graphics: 31 PASS, four fresh captures. R2 external snapshot/restore
4,453 files PASS; R0 preservation comparison 3,958 files unchanged. Renderer
spike, generator, rebasing, streaming, world persistence and M7/M8 remain open.
[R3 handoff](../rebaseline/R3-world-substrate.md) records paths and limits.

Additive seed-world-selection request is `Planned`, documentation only after
consolidating already-updated canonical specs/domains. WorldDescriptor owns
identity; immutable seed, new isolated catalogue, protected saves, pinned MIT
PixelPlanets review before use, deterministic gameplay-independent preview,
existing UI/root and no new autoload/scene switch. No host/join/discovery before
M7. Runtime begins only after accepted R4. [Canonical contract](../domains/ui-and-input/world-selection-contract.md).
Fresh docs check: 78 files / 173 local links, no broken targets; 37 unique
acceptance IDs. This is not feature runtime or release acceptance.

## 2026-09-11 — seed-based world-selection documentation checkpoint

- Documentation-only scope: `Planned`; no runtime, save format, upstream shader
  import, multiplayer flow or performance test was run.
- Required post-R4 validation is recorded: descriptor/catalogue round trips,
  invalid-seed rejection, protected-save preservation, deterministic preview
  parameters, shader compile/import, pixel UI navigation at target resolutions
  and bounded preview cost.
- Required M7 validation is recorded: authoritative server descriptor metadata
  and real connection acceptance before any host/join/discovery UI is enabled.
- Repository regression after the documentation update: `python3 tools/check.py`
  exited 0. It completed 9 Python tests, Godot import, foundation/clean-world/
  substrate/save/UI/art/asset/inventory/network suites and Asset Lab smoke. This
  is preservation evidence only; it does not execute a world catalogue, preview
  shader, server catalogue, target-hardware or export acceptance.

## 2026-09-11 — R2 gate and Moosling prerequisite checkpoint

R2 `Implemented`: complete inventory/farming/UI/input/data/save/transport
excision, minimal strict schema 3 and protected old-save path. Final aggregate
PASS: 9 Python / 5,413 Godot assertions, import and Asset Lab smoke. Graphics
PASS: clean 31, HUD 82 at 960×600 and 1440×900, motion 272 with 77 fresh files.
Manual window closes caused earlier motion FAILs; user confirmed, complete
rerun passed. New harness requires completion/freshness and preserves attempts.
Dead-code/preservation, exact logs/captures, deferred hardware/export/M7 gates:
[R2 handoff](../rebaseline/R2-no-inventory.md). No user save or sprite changed.

Moosling: exact source task's two conversation turns/attachment read; external
snapshot verifies 2,835 export hashes and all 128 historical reviewed frames.
Fresh Idle/Walk technical QA PASS, each 1,449 PASS / 128 visual REVIEW; five
new audit safety tests PASS. Current visual/runtime gates NOT_RUN. No active
integration: M4 friendly_animal/player_companion, with source/raster/provenance
and entity/spawn/save/network obligations in the
[contract](../domains/characters/moosling-integration-contract.md).
R3/R4 and product completion remain `Planned`/unfinished.

## 2026-09-11 — Moosling integration planning

- Documentation status: `Planned`; no Moosling runtime integration was performed
  by this documentation pass.
- Candidate validation: `NOT_RUN` here; the active implementation task must
  inspect the dedicated animation session and its actual artifacts first.
- Required future evidence: importer/registry PASS, direction/playback review,
  deterministic spawn, navigation/collision, streaming, save/load and duplicate
  prevention. Combat/authority evidence is required only for a hostile role.

## 2026-09-11 — R1 clean shell gate

R1 `Implemented`: neutral WorldRoot/Asset Lab, seven obsolete composition/data/
UID files removed with R0 recovery, no live fixtures/plots/stations or hidden
world actions. Fixed initial HUD 0×0 output without changing art. Full aggregate
PASS: 9 Python, 5,483 Godot assertions, import/Asset Lab smoke. Graphics PASS:
31 clean-world, 272 motion, 82 HUD each at 960×600/1440×900; day/night inspected.
Active player/quality_v5/shader/art hashes unchanged; isolated wall/review tests
replace obsolete house/fixture assertions. R2-R4 remain `Planned`, no user saves
touched. Scope, failed intermediate tests, retained consumers and R2 entry:
[R1 handoff](../rebaseline/R1-clean-shell.md).

## 2026-09-11 — R0 preservation gate

R0 `Implemented`; R1-R4 remain `Planned`. Added explicit-input snapshot and
six safety tests. External capture and isolated restore verify all 4,445 files.
Fresh aggregate: 9 Python/5,438 Godot checks and import/Asset Lab smoke PASS;
graphical motion 272 PASS, HUD 84 PASS each at 960×600/1440×900. Historical
register FAIL: 581 absent files and one scene hash mismatch, carried without
changing art or approval hashes. No gameplay or user-save changes. Full scope,
dependency audit, artifacts and R1 entry: [R0 handoff](../rebaseline/R0-baseline.md).

## 2026-09-11 — architecture-v2 documentation migration

- `python3 tools/check.py`: exit 0; Godot 4.5.2 import, 9 Python tests and 5,438
  Godot assertions passed with zero failures, including foundation, farming,
  playable runtime, HUD, art/UI, 4,703 sprite-contract, 270 motion, 62 asset-
  pipeline and 13 inventory checks plus Asset Lab smoke.
- Documentation link check: 120 Markdown files, zero broken local links.
- Stable architecture-v2 ID check: all 37 required `GEN/SAVE/HEIGHT/LIGHT/ART/
  TERRAIN/DOC/DUN/PERF` identifiers present.
- Active terminology/contract scan: no obsolete species placeholder, one-entry
  dungeon contract or equivalent stale wording in canonical targets.
- `DOC-01..04`: `PASS` for this documentation-migration scope.
- Architecture-v2 runtime tests: `NOT_RUN`; implementation is `Planned` and this
  task changed no code, scenes, assets or saves.
- No graphical renderer-spike, multiplayer, target-hardware or export test ran;
  these remain mapped future gates, not implied by the green legacy baseline.

## 2026-09-10 — animation-skill/toolchain evidence

- Skill-Creator: 4/4 project-local skills valid.
- Discovery: all four skills visible from repository root, `game/` and
  `game/scripts/`.
- Independent test rerun: 10/10 `tools/animation_pipeline/test_qa.py` tests
  passed.
- Independent final link/reference verification: 55 links and 723 SHA-256
  reference checks passed. An earlier check correctly failed while the
  concurrently created `validation.md` was not yet present; rerun passed after
  that file appeared.
- Working bounded slices: byte-identical reconstructed East/South Idle;
  deterministic East Walk; guarded North Jump; candidate export, backup and
  isolated restore; portable viewer frame timing/selection.
- Not fully accepted: remaining adapter profiles, exhaustive all-frame visual
  review, world-stride, all-direction Fighting, new live Godot landing/input,
  target hardware and human art acceptance. Tracked as `ANIM-TOOL-001`.
- Final merged-workspace `python3 tools/check.py` rerun after that task
  completed: 9 Python tests, Godot import, Asset Lab smoke and 5,438 Godot
  assertions passed with zero failures.

## 2026-09-10 — clean-world/inventory-removal documentation rebaseline

- Documentation-only pass; no `.gd`, `.tscn`, runtime asset or user-save file
  was intentionally changed.
- Terminology/contradiction scans found no Markdown use of the deprecated
  species placeholder; the legacy Duskroot art README was corrected so it no
  longer reports placeholder Breathe and missing-Punch state as current.
- `python3 tools/check.py`: exit 0. Naming, typography, HUD-asset and 3D-surface
  audits passed; 9 Python tests passed; Godot import and Asset Lab smoke passed;
  34 foundation + 87 farming + 21 playable + 63 HUD + 85 art/UI + 4,703
  sprite-contract + 270 motion + 62 asset-pipeline + 13 inventory checks =
  **5,438 Godot assertions, 0 failures**.
- The green legacy valley/inventory checks establish a stable removal baseline,
  not acceptance of the planned R1 clean-world or R2 inventory-removal state.
- Not run: new graphical capture, live co-op, target-hardware profiling and
  export acceptance, because this pass changed documentation only.

## 2026-09-10 — quality_v5 local motion integration

- **Implemented and tested:** existing Default registry entry uses reviewed
  quality_v5 art: 520 runtime PNGs, 72 directional clips. Source archive and
  original Desktop exports are separate; inactive revisions have `.gdignore`.
- **Source measurements:** 2,192 checks passed. Complete E/W near/far widths,
  shading/outline metrics and homologous frame comparisons; all 128 rebuilt
  jump frames have invariant torso textures and attached shoulder/hip roots.
- **Automated:** `python3 tools/check.py` passed naming/typography/HUD/surface
  audits, nine Python tests, Godot import, Asset Lab smoke and **5,438 Godot
  assertions**, zero failures: 34 foundation, 87 farming, 21 playable, 63 HUD,
  85 art/UI, 4,703 sprite contract, 270 motion, 62 asset pipeline, 13 inventory.
  Log: `artifacts/motion-v5-full-check.log`.
- **Graphical execution:** `test_motion_integration.gd -- --capture-motion`
  passed **272 checks**, zero failures. Actual viewport LMB edges, held/rapid
  clicks, consumed UI clicks, accepted-hand alternation and hooks, 16 directed
  hand strikes, locomotion phase changes, actual speed and grounded landing;
  all 64 eight-frame clips played through the existing game's Animation Lab.
  Log/JSON/captures: `artifacts/motion-v5-graphical.log`, `artifacts/motion-v5/`.
- **Visual:** all newly composed jump frames and changed E/W gait/punch frames
  inspected individually in contact sheets; all directions synchronously
  played at native/Nearest-Neighbor scale. All 32 exact E/W gait frames rendered
  in the real game were additionally inspected in `side-runtime-all-32.png`.
  This is agent visual review, not an invented later human acceptance.
- **Preservation:** original idle/sleep, world speeds 4.5/7, gravity 24, jump
  velocity 7 and cooldown .15 preserved. Original editor jump_south playback
  was examined earlier in the task; v5 deliberately replaces its torso squash
  with rigid motion under the newer user requirement. One observed existing
  main.tscn change hides authoring Body; it is documented, not attributed to
  this rebuild or silently restored.
- **Limits:** no damage/hitboxes, exact stride-distance calibration,
  co-op/target-hardware/export acceptance or broader M1 completion claimed.
  [Canonical integration/rollback](../domains/characters/animation-integration.md).

## 2026-09-08 – PixelLab manual review gate completion

- Asset Lab promotion now requires two explicit reviewer acknowledgements: a
  smooth one-piece rear head in north/north-east/north-west and the selected
  body preset reading across all eight views.
- `python3 tools/check_asset_pipeline.py`: 9/9 Python tests, 62/62 Godot checks
  and standalone Asset Lab smoke passed.
- `python3 tools/check.py`: naming/typography/HUD/surface audits, 9 Python tests,
  Godot import, 3,007 Godot assertions and Asset Lab smoke passed with zero
  failures.
- No second live PixelLab request and no candidate promotion were performed.

## 2026-09-08 – Claude handoff completion without sprite generation

- Sprite generation stopped by scope decision. No Punch/Breathe image was
  promoted; existing Punch references are documented as combat-idle poses.
- Runtime: exact `0.15` jump cooldown, cursor-facing left-click Punch contract,
  ray/ground projection, inverse `PI/4` mapping, action lock/unlock and blockers;
  Punch remains fail-closed without strike frames. Idle breathing is
  transform-only.
- F6 Animation Lab split into `Clips` and `Tuning`; graphical suite passed 80
  checks and both tab captures were inspected.
- Official Blender Lab MCP integration passed structured reads, screenshots,
  renders and reversible object mutation. Corrected generator rotations were
  rebuilt and Bucket, LanternPost, Cart, Wheelbarrow and Grindstone were
  visually inspected through MCP evidence.
- 3D validators: Blender 142 assets/0 errors/6 warnings; glTF 160/0; Godot
  import 160/0; Workshop 142/0.
- Ten deterministic 64x64 albedo/normal/ORM surface families and ten
  Compatibility materials passed static/import checks and graphical material-
  lab review.
- Final `python3 tools/check.py`: naming/typography/HUD/surface audits, 9 Python
  tests, 3,007 Godot assertions and Asset Lab smoke, zero failures.
- Open: authored Punch/Breathe art and eight-view ear/stature/limb/rear-arm
  acceptance; a separate external workflow may be chosen later.

## 2026-09-08 – repository specification synchronization

- Static runtime inspection: active player exposes directional idle, walk, run,
  jump, sit and sleep states; the body-rift glow shader/overlay and HQ-v3 HUD
  are present on the active path.
- `python3 tools/check.py`: passed naming, typography, HUD asset and 3D surface
  audits; 9 Python tests; Godot import; 3,006 Godot assertions; Asset Lab smoke.
- Godot assertion breakdown: 34 foundation, 87 farming, 21 playable, 59 HUD,
  85 art/UI, 2,646 sprite-contract, 61 asset-pipeline and 13 inventory; zero
  failures.
- Documentation audit: canonical status vocabulary and species terminology
  checked after edits.
- Not run: new stamina/vitals behavior, because no runtime implementation exists;
  graphical rerender, multiplayer acceptance and target-hardware release QA.
- Scope: documentation only; no source code or asset changes.

## 2026-09-08 – PixelLab v2 eight-view correction

- First live v1 export inspected: all 200 vendor PNGs present; candidate rejected
  for a split/two-lobed rear head and missing feminine slender silhouette.
- Python: 9/9 tests passed, including all-eight hash binding, state/Pro payloads,
  body/anatomy prompts and full 200-frame parent-direction normalization.
- Godot asset pipeline: 61/61 checks; standalone Asset Lab smoke passed.
- Graphical Apple M4/OpenGL Compatibility captures rendered and inspected at
  1280×800 and 960×600 for both generator and review tabs:
  `artifacts/asset-lab-{generator,review}-v2-{1280x800,960x600}.png`.
- API key remained absent from captures and process arguments. No second live
  PixelLab request and no promotion were performed.

## 2026-09-08 – Character visibility and runtime stability

- Restored production registry profile v1; v2 remains available for staging.
- Asset pipeline 61/61, HUD headless 59/59; graphical HUD 79/79 at 960x600,
  1440x900 and fullscreen with visible world character and portrait.
- 60-second day/night soak: 6,362 frames, 106 FPS average on the test host,
  no repeated portrait/layout work and no failures.
- Removed per-frame GUI/HUD layout and stable portrait texture assignment.

## HQ-v3 UI rebaseline

`artifacts/ui-quality-v3/check.log`: full aggregate passed. HUD: 52 headless
checks and 72 graphical checks at each of 960x600 / 1440x900. Visual review
covers native icon detail, alpha clips, full/idle/hover/day/night HUD, larger
menu/inventory/labs and readable generator controls. Source/reference/prompts
and all versioned new evidence live in the HQ-v3 artifact namespace. See the
[quality record](../domains/ui-and-input/quality-v3.md) for contracts and limits.

## 2026-09-08 – generated asset pipeline (initial offline baseline)

- PixelLab/registry Python tests: 7 passed.
- Godot asset contract/runtime suite: 48 checks, 0 failures, including the
  generator form and secret-free process-argument boundary.
- Standalone headless Asset Lab smoke: passed.
- Graphical Asset Lab: rendered and inspected on Apple M4/OpenGL Compatibility
  at 1280×800 and 960×600; review/reference actors and controls are readable.
- Generator tab: rendered and inspected at both resolutions; instructions,
  standard/Pro settings, size, seed, masked key, acknowledgement and dry/live
  actions fit without entering or recording a real credential.
- Dry-run: request recorded, no network call.
- Live PixelLab auth/balance/jobs/ZIP and human promotion: not run.
- Full aggregate rerun after active-loader cutover: passed import, naming audit,
  7 Python tests, 2,927 Godot assertions and Asset Lab smoke with zero failures.

## 2026-09-08 – Minimal floating HUD and portrait proportions

- Replaced the prior large-panel HUD with sliced tileset components, actual
  CanvasItem alpha clips and the pixel-quantized fluid shader. The portrait
  is taller than the entire shorter three-bar stack.
- Full aggregate passed (`artifacts/hud-minimal-check.log`). After the final
  one-pixel mask-height correction: focused headless 19/19, graphical 31/31
  each at 960x600 and 1440x900. Alpha clipping, exact 0/100 percent endpoints,
  temporal motion and modal visibility are exercised on the real renderer.
- Fixed a TextureRect minimum-size ordering defect found by graphical alpha
  tests: expand mode is set before assigning the 256px sprite texture, keeping
  the portrait at its requested 52x52 native size.
- Four corner/day images and one night image per resolution retained under
  `artifacts/hud-minimal-*`; native temporal samples under `hud-fluid-phase-*`.
- Documentation and source references: UI domain `minimal-hud.md`.
- No subagents or new generative service calls. Localization/accessibility and
  target-hardware profiling remain open. This is not domain-stat gameplay.

## 2026-09-07 – Documentation pass

- Static documentation structure inspection: passed.
- Existing runtime tests: not rerun in this documentation-only pass.
- New RPG behavior: not implemented and therefore not validated.
- Existing aggregate gate: exit code 1; save migration 2/0, foundation 36/0,
  farming 87/0, playable farm 21/0 and art/UI 73/0 passed. Sprite contract
  reported 1309 checks with 489 failures for the already open animation-clip
  and overlay-synchronization work.
- Multiplayer acceptance: remains open.
- Curve-shader acceptance: remains open.
- New domain documentation links and required files: validated after creation.
- Shader-tool contract references and the dedicated tool-design index: passed.
- No runtime code changed in the shader-tool documentation update.
## 2026-09-08 — Pixel typography and HUD shader polish

`python3 tools/check.py`: passed, including import, font hashes/license/policy,
41 HUD checks, 2632 sprite-contract checks and the existing domain suites.
Graphical HUD runs: 56/56 at each of 960x600 and 1440x900. Title, inventory,
day/night HUD, diagnostics, world labels and both asset/animation labs were
captured and visually inspected. Evidence and remaining acceptance limits:
[project validation](../../Project_Knowledge/project-state/06-validation-status.md).
