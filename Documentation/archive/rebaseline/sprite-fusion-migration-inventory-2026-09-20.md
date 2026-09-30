# Sprite-Fusion migration repository inventory — 2026-09-20

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../alpha-plan.md), [AGENTS.md](../../../AGENTS.md) and
> [CLAUDE.md](../../../CLAUDE.md) win; index: [archive/README.md](../README.md).

Status: `Implemented` for chronological migration item 4 only.

This is the evidence record for the existing
[clean-world migration sequence](../rebaseline-clean-world-plan.md), not a
second roadmap or decision log. Classification did not repair, migrate, delete,
rename, promote, reimport or activate any listed material. In particular,
`DELETE` means **candidate for item 20 after zero-reference proof and verified
external backup**, not permission to delete now.

## Classification and architecture boundary

| Class | Meaning in this inventory |
|---|---|
| `KEEP` | Valid authority, evidence, active 2D asset/runtime contract or allowed technical infrastructure. Preserve it through the named later item. |
| `MIGRATE` | The purpose remains, but its provider, visible presentation or integration path must change in the named later item. |
| `REPAIR` | One file/path contains both valid knowledge and contradictory or stale target statements. Edit the authoritative file in place in the named later item. |
| `DELETE` | Obsolete or duplicate production material with no accepted target role. Item 20 still requires zero-reference proof and verified external backup. |

The binding distinction is:

- visible characters, creatures, buildings, trees, props, terrain and effects
  default to 2D sprites, tiles, decals or equivalent 2D assets;
- `Node3D`, world coordinates, logical elevation/depth, semantic terrain,
  collision, navigation, lighting, camera systems and invisible proxies are
  valid technical infrastructure; and
- an isolated diagnostic 3D comparison or retained bake/reference input is not
  a production exception and does not become final art.

## Audit scope and measured repository facts

The audit began at the project/documentation routers, then followed only
concrete manifests, imports, UIDs and call sites. A targeted text search across
Markdown, Godot, scene, JSON and Python sources found 87 files containing
legacy 3D/Blender/bake terms. Meshy appears only in the authoritative migration
specification; there is no Meshy adapter, source tree, runtime call site or
asset manifest elsewhere in the checkout.

Measured retained 3D-production material under `game/art/3d/`:

| Surface | Observed inventory |
|---|---:|
| `source/` Blender sources/backups | 15 `.blend`/`.blend1` files |
| `export/` Godot-consumable exports | 160 `.glb` files plus 160 `.glb.import` sidecars |
| `tools/` generators/validators | 25 `.py`/`.sh` files |
| `previews/` contact sheets | 15 PNG files |
| `materials/surfaces/` | 10 `.tres` resources |
| `textures/` | 30 PNG files plus 30 `.import` sidecars |
| `docs/` | 8 Markdown/JSON evidence files |

No `.glb` path is referenced by a gameplay scene or runtime script outside the
legacy `game/art/3d/` tree. The only external live-source references to that
tree are documentation plus the surface-material checks identified below.

## Documentation, plans and historical evidence

| ID | Concrete path / evidence | Class | Evidence and rationale | Later owner |
|---|---|---|---|---|
| DOC-01 | `AGENTS.md`; `Documentation/sprite-fusion-migration.md`; `Documentation/rebaseline-clean-world-plan.md`; `Documentation/rebaseline/sprite-fusion-migration-baseline-2026-09-20.md` | `KEEP` | Canonical agent route, supplied specification, single chronological checklist and frozen baseline. They already distinguish documentation decisions from implementation. | Preserve through items 5–20. |
| DOC-02 | `Documentation/architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20`; `Documentation/domains/{art-and-presentation,characters,world-building,world-generation}/decisions.md` | `KEEP` | Accepted decision hierarchy owns the target architecture and explicitly preserves spatial technical infrastructure. | Item 5 may only align subordinate wording; do not replace this authority. |
| DOC-03 | `Documentation/README.md`; `Project_Knowledge/project-state/README.md`; `Documentation/progress/session-handoffs.md` | `KEEP` | Existing routers/status and the single append-only handoff location. This inventory is linked here rather than creating another tree. | Items 5–20 keep these routes current. |
| DOC-04 | `README.md`; `Farming_Game_Master_Prompt.md`; `Duskroots_Technical_Design_Paper.md`; `Documentation/ai-development-contract.md`; `Documentation/art-direction.md`; `concept-art/README.md` | `REPAIR` | Mixed valid product/data rules with stale PixelLab/GPT Image authority, true-3D energy exceptions, or environment-remains-3D wording. Examples include master-prompt real-3D tool rules and `concept-art/README.md` saying buildings/environment remain 3D. | Item 5. |
| DOC-05 | `Documentation/architecture-v2-migration-matrix.md`; `Documentation/rebaseline/R3-render-backend-decision.md`; `Documentation/rebaseline/R3-world-substrate.md` | `REPAIR` | Typed world/render evidence remains valid, but the retained class-wide real-3D energy exception is superseded. Keep measured R3 failures and diagnostic boundaries. | Item 5; item 6 maps retained R3 gates. |
| DOC-06 | `Documentation/domains/art-and-presentation/{README,current-state,milestones,known-issues}.md`; `Documentation/domains/world-generation/current-state.md`; `Documentation/domains/characters/{current-state,milestones}.md` | `REPAIR` | These active domain surfaces mix correct current implementation evidence with obsolete provider/true-3D target statements. The accepted domain decisions remain authoritative. | Item 5. |
| DOC-07 | `Documentation/milestones.md`; `Documentation/rebaseline-clean-world-plan.md`; `Project_Knowledge/project-state/07-milestone-status.md`; domain `milestones.md` files; W0–W3 in `Documentation/asset-pipeline/world-asset-production.md` | `MIGRATE` | Existing M0–M8, R4 and W0–W3 surfaces must receive the migration mapping without a new roadmap or loss of data/admission/collision gates. | Item 6. |
| DOC-08 | `Documentation/asset-pipeline/{README,pixellab-operations,style-system,import-contract,promotion-recovery}.md`; `Documentation/prompts/duskroots-asset-generation-masterprompt.md` | `MIGRATE` | Provider-specific PixelLab generation/auth language changes; staging, safe import, technical validation, human review, promotion, recovery and runtime isolation remain useful. | Items 7–9; obsolete provider-only remnants are reconsidered in item 20. |
| DOC-09 | `Documentation/asset-pipeline/world-asset-production.md`; `Documentation/domains/art-and-presentation/known-issues.md::ART-011`; `Documentation/issues/open-issues.md::QA-006` | `MIGRATE` | GPT Image 2.0 is the superseded target provider, while `0/500`, stable semantic IDs, batches of at most 25, first-100 skill gate and promotion/QA separation remain binding inputs. | Item 18. |
| DOC-10 | `docs/animation-pipeline/{README,standard,profiles,production,integration,qa-cli,reference-register.json}` | `REPAIR` | Reference, raster, QA, hash, backup and promotion rules are valid. `integration.md` still states eight frames/8×1 sheets and provider-era production details despite the binding individual-per-clip frame rule. | Item 5 for contradictory wording; item 7 for workflow migration. |
| DOC-11 | `Documentation/{character-animation-masterprompt,duskroot-character-animation-prompt,claude-code-duskroot-character-walk}.md` | `DELETE` | Superseded/duplicate execution prompts. The Claude walk prompt still names the old farmer manifest/catalog path; current skills and `docs/animation-pipeline/` own the reusable workflow. | Item 20, only after item 7 preserves unique valid content and zero-reference proof passes. |
| DOC-12 | `Documentation/claude-code-3d-assets-goal.md`; `MCPs/{README,blender-lab}.md` | `DELETE` | Active instructions for the removed Blender/GLB world-production workstream and its project-specific MCP route. They are still linked from the root README, so they are not deletable yet. | Item 20 after item 5 repairs routes and backup/zero-reference proof passes. |
| DOC-13 | `Documentation/coordination-status.md`; `game/art/README.md`; `Tests/README.md` | `REPAIR` | Mixed historical facts and current routing with statements that the 3D environment pipeline remains active, plus old Blender/material gates. | Item 5 for terminology; item 20 for verified obsolete routes/tests. |
| DOC-14 | `Documentation/execution.md`; `Documentation/progress/`; `Project_Knowledge/project-state/history/`; `Project_Knowledge/project-state/snapshots/`; `artifacts/animation-pipeline-validation/documentation-snapshot/` | `KEEP` | Dated execution, progress and snapshot evidence is not current architecture authority and must not be rewritten as if it were. | Preserve as history through item 20. |
| DOC-15 | `Documentation/rebaseline/R1-clean-shell.md`; `artifacts/render-spike/`; `artifacts/blender-mcp-acceptance/` | `KEEP` | Historical phase evidence and retained diagnostic/reference captures. They prove neither production 3D authority nor final art acceptance. | Item 19 may use the comparison evidence; item 20 must retain or externally back it up. |
| DOC-16 | `Documentation/domains/ui-and-input/typography.md`; UI/domain `Label3D` references; `game/art/fonts/provenance.json` | `KEEP` | `Label3D` is a spatial text node and allowed technical presentation, not a 3D asset-production pipeline. | Item 5 must not remove valid typography/Label3D rules. |

## Runtime and presentation call sites

| ID | Concrete path / symbol / call site | Class | Evidence and rationale | Later owner |
|---|---|---|---|---|
| RUN-01 | `game/project.godot::run/main_scene` → `game/scenes/main.tscn` → `game/scripts/presentation/app.gd::_ready` | `KEEP` | Normal startup is the production entry. `app.gd` instantiates `create_world()`, player, orthographic camera, lighting, flashlight, HUD and menu. | Preserve through item 19. |
| RUN-02 | `game/scripts/presentation/app.gd::create_world` → `BootstrapWorld.new()` → `game/scripts/world/world_root.gd` | `KEEP` | Current production world is still the bounded bootstrap; it is not the generated technical scene. | Item 19 changes only visible presentation as required. |
| RUN-03 | `game/scripts/world/world_root.gd::{Node3D,WorldAddress,ChunkManager,GroundCollision}` | `KEEP` | World space, stable address/config data and collision-bearing fallback are allowed technical infrastructure. | Items 6 and 19 preserve these contracts. |
| RUN-04 | `game/scripts/world/world_root.gd::_ready::{BoxMesh,MeshInstance3D("NeutralSurface")}` | `MIGRATE` | Visible neutral 3D box is an accepted temporary bootstrap/blockout, not target world art. Collision ownership is separate and retained. | Item 19. |
| RUN-05 | `game/scripts/gameplay/player.gd::{CHARACTER_ID,AnimatedSprite3D,AssetCatalog.apply_pivot}`; `game/scripts/presentation/{sprite_actor,sprite_animation_system}.gd` | `KEEP` | Active player/actors already render 2D frames as nearest-filtered camera-facing sprites in world space with registry-driven pivots. | Item 19 consolidates placement metadata without replacing gameplay. |
| RUN-06 | `game/scripts/presentation/app.gd::{Camera3D,DirectionalLight3D}`; `game/scripts/presentation/{character_light,flashlight,post_process}.gd` | `KEEP` | Orthographic camera, lighting, planar QuadMesh halos/cone and screen post-process are technical/presentation systems, not a Blender/world-mesh production pipeline. | Item 19 verifies shared placement/occlusion behavior. |
| RUN-07 | `game/scenes/generated_world.tscn` → `generated_world_scene.gd::create_world` → `GeneratedWorld.new()` | `KEEP` | Separate opt-in scene, explicitly titled “Technical terrain prototype”; it disables normal save/menu exposure and never replaces `run/main_scene`. | Item 19 retains the diagnostic boundary. |
| RUN-08 | `game/scripts/world/{chunk_runtime_coordinator,world_generation_result_batch,generated_world}.gd`; remaining data/semantic/address scripts in `game/scripts/world/` | `KEEP` | Deterministic generation, admission/lifecycle, stable addressing, semantic surfaces and collision readiness are representation-independent. | Item 6 maps them; item 19 must preserve them. |
| RUN-09 | `game/scripts/world/terrain_presenter.gd::build::{ConcavePolygonShape3D,TerrainCollision}` | `KEEP` | Generated collision is invisible technical infrastructure and separate from visible output. | Item 19. |
| RUN-10 | `game/scripts/world/terrain_presenter.gd::build::{ArrayMesh,MeshInstance3D("TechnicalTerrain")}` | `MIGRATE` | The current unshaded triangle mesh is explicitly temporary visible 3D terrain. | Item 19. |
| RUN-11 | `game/scripts/world/render_spike.gd::MODES["reference_3d","spatial_2d"]`; `game/tests/render_spike_*`; `game/tests/test_render_spike.gd` | `KEEP` | Isolated R3 comparison/diagnostic only. `spatial_2d` uses camera-facing baked sprite quads; the 3D mode is not a production alternative. | Item 19 may use its evidence; item 20 must not misclassify it as active art. |
| RUN-12 | `tools/bake_render_spike.py`; `artifacts/render-spike/r3-bake-v01/`; `artifacts/render-spike/r3-bake-v02/` | `KEEP` | Retained diagnostic bake/reference inputs explicitly allowed by the architecture decision. | Preserve through item 19; item 20 requires an evidence-retention decision. |
| RUN-13 | `game/tests/test_art_ui.gd` surface-material loop; `tools/check.py` texture/material checks | `REPAIR` | Mixed useful presentation/registry checks with obsolete `game/art/3d/materials/surfaces/` coupling. No test is removed in item 4. | Item 20 after replacement coverage exists. |
| RUN-14 | `game/tests/capture_material_lab.gd` | `DELETE` | Dedicated visible 3D box/material capture with no target-workflow role. | Item 20 after zero-reference proof and backup. |
| RUN-15 | `game/art/3d/source/`; `export/`; `tools/`; `docs/`; `modules/`; `previews/` | `DELETE` | Complete Blender/GLB environment-production pipeline. No gameplay scene/runtime script references any exported GLB. | Item 20 after all remaining documentation/check references are removed, zero-reference proof passes and backup is verified. |
| RUN-16 | `game/art/3d/materials/surfaces/`; `game/art/3d/textures/` | `DELETE` | Ten 3D shader materials and 30 imported textures remain referenced only by the material checks/capture above. | Item 20 after RUN-13/14 are resolved and backup is verified. |
| RUN-17 | `game/art/3d/materials/palette.json`; diagnostic bake manifests | `KEEP` | Colour/reference evidence is explicitly preserved independently of visible 3D production. | Item 20 records the retained evidence location. |
| RUN-18 | `game/project.godot::import/blender/enabled=false` | `KEEP` | Direct Blender import is already disabled; preserving this prevents implicit source-pipeline reactivation. | Item 20. |

## Providers, assets, skills, adapters and registries

| ID | Concrete path / symbol | Class | Evidence and rationale | Later owner |
|---|---|---|---|---|
| AST-01 | `game/assets/registry/assets.json`; `game/scripts/assets/{asset_registry,asset_loader}.gd` | `KEEP` | Canonical runtime registry has 95 entries: one approved `duskroot_default`, 94 legacy records, and `active_assets.player = duskroot_default`. Gameplay reads this registry, not staging or providers. | Preserve through items 7–19. |
| AST-02 | `game/scripts/assets/asset_contract.gd::{DIRECTIONS,STATUSES,FORMATS,entry_errors}` | `MIGRATE` | Safe IDs/paths/statuses and validation remain useful; the category whitelist currently covers only characters/animals/NPCs/creatures/items and lacks world-asset/footprint contracts. | Item 18 for world categories; item 19 for placement metadata. |
| AST-03 | `game/scripts/assets/generated_asset_actor.gd::configure`; `game/scripts/presentation/sprite_actor.gd::configure` | `KEEP` | Provider-independent sprite-frame loading, nearest filtering, billboarding, pivot application and isolated review/runtime actors. | Item 19 consolidates scale/anchor/footprint/occlusion behavior. |
| AST-04 | `game/assets/runtime/characters/duskroot_default/quality_v5/`; `game/assets/source/duskroot_default/quality_v5/`; registry key `characters:duskroot_default` | `KEEP` | Active approved local composition: 72 clips, eight existing directions, 256×256 frame contract, anchor `[128,192]`. Item 4 changes none of it. | Item 13 keeps it active until separate authorization; item 20 must not delete it. |
| AST-05 | `game/art/references/character/Idle/rotations/south.png`; `game/assets/references/provenance/rifthollow_south_v1.json`; controlled copies `game/assets/references/style/{rifthollow_south_v1.png,rifthollow_default_8view_v1/south.png}` | `KEEP` | All three image bytes share SHA-256 `d78792b4b247913258ccaa47c0e84dd6f2271e7532b7225b9d072e41004b0cfc`. The Sprite-Fusion input is the complete normal Idle/South image, never separated parts. | Item 10 locks this exact input/provenance. |
| AST-06 | `game/assets/references/style/rifthollow_default_8view_v1/`; `game/assets/references/provenance/rifthollow_default_8view_v1.json`; `game/assets/registry/styles/duskroots_rifthollow_{v1,v2}.json` | `MIGRATE` | Retained PixelLab comparison/provenance and style/anatomy knowledge. They must not replace AST-05 as the Sprite-Fusion input, and their fixed provider-era clip counts do not create a universal animation frame count. | Items 7 and 10; item 17 owns the explicit four-frame minimal Idle only. |
| AST-07 | `game/art/2d/characters/player/duskroot/rigging_test/body_parts/`; `game/assets/source/duskroot_default/quality_v5/parts/`; hidden `main.tscn::Duskroot/Body` authoring rig | `KEEP` | Source/provenance and hidden authoring support remain referenced. They are not the canonical Sprite-Fusion input. | Item 20 may reassess only after zero-reference proof; active/source preservation remains binding. |
| AST-08 | root `idle_south_spritesheet.png` | `DELETE` | Unreferenced 1384×299 output (SHA-256 `e9a240a4c0270ee0f1a0b7ad91e3fabb9af33fa642e58e9444cf027ddf994307`), not AST-05 and not an active registry asset. | Item 20 after verified backup/zero-reference proof. |
| AST-09 | registry key `creatures:fox`; `docs/animation-pipeline/fox.md`; isolated `artifacts/fox/` candidates | `MIGRATE` | Stable ID exists as non-runtime-compatible legacy atlas; the complete canonical Fadenfuchs South-Idle input is not yet locked in the runtime registry. Existing isolated references remain comparison evidence. | Items 14–16. |
| AST-10 | `tools/pixellab/{client,cli,prompts}.py`; `Documentation/asset-pipeline/pixellab-operations.md` | `MIGRATE` | PixelLab-specific HTTP/auth/job/generation implementation (`PIXELLAB_API_TOKEN`, `https://api.pixellab.ai/v2`) is not the target provider path. | Item 8 builds the central Sprite-Fusion adapter; item 20 removes superseded provider-only code after zero references. |
| AST-11 | `tools/pixellab/{importer,validator,promotion}.py`; `tools/pixellab/{test_pipeline,test_promotion}.py` | `MIGRATE` | Safe extraction/normalization, technical PNG validation, journaled promotion and activation separation are provider-independent concepts worth reusing; their namespace/tests are provider-coupled. | Item 8 reuses/extracts only necessary logic; item 20 removes obsolete provider regression remnants. |
| AST-12 | `game/scripts/assets/asset_lab.gd::{generation_arguments,request_live_generation,promote_selected}`; `game/scenes/asset_lab.tscn` | `REPAIR` | Mixed reusable review/promotion UI with direct PixelLab CLI/token/process coupling. Gameplay still has no provider dependency. | Item 8. |
| AST-13 | `game/assets/staging/rifthollow-pipeline-dryrun-20260908-163259/`; `rifthollow-player-female-v1-20260908-181628/`; `rifthollow-player-female-v2-20260908-201218/` | `KEEP` | Historical dry-run/rejected/request provenance; none is runtime-compatible or active. | Item 20 retains it as evidence unless an independently verified archival decision says otherwise. |
| AST-14 | absent `tools/sprite_fusion/` (the only matching repository paths are the specification and baseline) | `MIGRATE` | The required central adapter does not exist; no guessed endpoint or parallel implementation was found. | Item 8. |
| AST-15 | `.gitignore`; absent `.env.example`; absent `SPRITE_FUSION_API_KEY` implementation | `MIGRATE` | Current ignore file does not list `.env`, and only the plan/specification names the new process-only secret. No secret was read or written. | Item 9. |
| AST-16 | `.agents/skills/duskroot-animate/SKILL.md`; `.agents/skills/duskroot-character-variant/SKILL.md`; their foundation resources | `MIGRATE` | Current authoring is parts/compositor/foundation-first. Identity, raster, direction, hash and human-review gates remain; production internals must move to the approved Sprite-Fusion workflow. | Item 7. |
| AST-17 | `.agents/skills/duskroot-animation-qa/SKILL.md`; `.agents/skills/duskroot-animation-integrate/SKILL.md`; `tools/animation_pipeline/` | `KEEP` | Provider-independent technical/visual QA, hashes, separate human approval, dated backup, UID safety and authorized integration remain binding. Each animation keeps its own motion-derived frame count/timing. | Item 7 preserves and only adapts input metadata where needed. |
| AST-18 | absent `.agents/skills/duskroot-world-assets/`; gate in `Documentation/asset-pipeline/world-asset-production.md` | `MIGRATE` | No world-asset skill exists because the recorded accepted count is still `0/500`; the first 100 accepted IDs remain the skill-creation gate. | Item 18. |
| AST-19 | absent world-asset runtime/staging catalogue under `game/assets/`; registry category whitelist in `asset_contract.gd` | `KEEP` | Confirms `0/500` and no hidden provider/runtime implementation. Absence is status evidence, not a defect repaired in item 4. | Item 18. |
| AST-20 | `game/art/2d/duskroot_asset_manifest.json`; registry field `legacy_source`; `tools/pixellab/cli.py::registry import-legacy` | `KEEP` | Read-only legacy import/provenance source; current runtime goes through `assets.json`/`asset_loader.gd`. | Item 20 may retain it as provenance; do not reintroduce it as runtime authority. |

## Godot imports and UIDs

UID classification concerns identity preservation as well as later content
ownership. Item 4 performed no reimport and changed no UID.

| ID | Concrete import / UID evidence | Class | Evidence and rationale | Later owner |
|---|---|---|---|---|
| UID-01 | `game/scenes/main.tscn` = `uid://bd5srxbo8evlf`; `app.gd.uid` = `uid://b4qqwuhhuhohq` | `KEEP` | Production entry scene and script identity. | Preserve through item 19. |
| UID-02 | `player.gd.uid` = `uid://cwd513xycsie4`; `sprite_actor.gd.uid` = `uid://bik1gxb56w4bu`; `sprite_animation_system.gd.uid` = `uid://c5luqnojarksf`; `character_light.gd.uid` = `uid://domos7kaxfqfy`; `post_process.gd.uid` = `uid://s6jdhpd6nwdc`; `flashlight.gd.uid` = `uid://dmybggi18dge7` | `KEEP` | Active sprite/presentation identities. | Item 19 must preserve them unless a separately evidenced replacement is required. |
| UID-03 | `game/scripts/assets/{asset_contract,asset_lab,asset_loader,asset_registry,generated_asset_actor}.gd.uid` = `uid://deppr3h46vxkg`, `uid://50a0bnvurl3p`, `uid://d1sxsh66sua6j`, `uid://ccgwxf6ytbhox`, `uid://ciom0eaahefab` | `KEEP` | Existing registry/review/runtime adapter identities. | Items 8, 18 and 19 modify in place where required. |
| UID-04 | `world_root.gd.uid` = `uid://duhge760kqap5`; `generated_world_scene.gd.uid` = `uid://bxp2hc85wmaap`; `generated_world.gd.uid` = `uid://3sufrb4gdqhk`; `terrain_presenter.gd.uid` = `uid://ut0t5jlbyn4k`; `chunk_runtime_coordinator.gd.uid` = `uid://dn0odk6eksfyf`; `world_generation_result_batch.gd.uid` = `uid://dxrvk1welwgnn`; `render_spike.gd.uid` = `uid://p5nuacreldpd` | `KEEP` | Technical world/data/presentation identities. Visible mesh code is separately `MIGRATE`; the UIDs are not deletion candidates. | Items 6 and 19. |
| UID-05 | `game/assets/runtime/characters/duskroot_default/quality_v5/**/*.png.import` | `KEEP` | 520 import sidecars, 520 distinct UIDs; samples `animations/idle/south/frame_00.png.import` = `uid://buy05nem6a5o4` and `animations/walk/west/frame_07.png.import` = `uid://bqpubynrlkgyb`. | Item 13 preservation gate; no reimport in this sequence without authorization. |
| UID-06 | `game/art/references/character/Idle/rotations/south.png.import` = `uid://dked446yfchld`; controlled `rifthollow_south_v1.png.import` = `uid://c6gekfs2a7l45` | `KEEP` | Canonical full South reference and controlled copy imports. | Item 10. |
| UID-07 | Six `main.tscn` body-part imports: torso `uid://doyve3s2qiqfu`, legs `uid://be42tv18tf3hy` / `uid://08uh6vph5ner`, arms `uid://7d2whr4e0ott` / `uid://ld2tcyd6uu4p`, head `uid://claqiemgx2h8y` | `KEEP` | Concrete hidden authoring-rig references prove the part files are not zero-reference. They are not AST-05. | Item 20 may reassess only after scene-reference removal is separately authorized. |
| UID-08 | `game/art/3d/export/**/*.glb.import` | `DELETE` | 160 sidecars with 160 distinct UIDs. Representative UIDs: buildings `uid://txbrdhls4rnv`, farm `uid://s3jyyl5wqe`, infra `uid://stapk4vr6ocp`, modules `uid://nhcrjxt5ljf8`, nature `uid://s2jxmh6yg7ia`, props `uid://bequ7x5v2tj75`, village `uid://dnmox3qf3hf1y`. | Item 20 together with their GLBs, only after zero-reference proof and backup. |
| UID-09 | `game/art/3d/textures/*.png.import`; `dr_surface_wood_albedo.png.import` = `uid://bypm3f1lporxk` | `DELETE` | 30 sidecars with 30 distinct UIDs, coupled only to the obsolete surface resources/checks. | Item 20 after RUN-13/14 and backup. |
| UID-10 | `game/art/3d/godot_import_check.gd.uid` = `uid://cfl3sru5lahak` | `DELETE` | UID belongs solely to the obsolete GLB bulk-import verifier. | Item 20 with RUN-15. |
| UID-11 | all `game/**/*.gd.uid` | `KEEP` | 116 `.gd.uid` files and 116 distinct values at inventory time; no duplicate script UID was found. This is identity evidence, not runtime acceptance. | Any later item modifying a script must preserve or explicitly account for its UID. |

## Closed inventory conclusions and remaining work

- Item 4 classifies repository material only. Nothing in a `MIGRATE`, `REPAIR`
  or `DELETE` row has been changed accordingly.
- `KEEP` technical 3D infrastructure is not a visible-3D exception.
- `DELETE` candidates still have references in routers, checks or import
  metadata; item 20 must prove zero references after the owning earlier items.
- Active `duskroot_default`/`quality_v5`, all of its imports, the canonical
  complete Idle/South image and the existing registry selection remain
  unchanged.
- Later animations retain individual motion-derived frame counts, durations,
  phases and loop decisions. The explicit four-frame minimal Idle in item 17
  applies only to that clip.
- Item 5 is the sole next chronological step: repair contradictory core/domain
  documentation and standardize presentation terminology without beginning
  skill, adapter, provider, asset, runtime or deletion work.
