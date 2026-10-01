# Session-rotation handoff — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

**Writer stopped after this checkpoint.** Outgoing task:
`01a09102-f428-7ba1-9ab4-57c9feb30654`. Rotation requested by coordinator task
`01a07c34-a7cd-7590-9804-3303b459da0d`. No further implementation, R4 or asset
production may start in the outgoing task. The full goal is unfinished, not
marked complete. The existing successor is
`01a095bc-1ea9-7bb0-ad64-3be63937627c` (**Duskroots R3 – frische Fortsetzung**);
it reports its Goal set and remains read-only until this predecessor's final
response and idle state. The append-only
[FINAL rotation entry](../progress/session-handoffs.md) now completes the
required operational handoff. Never create a duplicate successor or run two
writers in this non-Git checkout.

## Current authoritative state

- Implemented: R0 preservation, R1 clean bootstrap/removal, R2 complete old
  inventory/farming removal; active quality_v5 player/body-rift/HQ-v3 baseline.
- Partially Implemented: R3 addressed data, isolated interaction, reference/2D
  render, raster and subtle curve diagnostics. No production curve activation.
- Planned: R4 hierarchical organic world/streaming/rebase; broader M0–M8
  gameplay and complete product acceptance. World-art production is 0/500.
- Blocked qualification: configured Compatibility retains 24 receiver failures.
  Reference-register verification retains 581 missing files + one scene mismatch.
- Unknown/NOT_RUN: full human art acceptance, target hardware, real co-op and
  packaged exports; power-cut/Windows/network-filesystem promotion durability.
- Deprecated: populated valley/fixtures, inventory/shared storage, old farming/
  shared sleep. Active paths removed; provenance/art/history retained.

The 37 acceptance IDs are unchanged. HEIGHT-01/LIGHT-01 remain FAIL; full
ART-03 remains NOT_RUN. Mobile/Forward+ scoped successes are not a backend
decision or complete R3/M2 gate. See [matrix](../architecture-v2-migration-matrix.md),
[backend qualification](R3-render-backend-decision.md) and
[subtle curve](R3-curve-presentation.md).

## Last implementation: CQ-01 publication recovery

The P1 source finding now has an implemented local cooperating-CLI contract:
OS-owned writer lock, hash-bound pending journal, verified immutable runtime
stage, approval metadata before registry commit, retained receipt and exact
retry. No real candidate was promoted. CQ-02–08 remain open; this is not an
atomic multi-file transaction, an authenticated human approval or an
Enterprise/release sign-off. [Contract/evidence](../../asset-pipeline/promotion-recovery.md).

Source changes in this last step:

| File | SHA-256 at handoff |
|---|---|
| tools/pixellab/cli.py | f9c8bc8ee7e4978effa35ac2b2e81cb7696925d932ad9b4183097a1177602e6b |
| tools/pixellab/promotion.py (new) | 1f59614fa26d13e931165f8dc3785551df14227b4012d509624252eac5759b8d |
| tools/pixellab/test_promotion.py (new) | 9b26678ee8f14ac9b87119810db3aeb191e1b620f83e6ebe0f354cd103c39ad2 |
| tools/check.py | 8e27c463189ad1b640d9886ff83cfea55a47ba78a2f0a208ca21b9d0998402af |
| tools/check_asset_pipeline.py | c417ed431bd78e4bfbffde0e1ebf1d5b47ee6409c81c296c4948b78101baaf60 |

Documentation synchronized: asset-pipeline README/import/operations/recovery,
CQ audit and issue register; project-state current/capabilities/risks/integrations/
validation/issues/milestones; testing domain; progress/development/validation/
milestone/changelog and this handoff. Prior step also weakened the diagnostic
curve and consolidated five mixed current-state pages; their old bodies remain
in the [Deprecated archive](../../../Project_Knowledge/project-state/history/2026-09-12/README.md).

## Executed checks, with exact scope

- `python3 tools/check_asset_pipeline.py`: 26 Python tests, 62 Godot asset checks
  and Asset Lab smoke PASS; predates the last source-change-before-commit test.
- `python3 tools/check.py`: completed exit 0, **6,149 Godot checks + 26 Python
  tests**, editor import/Asset Lab smoke PASS. Its Python subprocess loaded
  before the final source guard/test addition. Logs: `artifacts/pixellab-unit.log`
  and named Godot suite logs under `artifacts/`.
- Final focused `python3 -m unittest tools/pixellab/test_promotion.py -q`:
  **18 tests PASS in 9.333 seconds**, including final guard; tool execution
  session 41920. This focused output is in task history, not falsely presented
  as a newly archived full-run log. The earlier suites are 9 existing + 17
  promotion tests; final source now contains 9 + 18 = 27 Python tests.
- Fault cases include actual child-process exit after registry commit and OS
  lock recovery, twelve before/after write cases, rename/cleanup failure,
  source/registry/runtime changes, identity/activation mismatch and symlink
  rejection. All mutations use synthetic temporary repositories, no live assets.
- Fresh comparison: **3,962 protected source/runtime/HUD/shader/project and
  registry/style hashes unchanged**. No production journal or lock exists.
- Prior curve evidence retained: focused 76 PASS on each renderer; full Mobile
  422 PASS with 107 verified files. No new GPU run in the CQ-01 step.

NOT_RUN: final combined 27-test aggregate, Windows locking, power loss/network
filesystem, a real promotion, new graphical/soak tests, target hardware,
multiplayer/export. No user save was opened/copied/changed.

## Recovery / single-writer conditions

Pre-edit CLI and both runner files are under
`/Users/christiandreger/Desktop/Duskroot_Backups/cq01-promotion-20260912.JcfpML/`.
New helper/test are separate additions. Earlier 4,554-file capture plus isolated
restore is at
`/Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-12_R3_subtle_curve_01a09102`.
It predates subtle tuning and the documentation consolidation. Neither is
permission to overwrite this whole checkout. Compare hashes/diffs first.

All known check handles in this outgoing turn are terminal (11776 aggregate,
89079 asset check, 41920 final focused check). Sol audit agent finished read-only.
There is no known background implementation or active GPU run to restart.

## Exactly next smallest step (successor only)

1. Confirm outgoing task is idle and the successor is the sole writer; read
   root AGENTS/current handoff and verify the five source hashes above. If they
   differ, inspect intervening work rather than overwriting or assuming staleness.
2. Run **`python3 tools/check.py` once** on the final files, expecting 27 Python
   tests and 6,149 Godot checks, and preserve its actual result. This closes the
   current final-combined-check gap; do not begin another implementation first.

After that evidence is reconciled, the next smallest R3 package is the serial
full-spike qualification of the subtle profile on Forward+ and Compatibility,
as specified with entry/exit criteria in the FINAL rotation entry. Keep known
receiver failures distinct from new regressions and CQ-06 output-provenance
limitations explicit. CQ-02–08 remain later open work. No R4/art production or
production renderer switch is authorized by that qualification package.

Finalization process inspection found no Godot/check/promotion/snapshot process.
All owned handles were already terminal. After the final handoff response this
predecessor has no active operation and performs no further file mutations.
