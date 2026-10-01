# Deprecated historical record — archived 2026-09-12

This is the superseded contents of [00-current-state.md](../../00-current-state.md).
Do not use historical “current/latest” claims as present runtime evidence.
Relative Markdown links have been rebased; the original text and old results
are retained for traceability. See [archive policy](README.md).

---

# State / release-readiness report — 2026-09-11

Latest R3 curve checkpoint: bounded local vertex deformation and upright
sprite/reference offsets are `Partially Implemented` in an opt-in diagnostic.
No production camera, physical world, art or saves changed. Combined effects,
far picking, foundations and hardware acceptance remain open.
[Current evidence](../../../../Documentation/archive/rebaseline/R3-curve-presentation.md).
Fresh aggregate: 6,132 Godot / 9 Python PASS. Mobile/Forward+ diagnostic spike
404 PASS each; Compatibility retains its 24 known receiver failures. R3 remains
`Partially Implemented`; no production backend or art gate is closed.

Prior R3 raster checkpoint: the explicit local `WorldPixelProjection`
candidate is implemented/tested, not activated in the production camera.
Aggregate 6,017 Godot / 9 Python PASS; Mobile/Forward+ spike 338 PASS each;
Compatibility retains 24 known receiver failures. Its isolated raster
candidate has exact aligned RGB equality at 32 PPM / 1× and 2×; full ART-03
smooth-zoom/light/post-process/curve/rebase integration remains NOT_RUN.
[Scope](../../../../Documentation/archive/rebaseline/R3-render-backend-decision.md).

## R0 implementation checkpoint — 2026-09-11

R0 is `Implemented`: 4,445-file external SHA-256 snapshot and isolated restore
pass; fresh aggregate, graphical motion and both HUD resolutions pass.
R1 is now `Implemented`: neutral WorldRoot and Asset Lab stage,
populated constructors/fixtures removed, invisible station actions rejected,
and startup HUD layout fixed. R1 gate: [handoff](../../../../Documentation/archive/rebaseline/R1-clean-shell.md).
R2 is `Implemented`: source/data/UI/payload excision, schema 3 and
old-save protection exist; [R2 gate](../../../../Documentation/archive/rebaseline/R2-no-inventory.md).
R3 is `Partially Implemented`: typed world substrate/data/lifecycle tests pass;
local addressed interaction now passes 121 state checks and the expanded
Mobile graphical spike passes 139. No production input/save/network adapter
is connected to this diagnostic; full aggregate is 5,808 Godot / 9 Python.
Continuous traversal and backend-scoped pixel tests now exist. Forward+ and
Mobile pass the bounded 118-check diagnostic; configured Compatibility fails
24 light/height probes. Production backend/full slice acceptance remains open.
R4 is `Planned`.
Latest shadow extension supersedes the graphical count above: Mobile/Forward+
249 PASS each, Compatibility 249 checks / 24 known receiver failures.
LIGHT-02/03/04 pass only their documented planar caster/roof diagnostics;
production backend, diagonal stability, curve, art and performance remain open.
[R3 checkpoint](../../../../Documentation/archive/rebaseline/R3-world-substrate.md).
See [R0 baseline](../../../../Documentation/archive/rebaseline/R0-baseline.md).
Fresh animation-reference verification fails 582 entries (581 missing files,
main-scene hash mismatch); historical register PASS is not current evidence.

## Architecture-v2 documentation migration — 2026-09-11

The supplied v2 master prompt, integration prompt and architecture addendum
were consolidated into the canonical paper, master prompt, transition plan,
domain contracts and executable Goal. Documentation migration is `Implemented`;
all resulting runtime architecture remains `Planned`.

The target overworld is deterministic, persistent and practically infinite,
with signed integer world addresses, multiple surfaces/connectors, hierarchical
generation, semantic tiles and origin rebasing. The binding visible environment
is high-quality 2D pixel-art sprites/tiles in isometric spatial 2.5D; Blender
models are reference only. The isolated 3D spike is a technical comparison,
not a production alternative. The user explicitly retained real-3D energy
tools/magic on 2026-09-11. R3 diagnostic captures/checks do not approve final
pixel art; visual lighting/alignment defects and further gates remain open.
The planned portal contract creates a fresh complete run after the previous
run closes, while pending/active runs resume exactly; no runtime exists yet. R2 removed the old
inventory; future carried resources require a separate M3 contract.

## Clean-world rebaseline decision — 2026-09-10

Transition implementation is `Partially Implemented`. R1 removes the
`Deprecated` populated valley, houses/signs/plots/props and ten main-world
character/animal/NPC/creature fixtures. R2 removes the `Deprecated` inventory/
shared-storage stack and coupled farming definitions. R0-R4 must establish a clean
collision-bearing `WorldRoot`, then add deterministic globally sampled Perlin
hierarchical semantic terrain with bounded chunk streaming and origin rebasing.
Perlin fields are only environmental inputs. The current player, approved quality_v5 motion,
body-rift glow, camera/presentation and HQ-v3 HUD are the preservation baseline.
See [the canonical transition plan](../../../../Documentation/archive/rebaseline-clean-world-plan.md).

R1 source removal is recorded above; no world generation exists yet.
Legacy saves remain untouched; the future save path must
not overwrite schema-2 `user://duskroot/saves/hearth.json`.

## Seed-based world selection contract — 2026-09-11

`Planned` post-R4: local worlds use immutable `WorldDescriptor` identity
(`world_id`, seed, display name, generator version, creation time and preview
version). A globe is a deterministic presentation-only preview, not a planet
type or world simulation. The protected legacy and rebaseline saves remain
outside its catalogue boundary. PixelPlanets is not installed; commit-pinned MIT
provenance, project-renderer compilation and bounded-cost evidence are future
gates. Multiplayer server catalogue/host/join/discovery remains M7-only.

## GPT Image 2.0 world-asset programme — 2026-09-11

Status: `Planned`, documentation only; accepted count **0/500**. After the R3
production pixel/projection/renderer contract is accepted, GPT Image 2.0 will
produce world surfaces, vegetation, structures, resources/collectables and
2D item/tool/spell representations in batches of at most 25. Only technically
valid, visually reviewed and explicitly accepted unique semantic registry IDs
count. After the first 100 accepted IDs span every required category, a
project-local `duskroot-world-assets` skill must be created from the frozen
references before production continues to 500. This work may run alongside R4
and does not change its acceptance gates. No asset was generated, promoted,
moved or activated by this documentation change. Environmental foliage motion
is planned as deterministic visual-only shader animation; real-3D rift tools
and magic remain the documented exception.

## Project-local animation toolchain — 2026-09-10

Four repository-scoped animation skills and their shared guarded toolchain are
`Implemented`. Discovery succeeds from root, `game/` and `game/scripts/`; 4/4
skill manifests and 10/10 focused QA tests previously passed. The earlier
55-link/723-hash PASS is superseded by the R0 register FAIL above.
The tools use isolated outputs and fail closed on malformed metadata, unsafe
paths, stale approvals and Godot-project output targets. `ANIM-TOOL-001` remains
`Partially Implemented` coverage: selected Idle/Walk/Jump slices and sampled
viewer behavior were exercised, not blanket all-direction art, stride,
Fighting or new live-Godot acceptance.

## Current character revision — 2026-09-10

Reviewed local `quality_v5` animation art is active for `duskroot_default`: eight
frames in every direction for idle/walk/run/jump/sprint_jump/sleep and each
anatomical punch hand. Side-view boot ownership and complete far limbs are repaired; both jumps are
rebuilt with rigid torso textures and attached joints. Backed-up
activation, click alternation, grounded jump landing and weighted timings are
implemented. [Canonical contract](../../../../Documentation/domains/characters/animation-integration.md);
[current evidence](../../06-validation-status.md). This supersedes the 2026-09-08
no-Punch/transform-idle and legacy-default statements below; the rejected
PixelLab candidate remains rejected. M0/M1 remain partially implemented.

UI quality v3 is implemented: generated transparent HQ tiles, 212x100 native
HUD, shared physical sizing, larger GUI controls and idle/hover alpha. See
[quality-v3](../../../../Documentation/domains/ui-and-input/quality-v3.md) and
[validation](../../06-validation-status.md). Rubik is binding for screen UI; Pixelify Sans remains binding for lore and world text.

The character visibility regression is fixed: the runtime registry selects
Rifthollow v1 for the current legacy player, while v2 is the mandatory staging-
generation profile. HUD portrait
textures and GUI layouts now update on source/viewport changes instead of being
reassigned every frame. Current evidence is linked from validation status.

## Historical Claude handoff — 2026-09-08 (animation status superseded)

Implemented outside the paused sprite-art scope: jump cooldown `0.15`, a
left-click cursor ray projected onto walkable world/ground with the inverse
`PI/4` isometric direction mapping, a fail-closed non-looping Punch action lock,
and reliable `animation_finished` release. Punch remains unavailable until
approved directional strike frames exist; existing Punch references were
inspected as combat-idle poses, not strikes. Idle breathing remains a slow
runtime transform rather than authored frames. The F6 Animation Lab now has
separate `Clips` and `Tuning` tabs and reports missing Breathe/Punch provenance
without inventing clips.

The official Blender Lab MCP is integrated through stdio to the Blender bridge
at `127.0.0.1:9876` and passed structured read, screenshot/render and temporary
create/change/delete acceptance. Generator-source rotation fixes were rebuilt
for handles, wheels, axles and Grindstone-related assets. The new Duskroot
surface package supplies ten deterministic coarse texture families and ten
Compatibility-renderer materials through the `dr_<domain>_<name>` shader
package. Character-sprite generation is paused; a separate external workflow
may be used later, with ears, stature, limb proportions and rear-arm anatomy as
mandatory eight-view review gates.

## Historical asset-system rebuild — 2026-09-08

Status: `Partially Implemented` end-to-end.

Implemented: canonical asset registry and versioned production/staging style profiles, 95-record read-only
legacy migration, offline-first PixelLab standard/Pro character adapter,
bounded job/ZIP handling, strict PNG/metadata validator, shared Godot loader,
real-player cutover to that loader, standalone Asset Lab with direct-instruction
generation UI, eight-view reference and body-preset controls, and masked in-memory key entry, plus graphical captures at
1280×800 and 960×600. The latest aggregate evidence includes 9 Python tests,
62 Godot asset-pipeline checks and one Asset Lab smoke test with zero failures.

Not accepted: one authenticated v1 candidate was generated and rejected for
rear-head/body-silhouette defects; no corrected v2 candidate was promoted, and
`duskroot_default` remains the active `legacy` player. The latest aggregate
passes project import, naming audit, 9 Python tests, 3,007 Godot assertions and
the Asset Lab smoke test.

## Concept rebaseline — 2026-09-07

The product concept is being reworked into a Rifthollow farming, exploration
and real-time RPG. The canonical new design is documented in
`Duskroots_Technical_Design_Paper.md` and remains `Partially Implemented` at M0. The current
runtime described below is the current local Duskroot foundation with farming as a
previous brief; it has not been silently reclassified as the new RPG.

The new direction adds black rift-bodied characters, moon/stars energy,
personal rift progression, seed/chunk exploration, recurring per-visit rift dungeons,
grid-based world building and discovery-led narrative without an objective
journal or mandatory house route. The active directional character states,
body-rift glow shader and HQ-v3 HUD framework are verified M1 foundations.
Vitals/stamina logic, rift-energy gameplay, procedural 3D tools and the broader
RPG remain `Planned`.

**Naming update:** The user-facing name is **Duskroots**. Window title and HUD
use this spelling. The internal project name stays `Duskroot` to retain the
existing Godot user-data directory; asset IDs and save envelopes are unchanged.
The supplied logo still needs updated artwork.

**Current deliverable: clean playable Duskroots shell, preserved character/HUD/
presentation, local clock/weather and minimal schema-3 persistence. Legacy
farming and inventory are removed; the complete R2 aggregate/graphic gate passes.**
The complete multiplayer farming vertical slice is not accepted or complete.

| Status | Capabilities |
|---|---|
| Implemented | Godot 4.5.2 project; orthographic isometric camera and movement; preserved quality_v5 clips/sit, weighted timing, grounded landing and alternating punch hooks; synchronized 2D body-rift glow/light; HQ-v3 HUD; title/menu, post-process, flashlight, typography; registry/loader/Asset Lab; clean neutral collision surface; local time/weather and strict schema-3 atomic-save infrastructure. Legacy populated world and inventory/farming sources were removed. |
| Partially Implemented | M0 concept (species and boundaries fixed; lore/cultures incomplete), product M1 (character animation/body shader/HUD framework implemented; vitals, stamina and rift-energy gameplay absent), visual direction, UI accessibility/release QA and diagnostics |
| Planned | `PlayerVitalsState`, health/rift-energy/stamina binding and rules, personal rift progression, first shader-generated 3D energy tool, GPT Image 2.0 world-asset programme (0/500 accepted IDs; first-100 skill gate), domain-driven NPC/animal behavior, plant/water/harvest-specific player actions, crafting, economy, fishing/foraging, ENet host/join/reconnect, online persistence, settings and localization |
| Deprecated | Populated `valley.gd`/`valley.json` world, houses/signs/plots/props, main-world sprite fixtures, current bag/inventory/shared-storage model, inventory-coupled farming and schema-2 state |
| Blocked | Standalone/store release acceptance pending the implemented co-op slice, templates/presets, licensing review, signing and release QA; these do not block source prototype execution |
| Unknown | Target-PC stable 60 FPS, real network conditions, end-to-end multiplayer safety, store compliance, production accessibility |

No host migration, account integration, analytics or crash collection exists.
No user data is sent externally by the prototype. Concept generation was a
development tool operation, not a game integration.

## Earlier audit evidence — 2026-09-08 (current run in validation status)

Current `python3 tools/check.py` passes import, naming audit, 9 Python tests,
**3,007 Godot assertions with 0 failures** and the Asset Lab smoke test. The
Godot breakdown is 34 foundation, 87 farming, 21 playable, 59 HUD, 85 art/UI,
2,646 sprite-contract, 62 asset-pipeline and 13 inventory checks.

Additional current 3D evidence: Blender validation covers 142 assets with zero
errors and six residual coplanar warnings; glTF covers 160 files with zero
errors; Godot imports 160 files with zero errors; the Workshop contract covers
142 assets with zero errors. Official Blender MCP renders visually cover the
bucket, lantern post, cart, wheelbarrow and Grindstone. The graphical material
lab and both Animation Lab tabs were rendered and inspected. No Punch or
authored Breathe visual is claimed because those frames do not exist.

Historical evidence: the pre-migration baseline was **310 checks and 0
failures**. A prior post-character aggregate completed with **427 checks and 0
failures**: 2 save-migration, 36 foundation, 87 domain/persistence/security,
21 playable-farm, 73 art/UI, 195 sprite-contract and 13 inventory checks. The
graphical M2 inventory, grown-crop, menu, title and night-flashlight captures
were rendered and inspected at 1280×800 and 960×600. They prove
runtime integration and local readability, not final art quality, NPC/animal
runtime, online session, packaged export or target-PC performance. The latest
sprite pass applies manifest pivots, validates frame/timing contracts, mirrors
occlusion from one animation clock, keeps the base player sprite material-free
and pins the night-only glow overlay to its exact transform.
Inventory captures were inspected at 1280×800 and 960×600; focused close-button
text contrast was corrected. The current Apple M4 capture additionally verifies
the enlarged Duskroot player scale; dedicated directional action art remains open.

The inventory now scrolls its full item list while keeping Close/status visible
and restoring keyboard focus after transfers. Fine produce uses its harvest
icon. Full inventory was visually checked at 960×600. Direct Blender-source
import is disabled in Godot. The controlled DR namespace pass was run through
Blender 5.1.1 and the resulting GLBs were reimported by Godot; they remain
available for later level integration and are not silently treated as final
placement.

The active Duskroot presentation standard is documented in
`Documentation/art-direction.md` and the master prompt: cold dark ambience,
warm living light anchors, dominant grain/sharpening/grading/vignette, a
mouse-directed compact shader-cone night flashlight,
and no Fog-of-War or threat logic. The logo is runtime-integrated; Duskroot's
supplied character source is promoted through runtime-owned frame copies while
the originals stay under `game/art/references/`.

## Explicit sprite-test placement note

The currently visible NPC and animal actors were placed explicitly as temporary
sprite-sheet and animation test fixtures. They are not the final NPC/animal
integration or world-content layout. Later project phases will bind these assets
to domain-driven entities, spawn rules, behavior, schedules, interactions and
multiplayer state.

Shared sleep readiness is implemented and tested
with 2–4 domain actors. Its historical aggregate was 426 checks, zero failures. This adds
no ENet transport or online acceptance; the product remains a local M2 build.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../../../../Documentation/domains/ui-and-input/typography.md).
