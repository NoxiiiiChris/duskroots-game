# Duskroots

## Binding presentation direction

Duskroots targets a **2D-sprite-driven spatial 2.5D presentation**. Visible
characters, creatures, buildings, trees, props, terrain and effects use
sprites, tiles, decals or equivalent 2D assets by default. Placement, sorting,
camera, scale, anchors, occlusion, parallax, shadows and composition create the
spatial depth. Node3D/world coordinates, logical height/depth, semantic terrain,
collision, navigation, lighting, cameras and invisible proxies remain valid
technical infrastructure; diagnostic 3D comparisons and retained bake/source
references are not production-art exceptions. See the binding
[architecture decision](Documentation/architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20)
and ordered [Sprite-Fusion migration](Documentation/rebaseline-clean-world-plan.md).

Future direction-dependent presentation uses only North, South, East and West.
Diagonal movement remains normalized and resolves visibly by the binding
dominant-axis/last-facing rule. Existing active quality_v5 eight-direction
assets stay unchanged until a separately authorized, tested migration.

2026-09-12 R4 remains `Partially Implemented`: isolated immutable
`r4-chunk-generation-request-envelope-v1` binds only Ledger.started tickets to
public Generator-v1 identity, with complete Ledger and generator snapshots.
Focused2 and sole aggregate PASS. All17 prior R4 contracts/sources/UIDs/goldens frozen.
Accepted private Ledger validation is LOCAL, never historical authenticity or wire/save authority.
No generator execution, workers, Manager or production effect.
[Current contract and evidence](Documentation/rebaseline/R4-chunk-generation-request-envelope-v1.md).

The product is currently being rebaselined toward the Rifthollow RPG described
in [`Duskroots_Technical_Design_Paper.md`](Duskroots_Technical_Design_Paper.md).
The player species is the **Rifthollow**: black, readable silhouettes lit from
within through luminous rifts.
The runnable project below is the clean local Duskroot foundation and
already provides implemented directional idle/walk/run/jump/sit/sleep states,
the 2D body-rift glow shader and the HQ-v3 HUD presentation framework. It must
not be read as evidence that player-vitals/stamina, rift-energy gameplay, the
procedural world, dungeons, curve presentation or co-op slice is implemented.

The current product name is **Duskroots**. Existing `Duskroot` project/save
identifiers and `duskroot` asset paths remain stable for compatibility. The
supplied logo still contains the previous spelling and awaits revised artwork.

Implemented transition (2026-09-12): R1 removed the populated valley, houses,
signs, plots/props and all main-world NPC/animal/creature fixtures, replacing
them with a neutral collision surface. R2 removed the deprecated inventory/
shared-storage and coupled farming state and added a strict schema-3 save
boundary. R3 data/render diagnostics remain partial; R4 is Partially Implemented. Track gates in
[the clean-world rebaseline plan](Documentation/rebaseline-clean-world-plan.md).
The quality_v5 player, body-rift glow, camera/presentation and HQ-v3 HUD must be
preserved.

Godot **4.5.2** local Duskroot foundation, **not an accepted multiplayer slice**.
The R1 world is an empty bounded 3D collision surface with the preserved 2D
Rifthollow, orthographic isometric camera and screen-relative controls.
Farming/removed-station actions are unavailable; local time/weather and minimal
schema-3 saves remain. There is no inventory UI or resource model.
Duskroot's current presentation uses a dark indigo/violet
night atmosphere, warm actor light anchors, a dominant grain/sharpening filter
and an automatic mouse-directed flashlight with a shadowed 3D light plus a
Compatibility fallback cone. No buildings or crops are instantiated. The floating HUD uses transparent
brass frames and fluid shaders for visual health, rift-energy and stamina slots;
their values remain placeholders until `PlayerVitalsState` is implemented.
The title/menu remains active; inventory styling is historical, not runtime UI.
Rubik is bundled for all screen UI; Pixelify Sans is reserved for lore/dialogue and world text. NPC/animal domain behavior, ENet co-op and
final export remain open work.

## Asset system

Generated 2D assets use the controlled registry pipeline under
[`game/assets/`](game/assets/README.md). New runtime code reads
`game/assets/registry/assets.json`; the former 2D manifest is retained only as a
legacy import source. All 95 old records remain available with stable IDs.
PixelLab generation and the Asset Lab generator form below describe the
retained pre-migration implementation, not target provider authority. Sprite
Fusion is the target central production workflow where applicable; later
migration items 7–9 and 18 own provider/skill/auth changes. Staging, technical
validation, real Godot review, manual promotion and separate activation remain
binding gates.

The retained Asset Lab includes a `Generate` tab for direct character instructions,
binding body presets, the default eight-view Rifthollow reference or an explicit
from-scratch path, standard/Pro selection, size/seed controls and a masked
PixelLab API-key field. The key exists only in memory for the confirmed live
child process and is never saved or passed as a command-line argument. Dry-run
remains the default. These eight-view controls describe retained PixelLab
tooling, not the future four-cardinal direction target.

The retained provider implementation's first supported generated slice is a Rifthollow player with eight
directions and `idle`, `walk`, `run` and `action`. One v1 live candidate was
generated and rejected after visual review because its rear head split into a
two-lobed shape and its requested feminine silhouette remained too close to the
default body. The corrected v2 workflow remains available as tooling, but
character-sprite generation is deliberately paused and no new job or promotion
is part of the current work. If production art resumes, it may use a separate
external authoring/generation workflow with explicit North/South/East/West
checks for ears, stature, limb proportions and rear-arm anatomy. Diagonal
movement maps to those cardinal visible states. `duskroot_default`
retains its stable ID and uses the integrated local `quality_v5` revision;
the rejected generated candidate is separate. See the
[asset-pipeline guide](Documentation/asset-pipeline/README.md).

## Run

Working directory for every command below:

```sh
cd '/Users/christiandreger/Desktop/Websites - Projekte/Farming'
tools/godot.sh
```

`game/project.godot` can also be imported in the graphical Godot editor; press
F6 on `scenes/main.tscn` or F5 for the project. The locally downloaded engine is
`.tools/Godot.app/Contents/MacOS/Godot`. No network service or secret is needed.

Current R2 controls: WASD/arrows move relative to the screen, Shift
runs, Space jumps,
C sits, F5 saves, F6 opens the two-tab Animation
Lab, Mouse wheel/+ zooms in, Mouse wheel/- zooms out and Escape opens/closes the
local menu. Left click starts one cursor-facing strike, alternating anatomical left/right
on accepted clicks. Reviewed eight-frame clips and source parts are active; see
[animation integration](Documentation/domains/characters/animation-integration.md). Zoom
is smooth and bounded to a moderate range. Use Enter/Tab for menu keyboard
navigation. E/R and legacy tool/seed actions no longer operate invisible stations
or plots; I is unbound. Time/weather and the isolated/protected schema-3 save
workflow remain available;
online co-op is not implemented. The clock is
driven by the local authority
model; it is not yet a network-synchronized time system.

## Fresh machine

Install [Godot 4.5.2](https://godotengine.org/download/archive/4.5.2-stable/)
for your OS, then set the only optional environment variable to its executable:

```sh
export GODOT_BIN='/absolute/path/to/Godot'
tools/godot.sh --editor
```

On Windows use Godot directly with `--path game`; Python checks also accept
`GODOT_BIN`. POSIX launch scripts target macOS/Linux. Python 3 is required only
for the check runner. No pip/npm packages are used.

Current legacy character, animal, NPC and creature sheets live in
[`game/art/2d/`](</Users/christiandreger/Desktop/Websites%20-%20Projekte/Farming/game/art/2d/>).
Their original layout and animation metadata remain in
`duskroot_asset_manifest.json` for migration; the new registry normalizes that
contract and `game/scripts/assets/asset_loader.gd` is the runtime adapter. The
old `items_atlas.svg` is retained art, not an active inventory adapter. Large `overview_*.svg` files are visual
references and are not runtime atlases.

## Verify / preview

```sh
python3 tools/check.py
python3 tools/check_asset_pipeline.py
tools/godot.sh -- --play
tools/godot.sh -- --play --capture
tools/godot.sh res://scenes/asset_lab.tscn
```

The checker imports in the actual engine, then exercises physics, the clean
shell/inventory-absence contract, persistence, UI/camera and isolated world
substrates. Logs go to `artifacts/`. It does not include a fresh graphical
60-second runtime soak; see the [validation boundaries](Project_Knowledge/project-state/06-validation-status.md).
`--capture` needs a graphical display; it writes
`artifacts/milestone-2.png` and exits. Remove `--play` to capture the Duskroot
title screen and supplied logo.
Headless tests cannot establish visual quality or target-PC frame pacing.
`check_asset_pipeline.py` is fully offline. PixelLab is contacted only by an
explicit confirmed live action in the Asset Lab or a
`tools/pixellab/cli.py ... --live` command with `PIXELLAB_API_TOKEN` present.
Those commands document current legacy tooling; they do not authorize a call or
define the target Sprite-Fusion adapter.

## Saves

The runtime accepts only the current Duskroot save envelope. Pre-Duskroot saves
are not supported; the one-time converter for them has been retired.
Schema 3 uses `user://duskroot/saves/rebaseline-v3.json`, strict minimal fields,
atomic writes and verified backups. Earlier/unknown schemas are explicitly
incompatible and cannot be overwritten. The old `hearth.json` path and its
generations are protected before reading or writing; no legacy user save is
migrated or deleted. World-address/player-position persistence remains R3/R4.

## Package

The source project is runnable without export templates. Standalone executable
exports are not configured or validated yet (M8). A source archive is available
as the initial runnable handoff; it requires the engine version above.

```sh
mkdir -p build
zip -r build/duskroot-source.zip game README.md Farming_Game_Master_Prompt.md concept-art Documentation Tests tools Project_Knowledge -x 'game/.godot/*' '*.DS_Store' '*/__pycache__/*'
```

Before a future binary export, install matching templates and create an export
preset in Godot. The eventual command shape is `tools/godot.sh --headless
--export-release '<configured preset name>' '<output path>'`. This is a planned
command template, not a currently working export command or a published build.

## Navigation

- [Technical design paper](Duskroots_Technical_Design_Paper.md)
- [AI development contract](Documentation/ai-development-contract.md)
- [Documentation conductor](Documentation/README.md)
- [Domain documentation](Documentation/domains/)
- [Progress and validation logs](Documentation/progress/README.md)
- [Issue register](Documentation/issues/)
- [Architecture and risk register](Documentation/architecture.md)
- [Art and UI direction](Documentation/art-direction.md)
- [Generated asset pipeline](Documentation/asset-pipeline/README.md)
- [Asset-generation masterprompt](Documentation/prompts/duskroots-asset-generation-masterprompt.md)
- [Duskroot art layout](game/art/README.md)
- [Duskroot reference assets](game/art/references/README.md)
- [Light and isolation ideas](Project_Knowledge/ideas/duskroot-light-isolation/README.md)
- [Retained historical 3D asset brief](Documentation/claude-code-3d-assets-goal.md)
- [Milestone scope and acceptance](Documentation/milestones.md)
- [Clean-world and inventory-removal transition](Documentation/rebaseline-clean-world-plan.md)
- [Full autonomous development Goal](Documentation/prompts/duskroots-full-development-goal.md)
- [Exact-session retrieval prompt](Documentation/prompts/session-retrieval-clean-world-rebaseline.md)
- [Current implementation and release status](Project_Knowledge/project-state/README.md)
- [Test matrix and manual co-op acceptance](Tests/README.md)
- [Execution record and third-party tooling](Documentation/execution.md)
- [Retained Blender diagnostic/reference route](MCPs/blender-lab.md)
- [Duskroot character animation implementation prompt](Documentation/duskroot-character-animation-prompt.md)
- [Reusable character animation masterprompt](Documentation/character-animation-masterprompt.md)
- [Concept reference set](concept-art/README.md)
- [Current master prompt](Farming_Game_Master_Prompt.md)
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](Documentation/domains/ui-and-input/typography.md).

Animation authoring/QA now uses the project-local [Duskroot animation skills](docs/animation-pipeline/README.md). See that index for source-backed references, candidate-only tests and explicit remaining limits. Older generic production prompt instructions are superseded for the body-part workflow; historical records remain evidence.
