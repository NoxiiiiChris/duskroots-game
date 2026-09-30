# Current state

Slime (2026-09-26): the Blender-pipeline Slime v3 under
`game/assets/runtime/creatures/slime/v3/` is integrated and user-approved in game
(docs/pipeline/README.md "Slime v3"); v1/v2 were removed and archived.

Earlier creature baseline update: the user accepted Slime-v2 (now archived) and Moosling-v3 under
`artifacts/slime/2026-09-12-refinement/moosling-v3/` as visual production
baselines. This prevents regeneration/general art re-review but is not active
world integration. Candidate-specific hash, import, external backup and runtime
playback are `NOT_RUN`; gameplay integration is `Planned` for M4/M6.

User-directed deferral (2026-09-12): four checker boundary changes remain
reproducible; independent bit-decoded evidence explains checker classification,
while the upstream GPU precision stage remains Unknown. Final opt-in diagnostics:
532 / original 3 FAIL on each of Forward+ and Compatibility, 155 verified files
each. The separate 24 Compatibility receiver failures remain. No further pixel
investigation; R3 Partially Implemented, full ART-03 NOT_RUN. Independent R4 data
work is authorized by [this decision](../../archive/rebaseline/R3-render-deferral-R4-data-entry.md).
[Exact evidence](../../archive/rebaseline/R3-checker-cause-isolation.md).


Combined moving raster/subtle-curve fixture: **FAIL**, 136 checks / 3 raster
failures on both Forward+ and Compatibility. Full Forward+ spike: 558 checks /
those same 3 failures, no additional errors. Fixed marker, negative-control,
near-field collision and exact restoration checks pass; four checker pixels
violate the unchanged raster contract. No production activation or full ART-03
closure. [Exact attempts and next diagnostic](../../archive/rebaseline/R3-combined-curve-raster.md).

Successor subtle-profile full spikes: Forward+ 422 PASS; Compatibility 422
checks / same 24 receiver failures. Each has 107 verified capture hashes.
[2026-09-12 qualification](../../archive/rebaseline/R3-successor-qualification-2026-09-12.md).

Status: `Partially Implemented`.

Binding target distinction (2026-09-21): all future directional visible output
uses only `N/S/E/W`; diagonal movement remains normalized and presentation
chooses a stable cardinal direction. The eight-view Asset Lab and active
`quality_v5` statements below describe retained implementation evidence, not a
future production requirement. No active asset, runtime mapping or provider is
changed by migration item 6.

Item 7 (2026-09-22) records the future `duskroot-world-assets` skill contract
in the existing world-asset programme. The skill itself remains absent because
the first 100 accepted semantic IDs do not exist; W0–W3 stay `Planned` at 0/500.
Static art has no automatic direction set; only behavior-dependent tools and
effects need N/S/E/W, with individual motion-derived timing.

Local curve presentation now has a validated profile, actual terrain vertex
deformation, synchronized rigid sprite/reference offsets and GPU
projection/restoration/collision probes. This is test-only, not a curved
production world or accepted art. [Latest evidence and failed attempts](../../archive/rebaseline/R3-curve-presentation.md).

Counts in the older raster/shadow slices below are historical checkpoints;
use the linked curve record for the latest complete spike results.

An explicit local raster candidate now passes 209 math/negative checks and
isolated 32-PPM 1×/2× diagonal GPU comparisons. Final Mobile/Forward+ spike
338 PASS; Compatibility still has 24 receiver failures. The candidate is not
used by the production camera, and full smooth-zoom/light/post-process/curve
pixel qualification remains NOT_RUN. [Evidence](../../archive/rebaseline/R3-render-backend-decision.md).

R3 LIGHT-02/03/04 now have measured GPU caster/roof evidence on an isolated
neutral receiver, including shadow-disabled controls. The expanded spike passes
249 checks on Mobile/Forward+; Compatibility retains its 24 depth-mapped
receiver failures. No production camera/shader/art changes or full pixel-art
approval. [Scope](../../archive/rebaseline/R3-render-backend-decision.md).

The current sprite-driven spatial 2.5D runtime, orthographic camera, filter and
flashlight exist. A new versioned asset registry, binding Rifthollow style
profile, retained offline-first PixelLab character adapter, safe
importer/validator, shared runtime loader and standalone Godot Asset Lab are
implemented. The PixelLab adapter is pre-migration implementation evidence,
not target provider authority. All 95 previous manifest records remain
registered as legacy and the current player/presentation paths use the new
loader.

The Asset Lab also has a responsive generator form for direct instructions,
binding body profile and eight-view reference strategy, standard/Pro selection,
size/seed and masked in-memory key entry. Dry-run and confirmed live actions
both use the same binding style/CLI contract.

The active player is `duskroot_default` with approved local quality_v5 motion.
It contains integrated authored breathing, eight-direction locomotion/jumps,
sleep and separate left/right punches; see the character integration contract.
The first paid PixelLab candidate is retained historical provider evidence and
was manually rejected for rear-
head and body-silhouette defects. This is optional historical asset-pipeline
work: active quality_v5 remains the approved gameplay baseline, and future
sprite-pixel corrections are user-managed rather than a Codex milestone gate.

The 2D character body-rift shader is `Implemented` on the active player. It
provides a frame-synchronized white-detail/rift mask, controlled outline and
aura, night gating, pulse, colour tuning and a local rift light. The
sprite-driven energy-tool system remains `Planned`. Curve presentation
is `Partially Implemented` as an isolated local diagnostic; production-world
integration remains `Planned`. Neither is implied by the body shader.
[Curve scope](../../archive/rebaseline/R3-curve-presentation.md).

The `Deprecated` populated valley and sprite fixture paths were removed in R1.
R2 removed inventory UI and unused item-icon adapters. Both full gates preserve
player, HUD, camera, lighting, post-process and flashlight behavior.

The binding environment contract requires high-quality visible isometric 2D
pixel-art sprites/tiles over spatial 2.5D data. Blender models are reference
only; visible Rift-energy tools, magic and effects follow the same 2D default.
Logical depth, collision and invisible proxies remain valid spatial
infrastructure.
Production environment art remains `Planned`. The isolated R3 renderer spike
is `Partially Implemented`: seven diagnostic reference packages, 88 headless
checks and 139 interaction-expanded graphical checks under an explicit Mobile
override pass; the preceding Forward+ diagnostic passed 118 checks.
The configured Compatibility receiver fails 24 light/height pixel probes;
backend qualification and full visual/performance acceptance remain open.
Full local Mobile and Forward+ preservation suites now each pass 606 checks
with 136 fresh hash-verified files. Sampled images show preserved player/HUD
presentation; this does not constitute exhaustive visual or backend approval.
Its simple blockout bakes are not approved pixel art. See
[backend evidence](../../archive/rebaseline/R3-render-backend-decision.md).
Reference 3D is not a selectable production alternative. See the
[R3 handoff](../../archive/rebaseline/R3-world-substrate.md) for remaining gates.

Seed-derived shader globe previews are `Planned` post-R4 only. Any upstream
PixelPlanets component must be commit-pinned, isolated from world rendering,
carry its MIT notice and provenance, compile under the project renderer and
meet bounded preview-cost evidence before use.

The inherited GPT Image 2.0 world-asset programme is a `Planned` migration
input, not target provider authority. No objects count toward
its minimum 500 accepted IDs yet, and no world-asset reproduction skill exists.
Production waits for accepted R3 pixel/projection/renderer contracts; it then
runs only after chronological item 18 migrates it to the approved Sprite-Fusion
workflow, in review batches alongside later engineering without blocking R4.
Existing assets remain in place until inventoried and safely registered.
