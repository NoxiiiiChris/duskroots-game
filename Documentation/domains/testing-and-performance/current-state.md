# Current testing state — 2026-09-12

`QA-009` is `Partially Implemented`: the 15-minute focused-slice budget,
45-minute full-phase budget, narrow aggregate triggers and visible-result gate
are now canonical documentation. Operational proof begins with the next R4
visible-world slice. Entity/Moosling/Slime tests are `NOT_RUN` and their runtime
systems remain `Planned`.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Archived contract and evidence](../../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

User-directed deferral (2026-09-12): four checker boundary changes remain
reproducible; independent bit-decoded evidence explains checker classification,
while the upstream GPU precision stage remains Unknown. Final opt-in diagnostics:
532 / original 3 FAIL on each of Forward+ and Compatibility, 155 verified files
each. The separate 24 Compatibility receiver failures remain. No further pixel
investigation; R3 Partially Implemented, full ART-03 NOT_RUN. Independent R4 data
work is authorized by [this decision](../../archive/rebaseline/R3-render-deferral-R4-data-entry.md).
[Exact evidence](../../archive/rebaseline/R3-checker-cause-isolation.md).


Combined moving raster/subtle-curve fixture: **FAIL**, 136 checks / 3 raster
failures on both Forward+ and Compatibility. Full Forward+ spike: 558 checks /
those same 3 failures, no additional errors. Fixed marker, negative-control,
near-field collision and exact restoration checks pass; four checker pixels
violate the unchanged raster contract. No production activation or full ART-03
closure. [Exact attempts and next diagnostic](../../archive/rebaseline/R3-combined-curve-raster.md).

Successor subtle-profile full spikes: Forward+ 422 PASS; Compatibility 422
checks / same 24 receiver failures. Each has 107 verified capture hashes.
[2026-09-12 qualification](../../archive/rebaseline/R3-successor-qualification-2026-09-12.md).

Status: `Partially Implemented`. Current results and exact attempts are owned
by [STATE.md](../../../STATE.md); the log up to 2026-10-04 is the
[former validation page](../../../Project_Knowledge/project-state/history/2026-10-06/06-validation-status.md).
Dated smaller totals belong to phase/progress records, not competing “latest”
paragraphs in this page. Superseded duplicate chronology was removed on
2026-09-12; its pre-edit copy remains in the verified external checkpoint.

## Executed scope

- Latest aggregate:136,420 Godot/27 Python PASS; Envelope5,922/0 included.
  Focused1 compile FAIL and Audit1 helper false positive retained with authorized
  one-line source correction and callable-audit correction. No retry beyond those
  explicitly authorized. [Envelope evidence](../../archive/rebaseline/R4-chunk-generation-request-envelope-v1.md).

- Previous Transition aggregate:123,658 Godot/27 Python PASS, import/Asset Lab smoke;
  includes9,402 Transition checks. Focused1 PASS9.980s, no failed own run/retry.
  One necessary aggregate 415.539s; unchanged90s/Suite.
  [Exact transition evidence](../../archive/rebaseline/R4-chunk-request-transition-plan-v1.md).

- Previous Batch aggregate:114,256 Godot/27 Python PASS, import/Asset Lab smoke;
  includes11,977 Batch checks. Focused3 PASS2.435s; one failed Focused1 and
  bounded Diagnostic2 retained, WORLD-008 correction remains Planned.
  [Exact batch evidence](../../archive/rebaseline/R4-chunk-request-batch-plan-v1.md).

- Previous StreamingPlan aggregate: 102,279 Godot/27 Python PASS, import/Asset Lab smoke,
  including29,478 streaming-plan checks. Focused3 PASS1.213s; initial Focused1
  and authorized Diagnostic2 FAILs remain retained as new test-oracle evidence.
  [Exact streaming results](../../archive/rebaseline/R4-chunk-streaming-plan-v1.md).

- Previous Region aggregate: 72,801 Godot / 27 Python PASS, editor import/Asset Lab smoke.
  Includes 15,067 RegionDescriptor, 8,871 MacroRegion, 21,842 two-start-counts, 9,270 two-start, 6,165 hop-distance, 1,495 adjacency, 1,130 four-patch, 1,124 composition, 608 components, unchanged 371 incidence, 364 connectivity, 228 contour and 117 hierarchy checks; exit 0.
  [Fresh Region evidence](../../archive/rebaseline/R4-region-v1-decision.md).
  Earlier MacroRegion focused failures remain in its frozen contract.
  Also includes 124 curve, 209 projection and 96 headless spike checks. GPU cases
  remain explicitly NOT_RUN under headless.
- Subtle curve: 76 focused graphical checks PASS each under Mobile, Forward+
  and Compatibility; complete Mobile and fresh Forward+ spikes 422 PASS.
  Fresh complete Compatibility spike: 422 checks / same 24 receiver failures,
  no additional errors; 107 verified capture hashes per successor run.
- R0/R1/R2 preservation, clean-shell/absence, minimal schema and player/HUD
  graphical gates have separate [phase evidence](../../archive/rebaseline/R2-no-inventory.md).
- R3 typed data, addressed interaction, planar shadow/roof and explicit raster
  candidates have bounded automated/GPU evidence; no production integration
  acceptance follows from these diagnostics.

## Evidence and missing gates

The [Sol source audit](../../audits/2026-09-12-code-quality.md) is static-only.
Subsequent CQ-01 promotion fault/retry/process-exit tests now pass; backup and
malformed-registry/cache isolation cases remain unexecuted. The graphics runner currently uses mtime freshness,
not a unique run identity. Hashes verify captured bytes, not ownership alone.
The existing 60-second runtime-stability test is a separate gate, absent from
the aggregate; historical soak results are not a fresh soak.

The animation reference register still fails 582 entries (581 missing and one
scene mismatch), separate from passing active quality_v5 motion regression.
No unrequested authoring/repair/promotion is implied.

Full combined curve/raster/shadow/post-process/rebase and production picking,
organic terrain, human art acceptance, real co-op, target hardware and exports
remain NOT_RUN/Unknown as specified in the
[37-ID matrix](../../archive/architecture-v2-migration-matrix.md) (archived). World-art production
remains Planned, 0/500 accepted, provider/model provenance Unknown.
