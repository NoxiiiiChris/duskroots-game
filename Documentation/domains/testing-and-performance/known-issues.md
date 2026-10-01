# Known issues

- `QA-009` — `Planned`, P1: historic workflow over-tested isolated contracts
  without visible runtime progress. The binding 15/45-minute budgets and narrow
  aggregate triggers are documented but not yet exercised by a runtime slice.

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


ART-009 / QA-004 remains `Partially Implemented`: the new combined fixture
adds three raster-equality failures (four checker pixels) on Forward+ and
Compatibility. Projection/near-field/restore passes do not waive them.
[Reproduction and limits](../../archive/rebaseline/R3-combined-curve-raster.md).

| ID | Status | Issue |
|---|---|---|
| QA-005 | Partially Implemented | R0 runtime preservation passes, but the historical animation register has 581 absent files and one main-scene hash mismatch. Resolve before reference-dependent authoring, not by regenerating user art during rebaseline. |
| QA-001 | Partially Implemented | Implemented character/HUD foundations have coverage; remaining new-design behavior has no implementation test coverage. |
| RELEASE-001 | Unknown | Target-PC performance, export and release readiness are unknown. |
| QA-002 | Partially Implemented | R1 preservation and R2 source/input/UI/schema absence, new-save safety and synthetic old-save tests exist; final R2 whole-project gate tracked in handoff. |
| QA-003 | Partially Implemented | Integer hierarchical border/load-order tests exist; chunk-streaming performance and optional noise remain unimplemented. |
| QA-004 | Partially Implemented | GEN-02, ramp/interaction, LIGHT-02/03/04 and local raster/curve candidates have evidence. Compatibility receiver failure remains explicit. Combined camera/effects/curve, terrain/streaming and performance cases remain open, never implied by headless success. |
| QA-006 | Planned | No 500-object catalogue counter, verified Sprite Fusion provenance validator, world-asset pixel QA, duplicate/style-drift suite, shader-motion isolation test or first-100 skill reproduction evidence exists; inherited GPT Image 2.0 records remain item-18 migration input. |
| QA-007 | Implemented | Lost synthetic input was captured in graphics-dpejx5kf while unfocused, with controls enabled/no action lock. Test-owned holds now recover each physics tick; eight release controls and an external interruption pass in final Mobile/Forward+ runs. Earlier failures remain archived; production input/physics unchanged. |
