# Milestones

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../../alpha-plan.md), [AGENTS.md](../../../../AGENTS.md) and
> [CLAUDE.md](../../../../CLAUDE.md) win; index: [archive/README.md](../../README.md).

User-directed deferral (2026-09-12): four checker boundary changes remain
reproducible; independent bit-decoded evidence explains checker classification,
while the upstream GPU precision stage remains Unknown. Final opt-in diagnostics:
532 / original 3 FAIL on each of Forward+ and Compatibility, 155 verified files
each. The separate 24 Compatibility receiver failures remain. No further pixel
investigation; R3 Partially Implemented, full ART-03 NOT_RUN. Independent R4 data
work is authorized by [this decision](../../rebaseline/R3-render-deferral-R4-data-entry.md).
[Exact evidence](../../rebaseline/R3-checker-cause-isolation.md).


R3 combined diagnostic checkpoint (`Partially Implemented`): shared moving
raster/subtle-curve test implemented, raster contract FAIL on both tested
backends. No R3/M2 completion. [Evidence](../../rebaseline/R3-combined-curve-raster.md).

Migration item 6 maps the accepted sprite-driven architecture into these
existing milestones without changing a status: visible characters, creatures,
terrain, structures, props, Rift-energy tools, magic and effects use sprites,
sheets, tiles, decals or masks over retained spatial infrastructure. It does
not implement item 7 skills, item 18 provider migration or item 19 runtime
placement. Future direction-dependent outputs are North/South/East/West only;
normalized diagonal movement resolves by the binding dominant-axis/last-facing
rule, while active quality_v5 eight-direction files remain unchanged.

Migration item 7 documents the later world-asset skill contract without
creating `duskroot-world-assets`. Its W2 entry still requires 100 unique,
technically valid, visually reviewed and human-accepted semantic IDs. The
central adapter is item 8; item 18 owns operational world-asset provider
migration. No W0–W3 or product status changes.

- Asset M0 (`Implemented`): registry/schema, style profile, legacy import,
  operations documentation and active masterprompt.
- Asset M1 (`Implemented`, offline scope): importer/validator, runtime loader,
  Asset Lab review/generator tabs, focused checks and captures at 1280×800 and
  960×600.
- Asset M2/M3 (`Partially Implemented`, optional/paused): a v1 live candidate
  returned all jobs and was rejected; its import exposed a direction parser
  defect. A corrected v2 candidate is user-managed future art work and does not
  block the engineering Goal.
- Product M1 (`Partially Implemented`): Rifthollow sprite pipeline and pivots
  exist, and the active 2D body-rift glow shader plus directional
  quality_v5 idle/walk/run/jump/sprint-jump/sit/sleep/punch presentation is
  `Implemented`; the first sprite-driven Rift-energy tool does not exist. Active
  quality_v5 is the preserved sprite baseline; pixel-art revision is outside
  this Goal.
- R1/M2: preserve the player presentation in the clean world; add the
  curve-/vertex-shader only after coordinate/chunk boundaries are stable.
  Execute the feature-flagged height/bridge/light vertical spike and validate
  `LIGHT-01..04`, `ART-01..03` and `TERRAIN-01..08` before production acceptance
  of the mandatory 2D pixel-art path. The 3D comparison is reference only.
- M6: readable sprite-/sheet-/decal-/mask-based real-time magic and tool
  library with independent spatial interaction contracts.
- R3/M2 curve (`Partially Implemented`): local math and opt-in vertex/sprite
  diagnostic exist. Production moving-focus, broad-foundation, far-picking,
  raster/shadow/effects and hardware gates remain open; no M2 completion.
- M8: visual QA, accessibility and target-hardware profiling.
- Post-R4: validate deterministic low-resolution nearest-filtered world-preview
  globes, shader import/compile, viewport caching/pausing and measured preview
  cost. Preview presentation never replaces the Curve or Overworld renderer.
- Asset W0 (`Planned`, after R3): freeze world pixel/projection, taxonomy,
  provider-independent provenance, directory and shader-animation contracts.
- Asset W1 (`Planned` migration input): accept 100 unique world objects in four
  batches of at most 25 across every category and hard presentation case after
  item 18 moves the provider workflow to Sprite Fusion.
- Asset W2 (`Planned`, gated by W1): create and validate project-local
  `duskroot-world-assets` from the immutable 100-ID/hash reference tranche.
- Asset W3 (`Planned`): reach at least 500 accepted unique object IDs in batches
  of at most 25, without counting frames, variants, duplicates or rejections.

- Post-R4/M2 application shell: real display/audio adapters and existing-menu
  integration under the [shell contract](../../../domains/ui-and-input/decisions.md#2026-09-12--application-shell-contract).
  Preserve menu/logo/Theme/UiScale/typography and pixel-art filtering; no backend
  switch or reopening deferred R3 probes. Audio routing and real device behavior
  precede functional volume UI. Display rollback/Retina and M8 hardware gates
  require actual evidence; no speculative quality settings or shader warmup.
