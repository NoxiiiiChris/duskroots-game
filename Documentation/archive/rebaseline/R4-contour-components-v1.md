# R4 bounded contour component membership v1 — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented` for bounded patch membership. Entry and semantics were
frozen as Planned before source edits.
R3/R4 remain `Partially Implemented`.

## Entry, source scope and exit

Writer `01a0963f-2f72-7450-9632-c60311920cc7` verified completed predecessor
01a0960f FINAL. Coordinator 01a07c34 confirmed complete Goal, terminal operations
and external archival. The subsequent Application-Shell documentation writer
01a09623 also completed/closed its Goal and was externally archived before
explicit sole-writer release. Its 30 document changes are authorized baseline.
The independent animation task was confirmed completed/idle; it is never
contacted here. Passive inspection shows only prior user editor PID 7826.
Any new foreign mutation reinstates read-only waiting for coordinator release.

Mandatory bootstrap, latest FINAL/status/issues/logs, world-generation/building/
testing domains and actual WorldAddress/Surface/TileDescriptor/SurfaceConnector
contracts and callers were read. Data/ has no conductor. No subagent is needed.
Own bounded Goal was set after the current baseline was verified and secured.
Checkpoint: `/Users/christiandreger/Desktop/Duskroot_Backups/r4-components-20260912-175113/`:
25,918 unchanged predecessor entries, 18 matching R4 source hashes, 134 verified
selective before copies and all 37 acceptance rows. Recovery is individual-file
only; never whole-checkout restore or access to protected user saves.

Source scope: new `game/scripts/world/terrain_contour_components.gd`, new
`game/tests/test_terrain_contour_components.gd`, their engine UIDs and one suite
registration in `tools/check.py`. Freeze all four existing v1 contracts,
implementations and independent goldens. No runtime/production consumer.

Exit: independent complete integer/Fraction/SHA256 output goldens with nonempty
single/multiple components, seams/corners/negative/far/extreme addresses;
permutation/reconstruction/domain and mutation isolation; strict hostile input
rejection; focused and necessary aggregate regression; caller/preservation
audit and synchronized domain/issues/progress/milestone/validation/global/FINAL.
Rotate after this one package. Successor creation is outside Goal completion.

## Frozen contract: r4-components-v1

Version 1, factory snapshots through the frozen incidence factory.
Identity = SHA256(`r4-components-v1|` + incidence identity).
`membership(patch)` accepts exactly ONE canonical incidence-v1 envelope from
that factory. The accepted cells remain singleton, horizontal/vertical pair or
full 2x2 only. No new source samples, neighbor halo or chunk generation.

Check exact outer keys and strict contract/version/identity first. Reconstruct
once with existing `Incidence.assemble(patch.cells)`: at most four existing
connectivity cell calls, with the frozen at-most-65-vertex closed-border adapter.
Compare every supplied field recursively against the bounded expected structure
using the frozen incidence exact predicate. Reject types, excess/missing keys,
noncanonical array order, duplicate/dangling/forged observations or references,
mixed identity and any inconsistent source. Dictionary key insertion order is
irrelevant. Invalid input returns `{}` without partial publication.

Output keys: `contract`, `version`, `identity`, `source`, `components`.
`source` is the entire validated incidence envelope, unchanged and fresh,
including all cells, owners, corners, edges, segments, points, contexts and
unresolved observations. Empty segment sets produce `components: []`, retaining
all observations. No equality/coincident point becomes a segment.

Components are the equivalence classes of existing segment keys under shared
existing endpoint incidence, within this patch only. Each segment occurs once;
no new segment, connection, diagonal or endpoint is inferred. Each component:

- `key`: SHA256(component identity + `|` + source.patch_key + `|` + its
  lexically sorted segment keys joined by `|`);
- `segment_keys`: existing segment keys, unique and lexical;
- `point_keys`: union of their existing endpoints, unique and lexical;
- `cell_keys`: existing segment owner addresses, unique and lexical;
- `context_point_keys`: those point keys having at least one source context
  slot with a status other than `regular`, unique and lexical.

Components sort lexically by `key`. IDs are patch-scoped membership identities,
not global persistent contour IDs; changing patch coverage changes the key even
if the segment members remain equal. No global float coordinates enter identity.

Context slots stay in source order (negative then positive). `patch_boundary`,
`domain_boundary`, `equality_unresolved` and `saddle_unresolved` retain their
existing meaning. Context point references expose incomplete/unresolved context,
never contour ends. Unresolved observations with no regular endpoint remain in
source.unresolved without invented component membership. No closure/termination,
path order, orientation, curve geometry or saddle/equality resolution is emitted.

## Acceptance limits

SurfaceConnector is travel; this module neither creates connectors nor changes
Surface, TileDescriptor, WorldChunkState or any readiness state. No production
renderer, geometry/collision/navigation, streaming/rebase/save, entities,
resources/inventory, assets, animation or Application-Shell runtime work.
Shell runtime stays Planned post-R4/M2. Data tests do not prove unsampled bilinear
interiors, slopes/water, organic visuals, production worker/load/save behavior,
multiplayer, hardware/export or visual/human acceptance.
All 37 acceptance rows stay unchanged: full GEN-01/03,TERRAIN-02,ART-03 NOT_RUN;
HEIGHT-01/LIGHT-01 FAIL. Four checker pixels and 24 receiver failures remain
deferred, without probes or repair. World art Planned 0/500, Moosling M4;
CQ-02–08/CQ-06 and Application-Shell risks remain independent.

## Validation, attempts and preservation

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

## Next smallest package and rotation

Separately versioned bounded two-patch component composition over exactly two
nonoverlapping, side-adjacent full 2x2 patches (combined 4x2 or 2x4, eight cells
maximum). Consume the existing validated components-v1 envelopes and existing
endpoint keys only. Before edits define exact pair validation, canonical input/
output identity/order, ownership and interface-context reconciliation; preserve
both complete input sources without rewriting patch_boundary observations.
Reject overlap/gaps/diagonal contact/mixed identities/forged references. No
queries outside those eight supplied cells and no implicit halo. Join existing
members through shared existing endpoints only; retain equality/saddle and
remaining boundary uncertainty, with no global closure/termination or geometry.
Independent nonempty seam joins and distinct components, negative/far/extreme,
permutation/reconstruction/isolation/hostile-input tests, scoped backup,
regression/caller/preservation audit and synchronized documentation are required.
No production attachment, renderer, streaming/rebase/save, travel, assets,
entities/resources/inventory, animation or Application-Shell runtime.

Successor must wait for this writer's completed FINAL, complete bounded Goal,
terminal own operations and coordinator-confirmed external archival after FINAL
and fresh sole-writer release. Then verify current baseline and set its own Goal.
A foreign mutation reinstates read-only waiting; independent animation work is
never contacted, interrupted or attributed to R4. Follow the unchanged
[rotation protocol](../session-rotation-protocol.md).

## Final static checkpoint

38 synchronized documents, 427 local links, zero missing targets; all 37
acceptance rows unchanged. All 22 final R4 source/UID/runner hashes and 25,922
post-test source/art/tool/skill entries verified. No Shell contract lines removed.
All owned import/focused/aggregate operations are terminal. Implementation,
validation and documentation scope is achieved; successor creation follows
Goal closure and is outside its completion criteria. External archival must
follow the completed FINAL turn.
