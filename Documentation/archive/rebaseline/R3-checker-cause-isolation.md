# R3 checker cause isolation — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

2026-09-12 user-authorized exception: the R3 checker and Compatibility receiver
risks are deferred and remain unaccepted. Independent content-free R4 data
engineering may proceed; R3 remains Partially Implemented and R4 is Planned.
No further checker investigation in this path; no production renderer/art
activation. [Decision and exact R4 entry/exit](R3-render-deferral-R4-data-entry.md).


Status: `Partially Implemented`. The four original pixel changes are traced to
GPU `logical_xz` values crossing integer checker boundaries. Their precise
upstream GPU transform/raster arithmetic remains `Unknown`; no repair or R3
acceptance is claimed. Full ART-03 remains NOT_RUN. R4/world art stay Planned,
0/500. HEIGHT-01/LIGHT-01 and all 37 acceptance IDs are unchanged.

## Entry and preservation

Writer `01a095d5-7db7-7c31-af16-bc3ffc586959` remained read-only until predecessor
`01a095c8-20e6-7db0-8eed-cd25bd390592` final turn
`01a095c8-2231-76d3-954b-ce2db3a364b0` completed and coordinator
`01a07c34-a7cd-7590-9804-3303b459da0d` confirmed its completed bounded Goal,
no operations and external archival. Only then was a new rotation-scoped Goal
set. No concurrent writer, subagent, asset generation or user-save access.

Five predecessor final source hashes and 25/25/131 archived evidence hashes
were verified before editing. External checkpoint:
`/Users/christiandreger/Desktop/Duskroot_Backups/r3-checker-cause-20260912-153858/`.
It contains 34 hash-verified selective copies and a 24,204-file source/art/tool
manifest (broader than the predecessor's manifest). Restore only reviewed
individual files. The unchanged original failing helper, offsets and thresholds
remain in [the combined contract](R3-combined-curve-raster.md).

## Test-owned instrumentation

New `game/tests/render_spike_checker_diagnostic.gd` (+ engine UID) extends the
combined probe. It executes the entire original 18-offset case first, unchanged,
then instruments only its temporary terrain material. The original shader file,
projection module, fixture/player/physics and every production asset are intact.
The vertex function and declarations are copied exactly into an in-memory
shader; the additional fragment output transports float32 bits of `logical_xz`.

Six RGB captures encode the two coordinates as hexadecimal nibbles. Each nibble
uses a separated colour level; a 256-pixel ramp checks all 16 levels in each
channel, and three independent samples must reproduce two known float32 bit
patterns exactly. This transport encoding is separate from the original
1/255 raster acceptance threshold, which is unchanged. Values are decoded at
the three recorded baseline coordinates, for the baseline and all nine snapped
poses, both flat and curved: 60 coordinate pairs per backend. The original raw
nine frames and negative controls also still run.

Actual camera origin, basis, projection, serialized pose bytes, camera rays and
nearby original indexed mesh triangles are recorded. Two separate interventions
reuse exact stored poses for offsets 0 and 6, while retaining the original
failed captures and assertions. Instrumentation restores the original shader,
flat state and pixels bitwise.

Explicit runner: `python3 tools/check_graphics.py --phase R3 --suite
checker_diagnostic --rendering-method forward_plus` (or `gl_compatibility`).
The diagnostic suite is excluded from `--suite all`; ordinary curve, combined
and full-spike routes keep their existing contracts. Only the focused test
runner preloads this helper; no production caller exists.

## Observed causal chain

Both backends produce the same decoded values at the four changed occurrences:

| Offset / baseline pixel | Coordinate before | Coordinate after | Integer boundary |
|---|---:|---:|---:|
| 0 / (641,256) | z = -12.9999418258667 | z = -13.0000514984131 | -13 |
| 6 / (641,256) | z = -12.9999418258667 | z = -13.0000514984131 | -13 |
| 8 / (530,290) | x = 0.999987363815308 | x = 1.00002706050873 | 1 |
| 8 / (893,448) | x = 14.9999761581421 | x = 15.0000438690186 | 15 |

Independent PNG replay confirms that `mod(floor(x)+floor(z),2)` flips exactly
at these four occurrences, matching the full-image difference scan, with no
extra mismatch among the monitored coordinates. The flat control does not
cross a checker boundary at any monitored point in any snapped pose. This is
not a claim that the entire flat image was qualified at all offsets.

Every snapped pose retains the same actual basis and projection matrix.
Nominal zero offset 0 nevertheless changes camera origin by approximately
(0, 1.9073486e-6, 9.5367432e-7) metres. Offsets 6 and 7 differ in camera Z by
one float32 step (~9.5367432e-7 m), despite representing the same integer screen
shift. Reusing the baseline pose for 0 and the stored passing pose 7 for 6
produces zero changed pixels over the original full comparison interior.
These are causal controls, not replacements for those failing original cases.

A double-precision ray/triangle reference from actual camera matrices and mesh
triangles predicts much smaller logical movement (~1e-6 m) and no checker
crossing at these four occurrences; GPU varying changes reach ~1e-4 m. For
example, baseline/offset-0 CPU z is -12.9999976425 / -12.9999985997, versus the
GPU values above. The CPU model is explicitly not an emulator of float32
vertex operations, driver matrix arithmetic or hardware subpixel setup.

Thus the visible failure is a discontinuous checker classification of
slightly different interpolated logical coordinates, triggered in part by
nonidentical nominally raster-equivalent camera poses. Curve deformation puts
these samples close to cell boundaries. Lighting, marker centroid, collision,
semantic state and restoration failures do not explain these four pixels.
Attribution to a particular GPU precision stage or Godot/driver defect is still
unproved. No tolerance, mask, offset selection or production change is justified.

## Retained attempts

All attempts are immutable under `artifacts/rebaseline/R3/`:

| Attempt | Scope | Outcome |
|---|---|---|
| graphics-x0xoq1aw | Initial diagnostic load | Parse FAIL; explicit Vector2i type missing, owned child terminated; source/log retained. |
| graphics-jsvxjebt | Forward+, first byte transport | 207 checks / original 3 FAIL, 89 evidence files. |
| graphics-8hmsg77n | Forward+, mesh/pose controls | 212 / original 3 FAIL, 91 files. |
| graphics-2i3zae_w | Compatibility, first byte transport | 212 / 6 FAIL: original 3 plus 3 transport-calibration failures; coordinate decode is not accepted. |
| graphics-eg8t2cjt | Compatibility, calibrated nibble transport | 532 / original 3 FAIL, 155 verified files. |
| graphics-pgm4dtfp | Forward+, final identical source | 532 / original 3 FAIL, 155 verified files. |

The failed Compatibility byte encoding mapped low values incorrectly (e.g.
6→0 and 31→29). Nibble transport plus its complete level calibration fixes
only that instrumentation defect. All attempts and intermediate source copies
remain retained. No original raster threshold changed.

[Independent replay](../../../artifacts/rebaseline/R3/checker-cause-20260912/verify_evidence.py)
checks archive hashes, independently decodes PNG float bits, scans every
original snapped image over the unchanged interior, verifies the exact four
coordinates, checks parity against actual colours and verifies pose controls
and restoration. [Result](../../../artifacts/rebaseline/R3/checker-cause-20260912/verification.json).
The read-only script uses the locally installed Pillow; no dependency was added.
[Double-precision reference](../../../artifacts/rebaseline/R3/checker-cause-20260912/analyze_rays.py)
and [results](../../../artifacts/rebaseline/R3/checker-cause-20260912/cpu-ray-triangle.json)
retain the model and its exact inputs; they are supplementary numerical evidence.

## Deferred next boundary

The user explicitly stopped further checker diagnosis. No further vertex/clip,
backend, threshold or repair experiments are scheduled. The unresolved GPU
precision stage stays Unknown. Continue only the independent R4 pure-data
package under [the authorized exception](R3-render-deferral-R4-data-entry.md),
after the mandatory single-writer rotation.

Full expanded spike/backend repetition, Mobile, smooth follow/zoom, moving curve
focus, light/shadow/post-process, rebase, far picking, wide foundations,
hardware, multiplayer/export and human art review remain NOT_RUN in this task.
The previous 24 Compatibility receiver errors and CQ-06 mtime-only output
ownership remain separate. Every graphics attempt here was serial with an
absent transient output directory; prior transient results were preserved.

Final aggregate: `python3 tools/check.py` exit 0, 6,149 Godot / 27 Python
PASS, import and Asset Lab smoke PASS. The 78 previous root aggregate logs were
copied and hashed before the run; full output is external `aggregate.log`.
Headless success does not waive any GPU failure. No further regression run is
needed for the following documentation-only deferral/rotation synchronization.
