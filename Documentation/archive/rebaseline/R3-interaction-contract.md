# R3 — addressed two-level interaction

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Partially Implemented`. The local diagnostic transaction and real
camera/physics adapter are Implemented. Production farming/building, resource
ownership, persistence and multiplayer integration remain Planned.

## Implemented boundary

- `WorldMutationIntent` accepts only request ID, target ID, exact WorldAddress,
  expected target revision, the diagnostic `set_enabled` verb and a boolean.
  It cannot supply actor identity/position, tool ownership or visibility.
- `WorldInteractionState` owns copied target records, target/world revisions
  and bounded actor-scoped replay results. Registration is capped at 128
  targets; replay storage at 64 entries total. No signal, await or external
  side effect occurs inside validation/commit.
- The trusted adapter supplies grounded actor position, registered ready floor
  surface, selected diagnostic tool and an actual actor-to-target visibility
  ray. It first resolves the camera ray to the collider-bound stable target.
- Before publication, validate exact target address, revision, world/surface,
  finite cell-local offset, height, range, tool and visibility. A rejection
  changes neither target nor world state. Successful retries within the replay
  window return the original result; conflicting payloads reject. Evicted old
  requests still reject on stale target revision.
- Integer addresses are subtracted before converting local distances to float.
  The same range test works near the ±(2^40−1) chunk boundary.
- Renderer feedback derives from committed state: a tint on the existing
  reference sprite/material. No sprite pixels, player physics or colliders are
  modified by the transaction.

The two objects share X/Z `(4,-3)` and differ only in floor surface/elevation
(`ground`, 0 m; `bridge`, 3 m). Their overlapping footprints have distinct
camera picks and authority records. They are added only inside the explicit
render test, after traversal/light probes. A temporary invisible obstacle
tests a blocked actor visibility ray while the camera can still pick the
target; it is removed before captures. Nothing is placed in normal startup.

## Evidence

`test_world_interaction.gd`: 121 focused checks PASS. Includes malformed/type/
extra-field inputs, wrong level/height/address, range/tool/visibility rejects,
unchanged state, same-actor replay, changed-payload conflict, actor isolation,
stale revision, copied outputs, registry/replay bounds, revision exhaustion
and distant-address interaction.

`test_render_spike.gd`: Mobile/Metal real graphics PASS, 139 checks, 27 fresh
files in `artifacts/rebaseline/R3/graphics-r964n1t2`. Both reference/sprite modes
pick separate upper/lower objects; a ground actor cannot mutate the upper
record, missing tool and actual sight obstruction reject, valid clicks change
only the addressed level, and replay cannot double-commit. Four interaction
captures show committed tint feedback. Upper/lower sprite captures were
directly reviewed. The graphical report contains final authority records.
The headless suite carries the same physics/transaction cases without visual
or GPU equivalence claims.

Fresh aggregate after registration: 9 Python / 5,808 Godot checks, import and
Asset Lab smoke PASS. The spike contributes 88 headless checks and the new
state suite 121. All 3,959 selected R0 preservation hashes remain unchanged,
including player/HUD/source/runtime/shaders and project.godot. Screen actions
are invoked programmatically through the adapter; the normal InputMap and
mouse-punch route are not repurposed. No full manual play acceptance implied.

## Deliberate limits and next work

- This is one local authority in a test fixture, not authenticated M7 clients
  or a persistent mutation service. The API trusts adapter context; exposing
  those fields as network payload would violate the contract.
- `spike_probe` is an explicitly diagnostic tool capability, not an implemented
  energy tool or a substitute for its required 3D geometry/shader/gameplay.
- Interaction is on the same ready surface, within 0.25 m floor-height
  difference and at most 5 m configured range (default 3 m). Cross-surface
  connector reach/navigation policy is future M3 work.
- There is no JSON/network wire decoder, saved replay ledger, mutation overlay,
  generation/streaming binding, claim/resource consumption or new inventory.
  No perpetual idempotency guarantee is inferred from a bounded local cache.
- Production backend qualification, remaining lighting/camera/curve/performance
  cases, target hardware, multiplayer, export and final pixel-art acceptance
  remain open. Compatibility's receiver failure is unchanged.

## Changes and recovery

New: `game/scripts/world/world_mutation_intent.gd`, `world_interaction_state.gd`
and `game/tests/test_world_interaction.gd`. Modified: isolated render adapter,
sprite shader tint, render test and aggregate registration in `tools/check.py`.
No normal app/input route uses the probe. Existing R3 backend checkpoint
snapshot precedes this slice; recovery must preserve newer unrelated work and
remove new paths only after checking their callers. No protected save opened.

Phase owner: [R3 handoff](R3-world-substrate.md).
