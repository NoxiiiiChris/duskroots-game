# Codex integration status — 2026-09-06

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

Current architecture override (2026-09-20): this file retains evidence from the
former 3D environment workstream; it is not an active production route. Visible
characters, creatures, buildings, trees, props, terrain and effects use 2D
sprites, tiles, sheets, decals or masks by default in the binding spatial 2.5D
presentation. The `game/art/3d/` sources, exports and Blender evidence are
retained diagnostic/reference inputs pending item 20, not production
alternatives. Node3D/world space, logical height/depth, collision, navigation,
lighting, cameras and invisible proxies remain valid technical infrastructure.
PixelLab wording below is retained pre-migration implementation evidence;
Sprite Fusion is the target central workflow where applicable.

Rebaseline override (2026-09-10): no 3D building or prop may be placed in the
clean runtime during R1-R4. Existing exports remain source/library inputs only;
future settlement placement waits for an explicit post-chunk content contract.

This is the Duskroot integration record for the local 3D workstream. It does
not replace any future artist-authored production notes.

## Historical 2026-09-08 asset-pipeline coordination boundary

At that checkpoint the PixelLab system owned generated 2D character candidates
only. The then-separate Claude/Blender environment pipeline and procedural-
shader 3D energy-tool assumption are superseded as production targets by the
current override above. New 2D art resolves through
`game/assets/registry/assets.json`; the old manifest is retained only for
legacy migration. The standalone Asset Lab may render the existing 3D valley
for visual context but does not claim ownership of its models or placement.
Its generator tab is only a front end to the local 2D CLI; a pasted PixelLab
key remains masked and ephemeral and does not enter the 3D workstream.
Its generator form invokes only the local 2D PixelLab CLI; the API key remains
ephemeral and does not cross into gameplay or the 3D workstream.

The active generation prompt is now
`Documentation/prompts/duskroots-asset-generation-masterprompt.md`. The old
Claude character-walk prompt is deprecated; the 3D asset goal remains a
separate historical/workstream brief and must not be used to generate 2D
characters, items or creatures.

## Instruction and workstream checks

- Read the replacement goal, current master prompt, art contract, current
  project-state documents, supplied atlas README and
  `Documentation/claude-code-3d-assets-goal.md`.
- At the 2026-09-06 checkpoint root `AGENTS.md` did not physically exist. It
  exists now and is the current agent router; the old absence remains
  historical evidence only.
- `claude auth status` found the installed CLI but reported `loggedIn: false`
  and `authMethod: none` (exit 1). No Claude code/architecture/asset review was
  executed or claimed.
- At the initial check `game/art/3d/` did not exist. The existing smoke-test
  exports are now in the Duskroot namespace as `DR_PROP_SmokeBarrel_A.glb`,
  `DR_PROP_SmokeCrate_A.glb` and `DR_PROP_SmokeCrate_A_lod1.glb` under
  `game/art/3d/export/props/`. The subsequent check found an empty `docs/`
  directory and no README/JSON export status. These files were inventoried and
  their GLB metadata inspected read-only; no integration readiness is assumed.
  Inspection evidence is in `artifacts/claude-export-inspection.json`; this
  inventory is not evidence of final level placement.
- Blender 5.1.1 is available at the local application path. The controlled
  namespace migration updated only identifiers/references in the 3D pipeline;
  builder runs completed for modules, buildings, farm, infrastructure, props
  and smoke, and the resulting GLBs were reimported by Godot. Geometry and
  materials were not intentionally changed.

## Ownership and contract

The retained modular GLB exports and `.blend` sources are named with the Duskroot
namespace (`DR_Smoke.blend`, `DR_Kit_Modules.blend` and corresponding groups).
Godot's direct Blender importer remains disabled in `game/project.godot`, while
GLB/glTF imports remain enabled. The exports are retained diagnostic/reference
inputs and are not candidates for later production placement without a new
concrete documented technical exception.

Reference: [Godot 4.5 Blender importer settings](https://docs.godotengine.org/en/4.5/classes/class_editorsceneformatimporterblend.html).

The existing Godot blockout is retained as technical evidence until the
sprite-driven visible layer replaces it. The namespace pass was an identifier
migration only; it grants no production-art or placement authority.

The historical Claude task brief allowed some world items to be 3D. The binding
architecture now requires both environmental props and gameplay-item
representations to follow the visible 2D default. No conflicting export has
been integrated.

## Sprite stabilization delivered

- Every physically present character, animal, NPC and creature sheet now runs
  through the expanded canonical manifest. Missing optional files were not
  invented. The new 56-icon `items_atlas.svg` replaced the old item atlas, with
  explicit aliases for the current crop IDs.
- Atlas construction validates frame bounds, finite dimensions, frame counts,
  playback speeds and loops before constructing clips. Missing optional sheets
  return an empty result without an engine resource-load error.
- Player and fixture feet use the manifest anchor/baseline in billboard space.
- Occlusion mirrors the primary sprite through animation/frame signals and has
  no separate playback clock. Confirmed new actions restart the applicable
  clip; wall-blocked motion settles into idle.
- `sprite_actor.gd` remains presentation-only for isolated review. R1 removes
  `sprite_showcase.gd` and `game/data/sprite_fixtures.json`; no main-world
  demonstration placements or cycling remain. This is not NPC/animal gameplay.
- Corrected the satchel close button's focused text contrast after inspecting
  the actual inventory capture.

Remaining: dedicated directional/plant/water/emote sheets, domain behavior,
formal art-review of the DR exports, ENet/reconnect, complete slice and release
QA. The large `overview_*.svg` files are reference/contact sheets, not runtime
atlases, and remain intentionally outside the loader.
