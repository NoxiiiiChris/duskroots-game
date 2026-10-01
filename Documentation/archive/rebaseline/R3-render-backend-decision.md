# R3 backend qualification — sprite shadow receivers

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Latest combined diagnostic: [moving raster / subtle curve](R3-combined-curve-raster.md)
now runs in one test fixture. Its raster contract FAILS: three positions/four
changed checker pixels on both tested backends. Marker projection, collision
and exact restoration pass. The older separate probes below do not close this
newly executed case; full ART-03 remains NOT_RUN.

Successor subtle-profile full spikes: Forward+ 422 PASS; Compatibility 422
checks / same 24 receiver failures. Each has 107 verified capture hashes.
[2026-09-12 qualification](R3-successor-qualification-2026-09-12.md).

Status: `Partially Implemented`. Diagnostic backend comparison implemented;
production backend migration `Planned`, not accepted or activated.

## Invariant and decision boundary

Every visible environment object remains a 2D pixel-art sprite in spatial
isometric 2.5D. Changing an engine backend does not authorize visible 3D world
objects. Blender geometry is reference only; shadow/collision proxies are
invisible. The former class-wide real-3D energy-tool/magic exception is
superseded: visible tools, magic and effects follow the 2D default, while their
logical depth and interaction volumes may remain spatial.

Use explicit `--rendering-method` overrides for isolated R3 qualification.
Do not edit `game/project.godot` or silently fall back to reference geometry,
unlit sprites or disabled shadows to conceal a failed acceptance test.

## Cause and reference material

Godot 4.5.2 Compatibility computes receiver shadow coordinates in its vertex
stage from the flat quad position/normal. Fragment `LIGHT_VERTEX` updates the
lighting position, but does not rebuild those interpolated shadow coordinates.
Thus a correct per-pixel position/depth map does not make its built-in shadow
receiver spatially correct. The engine source shows both operations:
[Compatibility scene shader](https://github.com/godotengine/godot/blob/4.5.2-stable/drivers/gles3/shaders/scene.glsl#L619).
Forward+ performs lighting/shadow evaluation with the fragment-adjusted
position; the unchanged sprite shader was tested there separately.

The reference material now declares sRGB vertex colours, Lambert diffuse and
no specular, matching the diagnostic albedo palette/sprite shader. PNG colours
match the geometry palette exactly in the inspected tree/plateau/bed files.
The sRGB flag affects Forward+/Mobile, not Compatibility, per
[BaseMaterial3D](https://docs.godotengine.org/en/4.5/classes/class_basematerial3d.html#class-basematerial3d-property-vertex-color-is-srgb).

## Reproducible local evidence

Commands from the Farming root:

```sh
python3 tools/check_graphics.py --phase R3 --suite spike --rendering-method forward_plus
python3 tools/check_graphics.py --phase R3 --suite spike --rendering-method gl_compatibility
```

Both runs use Godot 4.5.2, the same seven diagnostic packages, fixed camera,
reset light positions and preserved player. Reports record the actual engine,
backend, driver and adapter; overrides never modify project configuration.

| Evidence | Forward+ | Compatibility |
|---|---|---|
| Attempt under `artifacts/rebaseline/R3/` | `graphics-f3t27lr7` | `graphics-v8ox7rnx` |
| Checks | 118 PASS, zero failures | 118 checks, 24 failures |
| Fresh files | 22 PNGs and graphical.json | 22 PNGs and graphical.json |
| Six light/height probes across four views | PASS | FAIL at all 24 probes |
| Maximum averaged RGB-channel difference from reference | 0.0108933 | 0.911983 |
| Allowed difference, fixed before comparison | 16/255 = 0.0627451 | Same |

Each probe averages a fixed 3×3 interior patch. Trees on ground/plateau,
ramp, plateau, bridge and roof are sampled. This is bounded pixel evidence,
not exhaustive image equality, final art approval or target-hardware proof.
The moving light also produces a measured nonzero sprite response.

Mobile/Metal was then run independently with `--rendering-method mobile`:
`graphics-46tl_qt9` passes 118 checks, zero failures, 23 fresh files, maximum
channel error 0.0126362. This qualifies the same bounded diagnostic, not its
performance or production preservation. No backend setting changed.

Four actual player walks run in each mode: ramp up/down and bridge over/under.
All eight segments reach their target elevations. 724 physics samples record
zero floor-contact misses and a maximum step of 0.085581 m. The player code,
physics and collision bodies are unchanged between modes. Headless coverage
is 71 checks; graphical runs add captures and pixel comparisons.

## Full local preservation regression — Mobile and Forward+

`python3 tools/check_graphics.py --phase R3 --suite all --rendering-method mobile`
completed in `artifacts/rebaseline/R3/graphics-xyzsbjmk` on the same Godot
4.5.2 / Metal 3.2 / Apple M4. All five suites PASS with zero engine errors:

| Suite | Checks | Fresh PNG/JSON evidence files |
|---|---:|---:|
| Clean world | 31 | 4 |
| HUD 960×600 | 82 | 14 |
| HUD 1440×900 | 82 | 14 |
| Complete motion | 272 | 77 |
| Interaction-expanded render spike | 139 | 27 |
| Total | 606 | 136 |

All 136 archived capture hashes match `results.json`. Directly inspected
Mobile `clean/gameplay-night.png`, `hud960/hud-960x600-idle.png`,
`motion/attack-left-south.png`, `motion/clip-run-east.png` and
`spike/spatial_2d-overview.png`; player, HUD and light presentation are visible
without an obvious layout loss in these sampled views. The R2 Compatibility
night capture was also inspected. This is sampled review, not exhaustive
clip/art approval or pixel-exact renderer equivalence: normal motion time and
mouse-directed flashlight differ between attempts. Diagnostic bakes are not
production pixel art. A fresh comparison of 3,959 selected R0 player/source/
runtime/HUD/shader/project-setting hashes finds no changed files.

Forward+ independently completed the same command with `--rendering-method
forward_plus` in `artifacts/rebaseline/R3/graphics-wmevczlb`: the same five-suite
606-check / 136-file table applies, with zero failures and all archived hashes
verified. Reported driver/adapter are Metal / Apple M4; maximum light-probe
error is 0.0122005, below 16/255. Directly reviewed its matching night, 960×600
HUD and spatial-2D overview views, with the same sampled-review limitations.

This closes the previously unexecuted Mobile/Forward+ automated preservation runs, not
backend adoption, target-hardware performance, all visual gates or phase R3.
No main-world objects, user saves, active art or production setting changed.

## LIGHT-02/03/04 — measured caster and roof cases

Implemented GPU-only helper `game/tests/render_spike_shadow_probe.gd`, invoked
only by the explicit render-spike test. It creates an isolated 640×400
SubViewport/World3D, neutral receiver plane, fixed isometric orthographic
camera (near 1 m / far 80 m) and one directional light with ray (-1,-1,0).
It uses unchanged diagnostic object/roof sprites and their original spatial
shadow/collision proxies in both comparison modes. No production fixture,
shader, camera or asset changed. Headless reports these GPU cases `NOT_RUN`.

| Case | Measured evidence | Boundary |
|---|---|---|
| LIGHT-02 | Three unchanged 1.4 m sprites form towers of 1.4/2.8/4.2 m. Geometric ground projection predicts extents 1.85/3.25/4.65 m; GPU scans measure exactly those 0.05 m samples in both modes/all three backends. | One fixed light angle, neutral planar receiver; not organic-terrain or arbitrary-light coverage. |
| LIGHT-03 | The same bodies/proxies move from an 8 px edge overlap to wholly 8 px outside the right viewport edge. Their visible ground shadow retains contrast: 0.360784 on Mobile/Forward+, 0.556863 on Compatibility. | Actual identity-preserving movement and geometric screen bounds; not a whole-world streaming/culling sweep. |
| LIGHT-04 | Hiding/restoring the roof changes its image while retaining the exact collision-ray RID/hit position. Its shadow contrast is unchanged and disappears in the shadow-disabled negative control. | Diagnostic visibility-only policy; future domain/navigation integration remains separate. |

Every positive capture has a matching control with caster shadows disabled;
2D controls hide the invisible proxy instead of accidentally displaying it.
Samples average 3×3 pixels. Fixed contrast threshold is 0.08; shadow-edge
tolerance is 0.20 m; all sampled coordinates must be within the viewport.
No threshold was relaxed. Main-world data remains unchanged after the helper.

Latest full spike attempts under `artifacts/rebaseline/R3/`:

| Backend | Attempt | Overall spike | New LIGHT-02/03/04 |
|---|---|---|---|
| Forward+ / Metal | `graphics-49g8hcbc` | 249 checks, 0 failures | PASS |
| Compatibility / OpenGL | `graphics-0jglops4` | 249 checks, 24 known receiver failures | PASS |
| Mobile / Metal | `graphics-sn2vcofw` | 249 checks, 0 failures | PASS |

Each attempt has 54 PNGs plus `graphical.json`, all 55 archived hashes verified.
Directly inspected the Forward+ spatial-2D tall tower, offscreen shadow,
visible roof and hidden roof images. These are diagnostic blockout images;
stack seams and unfinished art are not production-pixel approval. This does
not resolve the depth-mapped Compatibility receiver failure in LIGHT-01.

Failed harness attempts are retained: `graphics-u68upyt1` (18 failures with
default 4,000 m camera far plane), `graphics-2_ogcf8p` (two first-capture
failures after range correction). Counting physics ticks alone did not ensure
enough completed GPU frames; the final helper waits eight completed render
frames per capture. Intermediate `graphics-3n2vawml` passed 263 checks before
strengthening the offscreen case to move the same nodes. The final 249-check
count removes redundant fixture construction assertions and adds bounds/body
identity checks, not fewer acceptance scenarios. Cold-start latency is not
qualified by this settled-frame test.

Godot 4.5.2 source confirms that orthographic directional shadow coverage uses
the camera far plane rather than the light maximum-distance setting:
[renderer_scene_cull.cpp](https://github.com/godotengine/godot/blob/4.5.2-stable/servers/rendering/renderer_scene_cull.cpp#L1952).
The diagnostic bounds its camera range; the production camera stays unchanged.

## ART-03 — explicit local raster candidate, not production camera migration

`WorldPixelProjection` is implemented as a local presentation-only candidate
in `game/scripts/world/world_pixel_projection.gd`. It validates native density
and integer magnification, derives orthographic size from viewport height,
uses fixed true-isometric axes, and snaps only the requested presentation
focus. It never changes player, collision, domain state or saved coordinates.
The existing production camera's smooth follow/18–30 zoom remains unchanged.

The GPU helper `game/tests/render_spike_pixel_probe.gd` uses unchanged depth-
mapped diagnostic sprites in an isolated 640×480 World3D. It compares nine
positive/negative diagonal fractional/whole-pixel offsets at 32 native PPM and
1×/2× display magnification. Each current image is shifted back by the expected
integer displacement and compared over 272,384 common interior pixels. The
16 px viewport border exclusion removes newly exposed viewport content, not
internal object edges. Differences above one 8-bit RGB step count as changed.
Ambient-only lighting, no post-process, TAA or MSAA isolate raster sampling.

The 18 raster-candidate comparisons contain zero changed pixels; the 18 raw
fractional-camera controls contain 7,019 changed-pixel occurrences in total.
This raw control is a representative unsnapped camera at the same native
density, not a fresh capture of the production app's complete camera/lighting
stack. Its intentional FAIL is recorded separately from the passing candidate
and passing harness; it is not hidden by relaxing a threshold.

A new instance of the unchanged active player then moves via actual diagonal
Input actions for 60 sampled physics/render frames. Five captures show the
player and candidate follow camera. Ground contact is retained and observed
presentation correction stays below half a display pixel per axis. This is
motion/camera integration evidence, not a new character-art approval. The
main test player's controls are temporarily suspended/restored to isolate the
global input actions; production data is checked unchanged afterward.

Focused mathematical/negative coverage: 209 PASS. Configuration accepts only
integer native PPM 8–256, integer zoom 1–4, bounded viewport height and finite
local focus/phase/distance. GPU qualification covers only 32 PPM at 1×/2×.
Small correction vectors avoid reconstructing large float32 positions. An
unrepresentable pose returns an invalid sentinel rather than drifting beyond
the 0.01 px phase / 0.51 px correction numerical guard. Future integration must
check validity and retain a safe presentation pose or rebase; this module
does not itself implement rebasing, phase persistence or streaming.

ART-03's complete intended renderer gate remains `NOT_RUN`: smooth zoom,
lighting/shadow-map motion, post-process, curve presentation and integrated
rebase-phase behavior still need combined evidence. The bounded candidate
PASS does not select a production raster policy, approve world art or trigger
the post-R3 asset programme.

Final precision-guard runs under `artifacts/rebaseline/R3/`:

| Backend | Attempt | Full spike | Raster candidate |
|---|---|---|---|
| Forward+ / Metal | `graphics-rt7fb96i` | 338 checks, 0 failures | PASS |
| Compatibility / OpenGL | `graphics-ck2w3hil` | 338 checks, 24 known receiver failures | PASS |
| Mobile / Metal | `graphics-q9ngod9j` | 338 checks, 0 failures | PASS |

Each run archives 97 PNGs plus `graphical.json`; all 98 hashes verified.
Candidate maximum RGB-channel delta is exactly 0.0 after alignment, not merely
below tolerance. All three runs report 7,019 changed-pixel occurrences in the
raw negative control, zero floor misses, and maximum observed player-follow
correction 0.490366 px. The full configured Compatibility spike remains FAIL.
The earlier `graphics-glv5pzga` / `graphics-qmp5nkdq` successes precede the
additional large-local-coordinate precision guard; final runs above supersede
them. Reviewed initial native/2×/player-follow images are diagnostic snapshots,
not complete animation playback or final art approval.

## Next gates and rejected shortcuts

- A bounded local curve diagnostic now exists separately; see
  [curve contract/evidence](R3-curve-presentation.md). This is not combined
  moving-curve, raster, shadow, post-process or production-world acceptance.
- Compare measured Mobile/Forward+ cost and preservation behavior; both now
  pass this bounded shadow-receiver diagnostic and complete automated
  preservation suite, but neither has full backend
  acceptance. Lower Mobile cost is not assumed without measurement.
- The local height-aware picking/atomic diagnostic now passes; see
  [interaction evidence](R3-interaction-contract.md). Production integration
  remains open. The bounded shadow-length/offscreen/roof cases above now pass.
  The local raster candidate above passes bounded diagonal tests; complete
  combined smooth-zoom/light/post-process pixel stability and curve presentation.
  Do not infer production organic-terrain behavior from planar diagnostics.
- Measure bounded light/scene/GPU costs, finish visual gates and repeat the
  preserved HUD/player/lighting regressions after any further shader/backend
  change before proposing a production backend transition.
- Target hardware, multiplayer, exports and production pixel-art acceptance
  remain NOT_RUN. `project.godot` still selects Compatibility for the empty
  bootstrap. This is not a completed R3/M2 or release gate.
- Compatibility cannot be called accepted for this depth-mapped receiver.
  Keeping it would require a separately designed/tested shadow-receiver path
  or an explicit engine change; neither has been implemented.

Recovery is trivial for diagnostic overrides: omit the CLI flag. No active
art, protected save, scene entrypoint or production renderer setting changed.

Phase scope and historical failed attempts: [R3 handoff](R3-world-substrate.md).
