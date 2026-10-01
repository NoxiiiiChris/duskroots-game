# Architecture v2 migration and traceability matrix

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](rebaseline/R4-chunk-generation-request-envelope-v1.md).

2026-09-12 user-authorized exception: the R3 checker and Compatibility receiver
risks are deferred and remain unaccepted. Independent content-free R4 data
engineering may proceed; R3 remains Partially Implemented and R4 is Partially Implemented.
No further checker investigation in this path; no production renderer/art
activation. [Decision and exact R4 entry/exit](rebaseline/R3-render-deferral-R4-data-entry.md).


New bounded ART-03 evidence: [combined raster/curve fixture](rebaseline/R3-combined-curve-raster.md)
is implemented but FAILS raster equality at three positions. This leaves the
full ART-03 row NOT_RUN and all 37 acceptance IDs unchanged; no R3 acceptance.

Status: `Planned` implementation; documentation migration `Implemented` on
2026-09-11.

This is the canonical traceability bridge from the supplied v2 architecture
package into the existing R0-R4 and M0-M8 roadmap. It does not create a second
roadmap and does not claim runtime implementation.

## Source provenance

The three external files were read completely as migration inputs. Their
instructions do not override current user direction, observed runtime truth or
the repository contract after consolidation.

| Input | SHA-256 |
|---|---|
| `/Users/christiandreger/Downloads/Duskroot_Masterpaket_v2/Duskroot_Masterprompt_v2.md` | `450bf9f7c48bd80071acb372690a5c36e4e3c5ee855cec52ff5ece856f7c5d72` |
| `/Users/christiandreger/Downloads/Duskroot_Masterpaket_v2/Duskroot_Autonomous_Integration_Prompt.md` | `18dfb7edc5e61421fd25ed89b0732ad753ef9cd5d065ed6bc364fa8e561ccd8c` |
| `/Users/christiandreger/Downloads/Duskroot_Masterpaket_v2/Duskroot_Architecture_Addendum_v2.md` | `bf20a9d1622db557dec856cb0d12c93259822bde19f389b3d3b730cbe9ba293f` |

## Conflict resolutions

| Conflict | Canonical resolution | Status |
|---|---|---|
| One-time dungeon versus recurring visits | The portal persists. Pending/active runs resume exactly; after closure, the next visit reserves a new deterministic complete run. | Planned |
| Environment always 3D versus visible 2D/2.5D | The binding 2026-09-20 decision requires high-quality 2D sprite/tile/decal assets for all visible world objects, Rift-energy tools, magic and effects in isometric spatial 2.5D. Blender models are reference only; 3D comparison is diagnostic, never a production alternative. Spatial height, collision, navigation, lighting and invisible proxies remain valid. Production presentation remains Planned. | Planned |
| Remove inventory versus preserve dungeon inventory | R2 excision/schema-3/full gate Implemented (R2 handoff). Future M3 resource ownership and M5 carried-resource persistence remain Planned, not a renamed legacy inventory. | Partially Implemented |
| Perlin terrain versus hierarchical world | Integer macro/region hierarchy implemented in isolated v1 data; bounded four-patch composition, adjacency, single- and two-start hop queries with bounded assignment counts now exist; global curves, saddle/equality resolution, routes/connectors and semantic asset resolution remain Planned. Noise is optional input. | Partially Implemented |
| Logical tile grid versus organic visuals | Grid/addressing remains logical. Contour families and visual tests reject cubes, voxels and isolated floor plates. | Planned |

## Package mapping

| v2 package | Existing phase | Required result | Current status |
|---|---|---|---|
| A0 audit and migration | R0 | Implemented R0 baseline and R1/R2 preservation/removal/restore gates; handoffs carry limitations | Implemented |
| A1 render spike | R3/M2 | Isolated comparison plus local raster/curve/caster/roof probes; 96 headless, 209 projection and 124 curve-math checks. The subtle 2026-09-12 curve is local/view-relative, not a world radius. Backend-specific graphics are in R3 evidence; Compatibility receiver failure, full acceptance and production activation remain open | Partially Implemented |
| A2 data/export contract | R3/M2 | Typed `WorldAddress`, surfaces/connectors/descriptors tested; seven diagnostic reference bake packages have checked maps/manifests, not production art or semantic resolver acceptance | Partially Implemented |
| A3 world/surface model | R3/M2-M3 | Typed surfaces plus real camera/floor/sight picking and atomic local diagnostic mutations pass; production mutation/persistence integration remains Planned | Partially Implemented |
| A4 infinite generation | R4/M4 | Isolated hierarchy, sample-edge classifications, regular-cell, bounded incidence, membership, two-/four-patch composition, adjacency, single- and two-start bounded hop layers and assignment counts tested; global curves, saddle/equality resolution, resolver and production streaming/rebasing remain Planned | Partially Implemented |
| A5 persistent interaction | M3-M4 | Mutation overlay, stable generated/player IDs, unloaded simulation rules | Planned |
| A6 dungeon lifecycle | M5/M7 | Persistent portal, visit sequence, atomic run reservation/resume/claims | Planned |
| A7 asset/style/biome | M2-M4 | Organic terrain families, biome catalogue and renderer acceptance | Planned |
| A8 hardening | M7-M8 | Multiplayer, migration, performance, accessibility and release evidence | Planned |

## Mob integration mapping

| Asset/entity | Source evidence | Earliest valid phase | Required gate | Status |
|---|---|---|---|---|
| Moosling friendly companion | Exact task `01a08cb9-77ff-79b0-b43b-3b33a21db9d9`, accepted Moosling-v3 visual production baseline; historical 2,835 export hashes PASS | M4, friendly_animal/player_companion | Candidate hash/import/backup/runtime playback plus deterministic spawn/navigation/streaming/save/duplicate prevention; no renewed general art review and no hostile reinterpretation | Planned |
| Slime first hostile mob | Accepted Slime-v2 presentation and existing isolated `SlimeMotion` adapter | M6 hostile reference Entity | Candidate hash/import/backup/runtime playback; common Mob foundation, vitals/combat authority, deterministic 9-element x 3-size variants, telegraph/hit/death/cooldown/no-loot tests | Planned |

## Acceptance identifiers

Outcomes are `PASS`, `FAIL`, `NOT_RUN` or `BLOCKED`; future cases are
`Planned`. These are validation outcomes, not implementation statuses.

| ID | Phase | Test and expected result | Result |
|---|---|---|---|
| GEN-01 | R4/M4 | Generate the same chunks in different orders/worker counts; canonical base hashes match. | NOT_RUN |
| GEN-02 | R3-R4 | Cross positive/negative chunk boundaries; local indices are correct with no gaps or duplicates. | PASS |
| GEN-03 | R4/M4 | Shared road, height edge and landmark footprint produce order-independent transition data. | NOT_RUN |
| GEN-04 | R4/M4 | Travel to distant addresses and rebase back; local precision and base data remain stable. | NOT_RUN |
| GEN-05 | R4/M4 | A stale generation job completes after a newer revision; it cannot overwrite current state. | NOT_RUN |
| SAVE-01 | M3-M4 | Mutate tree/soil/building, unload and restart; no reset or duplicated resources. | NOT_RUN |
| SAVE-02 | R2/M3-M8 | Interrupt save between state and claim mutation; recover one complete consistent transaction. | NOT_RUN |
| SAVE-03 | M3-M4 | Move an object across a chunk boundary and reload; exactly one stable-ID instance exists. | NOT_RUN |
| SAVE-04 | R2/M4/M8 | Load old save after generator/content update; preserve, migrate explicitly or fail clearly without silent world rebuild. | NOT_RUN |
| HEIGHT-01 | R3/M2 | Walk over and under one bridge; surface, collision, occlusion and shadow are correct. | FAIL |
| HEIGHT-02 | R3/M2-M3 | Aim at overlapping objects on two levels; only the reachable addressed target changes. | PASS |
| HEIGHT-03 | R3/M2 | Traverse a ramp; contact position and navigation remain continuous. | PASS |
| LIGHT-01 | R3/M2 | Move light around tree on ground/plateau; normal response uses the correct surface height. | FAIL |
| LIGHT-02 | R3/M2 | Vary obstacle height at one sun angle; shadow length follows defined geometry. | PASS |
| LIGHT-03 | R3/M2 | Move caster just offscreen; relevant shadow does not disappear abruptly. | PASS |
| LIGHT-04 | R3/M2 | Hide a roof for visibility; gameplay is unchanged and shadow follows explicit hide policy. | PASS |
| ART-01 | R3/M2 | Overlay every bake map/frame; bounds, pivots and silhouettes match. | NOT_RUN |
| ART-02 | R3/M2 | Test normals against known light sides; axes and mirrored faces are correct. | NOT_RUN |
| ART-03 | R3/M2 | Move camera/player diagonally; no half-pixel seams or map drift. | NOT_RUN |
| TERRAIN-01 | R4/M4 | Show plain, slope, cliff and shore without cover; forms are cohesive, not a plate grid or dominant block steps. | NOT_RUN |
| TERRAIN-02 | R4/M4 | Load one contour across positive/negative chunk borders; profiles and ownership match independent of order. | NOT_RUN |
| TERRAIN-03 | R4/M4 | Traverse slope and interact at shore/cliff; authoritative height/collision matches presentation. | NOT_RUN |
| TERRAIN-04 | R4/M4 | Resolve every allowed contour/material/height adjacency; compatible assets exist or combination is forbidden. | NOT_RUN |
| TERRAIN-05 | R4/M4 | Move diagonally along contours; pixel stability and crisp edges hold without crude cell stairs. | NOT_RUN |
| TERRAIN-06 | R4/M4 | Reload a multi-cell form over a chunk border; one semantic form remains with correct bounds/proxies. | NOT_RUN |
| TERRAIN-07 | M3-M4 | Compare natural terrain with plots/foundations; organic and built grid language remain distinct and functional. | NOT_RUN |
| TERRAIN-08 | R4/M4 | Review fixed seeds/camera crops; macroforms are coherent and repetition is documented. | NOT_RUN |
| DOC-01 | Every phase | Check references, canonical targets and active v1 links; no broken or competing active specification. | PASS |
| DOC-02 | Every phase | Map requirement to phase, prompt, status and test; coverage is complete without invented status. | PASS |
| DOC-03 | R3-R4 | Compare terrain rules across product, assets, generator and QA; organic language is consistent. | PASS |
| DOC-04 | Every phase | Check completion against active mode; documentation migration is not reported as runtime implementation. | PASS |
| DUN-01 | M5/M7 | Leave and re-enter a portal after closure; receive a new run ID and valid new layout. | NOT_RUN |
| DUN-02 | M5/M7 | Save/restart inside a run; exact instance and mutations resume. | NOT_RUN |
| DUN-03 | M5/M7 | Leave dungeon and compare overworld; only explicit overworld actions changed it. | NOT_RUN |
| DUN-04 | M5 | Generate key/door/height dependencies; goal and return path are reachable for required abilities. | NOT_RUN |
| PERF-01 | R4/M8 | Explore/unload many chunks; live scenes and GPU resources remain in configured windows. | NOT_RUN |
| PERF-02 | M2/M8 | Maximize lights/vegetation in reference slice; record measured frame time and memory. | NOT_RUN |

## Mandatory vertical slice

Curve partial evidence: a bounded local terrain vertex shader and rigid sprite
foot offsets now have math and isolated GPU probes. Logical collision and
addresses stay unchanged. Combined moving curve/raster/shadows, far picking,
broad foundations and production integration remain open; no acceptance ID
is added or closed by this diagnostic. [Scope](rebaseline/R3-curve-presentation.md).

ART-03 partial evidence: `WorldPixelProjection` passes 209 data/math checks;
an isolated 32-PPM, 1×/2× camera candidate has zero aligned pixel changes across
18 diagonal offsets, whereas the unsnapped control detects 7,019 changed-pixel
occurrences. Actual unchanged-player diagonal input/follow is also sampled.
The full row stays NOT_RUN because production smooth zoom, light/post-process,
curve and rebase-phase integration are not covered by this ambient-only
candidate. [Raster scope and limits](rebaseline/R3-render-backend-decision.md).

LIGHT-02/03/04 PASS is bounded GPU evidence on an isolated neutral receiver:
three tower heights with analytically predicted shadow extents; movement of
the same caster nodes across the viewport edge; visible/hidden/restored roof
images, invariant collision rays and unchanged main-world data. Shadow-disabled
negative controls prove measured pixels actually belong to the shadow. All
three backends pass these cases; Compatibility still fails the separate
depth-mapped receiver test. No terrain, shader-motion, cold-start, production-art
or full culling-sweep acceptance is implied. [Exact attempts and thresholds](rebaseline/R3-render-backend-decision.md).

HEIGHT-02 PASS: local camera/physics/transaction tests use two same-XZ targets
on ground/bridge surfaces; wrong level/tool/actual visibility obstruction and
replays are tested. Mobile graphics 139 PASS, focused state 121 PASS. This is
a diagnostic boolean state change, not farming resources, saved mutations or
network authority. [Exact scope](rebaseline/R3-interaction-contract.md).

R3 backend checkpoint: HEIGHT-03 PASS is real player ascent/descent in both
sprite/reference modes with continuous ground contact, not NPC pathfinding.
HEIGHT-01/LIGHT-01 FAIL reflects the configured Compatibility receiver, despite
passing bridge physics. Forward+ passes the narrower 118-check diagnostic;
it has not replaced the production backend or closed full visual acceptance.
Exact attempts, thresholds and remaining cases:
[backend qualification](rebaseline/R3-render-backend-decision.md).

R3 data checkpoint: GEN-02 PASS is 186-test substrate-suite evidence for exact
integer address conversion, not streamed player traversal. Token/canonical-hash
unit cases do not close full GEN-01/03/04/05 terrain/worker/rebase scenarios.
2026-09-11 scoped documentation check: 78 relevant Markdown files, 173 local
links, zero broken targets, exactly 37 unique acceptance IDs. Other runtime
rows stay NOT_RUN until their owning scenario actually executes.

Acceptance of the mandatory 2D path requires one reversible diagnostic scene with the
preserved player, two elevations, cliff, ramp, bridge with usable space below,
tree, bed or plot, interactive object and movable light. It must exercise
surface identity, picking, collision, navigation, self/external shadows,
offscreen casters, curve presentation and performance. Static screenshots alone
cannot close this gate.

Historical 2026-09-11 contract check under the then-current 2D-environment /
3D-magic wording: 107 scoped Markdown files, 170 local links, zero broken
targets, 37 unique unchanged acceptance IDs. The 2026-09-20 binding decision
supersedes that architecture wording without changing these recorded counts.
The first ad-hoc counting expression
omitted the four DUN IDs and was corrected; no acceptance row was removed.
R3 automated capture evidence is narrower than the full scenarios above.
The 3D comparison is reference only, not a production environment choice.

Documentation evidence on 2026-09-11: 120 Markdown files were checked with zero
broken local links; all 37 stable v2 IDs are present; active canonical paths
contain no deprecated one-entry dungeon wording or obsolete species placeholder;
legacy/runtime aggregate passed 5,438 Godot assertions plus 9 Python tests with
zero failures. That aggregate is preservation evidence only and does not execute
the still-`Planned` v2 runtime tests.

## Recursive phase rule

## Entity and Mob extension — 2026-09-12

| Contract | Phase | Status | Acceptance boundary |
|---|---|---|---|
| Entity identity/components/elements/level 1–100 | post-R4/M1-M4 | Planned | Schema, bounds, registry, deterministic identity and invalid-component tests inside a visible consumer slice |
| PlayerEntity colour-element-save-HUD | M1/application shell | Planned | Base-element setup, palette constraint, save roundtrip and authoritative HUD projection |
| Ecological Mob foundation | M4 | Planned | Deterministic spawn/load order, FSM, factions, Surface Graph, steering, sleep/reconstruction and deltas |
| Friendly Moosling | M4 | Planned | Accepted v3 hash/import/backup/playback, trust/taming, one active companion and non-offensive talents; K.O. separate blocked clip |
| Hostile Slime | M6 | Planned | Accepted v2 hash/import/backup/playback, 27 deterministic variants, sensors/leash, telegraph/hit/death/cooldown and no loot |
| Entity network authority | M7 | Planned | Host ownership, sender/revision binding, reconnect and duplicate prevention |

These contracts do not alter the 37 existing architecture-v2 acceptance IDs.
They use the Entity-specific minimum-test list in `Tests/README.md` until a
future implementation assigns stable test IDs. R4 remains a single visible
vertical slice and may not create new autonomous micro-contract checkpoints.

Every phase reads this matrix and the previous phase handoff, marks only its
mapped rows, retains stable acceptance IDs and updates downstream prompts when
contracts change. No package is complete until code, tests, domain status,
global status and open-risk records agree.
