# Code quality and dead-code audit — 2026-09-12

Status: review `Implemented`; remediation `Partially Implemented`. Requested parallel model:
**GPT-5.6 Sol**. The agent performed a bounded read-only first-party source
review; the primary agent rechecked the principal code paths. No audit finding
below was fixed, no active asset promoted, and no source file deleted in this
documentation cleanup. No P0 found in this scope; no Enterprise/release approval.

Subsequent implementation: **CQ-01 local recovery contract Implemented**;
[journal/locking, injected failures and process-exit evidence](../asset-pipeline/promotion-recovery.md).
The original findings table below is retained as the audit snapshot. CQ-02–08
remain open; power-cut/Windows/network-filesystem qualification is not inferred.

Evidence: static source/call-chain inspection. No fault-injection, fresh save
I/O, malformed-registry runtime reproduction, performance or visual testing by
the audit agent. Separate curve/aggregate runs do not validate these failure
paths. Stable acceptance IDs are unchanged; CQ labels below are local findings.

## Prioritized findings

| Finding | Severity | Source and consequence | Minimal follow-up / regression |
|---|---|---|---|
| CQ-01 | P1 | [command_promote](../../tools/pixellab/cli.py) copies runtime frames, publishes registry, then updates candidate status without a multi-file transaction. A mid-sequence failure can orphan runtime output or publish an approved registry while the candidate stays staging; existing-directory guard blocks a simple retry. | Stage and verify the complete publication, define recoverable commit/idempotency; inject failures at each persistent mutation. |
| CQ-02 | P2 | [Asset Lab promote_selected](../../game/scripts/assets/asset_lab.gd) uses the generic reviewer `asset-lab`; [promotion_review](../../tools/pixellab/cli.py) persists that identity. UI acknowledgements are not named human provenance. | Require explicit reviewer identity and reviewed candidate hashes; reject empty/generic attribution and verify persisted metadata. No claim that current approved art is thereby retroactively invalid. |
| CQ-03 | P2 | [SaveSystem.save_game](../../game/scripts/persistence/save_system.gd) rotates verified backups before final primary rename. On final failure the old primary remains, but backup generations may already differ. Individual atomic renames do not make all generations transactional. | Define recovery-generation semantics or recoverable transaction; inject final-rename failure and compare every generation. The existing “previous save retained” claim is valid for the primary, not proof that all files are unchanged. |
| CQ-04 | P2 | [AssetRegistry.data/registered_entry](../../game/scripts/assets/asset_registry.gd) return references to the shared mutable registry cache. A consumer can mutate subsequent lookups without validation. | Return defensive/read-only projections with an intentional cost model; mutate returned nested data and assert independent later lookups remain unchanged. No actual corrupting consumer observed. |
| CQ-05 | P2 | [AssetContract.registry_errors](../../game/scripts/assets/asset_contract.gd) passes each entry to a Dictionary-typed function before checking that entry's type. Malformed JSON entries may cause a script type error instead of controlled validation failure. | Validate Variant types at each boundary; null/array/string/number entries must return errors without engine errors. Runtime reproduction still NOT_RUN. |
| CQ-06 | P2 | [check_graphics.py](../../tools/check_graphics.py) uses mtime >= attempt start for freshness. Future-dated stale output can qualify; only motion/spike require a named graphical report. | Bind suite outputs to unique attempt/run identity and required files; negative tests for future-dated stale files, missing reports and missing captures. Existing hash verification proves archived bytes, not run ownership on its own. |
| CQ-07 | P2 coverage gap | [test_runtime_stability.gd](../../game/tests/test_runtime_stability.gd) is not in [check.py](../../tools/check.py). A green aggregate contains no fresh 60-second Character/HUD soak. A separate soak is legitimate if explicit. | Document/run as an independent gate or add a dedicated bounded runner; verify expected suite/marker registration. Historical soak remains historical. |
| CQ-08 | P3 diagnostic only | [RenderSpike.configure](../../game/scripts/world/render_spike.gd) appends objects incrementally; failure after a prior object leaves a partial tree, and the nonempty guard prevents retry. | Prevalidate/build off-tree then publish, or safely roll back owned nodes. Inject a malformed middle input and verify empty state/retry. Production WorldRoot does not call this spike. |

## Dead-code and readability classification

- `duskroot_hud_frame.gd`: no production/script/scene/test/tool consumer found
  by path, UID or class-name inspection. Retained as a **Deprecated candidate**,
  not removed. The active HUD uses HQ-v3 components; its art README's conflicting
  “current floating HUD” section is reclassified as historical.
- `DuskrootSession.request_id`: initialized/reset in production, only observed
  by tests; no current request sequencing responsibility. Candidate for a
  narrow source/test cleanup, not an excuse to remove future transport contracts.
- Player tool/sleep entry points, DuskrootTransport, hidden authoring rig and
  R3 class-name types are **not classified dead**: explicit contracts, tests or
  authoring/future milestones retain them. No speculative deletion.
- Highest maintainability value is clarifying publication/ownership/error
  contracts above. Broad file splitting, formatting and new abstraction layers
  are not justified solely by an “Enterprise Level” request.

## Documentation remediation performed

Five mixed current-state pages were replaced with concise current status and
linked evidence; old bodies are retained in the
[Deprecated archive](../../Project_Knowledge/project-state/history/2026-09-12/README.md).
Root/HUD navigation now distinguishes removed gameplay from preserved art and
active quality_v5 from rejected generated candidates. Weak local curve direction
is synchronized with the paper, master prompt and executable Goal.

Scope is current navigation, not exhaustive archival deletion. Remaining
historical phase logs and failed attempts are intentionally retained. Current
results and unexecuted gates belong in
[validation](../../Project_Knowledge/project-state/history/2026-10-06/06-validation-status.md).
