# R3 local curve presentation diagnostic

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Latest combined diagnostic: [moving raster / subtle curve](R3-combined-curve-raster.md)
now runs in one test fixture. Its raster contract FAILS: three positions/four
changed checker pixels on both tested backends. Marker projection, collision
and exact restoration pass. The older separate probes below do not close this
newly executed case; full ART-03 remains NOT_RUN.

Status: `Partially Implemented`. Local math, terrain vertex deformation and
rigid sprite/reference displacement are `Implemented` in an opt-in test
fixture. Production presentation, far picking and complete M2 qualification
remain `Planned`; production performance is `Unknown`.

## Current subtle profile — 2026-09-12

The user rejected the strong, unnatural small-planet appearance. The new
`subtle_default()` candidate uses strength **0.0006**, flat radius **8 m**,
radius limit **64 m** and maximum drop **1.5 m**. At 18 m from local focus,
drop is **0.06 m**, versus the old stress profile's 1.44 m (24× smaller);
at 32 m it is 0.3456 m. Profile limits are local presentation bounds, never
world extents. Translating focus/points together does not increase deformation;
actual moving-focus/rebase ownership is still not integrated.

The diagnostic plane grows from 48 m to 128 m with 255 subdivisions per axis,
covering the measured view without exposing a small finite rim. It is not the
production world or a generation limit. The existing 107 stress/negative math
tests remain and 17 subtle-default tests bring the focused suite to 124 PASS.
No production app, camera, player art, user save or backend setting changed.

Fresh aggregate: **6,149 Godot / 9 Python PASS**, editor import and Asset Lab
smoke PASS. New focused `--suite curve` graphics, Godot 4.5.2 / Apple M4:

| Backend | Attempt under artifacts/rebaseline/R3 | Result |
|---|---|---|
| Mobile / Metal | graphics-0ca2af5i | 76 PASS |
| Forward+ / Metal | graphics-mt7n00i8 | 76 PASS |
| Compatibility / OpenGL | graphics-2hs7y8le | 76 PASS |

All 10 archived files per attempt match their recorded SHA-256. Marker error
is at most 0.179756 px against a tightened 0.35 px tolerance. The curved-minus-
flat displacement must lie between 0.5 and 1.5 px, detecting a disabled weak
effect. Eight edge probes per mode reject an exposed black rim. Exact visual
restore and collider invariance still pass. A Mobile curved image was inspected
for reduced deformation/view coverage; no final pixel-art or human approval.

The complete Mobile spike `graphics-q9iabr0y` also passes **422 checks** with
the subtle profile; all 107 archived files match their recorded hashes. This
is the integrated diagnostic, not production activation. Successor complete
Forward+ `graphics-d6el9x3w` now passes 422 checks; Compatibility
`graphics-76nrwxpf` completes 422 with the same 24 receiver failures. All
107 capture hashes verified per run, curve marker error <=0.179756 px.
[Fresh scope](R3-successor-qualification-2026-09-12.md).

The focused suite does not include the full spike's known 24 Compatibility
receiver failures. Earlier strong-profile results below remain historical
technical evidence, not acceptance of that rejected art direction. The
[source audit](../../audits/2026-09-12-code-quality.md) records the runner's mtime-
only freshness limitation; hashing proves bytes, not an independent run identity.

Before tuning/docs cleanup, **4,554 files** were captured and isolated-restore
tested PASS at
`/Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-12_R3_subtle_curve_01a09102`.
It preserves the previous strong-profile implementation and documents.

## Scope, ownership and limits

The paper/master/Goal require a locally traversable world with a shader-bent
horizon, not a physical sphere. `CurvePresentationSystem` owns only a validated
local presentation profile. It does not receive or persist WorldAddress,
generation data, gameplay, save, network or authority state. Normal startup
has no consumer. No player, camera, active art or post-process was changed.
The user-confirmed real-3D Rift-tool/magic exception remains binding.

The diagnostic displacement is:

```text
d = min(length((point - focus).xz), radius_limit)
drop = min(max_drop, strength * max(0, d - flat_radius)^2)
visual_point = logical_point - (0, drop, 0)
```

Inputs reject coercions, nonfinite values and out-of-range parameters. Strength
is 0–0.1; flat radius 5–32 m; radius limit is greater than the flat radius and
at most 128 m; maximum drop 0–32 m. Local point/focus lengths must be at most
8,192 m; projection/inverse reject out-of-range outputs. Zero strength or drop
is identity. Moving focus and point together preserves the displacement; this
is a math property, **not integrated origin-rebasing evidence**.

`spike_curve_terrain.gdshader` deforms actual vertices of a subdivided neutral
128 m plane and corrects normals using the deformation Jacobian. Its checker
and red measurement marker are diagnostics, not accepted organic terrain or
production pixel art. The capped profile has a derivative discontinuity at
its outer cap; no smooth production-horizon claim is made.

`render_spike.gd.set_curve` copies/validates a whole profile and every object
drop before changing presentation. Its identity-transform fixture is explicit;
unsupported parent/root transforms are rejected. Visible sprites retain their
silhouette via a rigid foot-anchor vertex offset; fragment depth and lighting
positions receive the same offset. Reference geometry/invisible shadow proxies
receive the same translation. Collision roots, shapes and IDs remain logical.
Null profile restores the flat fixture without reconstructing any object.

The historical stress profile used strength 0.01, flat radius 6 m, radius limit 48 m and
maximum drop 8 m. Its logical terrain marker at (0, 0, -18) rendered 1.44 m
lower; the current subtle profile renders it only 0.06 m lower. The original
player stays in the flat near field with real physics.
The diagnostic sun has shadows disabled: the existing independent caster tests
still run, but curved shadow-caster/receiver qualification is **not inferred**.

## Verification contract

- 124 focused math/negative checks: input bounds, flat/zero identity,
  symmetry, caps, inverse, normal finite differences and translation invariance.
- GPU reports compare the red terrain-marker centroid against the CPU-projected
  point within a fixed 0.35 px tolerance, in both reference and sprite modes.
- Seven fixed 3×3 far/near sprite-interior RGB probes compare rendered reference
  and sprite views with the existing 16/255 channel tolerance.
- Flat → curved → restored → repeated-restored captures test actual visual
  change and exact environment restoration. Animated player visibility is
  disabled only for environment equality; its physics stays active.
- Actual far floor rays, collider/shape RIDs/transforms, a separate semantic
  snapshot and the main-world state remain unchanged. Invalid profiles/focus
  reject without partial visual changes. Headless records GPU cases `NOT_RUN`.

## Historical strong-profile attempts and input-harness diagnosis

Pre-subtle-profile `python3 tools/check.py`: 6,132 Godot checks and 9 Python tests
PASS, including editor import and Asset Lab smoke. Named logs include
`artifacts/curve-presentation-tests.log` (107),
`artifacts/render-spike-tests.log` (96) and
`artifacts/world-pixel-projection-tests.log` (209). GPU curve cases explicitly
remain `NOT_RUN` in the headless report; the graphical evidence below is separate.

The strengthened Forward+ / Metal / Apple M4 run
`artifacts/rebaseline/R3/graphics-2t5bh3g8` passes 396 checks. Its maximum
terrain-marker centroid error is 0.110779 px; the seven sprite/reference
interior probes have maximum RGB-channel error 0.003486. Both environment
restorations are bitwise exact. The earlier Mobile `graphics-eagzsg9f`
passes 386 checks but predates the seven interior/initial-flat equality tests;
do not treat that earlier result as the strengthened suite.

Compatibility attempt `graphics-l8cfjmjz` completed 396 checks with 26
failures: 24 known uncurved light/height receiver failures plus two reference
ramp-up destination/elevation failures. The character retained floor contact
but stopped at (-6.000012, 2.36107, 0.355257); the later sprite-mode ramp walk
passed. The curve cases passed. The cause of this isolated traversal stall is
`Unknown`, not attributed to curve or focus loss without evidence. The test
now records bounded missing-action/control/window-focus telemetry during
traversal. No movement physics, input semantics or tolerance was changed.

The subsequent Mobile `graphics-wbnnmhta` completed 396 checks with four
spatial-mode ramp destination/elevation failures (ramp-up and ramp-down),
also without floor misses; all curve, pixel and lighting probes passed. That
process had loaded the test before telemetry was added. The traversal issue
is therefore not Compatibility-specific. Preserve both attempts; a repeated
PASS alone does not establish the root cause of the intermittent stall.

The telemetry run `graphics-dpejx5kf` then reproduced a reference ramp-up
stall: from tick 4 onward both owned actions (`move_right`, `move_up`) were
absent for 236 ticks, with controls enabled, no action lock, an unfocused
window and zero floor misses. Godot 4.5.2's macOS
[window delegate](https://github.com/godotengine/godot/blob/4.5.2-stable/platform/macos/godot_window_delegate.mm#L314)
explicitly clears pressed events on losing key-window status. This supports
the diagnosed one-shot test-input loss; it does not identify who/what caused
the focus event, nor retroactively instrument the earlier failures.

The test now reasserts only its owned held actions each physics tick; the
player and production input route are unchanged. Each of the eight walks
includes an explicit synthetic release/recovery control and still must reach
its original destination/elevation with uninterrupted ground contact. Reports
separate injected controls from observed external action losses. The pixel
follow test similarly maintains its owned hold. Eight additional assertions
bring the full graphical suite to 404 and the headless spike to 96 checks.

Final Mobile `graphics-4sfvwlwl` and Forward+ `graphics-mwta_bc6` each pass
404 checks with 724 traversal samples and zero floor misses. Forward+ also
observed/recovered one non-injected missing-input tick while still completing
all walks; Mobile observed none. Both pass all eight explicit release controls.
This is fresh test-harness recovery evidence, not a change to game input rules.

Final Compatibility `graphics-jqz5bvwp` completes 404 checks with exactly the
24 known uncurved light/height receiver failures and no other engine/test
errors. It also records 724 traversal samples, zero floor misses, all release
controls passed, and all curve cases passed. Final runs each archive 106 PNGs
plus `graphical.json`; all 107 hashes per run verified. The maximum marker
error across backends is 0.110779 px; maximum curve-interior RGB difference is
0.003922, below the fixed 16/255 tolerance. The complete Compatibility spike
remains `FAIL`, not accepted because its new curve subcases pass.

Final Forward+ flat/curved sprite images and the earlier player/reference
comparisons were inspected visually. This is sampled diagnostic review, not
complete motion review, human pixel-art acceptance or target-hardware proof.

## Remaining boundaries

Far physical colliders intentionally differ from their curved visible position.
Point inversion alone is not camera-ray picking: presentation proxy/ray
resolution and authority validation still need an explicit adapter. Near-field
safety assumes the caller keeps the actor/reachable interaction region flat;
this fixture does not implement a moving focus owner or arbitrary-range tools.
Wide foundations and bridges may float/intersect because rigid objects follow
only their foot anchor. Terrain tessellation/seams, multi-surfaces, connectors,
curved shadow casters/receivers, moving focus, raster phase, smooth zoom,
post-process and real 3D tools all require combined qualification.

No target-hardware budget, full visual/human art acceptance, multiplayer or
export test is covered. ART-03 remains `NOT_RUN` for its full intended gate;
HEIGHT-01/LIGHT-01 retain the configured Compatibility receiver failure.
All 37 existing acceptance IDs stay unchanged. R3/M2 are not complete.

## Recovery

Fresh preservation comparison: all 3,959 selected R0 player/source/runtime,
HQ-v3 HUD, protected shader and project-setting hashes are unchanged. Among
95 existing runtime source/scene/data/registry/settings files from the
pre-curve checkpoint, only the two test-only spike files changed
(`render_spike.gd`, `spike_sprite.gdshader`). The new curve module/shader are
additions. Usage audit finds only explicit tests/diagnostic consumers; no
production app, input, save or ENet consumer and no dead-code deletion.

Before this edit, 4,544 files were captured and isolated restore tested PASS in
`/Users/christiandreger/Desktop/Duskroot_Backups/rebaseline_2026-09-11_R3_curve_checkpoint_01a09102`.
It includes the prior raster work, but predates this curve implementation.
Restore to a new external directory, then compare current changes before any
selective live restore. No user saves were read/copied/changed. Named graphics
attempt archives remain separate project evidence, not implicit snapshot files.

Related: [backend/raster evidence](R3-render-backend-decision.md),
[R3 handoff](R3-world-substrate.md),
[stable acceptance matrix](../architecture-v2-migration-matrix.md).
