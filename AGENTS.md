# Duskroots project guidance

Godot project: `game/project.godot`; project scope is this Farming directory (currently no Git repository). Follow the user's supplied Global Codex Operating Base. Load only relevant domain documentation. Do not modify unrelated active work. Root `README.md`, `Documentation/domains/`, and `Project_Knowledge/project-state/README.md` provide navigation; historical statuses are not fresh runtime evidence.

**Binding product plan (2026-09-24): [Documentation/alpha-plan.md](Documentation/alpha-plan.md)** — first Steam Playtest, phases A1-A9, many points still to be asked of the user (§13). Sprite-Fusion items 12-20 are shelved.

Sprite-Fusion, PixelLab and the 2D part-based animation pipeline are archived (2026-09-24, external backup `~/Desktop/Duskroot_Archive/2026-09-24_old_player_character_and_pipelines.zip`, sha256 `f335bb89…`); their documents are historical evidence only.

Binding presentation decision: [Documentation/architecture.md](Documentation/architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20) with domain consequences in [art and presentation decisions](Documentation/domains/art-and-presentation/decisions.md). Duskroots targets 2D-sprite-driven spatial 2.5D presentation; this accepted documentation decision is not runtime or asset implementation. The clean-world plan owns the remaining ordered migration.

## Character pipeline (binding, 2026-09-24)

The only character and asset production path is the Blender pixel pipeline: canonical brief [docs/pipeline/DUSKROOT_BLENDER_PIXEL_PIPELINE.md](docs/pipeline/DUSKROOT_BLENDER_PIXEL_PIPELINE.md), implementation state and decisions in [docs/pipeline/README.md](docs/pipeline/README.md), tools in `tools/blender_pixel/`. The binding player character is `rifthollow` (master `art/blender/characters/rifthollow/rifthollow_master.blend`, runtime `game/assets/runtime/characters/rifthollow/v1/`, exported by `tools/blender_pixel/godot_export.py`). The old `duskroot_default` player, its assets and the old pipelines (PixelLab, Asset Lab generation, Sprite-Fusion, `tools/animation_pipeline`, `.agents/skills/duskroot-*`) are archived. Slime and Moosling assets stay. Choose and document an individual frame count per animation from its motion phases; explicit user counts win.

Direction rule (amended 2026-09-24): the player renders and faces all eight directions (`OctantFacing`, W+D faces north-east, hysteresis near octant boundaries). All Blender-rebuilt creatures use `OctantFacing` too: Slime v3 (`slime_motion.gd`), Moosling v3 (`moosling.gd`) and Fadenfuchs (`fadenfuchs.gd`) (confirmed 2026-09-28). Directional actors not yet rebuilt through the Blender pipeline keep the four-direction `CardinalFacing` rule (analog: dominant axis with hysteresis). `CardinalFacing` also owns the camera yaw and the world/screen conversion.

Before integration: fresh technical PASS, individually resolved visual REVIEWs, original-size/NN/playback evidence for every required direction, exact hashes, authorized scope, and a verified dated backup outside `game/`. Preserve physics, movement and input. The Rifthollow strike combo (the rift tool's fight mode), the sits (ground, rest, edge, chair), turn, start/stop transitions, idle variants and gestures are authored and integrated (user approval 2026-09-30, docs/pipeline/README.md); any missing clip still fails closed. Do not introduce duplicate Godot resource imports/UIDs or bulk-delete directories. Any changed input invalidates its review. A new skill or passing headless tests does not authorize swapping active art.

Post-processing (user decision 2026-09-26): the Duskroot full-frame filter (`post_process.gd`, `dr_post_duskroot.gdshader`) is removed completely; the game has no screen filter. It must be rebuilt later as proper post-processing, never as a UI overlay; requirements in [Documentation/domains/art-and-presentation/post-processing.md](Documentation/domains/art-and-presentation/post-processing.md).

The Blender pipeline was developed on `feature/blender-pixel-pipeline` and merged into `main` on 2026-09-25; state and next steps: docs/pipeline/README.md.
