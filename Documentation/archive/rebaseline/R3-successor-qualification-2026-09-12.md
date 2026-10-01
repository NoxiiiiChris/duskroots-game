# R3 successor qualification — 2026-09-12

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Partially Implemented`; R3 remains partial, R4 Planned.
Writer: `01a095bc-1ea9-7bb0-ad64-3be63937627c`.

## Entry and final combined regression

Predecessor `01a09102-f428-7ba1-9ab4-57c9feb30654` completed its final handoff,
was observed idle and was then archived by coordinator 01a07c34. The final
handoff records its old Goal blocked and forbids automatic continuation. The
coordinator explicitly released sole writer ownership. No repository mutation
or tests occurred before the predecessor terminal/Goal-stop evidence.

All five source hashes in the predecessor checkpoint matched current files.
`python3 tools/check.py` completed exit 0: **27 Python tests in 30.068 s,
6,149 Godot checks**, editor import and Asset Lab smoke PASS. This includes
the final CQ-01 source-change guard and closes only the final-combined gap.

Complete stdout/stderr and 78 preserved previous logs:
`/Users/christiandreger/Desktop/Duskroot_Backups/r3-successor-entry-20260912-151232/`.
The new run is `final-combined.log`; `prior-logs.json` binds older logs.
`source-before-graphics.json` records 4,118 current source/art hashes from the
prior checkpoint's existing game paths plus six current tool files.

No gameplay, renderer, asset, save or test source was edited. No live promotion,
network provider call, human acceptance, target-hardware or export check.
Scoped preload/call-site audit finds render-spike, curve and raster helper
consumers only in test scripts; no source was deleted. No subagents or art skills.

## Next bounded qualification

Forward+ completed: **422 checks / 0 failures, exit 0**, Godot 4.5.2,
Metal / Apple M4. Attempt `artifacts/rebaseline/R3/graphics-d6el9x3w`: all
107 capture hashes verified, production_activation=false. Profile .0006/8/64/1.5;
maximum marker error 0.179756 px. Native spatial-2D curved capture visually
inspected: continuous diagnostic coverage, no exposed plane edge. No human art
approval. Prior transient output was moved intact to external backup before
launch, so the source output directory did not exist at start; execution was
serial under exclusive ownership.

Compatibility completed: **422 checks / 24 failures, exit 1**, Godot 4.5.2,
OpenGL3 / Apple M4. Attempt `artifacts/rebaseline/R3/graphics-76nrwxpf`: all
107 capture hashes verified. The 24 failure labels exactly match historical
`graphics-jqz5bvwp`; no other ERROR lines. Curved capture visually inspected,
continuous diagnostic coverage/no exposed rim; no human or production approval.
Its transient source directory also did not exist at run start. Both runs were
serial; each report confirms backend, subtle profile and no production activation. Prior mtime-only capture ownership limitation CQ-06 remains.
Known Compatibility receiver failures are not waived. No production backend
switch, full ART-03 closure or R4/asset gate release is implied.

## Final verification and scope

Both runs record 724 traversal samples, zero floor misses and eight injected
held-input interruptions recovered. Exact metrics are retained in external
`qualification-summary.json`. Both curve marker maxima are 0.179756 px.
4,118 source/art/tool hashes match the pre-graphics manifest, zero changes.
No gameplay, production settings, assets or test-source edits were made.

Three independently reviewable verification slices are complete: final
aggregate, Forward+ qualification and Compatibility qualification. This task
rotates before implementing another package. R3 remains Partially Implemented;
HEIGHT-01/LIGHT-01 FAIL and full ART-03 NOT_RUN remain unchanged.

Next smallest R3 work: add an isolated combined moving-raster/subtle-curve
probe, beginning with the existing projection and curve helpers. Current
`test_render_spike.gd` invokes PixelProbe and CurveProbe separately; the pixel
probe is ambient-only, while the curve probe uses a fixed camera. Establish
a measured CPU/GPU position, near-field collision and restoration contract
with fixed negative controls before extending it. Keep production camera,
backend, lighting, assets and world composition unchanged. Smooth zoom, shadows,
post-process, rebase, far picking and human acceptance stay open unless actually
measured. Do not claim full ART-03 from this bounded next increment.

Final documentation check: 14 changed Markdown files, 158 local
links, zero missing targets; exactly 37 unique unchanged acceptance IDs.
All 4118 source/art/tool hashes unchanged. External `final-verification.json`
retains the machine-readable result. No operations remain active.

Bounded Goal complete; sole successor created: `01a095c8-20e6-7db0-8eed-cd25bd390592`.
All file bookkeeping is complete. This predecessor performs no further tests
or repository writes after this final handoff.
