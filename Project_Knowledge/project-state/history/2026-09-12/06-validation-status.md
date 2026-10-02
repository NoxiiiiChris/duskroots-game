# Deprecated historical record — archived 2026-09-12

This is the superseded contents of [06-validation-status.md](../../06-validation-status.md).
Do not use historical “current/latest” claims as present runtime evidence.
Relative Markdown links have been rebased; the original text and old results
are retained for traceability. See [archive policy](README.md).

---

# Validation — 2026-09-11

## R3 — local curve and resilient test input

Fresh aggregate PASS: 6,132 Godot / 9 Python, editor import and Asset Lab smoke.
Curve math 107, headless spike 96 and projection math 209 checks. Final Mobile
`graphics-4sfvwlwl` / Forward+ `graphics-mwta_bc6`: 404 graphical PASS each;
Compatibility `graphics-jqz5bvwp`: 404 checks / 24 known receiver failures only.
Each archives 107 hash-verified files. GPU curve projection/restoration and
unchanged-collision tests pass, not production curve/raster/shadow integration.
[Full evidence and earlier failures](../../../../Documentation/archive/rebaseline/R3-curve-presentation.md).

Eight forced input releases recover without changing player physics; Forward+
also recovers one measured external action loss. All three final runs retain
724 traversal samples and zero floor misses. All 3,959 selected R0 preservation
hashes remain unchanged. No user-save access, multiplayer, target-hardware or
export acceptance is claimed. Earlier smaller totals below are historical.

## R3 — explicit raster candidate

Fresh aggregate PASS: 6,017 Godot / 9 Python, import and Asset Lab smoke.
Includes 209 projection math/negative tests. Mobile `graphics-q9ngod9j` and
Forward+ `graphics-rt7fb96i`: 338 graphical PASS each; Compatibility
`graphics-ck2w3hil`: 338 checks / 24 existing receiver failures. All 98 files
per attempt hash-verified. Raster-candidate aligned RGB delta exactly zero;
unsnapped controls detect 7,019 changed-pixel occurrences. Actual player
follow has zero floor misses and maximum observed correction 0.490366 px.
Existing 93 runtime source/scene/data/registry/settings files match the prior
R3 shadow checkpoint; 3,959 selected R0 baseline files remain unchanged.
[Evidence and full ART-03 limits](../../../../Documentation/archive/rebaseline/R3-render-backend-decision.md).

## R3 — measured shadow caster and roof cases

Latest aggregate: 5,808 Godot / 9 Python, import and Asset Lab smoke PASS.
Headless spike remains 88 checks and explicitly marks GPU shadow cases NOT_RUN.
Mobile `graphics-sn2vcofw` / Forward+ `graphics-49g8hcbc`: 249 GPU checks PASS
each. Compatibility `graphics-0jglops4`: 249 checks / 24 existing receiver
failures, no new caster/roof failures. All 55 files per attempt hash-verified.
LIGHT-02/03/04 now PASS their bounded geometric/pixel/collision scenarios;
not production terrain, complete visual quality, cold-start or performance.
[Exact scope and preserved failed attempts](../../../../Documentation/archive/rebaseline/R3-render-backend-decision.md).

## R3 — full Mobile/Forward+ graphical preservation

Both explicit backend runs PASS: clean 31, HUD 82 at each of two resolutions,
motion 272 and spike 139 = 606 checks / 136 fresh hash-verified files each.
Attempts `graphics-xyzsbjmk` (Mobile) and `graphics-wmevczlb` (Forward+) under
`artifacts/rebaseline/R3/`; Godot 4.5.2 / Metal / Apple M4. Selected image review
is not exhaustive art approval. 3,959 R0 baseline hashes remain unchanged.
[Backend evidence and next gates](../../../../Documentation/archive/rebaseline/R3-render-backend-decision.md).
Production Compatibility remains unchanged and its known receiver test FAIL
is not resolved by alternative-backend success. Performance, remaining visual
cases, target hardware, multiplayer and export acceptance remain open.

## World-asset programme — documentation only

Status `Planned`; [contract](../../../../Documentation/asset-pipeline/world-asset-production.md)
and first-100/500 counting, model provenance, shader isolation and human gates
are documented. Programme inventory, provider/model verification, generation,
per-class QA, duplicate/style-drift checks, real-Godot review, acceptance,
reproduction skill and promotion: `NOT_RUN`. Existing catalogue eligibility
and exact model availability: `Unknown`. No prior character/spike test implies
production world-art acceptance or closes R3/R4/M2–M6.

## R3 — addressed interaction checkpoint

Current aggregate: 5,808 Godot / 9 Python, import and Asset Lab smoke PASS.
Includes 121 strict transaction-state and 88 headless spike checks.
Mobile/Metal graphics: 139 PASS, 27 fresh files in `graphics-r964n1t2`.
Real camera/floor/visibility rays and bounded atomic commits pass for two
same-XZ objects on different levels. Wrong level/tool/occlusion and replay
are covered; programmatic screen actions do not rebind normal player input.
Preservation: 3,959 selected R0 hashes unchanged. [Scope and limits](../../../../Documentation/archive/rebaseline/R3-interaction-contract.md).
No production mutation/persistence, M7, full backend or release acceptance.

## R3 — isolated reference render diagnostic

Fresh full aggregate: 9 Python / 5,670 Godot checks, import/Asset Lab smoke PASS;
six snapshot safety tests PASS. R2/typed-R3 totals below were corrected by
recounting actual named suite logs (including the immutable R2 snapshot), not
by changing tests: 5,413 and 5,599 respectively.
Mobile/Metal also passes the same 118-check diagnostic in `graphics-46tl_qt9`.

Latest backend/traversal checkpoint supersedes the initial diagnostic below:
71 headless checks; Forward+/Metal 118 graphical PASS with 24 pixel probes;
Compatibility 118 checks / 24 FAIL. Eight real player walks pass with zero
floor-contact misses. Production backend is unchanged; exact attempts and
remaining gates in [backend qualification](../../../../Documentation/archive/rebaseline/R3-render-backend-decision.md).

Typed substrate: focused 186 checks PASS; prior aggregate 9 Python / 5,599
Godot plus import/Asset Lab smoke PASS. Separate render-spike headless test:
47 PASS; local graphics capture passes with 15 fresh evidence files per run.
These are technical outcomes, not complete HEIGHT/LIGHT/ART acceptance.
Overview review found lighting/alignment defects; fixed A/B camera/light
controls remove the alignment confound, but triangular lighting/shadow
artifacts remain. Visual acceptance FAIL; target hardware, multiplayer, export
and production pixel-art acceptance NOT_RUN. No production art activation.
The user mandates visible 2D world sprites with Blender as reference only and
explicitly retains real-3D energy tools/magic. The 3D comparison is diagnostic.
[R3 evidence and limitations](../../../../Documentation/archive/rebaseline/R3-world-substrate.md).

## R2 — inventory excision gate

Final aggregate PASS: 9 Python / 5,413 Godot, import and Asset Lab smoke.
Graphics PASS: clean 31, HUD 82 each at 960×600/1440×900, motion 272 with
77 fresh evidence files. Interrupted motion attempts were caused by user
window closes (confirmed), not accepted as PASS; fresh completion succeeded.
Save 48 / session 39 / absence 33 / ENet loopback 32 are included in aggregate.
Actual old saves deliberately not opened; sprites unchanged. Evidence,
recovery, dead-code audit and separate M7/hardware/export limits:
[R2 handoff](../../../../Documentation/archive/rebaseline/R2-no-inventory.md).

Separate Moosling candidate audit: all 2,835 export hashes and 128 historical
reviewed-frame hashes PASS; fresh Idle/Walk technical PASS, five audit safety
tests PASS. No fresh visual or runtime approval. Planned M4 friendly companion
[contract](../../../../Documentation/domains/characters/moosling-integration-contract.md).

## R1 — clean-world gate

Full aggregate `PASS`: 9 Python tests, Godot import, 5,483 Godot assertions and
Asset Lab smoke. Graphical `PASS`: 31 clean-world, 272 motion, 82 HUD each at
960×600 and 1440×900. New initial-layout regression fixes HUD output remaining
0×0 until resize; no art changed. Source/tree/traversal/isolated wall and removed
station negative tests pass. Day/night captures inspected; evidence, old-save
boundary and remaining `NOT_RUN` checks: [R1 handoff](../../../../Documentation/archive/rebaseline/R1-clean-shell.md).

## R0 — fresh preservation evidence

`PASS`: 6 snapshot tests; 4,445-file capture and isolated restore; 9 Python tests,
5,438 Godot assertions, import/Asset Lab smoke; 272 graphical motion checks;
84 graphical HUD checks each at 960×600 and 1440×900. `FAIL`: historical
animation register, 582 deviations (581 missing files, one scene hash mismatch).
This supersedes register PASS claims below. User saves were not opened or
modified. See [R0 handoff](../../../../Documentation/archive/rebaseline/R0-baseline.md) for
commands, artifact locations, sampled visual review and remaining `NOT_RUN` gates.

## 2026-09-11 — architecture-v2 documentation migration

Documentation checks passed: 120 Markdown files have zero broken local links,
all 37 stable v2 acceptance IDs are represented, and active canonical targets
contain no deprecated one-entry dungeon wording or obsolete species placeholder.
`DOC-01..04`
are `PASS` for this migration. The unchanged runtime baseline also passed
`python3 tools/check.py`: 9 Python tests and 5,438 Godot assertions with zero
failures on Godot 4.5.2. These results preserve the legacy baseline; all new
world/surface/renderer/dungeon runtime cases remain `NOT_RUN` and their
implementations remain `Planned`.

## 2026-09-10 — project-local animation skills/tooling

- Four repository skills pass Skill-Creator validation and App-Server discovery
  from root, `game/` and `game/scripts/`.
- Independent rerun: `python3 -m unittest discover -s
  tools/animation_pipeline -p 'test_qa.py' -v` passed 10/10.
- `tools/animation_pipeline/verify_skills.py` passed 55 links and 723 current
  reference hashes after `validation.md` became available.
- Bounded production evidence: East/South Idle reconstruction matches accepted
  exports byte-for-byte; East Walk and North Jump smoke paths pass; portable
  native/2x viewer behavior was exercised.
- Open boundary: other adapters, full all-direction art review, exact world
  stride, both Fighting hands in every direction, new Godot landing/input and
  target-hardware acceptance were not established. See `ANIM-TOOL-001`.
- Final merged-workspace aggregate: `python3 tools/check.py` was repeated after
  the animation-tooling task completed and again passed 9 Python tests, Godot
  import, Asset Lab smoke and 5,438 Godot assertions with zero failures.

## 2026-09-10 — documentation and clean-world rebaseline

- **Scope:** documentation/specification only; no gameplay source, asset or
  user-save mutation.
- **Static consistency:** no Markdown occurrence of the deprecated species
  placeholder; stale active claims for placeholder breathing and missing Punch
  were removed from the legacy art README. Canonical documents now link
  the R0-R4 transition and both new-session prompts.
- **Aggregate:** `python3 tools/check.py` completed with exit code 0 after the
  documentation changes: naming, typography, HUD assets, 3D surfaces, nine
  Python tests, Godot import, 34 foundation, 87 farming, 21 playable, 63 HUD,
  85 art/UI, 4,703 sprite-contract, 270 motion, 62 asset-pipeline and 13
  inventory checks; **5,438 Godot assertions, zero failures**, plus Asset Lab
  smoke.
- **Interpretation:** this proves the preserved pre-transition runtime still
  passes its existing automated suite. Passing valley, fixture, farming and
  inventory tests does not implement or accept R1/R2; those systems are
  intentionally `Deprecated` and remain present until the execution Goal.
- **Not run:** a new graphical capture, multiplayer run, target-hardware
  profile or export. No render/runtime implementation changed in this pass.

## 2026-09-10 — quality_v5 local motion integration

- **Implemented and tested:** existing Default registry entry uses reviewed
  quality_v5 art: 520 runtime PNGs, 72 directional clips. Source archive and
  original Desktop exports are separate; inactive revisions have `.gdignore`.
- **Source measurements:** 2,192 checks passed. Complete E/W near/far widths,
  shading/outline metrics and homologous frame comparisons; all 128 rebuilt
  jump frames have invariant torso textures and attached shoulder/hip roots.
- **Automated:** `python3 tools/check.py` passed naming/typography/HUD/surface
  audits, nine Python tests, Godot import, Asset Lab smoke and **5,438 Godot
  assertions**, zero failures: 34 foundation, 87 farming, 21 playable, 63 HUD,
  85 art/UI, 4,703 sprite contract, 270 motion, 62 asset pipeline, 13 inventory.
  Log: `artifacts/motion-v5-full-check.log`.
- **Graphical execution:** `test_motion_integration.gd -- --capture-motion`
  passed **272 checks**, zero failures. Actual viewport LMB edges, held/rapid
  clicks, consumed UI clicks, accepted-hand alternation and hooks, 16 directed
  hand strikes, locomotion phase changes, actual speed and grounded landing;
  all 64 eight-frame clips played through the existing game's Animation Lab.
  Log/JSON/captures: `artifacts/motion-v5-graphical.log`, `artifacts/motion-v5/`.
- **Visual:** all newly composed jump frames and changed E/W gait/punch frames
  inspected individually in contact sheets; all directions synchronously
  played at native/Nearest-Neighbor scale. All 32 exact E/W gait frames rendered
  in the real game were additionally inspected in `side-runtime-all-32.png`.
  This is agent visual review, not an invented later human acceptance.
- **Preservation:** original idle/sleep, world speeds 4.5/7, gravity 24, jump
  velocity 7 and cooldown .15 preserved. Original editor jump_south playback
  was examined earlier in the task; v5 deliberately replaces its torso squash
  with rigid motion under the newer user requirement. One observed existing
  main.tscn change hides authoring Body; it is documented, not attributed to
  this rebuild or silently restored.
- **Limits:** no damage/hitboxes, exact stride-distance calibration,
  co-op/target-hardware/export acceptance or broader M1 completion claimed.
  [Canonical integration/rollback](../../../../Documentation/domains/characters/animation-integration.md).

## Historical Claude handoff completion — 2026-09-08

- `python3 tools/check.py`: passed naming, typography, HUD and 3D-surface
  audits; 9 Python tests; Godot import; 3,007 Godot assertions; Asset Lab smoke;
  zero failures. Breakdown: 34 foundation, 87 farming, 21 playable, 59 HUD, 85
  art/UI, 2,646 sprite-contract, 62 asset-pipeline and 13 inventory.
- Focused animation coverage verifies exact `0.15` jump cooldown, left-mouse
  binding, cursor ray/ground projection, inverse `PI/4` direction mapping,
  fail-closed Punch, action locking/unlocking and jump/sit/sleep/showcase
  blockers. Graphical HUD coverage passed 80 checks; both `Clips` and `Tuning`
  captures were inspected.
- Official Blender Lab MCP passed structured scene/object reads, object details,
  area/window screenshots, viewport renders and a reversible temporary
  collection/object create-change-reinspect-delete cycle. Final asset renders
  cover Bucket, LanternPost, Cart, Wheelbarrow and Grindstone.
- 3D: Blender validator 142 assets, 0 errors, 6 warnings; glTF 160 files, 0
  errors; Godot import 160 files, 0 errors; Workshop contract 142 files, 0
  errors. The final Wheelbarrow rebuild is included.
- Compatibility material lab: all ten coarse texture/material families rendered
  on Apple M4 with Godot 4.5.2 OpenGL Compatibility and were visually inspected.
- Not claimed: generated Punch/Breathe frames, multi-direction Punch visual
  evidence or character anatomy acceptance. Sprite generation is paused and a
  later external workflow is only an option, not an active task.

## Historical documentation synchronization — 2026-09-08

`python3 tools/check.py` passed on 2026-09-08 after the runtime inspection used
for this documentation pass: naming/typography/HUD/surface audits, 9 Python
tests, Godot import, 3,007 Godot assertions and the Asset Lab smoke test. Godot
breakdown: 34 foundation, 87 farming, 21 playable, 59 HUD, 85 art/UI, 2,646
sprite-contract, 62 asset-pipeline and 13 inventory checks; zero failures.

This directly supports the `Implemented` status of directional idle/walk/run/
jump/sit/sleep, the 2D character body-rift shader and the HUD presentation
framework. The tests also confirm that the HUD name/stat values remain
placeholders. No `PlayerVitalsState`, stamina drain/recovery, rift-energy
gameplay, multiplayer acceptance or target-hardware release acceptance was
validated; those statuses remain `Planned` or `Unknown` as documented.

## Character visibility and runtime stability — latest evidence

- Runtime registry selects production profile v1 and the contract verifies the
  referenced profile; v2 is retained only for staged candidate generation.
  Asset pipeline: 62 checks, 0 failures.
- HUD headless: 59 checks, 0 failures. Graphical runs: 79 checks, 0 failures at
  960x600, 1440x900 and fullscreen; all three character/HUD captures inspected.
- 60-second day/night soak: character and portrait remained visible, stable
  portrait assignments/layout counts did not change, 6,362 frames at 106 FPS
  average on the test host, 0 failures and no Engine errors.
- Aggregate evidence is recorded in `artifacts/ui-quality-v3/check-runtime-fix.log`.

## PixelLab v2 multi-view correction — latest asset evidence

- First v1 live result: 200 vendor PNGs received; retained as rejected after the
  rear head and requested feminine/slender silhouette failed visual review.
- `python3 tools/check_asset_pipeline.py`: 9 Python tests, 62 Godot checks and
  standalone Asset Lab smoke passed with no failures.
- Coverage includes eight hash-bound reference views, v2 body/anatomy prompts,
  state/Pro source-character payloads, complete 200-frame normalization and the
  two required semantic review acknowledgements before promotion.
- Generator/review tabs were captured and inspected at 1280×800 and 960×600 in
  `artifacts/asset-lab-{generator,review}-v2-{1280x800,960x600}.png`.
- No corrected v2 live generation or promotion has occurred.

## HQ-v3 UI rebaseline — latest

- Aggregate `python3 tools/check.py` passed: `artifacts/ui-quality-v3/check.log`.
  HUD headless: 52 checks, no failures; graphical: 72 checks at each target
  960x600 and 1440x900 (`visual-960-final.log`, `visual-1440-final.log`).
- Generated RGBA sheet repaired and inspected, 14 slices reviewed before
  promotion, dimensions/hashes audited; binary masks enforce bar clipping.
  Source, rejected checkerboard candidate, prompts and 1440x900 reference
  remain under `artifacts/ui-quality-v3/`.
- Visually reviewed larger day/night HUD, idle/hover opacity, menu, inventory,
  animation tools and Asset Lab. Review actors were re-centered beside the
  enlarged tools. Generator tab at 960x600 remains scrollable and legible.
- Regression tests verify 2.5s idle grace, 0.2s fades, 80%/100% bounds,
  visibility reset, actual mouse delivery through HUD, four corners and glyph
  bounds. Native HUD is 212x100 with 64px portrait, 124x12 bars and 16px icons.
- Historical typography/HUD captures are unchanged. One generic asset-lab.png
  was accidentally replaced by the capture helper's invalid-name fallback;
  details are in the [quality record](../../../../Documentation/domains/ui-and-input/quality-v3.md).
- Remaining: user artistic acceptance, full accessibility and target hardware
  beyond the two captured resolutions. Health/rift-energy/stamina values and
  name remain placeholders.

## Rubik screen UI and Pixelify Sans lore typography — current

Rubik and Pixelify Sans are bundled with SIL OFL 1.1 and verified upstream
hashes. The central theme covers UI controls with Rubik; world labels explicitly
use Pixelify Sans. German glyphs, bold name, physical UI scaling, HUD text bounds, mask
endpoints, critical pulse recovery and corner layouts are regression-tested.
The current HQ-v3 HUD is 212x100 native pixels (424x200 at 2x), with a 64x64
avatar and three 124x12 bars. Screenspace UI renders after the world filter at
native scale.
Earlier bitmap-font and layout results below are historical evidence.

The complete aggregate passed in `artifacts/typography-check.log` (41 HUD
checks; 2632 sprite-contract checks). Both graphical runs pass 56 checks each.
Graphical
evidence is `artifacts/typography-{resolution}-{title,inventory,animation-lab}.png`,
`artifacts/hud-minimal-{resolution}-{corner2,night}.png` and
`artifacts/typography-asset-lab-{960,1440}.png`. HUD and menu/inventory captures
were visually reviewed at both target resolutions, plus world text and Asset
Lab. Small world labels remain limited by projected size and world effects.
No target-hardware performance or complete localization acceptance is claimed.

The initial aggregate exposed a test timing defect: a fixed 0.1-second delay
could expire during cold font/asset startup before physics grounded the player.
The sprite test now waits bounded physics frames for actual grounding before
testing grounded actions; gameplay code was not changed.

## Minimal floating HUD — latest presentation

- Implemented: large panel removed from runtime; only original tileset slices
  supply HUD decoration. Portrait is 104x104 screen pixels; each bar 212x20,
  with the complete three-bar stack 68 pixels high at integer 2x.
- `python3 tools/check.py` passed; log: `artifacts/hud-minimal-check.log`.
  The final mask-height correction and portrait-size regression assertion were
  followed by focused tests: 19/19 headless checks; 31/31 graphical checks at
  each of 960x600 and 1440x900 on Apple M4/OpenGL Compatibility.
- Render assertions compare actual pixels: empty/full endpoints, no change
  outside the alpha clip mask, transparent element gaps, temporal fluid motion.
  Four corner captures plus night captures were generated for each resolution;
  default layouts and day/night contrast were visually inspected.
- Latest images: `artifacts/hud-minimal-{resolution}-corner{0..3}.png`,
  `artifacts/hud-minimal-{resolution}-night.png`, and native animation samples
  `artifacts/hud-fluid-phase-{0..2}.png`. Earlier duskroot-hud images below
  record the superseded large-panel implementation.
- Exact hierarchy, shader, clip controller, source regions and slicing guide:
  `Documentation/domains/ui-and-input/minimal-hud.md`.
- Still open: multilingual font coverage, target-hardware profiling and final
  accessibility acceptance. Name and stats remain placeholders.

## Asset-system rebuild — initial offline evidence, 2026-09-08

- `python3 tools/check_asset_pipeline.py`: **passed**. Seven Python unit tests
  cover binding style/reference, lossless 95-record legacy import, ZIP traversal,
  RGBA8/hard alpha, exact first-slice clip metadata, v3/Pro payload separation,
  token requirement and failed/timed-out jobs. Godot reports **48 checks, 0
  failures** for registry/path contracts, all required legacy player aliases,
  item icons, shared generated actor, real player loading, Asset Lab startup and
  the fail-closed generator form/key/process-argument contract.
  The standalone Asset Lab smoke test also passes.
- Graphical Apple M4/OpenGL Compatibility captures were rendered and inspected
  at 1280×800 and 960×600: `artifacts/asset-lab-1280x800.png` and
  `artifacts/asset-lab-960x600.png`, plus
  `artifacts/asset-lab-generator-1280x800.png` and
  `artifacts/asset-lab-generator-960x600.png`. They show the real
  valley/post-process, review/reference actors, metadata/manual decision
  controls and the complete generator form without entering a real key.
- A dry-run request was written under
  `game/assets/staging/rifthollow-pipeline-dryrun-20260908-163259/`; it contains
  no vendor output and performed no HTTP request.
- Not validated: real token/auth, balance/credits, billing, rate limits, live
  PixelLab job/ZIP responses, a new generated candidate, manual promotion or
  activation.
- Full `python3 tools/check.py`: **passed** after every active art consumer was
  switched to the registry loader. Import, naming audit, 7 Python tests, 2,927
  Godot assertions and the Asset Lab smoke test complete without failures. The
  current Godot breakdown is 34 foundation, 87 farming, 21 playable, 19 HUD,
  74 art/UI, 2,631 sprite-contract, 48 asset-pipeline and 13 inventory checks,
  for **2,927 assertions**.

## Duskroot HUD and architecture rebaseline — earlier 2026-09-08 evidence

- Active runtime paths use `DuskrootSession`, `DuskrootWorld`,
  `DuskrootTransport`, `DuskrootsAssetLoader`, `farming_presenter.gd` and the
  `duskroot_asset_manifest.json` contract. The active save path is
  `user://duskroot/saves/hearth.json`; the former path is not read or deleted.
- `python3 tools/check.py` passed after the HUD shader pass: import, naming
  audit, foundation, farming, playable Duskroot, HUD, art/UI, sprite contract
  and inventory layout suites all completed with zero failures. The focused HUD
  suite reports 23 checks and covers shader materials/uniforms, generated
  accent integration, data flow, four corners and menu/inventory hiding.
- Visual captures were rendered and inspected at 1440x900 and 960x600:
  `artifacts/duskroot-hud-1440x900.png` and
  `artifacts/duskroot-hud-960x600.png`. The HUD uses compact transparent
  framing, shader-driven segmented placeholder bars, panel grain/vignette,
  portrait parallax/sweep, icon rim/sparkle, text glint, generated Rift
  accents, the modular tileset and a fixed `idle_south` upper-body alpha
  cutout behind the avatar ring.

## Documentation rebaseline — 2026-09-07

The new RPG concept and documentation architecture were added in a
documentation-only pass. New rift, procedural-world, dungeon, curve-shader
and co-op behavior were not implemented or validated. Existing runtime test
evidence remains applicable to the current local Duskroot foundation and its farming domain.
The now-`Deprecated` aggregate rerun passed save migration (2), foundation (36), farming (87),
playable farm (21) and art/UI (73), but the existing sprite contract exited
with 1309 checks and 489 failures for missing animation clips and overlay
synchronization. This is recorded as `ART-003` and is unrelated to the new
documentation files.

- Official Godot 4.5.2 macOS universal archive SHA512 matches published manifest.
- Actual headless editor import and the full local suite invoked by
  `tools/check.py` were run individually after the character change. Aggregate
  result: **427 checks, 0 failures**: 2 save-migration, 36 foundation, 87
  domain/persistence/security, 21 playable-farm, 73 art/UI, 195 sprite-contract
  and 13 inventory layout/focus/icon checks. This includes the
  continuous physical walk from spawn through the whole valley, behind-building
  occlusion, Duskroot directional image-sequence clips, crop Sprite3D, item
  icons and modal inventory.
  The sprite contract covers all physically supplied character, animal, NPC and
  creature sheets; inventory coverage verifies the canonical 56-icon atlas and
  current item aliases.
  The sprite contract covers all present sheets, every frame rectangle and
  playback clip, malformed metadata, absent sheets, manifest pivots, actor
  reconfiguration, action restart, synchronized occlusion, wall-blocked idle,
  velocity-scaled walking, uniform breathing idle, material-free 1:1 base
  sprite geometry, exact-transform night-gated white sprite glow/outline,
  compact flashlight cone and the nested, root-confined 2D asset layout.
  Duskroot naming audit and current-only save envelopes also pass. Canonical
  current outputs: `artifacts/check.log`
  and `artifacts/tests.log`; the combined report is `artifacts/duskroot-final-check.log`.
  A direct all-in-one checker run was started, but the task automation's
  30-second command boundary ended it during the suite; the individual commands
  above supply the current final evidence instead.
- Actual graphical scene launched on Apple M4, OpenGL Compatibility via Metal.
  Play and title screenshots inspected; exposure corrected, bridge traversal
  fixed after a failing physics test, and focus contrast improved.
  Latest graphical playable suite: 25 checks, zero failures, including four
  captures per resolution; the dominant dark filter, warm local figure lights,
  automatic flashlight, Duskroot logo and world/UI readability were inspected at
  1280×800 and 960×600. Final Duskroot captures are retained under
  `artifacts/duskroot-captures/1280x800/` and
  `artifacts/duskroot-captures/960x600/`; the pre-change baseline remains under
  `artifacts/baseline-before-postprocess-zoom/`.
  Additional full-inventory graphical suite at 960×600: 12 checks, zero failures,
  including capture; inspected `artifacts/inventory-full.png`. All nine item
  types remain accessible with fixed Close/status controls and preserved focus.
  Final import succeeds with DR-prefixed Blender sources/exports present because
  direct `.blend` import is disabled in the Godot project, leaving GLB import
  available. The controlled identifier migration was verified with Blender 5.1.1
  source inspection and Godot reimport; the procedural blockout remains the
  playable scene.
- The current graphical night suite additionally rendered
  `artifacts/m2-night-flashlight.png` after the 1:1 base sprite, exact-transform
  white-only glow/soft outline, uniform idle scaling and compact cone change.
  It confirms a visible single cone without a radial spot circle, but does not
  replace a complete manual animation acceptance pass.
- Six concept PNGs generated and visually reviewed as consistent pitch references.
  They are not evidence of implemented gameplay or a precise map specification.
- Not validated: complete manual keyboard session, packaged executable exports,
  multiplayer, domain-driven NPC/animal behavior, final commercial art-direction
  acceptance, adaptive UI accessibility, target midrange PC performance,
  security/release QA and flashlight shadow performance on target hardware.

Tests are scoped to M1/M2 local behavior. A green local run cannot accept the
full multiplayer slice or production visual quality.

## Deprecated character-animation follow-up — 2026-09-07

This section is retained as historical attempt evidence only. The current
directional run/jump/sit/sleep clips and state transitions are implemented and
pass the latest aggregate documented at the top of this file.

- **Static/provenance:** `artifacts/duskroot-character-animations/BLOCKED.md`
  records that no runtime animation frame was created. `RIG_FEASIBILITY.md`
  records why the existing narrow rig cannot author the complete pose contract;
  `pilot/PILOT_REVIEW.md` marks the South sit/sleep studies rejected. Existing
  Walk remains eight directions with nine frames each. No manifest change was
  made.
- **Runtime boundary:** named Space/C/R/F6 actions and the local showcase are
  wired fail-closed. Missing jump/sit/sleep clips are rejected or shown as
  unavailable; no placeholder frame is loaded. The existing R rest/domain path
  is not evidence of a sleep animation.
- **Automated evidence:** the focused follow-up log
  `artifacts/sprite-contract-qa-agent.log` ends at **1308 checks, 496
  failures**, primarily because the requested new clips and their metadata are
  absent. This is a blocker record, not a passing regression result. The older
  427-check M2 aggregate above remains historical evidence for the pre-follow-up
  runtime and does not close this asset request.
- **Visual/live acceptance:** no complete new-clip visual acceptance is
  claimed. Existing showcase captures only document available idle/walk states
  and missing-state UI; the rejected pilots are not runtime evidence.

## Duskroots display-name follow-up

Focused `test_art_ui.gd`: 73 checks, zero failures, including the current
window title and stable internal project identifier. Character integration is
unchanged. The full aggregate was not rerun for this display-text change.

## Stack-transfer follow-up

Full `python3 tools/check.py` passed after repairing an obsolete shader tab
reference in the local generated editor layout. Inventory tests now include
partial-stack deposit and bounded full-stack withdrawal via Shift input and
actual buttons: 13 headless checks, 14 graphical checks at 960x600. The rendered
`artifacts/inventory-full.png` was inspected; footer and instructions fit.
Original layout failure logs are preserved under `/tmp/duskroots-stale-layout-*`.
No character, camera, save format or Claude-owned 3D files changed.

## Shared sleep domain validation

Focused farming suite: 87 checks, zero failures (16 additional readiness
checks). Tests cover quorum with 2–4 actors, stale revision rejection, moving
away, offline actor rejection, inventory preservation on disconnect, remaining
connected player sleep and runtime reset. No real ENet transport is used.
No visual presentation changed; no new graphical acceptance is claimed.

Aggregate after shared sleep: `python3 tools/check.py` passed with 426 checks
and zero failures (2 migration, 36 foundation, 87 farming, 21 playable,
73 art/UI, 194 sprite, 13 inventory), including actual Godot editor import.
