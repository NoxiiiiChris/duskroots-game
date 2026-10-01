# R3 combined moving raster / subtle curve — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

2026-09-12 user-authorized exception: the R3 checker and Compatibility receiver
risks are deferred and remain unaccepted. Independent content-free R4 data
engineering may proceed; R3 remains Partially Implemented and R4 is Planned.
No further checker investigation in this path; no production renderer/art
activation. [Decision and exact R4 entry/exit](R3-render-deferral-R4-data-entry.md).


Status: `Partially Implemented`. The isolated shared GPU probe is implemented;
its fixed raster-equality contract is **FAIL**, not accepted production behavior.
Full ART-03 stays NOT_RUN. R3 remains partial; R4 and world art (0/500) Planned.

## Ownership and entry

Writer `01a095c8-20e6-7db0-8eed-cd25bd390592` observed predecessor
`01a095bc-1ea9-7bb0-ad64-3be63937627c` final confirmation turn
`01a095c9-18a1-7d22-a8ce-2d88bd948559` completed. Coordinator confirmed its
completed bounded Goal, idle state, external archival and no active operation.
No repository mutation or test preceded this gate. New rotation-scoped Goal
was then created. The earlier interrupted predecessor turn was not treated as
final confirmation. No subagents, generation, vendor calls or user-save access.

All 4,118 source/art/tool hashes in the preceding checkpoint and both prior
107-file graphics archives matched before editing. Verified selective backup:
`/Users/christiandreger/Desktop/Duskroot_Backups/r3-combined-20260912-152515/`.
It contains 35 copied files with `backup-hashes.json` and `source-before.json`.
Restore only reviewed individual files; never restore the entire checkout.

## Source-derived contract

`render_spike_pixel_probe.gd` previously moved a raster camera over planar
objects; `render_spike_curve_probe.gd` used a fixed camera over curved terrain.
The new `game/tests/render_spike_curve_raster_probe.gd` subclasses only the
curve test fixture, reusing its existing diagnostic terrain shader, sprite
packages, original player and physical floor. It runs from the focused
`test_curve_graphics.gd -- --combined-raster` route and the complete graphical
`test_render_spike.gd`. Headless reports the combined case NOT_RUN.

The local curve focus is **fixed at zero**. Camera focus moves; this is not a
moving curve-focus owner. At 960×640, native 32 PPM and integer zoom 1, the
camera size is 20 m. The isometric RIGHT/UP/TOWARD basis, snapped focus and
camera pose come directly from `WorldPixelProjection`. Camera requests use the
same nine positive/negative diagonal offsets as the existing planar probe.
Both raw and snapped branches yield 18 settled captures in the same curved
world. There is one static diagnostic sun with shadows disabled, not a lighting
qualification sweep. Animated player visibility is suppressed for exact image
comparisons; its unchanged physics remains active.

The existing CPU and GPU drop equation is:

```text
drop = min(1.5, 0.0006 * max(0, min(length((point-focus).xz),64)-8)^2)
visual_point = logical_point - UP_WORLD * drop
expected_marker = camera.unproject_position(visual_point)
```

The marker is the existing shader's logical (0,0,-18) red disc: drop 0.06 m.
Thresholds were fixed before graphics execution and were not relaxed:

- Red centroid includes at least 8 pixels and differs from CPU projection by
  at most 0.35 px in baseline and every raw/snapped frame.
- Snapped screen displacement differs from integer pixels by less than 0.005.
- After the expected integer translation, zero pixels may differ by more than
  1/255 + 0.00001 in any RGB channel. Same 16px disocclusion border as the planar
  test; 564,224 pixels compared per frame, without hiding terrain/sprite edges.
- Collider/root/shape identities and transforms and independent addressed
  interaction state remain exactly unchanged. A real near-field floor ray
  retains its RID and position; original player remains on floor within 0.03 m
  and within the curve's exactly flat region.
- Camera return restores curved pixels bitwise; disabling curve restores
  initial flat pixels and camera transform exactly. Repeated round-trip must
  reproduce flat bytes, collision and semantic state again.

Fixed negative controls: raw fractional-camera images must have nonzero pixel
changes; the actual flat capture must fail the same curved-marker 0.35px test;
an intentionally wrong CPU curve focus (0,0,-8) must also fail that threshold.
No production shader, camera, backend, input, physics or art is changed.

## Attempts and observed failures

All attempts are retained under `artifacts/rebaseline/R3/`:

| Attempt | Backend / scope | Result |
|---|---|---|
| graphics-dbcy9io8 | Forward+, initial load | FAIL: alias Projection collided with a Godot builtin type; waiting child terminated, no captures. Failed source retained externally. |
| graphics-nv7flunt | Forward+, focused combined | 136 checks / 3 failures, 25 evidence files |
| graphics-14n8tsxs | Compatibility, focused combined | 136 checks / same 3 failures, 25 evidence files |
| graphics-_fufcrm0 | Forward+, complete spike | 558 checks / same 3 failures, 131 evidence files |

The corrected alias is `PixelProjection`; no numeric threshold changed.
Both actual GPU runs fail snapped offsets 0, 6 and 8 with 1, 1 and 2 changed
pixels respectively. Six other snapped positions pass. Maximum red-marker
error is 0.186384 px. Disabled-curve error is 1.621414 px; wrong-CPU-focus error
is 1.558390 px. Raw control has 74,132 changed-pixel occurrences on Forward+
and 74,118 on Compatibility. All collision, near-field and restoration checks
pass. These passes do not waive the raster failure.

Independent PNG inspection of Forward+ locates the changes at baseline
(641,256) for offsets 0/6 and (530,290), (893,448) for offset 8. The colours
alternate between the diagnostic checker cells, with maximum 27/255 channel
difference. Exact coordinates/RGB pairs are in external
`first-gpu-differences.json`. Native curved capture was visually inspected;
these are diagnostic bakes and checker terrain, not accepted pixel art.

Reported snapped offsets include (-0.000005,-0.000003) for the nominal zero
shift. Float camera/projection and interpolated checker-boundary sensitivity
is a plausible explanation, **not yet an isolated root cause**. Do not mask
the pixels, change offsets, increase the tolerance or change production code
to manufacture a PASS.

## Integration, regression and next boundary

Complete Forward+ spike: **558 checks / exactly the same three failures**, exit
1. No additional ERROR labels; 724 traversal samples, zero floor misses, eight
injected holds recovered, zero external input losses. All 131 capture/report
hashes verified. Both focused attempts have 25 verified files each.

`python3 tools/check.py`: **exit 0, 6,149 Godot / 27 Python PASS**, editor import
and Asset Lab smoke PASS. Its headless combined case explicitly says NOT_RUN;
this green aggregate does not contradict or waive the GPU failure. Complete
output is external `aggregate.log`; 78 preceding logs were preserved before
execution. Full expanded Compatibility and Mobile combined runs were not run:
focused Compatibility already reproduces the defect, and the prior complete
Compatibility result remains 422 checks / 24 known receiver failures. Do not
invent a measured expanded Compatibility total.

Call-site audit: only the focused test runner and graphical spike preload/run
the new helper; normal gameplay has no consumer. Source changes are the new
probe and its engine-generated UID, the two test runners and the graphics-suite
registration. No source deletion, original helper/module/shader/asset change.
Of the 4,118 prior manifest entries, 4,116 are unchanged; the two intentional
changes are test_render_spike.gd and tools/check_graphics.py. The focused
runner is separately covered by the verified selective backup. Exact final
five-file hashes are external `final-source-hashes.json`.

Existing known Compatibility
receiver failures remain separate from these newly measured shared-fixture
raster failures. CQ-06 general mtime-only ownership remains open; runs here
are serial with an absent transient destination at start and retained attempts.

Next bounded work is a test-only cause isolation of the saved checker-boundary
failure, keeping the original failing case and fixed thresholds. First compare
effective camera poses/projection and flat-versus-curved checker interpolation
at those exact pixels. Any proposed repair requires its own measured evidence;
no production camera/shader activation is authorized by this record.

Production smooth follow/zoom, moving local curve focus, lighting/shadow
sweeps, post-process, rebase, far picking, broad foundations, real multiplayer,
target hardware, exports and human approval remain untested. HEIGHT-01 and
LIGHT-01 remain FAIL. All 37 existing acceptance IDs are retained.

Final documentation/preservation audit: 20 changed Markdown files, 185 local
links, zero missing targets; 37 unique unchanged acceptance IDs; all five final
source hashes verified. New test UID is unique among test UID files.
External `final-verification.json` retains the audit. No Godot/check process
remains active. No regression rerun is needed after documentation-only edits.
