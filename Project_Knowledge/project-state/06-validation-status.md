# Validation — 2026-09-30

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

# Validation — 2026-09-23 (historical below)

## 2026-09-23 — Item-8 direction-batch correction

- User decision supersedes the prior item-8 `direction-set` refusal: the
  documented operation produces eight raw outputs, all retained in staging;
  only four manually identified and reviewed cardinal views are later
  integration candidates. The API documentation does not establish a stable
  output-index-to-direction mapping, so the adapter marks labels `UNVERIFIED`.
- The earlier two item-8 checks remain historical evidence for the pre-correction
  code. This correction's focused checks are recorded separately below.
- No provider, credits, asset or Godot execution occurred. Item 9 is `NEXT`.

## 2026-09-23 — Sprite-Fusion migration item 8

- The official API reference, operation, input and SSE documents were checked
  on 2026-09-23. `POST /generate` is the documented request path;
  `direction-set` always produces eight views and is blocked locally.
- Focused offline check 1 `PASS`: a real hashed complete South reference
  produced a cardinal `edit` dry-run plan, and `direction-set` was rejected.
  No local output or provider request was created.
- Scoped check 2 `PASS`: adapter syntax, one provider write path, all 20
  chronological items (1–8 complete, only 9 `NEXT`), status routes, four frozen
  files and both `quality_v5` trees match the baseline. Its first attempt used
  an incorrect test-harness path for the source tree; correcting that path
  yielded the stated PASS. No project file failed that attempt.
- No Godot, graphics, aggregate, credits or provider run is claimed.
- Item 8 is complete; item 9 is the sole `NEXT`. Active assets, registry,
  runtime scene, R4 source and milestone acceptance remain unchanged.

## 2026-09-22 — Sprite-Fusion migration item 7

- Item 7 skill-contract work is complete; item 8 is the sole `NEXT`.
- Completion check budget: `2/2` targeted documentation checks; no separate
  regression phase or `tools/check.py` run.
- Check 1 `PASS`: the four existing Skill frontmatters and two JSON job
  templates parse; four-cardinal, complete-reference and legacy-approval
  boundaries are explicit. The bundled `quick_validate.py` could not start
  because both available Python runtimes lacked `yaml`; equivalent
  frontmatter/JSON checks ran through the installed Ruby YAML/JSON runtime.
  One over-specific anchor in the local harness was corrected and only this
  check was repeated.
- Check 2 `PASS`: the 20-item sequence has only item 8 `NEXT`; 11 status
  routes, 383 local links and exactly one item-7 handoff agree. Fourteen
  baseline file hashes, both complete `quality_v5` trees, the reference
  register, all three complete South inputs and unique script UIDs match;
  active player selector remains `duskroot_default`. No new adapter or
  world-asset skill exists. An initially case-sensitive search anchor and a
  missing explicit NEXT sentence in the validation log were corrected before
  this targeted rerun.
- `NOT_RUN`: Godot, import, graphics, aggregate/regression, Sprite Fusion,
  PixelLab and every external/paid API operation.

## 2026-09-21 — Sprite-Fusion migration item 6

- Completion checks budget: `2/2`; no separate regression phase and no
  `tools/check.py` run.
- Check 1 `PASS`: the canonical plan has exactly 20 items, exactly items 1–6
  complete and only item 7 `NEXT`. Existing M0–M8/R4/W0–W3 statuses and their
  data, admission, lifecycle, streaming, collision, save and acceptance gates
  remain intact. Canonical target surfaces require only `N/S/E/W`, preserve
  normalized diagonal movement and retain active `quality_v5` eight-direction
  assets as current evidence. R4's recorded failures and isolated-work boundary
  agree.
- Check 2 `PASS`: exactly one item-6 entry exists in each required progress,
  validation and handoff surface; routers/statuses agree. The registry, both
  active/source `quality_v5` trees, reference register, three complete South
  inputs, 13 frozen technical-slice sources and six associated UIDs match the
  item-1 baseline.
- Neither check failed or required a rerun.
- Godot runtime/import/graphics, aggregate/regression, Sprite Fusion, PixelLab
  and every other external/paid API operation were `NOT_RUN`.

## 2026-09-20 — Sprite-Fusion migration item 5

- Completion checks used: `2/2`; no separate regression phase and no
  `tools/check.py` run.
- Check 1 `PASS`: all active surfaces classified as `DOC-04`, `DOC-05`,
  `DOC-06`, `DOC-10` and `DOC-13` contain the binding visible-2D versus
  spatial-infrastructure terminology; obsolete active target phrases are
  absent, the animation contract has no universal eight-frame rule, and the
  reference register remains valid JSON.
- Check 2 `PASS`: the canonical checklist has exactly 20 items, exactly items
  1–5 complete and only item 6 marked `NEXT`; current/open/risk/issue/milestone
  routes and the single new handoff agree. R0/R1/R2 remain `Implemented` and
  R3/R4 remain `Partially Implemented`. Active registry/`quality_v5`, all three
  complete South inputs, the reference register and every frozen technical-
  slice source hash match the baseline.
- Check 1's first attempt used three line-wrap-sensitive fixed strings; only
  those harness anchors were shortened. Check 2's first attempt assumed one
  exact slash-form status sentence; the project-state router was repaired to
  state R0–R4 explicitly and the harness accepted existing equivalent status
  forms elsewhere. Only the affected check was repeated each time.
- Godot runtime/import/graphics, aggregate/regression, Sprite Fusion and every
  other external/paid API operation were `NOT_RUN`.

## 2026-09-20 — Sprite-Fusion migration item 4

- Completion checks used: `2/2`; no separate regression phase and no
  `tools/check.py` run.
- Check 1 `PASS`: the inventory contains 65 unique rows (16 documentation,
  18 runtime/presentation, 20 provider/asset/skill/registry and 11 import/UID),
  each with exactly one classification and a later owner. The measured legacy
  tree, registry, import and UID counts match the concrete evidence, no gameplay
  scene/runtime script references a legacy exported GLB, and no Meshy
  implementation exists outside the supplied specification.
- Check 2 `PASS`: the canonical checklist has exactly 20 items, exactly items
  1–4 complete and only item 5 marked `NEXT`; scoped status routes preserve
  R0/R1/R2 `Implemented` and R3/R4 `Partially Implemented`. Registry,
  `quality_v5` runtime/source, reference-register, all three complete South
  inputs and the frozen technical-slice source hashes match the baseline.
- Check 1 was repeated only after replacing the check harness's accidental
  `rg -h` help switch with `--no-filename`; no project content failed that
  attempt. Check 2 found and repaired only a missing inventory link in the
  milestone log and a 60-character typo in the baseline's `main.tscn` hash;
  the source file predates the baseline and its verified 64-character SHA-256
  is `cf90311dd1a8af8abf461e3d7529de5060924f333350d3a5286665e62837b45f`.
- Godot runtime/import/graphics, aggregate/regression, Sprite Fusion and every
  other external/paid API operation were `NOT_RUN`.

## 2026-09-20 — Sprite-Fusion migration item 3

- Completion checks used: `2/2`; no separate regression phase and no
  `tools/check.py` run.
- Check 1 `PASS`: one accepted global architecture decision owns the
  sprite-driven 2.5D/default-2D, Sprite-Fusion, static-direction and invisible-
  technical-proxy boundaries; four domain decision files and four routers link
  to its canonical anchor.
- Check 2 `PASS`: the 20-item checklist has exactly items 1–3 complete, exactly
  item 4 marked `NEXT`, preserved R0/R1/R2 `Implemented` and R3/R4
  `Partially Implemented`, and preserved Rifthollow reference/frame rules.
- Each check's first execution was repeated only after replacing a
  line-wrap-sensitive `rg` literal in the check harness. The required content
  was already present; no project file was repaired for those harness aborts.
- Godot runtime/import/graphics, aggregate/regression, Sprite Fusion and every
  other external/paid API operation were `NOT_RUN`.

## 2026-09-20 — Sprite-Fusion migration item 2

- Completion checks used: `2/2`; no separate regression phase and no
  `tools/check.py` run.
- Check 1 `PASS`: the canonical project copy is byte-identical to the supplied
  download (SHA-256
  `131d62059331a055937e7e17dd02a9f6258499fc1cfc8d98bf7229efd2795789`),
  and the three required router links are present.
- Check 2 `PASS`: the canonical plan has exactly 20 items, exactly items 1–2
  complete, exactly item 3 marked `NEXT`, and the scoped status/problem
  surfaces preserve R0/R1/R2 `Implemented` plus R3/R4
  `Partially Implemented`.
- Godot runtime/import/graphics, aggregate/regression, Sprite Fusion and every
  other external/paid API operation were `NOT_RUN`.

## 2026-09-20 — Sprite-Fusion migration item 1

- Completion checks used: `2/2`; no separate regression phase and no
  `tools/check.py` run.
- Check 1 `PASS`: recomputed the active registry, complete `quality_v5`
  runtime/source trees, character reference register, complete normal
  Rifthollow Idle/South input and every recorded R4 technical-slice source
  hash. Retained result files still show Focus 1 exit -15, Focus 2 5/117
  failures, Graphics 1 9/138 failures and no aggregate result.
- Check 2 `PASS`: the existing clean-world plan contains exactly 20 migration
  items with only item 1 complete and item 2 marked next; scoped current-state,
  open-work, risk, milestone and issue documents agree, and all relative links
  in those changed documents resolve.
- Initial executions of each check were repeated only after correcting the
  check harness: a zsh-local `path` variable masked command lookup in check 1;
  a case-/line-wrap-sensitive literal caused check 2 to reject correct prose.
  Neither failure touched project files or exposed a project defect.
- Godot runtime/import/graphics, aggregate tests, external APIs and paid
  generation were `NOT_RUN`. Historical R4 attempts were inspected only.
- Full evidence and immutable values:
  [migration baseline](../../Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md).

## 2026-09-13 — Idle black-bar forensics, renderer repair and 13-frame candidate

- The preserved `duskroot-default-idle-20260913-v3` candidate was not modified.
  Read-only comparison against fresh canonical-part composition found 56
  affected frames across all eight directions (legacy frames 01–07), with
  dark palette-colored opaque rectangles and islands attributed to
  `repair_local_connections/connect_integer_components`.
- The repair removed broad fill/connect behavior, uses fresh transparent RGBA
  canvases, integer-only part movement, mask-respecting composition and explicit
  `FOUNDATION_PIXEL`/`PART_PIXEL`/`AUTHORIZED_REPIXEL_PIXEL` labels. The new
  `duskroot-default-idle-20260913-v4-r6` candidate contains 8 × 13 = 104 frames:
  one byte-identical starting pose plus twelve motion phases per direction.
- Candidate builder result: machine `PASS`, visual `REVIEW`, human `PENDING`,
  integration `NOT_AUTHORIZED`. Clip QA records zero visible unknown provenance
  pixels, 104/104 repeated-render byte-identity, stable support anchors and
  loop continuity. The review package keeps the black-bar checkbox explicitly
  open for human inspection.
- Regression suite: `python3 -m unittest discover -s tools/animation_pipeline
  -p 'test_*.py' -v` — 21/21 `PASS`. CLI check of v4-r6: technical
  `PASS`, visual `REVIEW`. No active Godot assets/imports/runtime PNGs/UIDs or
  promoted foundation files were modified.

## 2026-09-13 — Superseded v3 idle baseline retained for forensics

## 2026-09-13 — Foundation-gated idle architecture and candidate

- The earlier `tools/animation_pipeline/idle.py` run validated the promoted foundation pointer,
  approval/handoff hashes, locked foundation data and all eight source hashes;
  it writes only an isolated candidate and never targets `game/`.
- The preserved v3 `duskroot_default` `idle` candidate was 8 directions × 8
  frames, 256×256 RGBA, 300 ms/frame, looping, fixed support anchor
  `[128,192]`, integer-only motion. It is now explicitly classified
  `IDLE_CLIP_REPAIR_REQUIRED` after black-bar/compositor-artifact review; its
  original machine `PASS` is not an approval claim.

## Process and Entity update

- Documentation consistency checks for the Entity/mob rebaseline: `PASS` — 163
  scoped Markdown files, zero broken relative links; no stale “M4 or M6” role,
  per-phase aggregate rule or old Moosling fresh-general-art gate found in
  active nonhistorical documentation.
- Entity, PlayerEntity, Moosling runtime and Slime runtime tests: `NOT_RUN`;
  implementation is `Planned`.
- Next R4 visible slice must apply the 15-minute focused and 45-minute phase
  budgets and provide a startable run plus capture.
- No aggregate is required for this documentation-only update.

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
[Complete contract and retained attempts](../../Documentation/rebaseline/R4-chunk-generation-request-envelope-v1.md).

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
[Contract and retained attempts](../../Documentation/rebaseline/R4-chunk-generation-request-envelope-v1.md).

## 2026-09-12 — Immutable Request Ledger v1 completed bounded checkpoint

Implemented isolated immutable typed12-field bootstrap/advance. Stable kept
four-field tickets, epoch1..2147483647, current events and bounded nonrecursive
previous checkpoint; full public Streaming reconstruction and exact local step
comparison. LOCAL provenance only: no authenticity, historical replay, wire/save/
multiplayer/authority claim. Active subset requests; started-only jobs budget;
residents not counted as extra active tickets. No runtime cancellation or Manager.
29 independent complete Integer/SHA256 chains/241 steps plus2 synthetic epoch
fixtures;76 saturated,100 zero-start,163 over-start-budget,8 resolved/evicted steps.
Public Batch bootstrap and Transition first-advance reference; later full oracles.
Import1 session91510 Exit0/3.241s. Focused1 session49464 Exit0:
**6,840 checks/0 failures in5.155s**. Exactly ONE Aggregate1 session35685 Exit0:
**130,498 Godot/27 Python PASS**,29.296s Python/420.829s entire run.
Import/Asset Lab smoke PASS; unchanged90s/Suite. No Godot failure or retry.

Retained helper failures: Oracle1 Exit1 failed its missing resolved_evicted
coverage assertion. Coordinator authorized ONLY new Teleport resident(0,0)->(1,0)
and Oracle2; all counters positive,8 prior-active->resident/resolved/evict cases.
Original oracle/goldens/error and exact one-fixture diff retained. No old golden
or source repair. Preparatory hash audit Exit1 wrongly froze tools/check.py;
the shell nevertheless started sole Aggregate1. Immediate inspection confirmed
ONLY authorized runner+1-suite differed, no foreign mutation. Coordinator allowed
that one run to finish. NO pre-aggregate manifest was written or later claimed;
explicit during-aggregate manifest and final comparison retained. Source continuity
since focus uses edit history/preceding file mtimes plus during/final hashes,
not a nonexistent separate pre-focus hash checkpoint.

All16 old contracts and65 old algorithm/source/test/UID hashes frozen. Old map66
includes separately audited runner; current map70=69 source hashes+runner.
25,989/25,990 initial source entries unchanged, only runner+1 and4 new source/
test/UIDs,zero deletions.25,994 current entries. Shell decisions/eight phase suffixes
and all37 acceptance rows preserved. WORLD-008 remains open and unmodified;
all old Batch/Streaming/MacroRegion failures retained. R3/R4 partial; HEIGHT-01/
LIGHT-01 FAIL,fullGEN-01/03,TERRAIN-02,ART-03 NOT_RUN; checker4/receiver24 deferred.
No R3 graphics,animation,Shell runtime,content,generation,production or save access.
Art Planned0/500,MooslingM4; all Shell runtime post-acceptedR4/M2,multiplayerM7,
hardware/exportM8. Checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r4-request-ledger-v1-20260912-213306/`.
Next only coordinator-selected Chunk-Generation-Request-Envelope v1, with exact
API/schema/encoding/reconstruction decision before its Goal/source. No envelope
implementation in this slice. Successor only after terminal checkpoint and Goal
complete; completed FINAL/external archival AFTER FINAL/fresh release gate writing.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](../../Documentation/rebaseline/R4-chunk-generation-request-envelope-v1.md).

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
[Exact contract/evidence](../../Documentation/rebaseline/R4-chunk-request-transition-plan-v1.md).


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
[Exact contract/evidence](../../Documentation/rebaseline/R4-chunk-request-transition-plan-v1.md).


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
[Exact contract/evidence](../../Documentation/rebaseline/R4-chunk-request-batch-plan-v1.md).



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
[Exact contract/evidence](../../Documentation/rebaseline/R4-chunk-request-batch-plan-v1.md).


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
Final static audit:38 documents/500 file links/25 headings,zero missing targets;
37 acceptance rows,13 frozen contracts,58 R4 hashes and25,982 source entries
verified. Shell decisions/eight phase suffixes preserved; all own operations terminal.
[Exact contract/evidence](../../Documentation/rebaseline/R4-chunk-streaming-plan-v1.md).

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
[Exact contract/evidence](../../Documentation/rebaseline/R4-chunk-streaming-plan-v1.md).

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

Final static audit:38 documents/486 file links/24 headings,zero missing;37
acceptance rows unchanged,12 frozen contracts,54 R4 hashes,25,978 aggregate-source
entries unchanged. Source audit retains one runner registration/four new files;
no deletion or production caller. All own operations terminal.
[Contract and exact evidence](../../Documentation/rebaseline/R4-region-v1-decision.md).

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
[Exact contract, attempts and next gate](../../Documentation/rebaseline/R4-macroregion-v1-decision.md).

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
[Contract and next package](../../Documentation/rebaseline/R4-contour-two-start-counts-v1.md).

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
[Contract and next package](../../Documentation/rebaseline/R4-contour-two-start-v1.md).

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
[Contract and next package](../../Documentation/rebaseline/R4-contour-hop-distance-v1.md).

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
[Contract and next package](../../Documentation/rebaseline/R4-contour-adjacency-v1.md).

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
[Contract and next package](../../Documentation/rebaseline/R4-contour-four-patch-v1.md).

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
[Contract and exact next package](../../Documentation/rebaseline/R4-contour-composition-v1.md).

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
[Contract, evidence and next package](../../Documentation/rebaseline/R4-contour-components-v1.md).

## 2026-09-12 — Application-shell documentation only

Specification integration `Implemented`; new runtime cases `Planned` with
outcome NOT_RUN. Final static checks PASS: 30 documents, 304 local links,
35 heading links, no link/status errors and 37 distinct unchanged v2 IDs.
Scoped evidence and full file inventory live
in the [validation record](../../Documentation/progress/validation-log.md#2026-09-12--application-shell-documentation-gate).
All runtime entry waits for accepted R4, including Settings core. No Godot,
import, runtime/device/performance test or acceptance-row change occurred.
This is not a new aggregate result; R4/R3 evidence below remains independent.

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
[Contract, boundaries and exact next package](../../Documentation/rebaseline/R4-contour-incidence-v1.md).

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
[Versioned contract, ownership, entry/exit and evidence](../../Documentation/rebaseline/R4-contour-connectivity-v1.md).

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
[Versioned contract, entry/exit and evidence](../../Documentation/rebaseline/R4-terrain-contours-v1.md).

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
[Contract, attempts and preservation](../../Documentation/rebaseline/R4-hierarchical-data-v1.md).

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
[Evidence](../../Documentation/rebaseline/R3-checker-cause-isolation.md) and
[binding exception / R4 entry-exit](../../Documentation/rebaseline/R3-render-deferral-R4-data-entry.md).


## New combined raster/curve qualification — FAIL

Focused Forward+ graphics-nv7flunt and Compatibility graphics-14n8tsxs:
136 checks / 3 raster failures each, 25 hash-verified files per attempt.
Full Forward+ graphics-_fufcrm0: 558 checks / same 3 failures, 131 verified files;
724 traversal samples, no floor losses and all eight input controls recovered.
Projection maximum 0.186384px, negative controls, near-field collision and exact
restoration pass. Four checker pixels fail the fixed raster contract; full
ART-03 remains NOT_RUN. Aggregate rerun on these changes: exit 0, 6,149 Godot / 27 Python PASS.
The headless report explicitly records the combined GPU case NOT_RUN.
[Canonical evidence](../../Documentation/rebaseline/R3-combined-curve-raster.md).

Status labels describe implementation; PASS/FAIL/NOT_RUN describe checks.
Source, automated runtime, graphical measurements, visual review, human
approval, multiplayer, target hardware and export are separate evidence levels.
Historical counts and failed attempts are retained in
[history](history/2026-09-12/README.md) and the phase handoffs.

## Latest aggregate

`python3 tools/check.py`: **57,734 Godot /27 Python PASS**, Exit0,
29.313s Python/395.13s entire run. Includes8,871 MacroRegion checks
and all eleven frozen R4 suites. Exactly one aggregate; earlier focused fixture/
harness failures are retained above. Import/Asset Lab smoke PASS. No GPU,
60-second soak, real-peer, hardware, export or production R4 acceptance implied.

Earlier R3 qualification after exclusive writer transfer (historical): exit 0,
27 Python tests in 30.068 s and 6,149 Godot checks. The final CQ-01 guard is
included. [Fresh evidence](../../Documentation/rebaseline/R3-successor-qualification-2026-09-12.md).
[Session-rotation checkpoint](../../Documentation/rebaseline/session-handoff-2026-09-12.md).

The [Sol source audit](../../Documentation/audits/2026-09-12-code-quality.md)
ran read-only without tests. Subsequent CQ-01 local publication recovery now
has actual isolated fault/retry/process-exit evidence; other audit findings
remain open, not fixes or blanket quality approval.

## Subtle local curve — focused graphical PASS

Godot 4.5.2 / Apple M4, 960 × 640, opt-in fixture only:

| Backend | Attempt under artifacts/rebaseline/R3 | Result |
|---|---|---|
| Mobile / Metal | graphics-0ca2af5i | 76 checks, 0 failures |
| Forward+ / Metal | graphics-mt7n00i8 | 76 checks, 0 failures |
| Compatibility / OpenGL | graphics-2hs7y8le | 76 checks, 0 failures |

Each attempt contains 10 SHA-256-verified evidence files. At 18 m from the
local focus the drop is 0.06 m instead of the historical stress profile's
1.44 m. Maximum CPU/GPU marker discrepancy is 0.179756 px (fixed tolerance
0.35 px). View-edge probes, visual restoration and unchanged physical
colliders pass. The 128 m plane is a diagnostic coverage surface, not a world
size. Sampled Mobile image review shows the reduced curve/no exposed rim;
this is not final pixel-art or human acceptance.
[Full contract and limitations](../../Documentation/rebaseline/R3-curve-presentation.md).

These focused results do **not** repair the complete Compatibility receiver
failure. Complete Mobile spike **graphics-q9iabr0y: 422 PASS**, 107 hash-verified
files. Successor full subtle-profile Forward+ **graphics-d6el9x3w: 422 PASS**;
Compatibility **graphics-76nrwxpf: 422 checks / 24 known receiver failures**.
107 hashes verified per run; no additional error labels.
[Fresh qualification](../../Documentation/rebaseline/R3-successor-qualification-2026-09-12.md). The earlier full spike used the stronger historical curve:
Mobile graphics-4sfvwlwl and Forward+ graphics-mwta_bc6 each 404 PASS;
Compatibility graphics-jqz5bvwp 404 checks / 24 known receiver failures.
Each archived 107 verified files and 724 traversal samples without floor misses.
Eight forced held-input interruptions recovered in each; Forward+ additionally
recovered one measured external input loss. Production player input is unchanged.

## Established phase and diagnostic evidence

- R0: 4,445-file external capture and isolated restore PASS; animation-reference
  verification FAIL, 582 deviations (581 missing, one main-scene mismatch).
  Earlier 723-reference PASS is superseded.
  [Preservation gate](../../Documentation/rebaseline/R0-baseline.md).
- R1: clean-world removal, source/tree/traversal and graphical player/HUD
  preservation PASS. [Handoff](../../Documentation/rebaseline/R1-clean-shell.md).
- R2: complete inventory/farming excision, strict minimal schema and protected
  legacy path PASS; save 48/session 39/absence 33/isolated ENet 32 checks.
  Original interrupted motion attempts were not accepted; the user confirmed
  closing those windows and later complete runs passed.
  [Handoff](../../Documentation/rebaseline/R2-no-inventory.md).
- R3 typed substrate 186 and addressed interaction 121 checks; isolated real
  camera/floor/sight and replay/range/level tests have bounded runtime evidence.
  No normal input/save/network adapter.
  [Substrate](../../Documentation/rebaseline/R3-world-substrate.md).
- Planar caster/roof diagnostics and explicit 32-PPM raster candidate have
  backend-scoped pixel/runtime evidence. Aligned raster RGB delta was zero at
  1×/2×; unsnapped negative controls detected changes. Combined production
  smooth camera/zoom/effects/curve/rebase ART-03 remains NOT_RUN.
  [Renderer record](../../Documentation/rebaseline/R3-render-backend-decision.md).

## Preservation and recovery

Fresh post-edit comparison verified 3,959 protected player/source/HUD/shader/
project-setting hashes unchanged. Before subtle tuning and documentation
cleanup, the external checkpoint
`/Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-12_R3_subtle_curve_01a09102`
captured and isolated-restore-tested **4,554 files PASS**. No user saves were
opened, copied or changed. Historical graphics archives remain separate.

## Open acceptance boundaries

- FAIL: configured Compatibility depth/lighting receiver qualification.
- NOT_RUN: production curve owner, far picking, wide foundations, moving
  curve/caster/receiver/raster/rebase combination and complete organic terrain.
- NOT_RUN/Unknown: full art/human acceptance, multiplayer beyond isolated
  localhost groundwork, target-PC stable frame pacing and packaged exports.
- World-art programme: Planned, **0/500 accepted**; provider/model provenance
  Unknown; first-100 human acceptance/skill gate not executed.
- Moosling: historical candidate hashes/selected technical checks do not supply
  fresh visual/human/runtime integration approval.
- Animation reference-register FAIL remains separate from passing active motion
  regression. No unrequested asset repair or promotion occurred.

The existing 37 acceptance IDs are unchanged. R3/M2 and release are not complete.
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

