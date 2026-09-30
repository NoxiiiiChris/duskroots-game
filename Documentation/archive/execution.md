# Execution record — 2026-09-05

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

Current override (2026-09-10): this file is historical execution evidence.
Inventory, populated-valley and main-world fixture accomplishments below are
now `Deprecated`; removal is specified in `rebaseline-clean-world-plan.md`.

## 2026-09-08 Claude handoff completion without sprite generation

Stopped character-sprite generation and retained no generated candidate in the
runtime art tree. Documented the inspected Punch references as combat-idle
poses and deferred real Punch/Breathe art to an optional later external
workflow with explicit ear, stature, limb and rear-arm consistency gates.

Implemented the remaining runtime/UI work: exact `0.15` jump cooldown,
left-click cursor ray projection, inverse `PI/4` facing conversion, fail-closed
Punch action contract and reliable animation-finished unlock; split the F6 lab
into `Clips` and `Tuning`. Relocated shaders into the `dr_<domain>_<name>`
package and added ten deterministic coarse world texture/material families.

Integrated the official Blender Lab MCP 1.0.2 server over stdio to the official
Blender 5.1 extension bridge on `127.0.0.1:9876`. MCP acceptance covered
structured reads, screenshots/renders and a reversible temporary-object cycle.
Corrected handle, wheel, axle and Grindstone rotations in generator causes,
rebuilt affected sources/GLBs and visually inspected representative assets.

Validation completed with zero errors: Blender 142 assets (six residual
warnings), glTF 160 files, Godot import 160 files, Workshop 142 files, graphical
HUD 80 checks, focused Art/UI 85 checks and the full aggregate with 9 Python
tests plus 3,007 Godot assertions. No deployment, publication or paid sprite
generation occurred. No subagents were used.

## 2026-09-08 PixelLab v2 multi-view correction

Inspected the first live candidate and its complete vendor export. PixelLab had
returned 8 idle rotations plus 192 animation frames, but the importer stopped
direction lookup at `frame_NNN.png`, leaving only idle clips in `candidate.json`.
Visual review rejected the candidate because the rear cranium had a pronounced
center split/two-lobed reading and the requested feminine, narrower-waist body
was not materially different from the default.

Replaced the single-south variant path with `duskroots_rifthollow_v2`: eight
hash-bound local direction references plus their PixelLab source character,
explicit body presets and a no-cleft rear-head anatomy contract. Standard
default variants now use `create-character-state`; Pro uses
`style_character_id`. The importer now searches parent folders for direction
and normalizes all 200 frames. The Asset Lab exposes body/reference selectors,
keeps the API-key boundary unchanged and requires separate rear-head and
all-view body checks before its Promote action becomes available.

Focused validation passed 9 Python tests, 62 Godot checks and the Asset Lab
smoke test. Generator and review captures at 1280×800 and 960×600 were rendered
and inspected. The full aggregate passed import/audits plus 3,007 Godot
assertions with zero failures. No second paid request was made; the corrected
live candidate and production promotion remain open.

## 2026-09-08 controlled PixelLab asset-system rebuild

Read the root/product/architecture/art/character/test/project-state conductors,
inspected the real player/presentation/item call sites and retained the current
legacy art unchanged. Added the canonical registry/style/staging/runtime layout,
stdlib PixelLab adapter, safe ZIP importer, strict character validator, manual
promotion CLI, shared Godot registry loader/actor and standalone Asset Lab with
a direct-instruction generator form and masked in-memory API-key field.
Migrated 95 old manifest records as `legacy`; 68 currently resolve all required
files and 27 preserved/reserved entries remain non-runtime-compatible.

Checked the current PixelLab `llms.txt` and OpenAPI schemas for character v3,
character Pro, character animation, jobs, balance and ZIP export. Corrected Pro
animation payloads so v3-only frame fields are omitted. No token was read and no
live or paid request was sent. One dry-run request record was retained in
staging as non-candidate evidence.

Validation: `python3 tools/check_asset_pipeline.py` passed 7 Python tests, 48
Godot checks and the Asset Lab smoke test. Graphical Apple M4/OpenGL
Compatibility review and generator captures at 1280×800 and 960×600 were
rendered and inspected.
An initial full aggregate attempt stopped because `duskroot_hud.gd` was absent
from a concurrent presentation workstream. The file later became available.
After the generator-UI pass, the final full rerun passed import, naming audit,
7 Python tests, 2,927 Godot assertions and Asset Lab smoke with zero failures.
No live key/request was used and no subagents were used.

## 2026-09-06 dominant dark presentation pass

Read the current M2 project state before editing and preserved the exact
pre-change captures in `artifacts/baseline-before-postprocess-zoom/`. Added the
full-frame screen filter, bounded presentation zoom and presentation-only warm
light anchors for the player and existing sprite fixtures. The filter now
reduces ambience more strongly while retaining bright figure pixels; each
visible figure receives a small shadowless OmniLight3D and additive camera-facing
halo. Farming, save, item, atlas and network contracts were not changed.

Headless Godot 4.5.2 import and the complete checker passed **310 checks with
zero failures**. Foundation and art/UI regression coverage now includes zoom
limits/input gating, full-frame shader setup, dark ambience parameters and local
figure lights. Real Compatibility-renderer captures were rendered at 1280×800
and 960×600 and inspected for dominant darkness, figure readability, UI
legibility and halo restraint. The extra full-screen pass and per-figure lights
remain a target-PC performance gate; no stable-60-FPS claim is made.

## 2026-09-06 inventory overflow/focus pass

Re-read the replacement goal, current state/open work, asset README and current
inventory implementation. Root AGENTS.md still absent; Claude CLI auth remains
false, and Claude's export docs directory remains empty. No Claude review or
3D changes performed. No subagents used for this bounded UI correction.

Added a bounded focus-following item scroll area, preserved action focus and
scroll position after real domain transfers, corrected misleading stack copy
to one item per click, and mapped fine crop icons to their base harvest atlas
cell. The supplied atlases and inventory/save domain contracts were unchanged.

Ran `python3 tools/check.py` and the targeted
`tools/godot.sh --resolution 960x600 --script res://tests/test_inventory_layout.gd -- --visual`.
The graphical inventory suite passed 12 checks, including a PNG capture of all
nine current item types. Inspected `artifacts/inventory-full.png`: Close and
feedback remain visible, the last item can be keyboard-focused and transferred,
and its corresponding icon is used. Final aggregate count is recorded in
project-state/06-validation-status.md.

During final validation, new Claude `.blend` sources caused the headless import
to fail with `Blender path is invalid or not set`. Disabled direct Blender import
via the documented Godot project setting only; preserved all existing project
settings and Claude files. GLB/glTF import remains available. Re-ran the combined
checker after this import-boundary correction.

## 2026-09-06 replacement-goal / sprite stability pass

Read the current goal, master prompt, asset README, project-state/art/architecture
documents and Claude 3D brief. Root AGENTS.md is missing. `claude auth status`
returned exit 1, `loggedIn: false`, `authMethod: none`; no review was attempted
without authentication. No subagents were used for the focused sprite changes.

Executed `tools/godot.sh --headless --script res://tests/test_sprite_contract.gd`
while developing the new regression suite. Initial test parsing errors were
fixed; a frame-sync assertion exposed a one-frame lag and led to signal-driven
occlusion synchronization. Final `python3 tools/check.py`: 229 checks, 0 failures.
Ran `tools/godot.sh --script res://tests/test_playable_farm.gd -- --visual` and
the same command with `--resolution 960x600`: 23 checks, 0 failures each, with
actual PNGs visually inspected. Legacy farmer references remain only in the
retirement assertion, not active presentation code.

Inspected Godot 4.5.2's `scene/3d/sprite_3d.cpp` from the official source to
confirm billboard image-coordinate inversion before applying the manifest
anchor. No engine or third-party source was modified.

Three Claude smoke-test GLBs arrived during the pass; read-only header/glTF
inspection is recorded in `artifacts/claude-export-inspection.json`. No export
readiness documentation was present, so none was placed in the game. The
Claude-owned files/brief remained untouched. See `coordination-status.md`.

## Context and scope
Read the attached master brief, existing root `Farming_Game_Master_Prompt.md`
opening and root inventory. No AGENTS.md/README or project conductor existed.
Applied supplied global engineering rules and the imagegen skill. A targeted
memory lookup for Farming/Duskroot returned no relevant entries. Unrelated
projects and their memories were not loaded. No subagents were spawned; M1 was
implemented and reviewed in one agent to avoid redundant context/cost.

## Command record (repository root unless noted)
| Command / operation | Result |
|---|---|
| `pwd`, targeted `rg --files`, `ls -la`, conductor existence checks | Only master prompt and empty concept-art directory initially |
| `command -v godot`, `command -v godot4`, application-name search | No existing Godot found in those locations |
| `curl -fL --retry 2 -o .tools/godot.zip https://github.com/godotengine/godot-builds/releases/download/4.5.2-stable/Godot_v4.5.2-stable_macos.universal.zip` | Downloaded official engine |
| `unzip -q .tools/godot.zip -d .tools` | Local engine extracted; no system installation |
| `.tools/Godot.app/Contents/MacOS/Godot --version` | `4.5.2.stable.official.6ce3de25a` |
| `curl -fL --retry 2 -o .tools/SHA512-SUMS.txt https://github.com/godotengine/godot-builds/releases/download/4.5.2-stable/SHA512-SUMS.txt` and Python hashlib comparison | Archive digest matched official manifest |
| `tools/godot.sh --headless --editor --import --quit` | Initial and subsequent imports succeeded |
| `tools/godot.sh --headless --script res://tests/test_foundation.gd` | Initial bridge test failed; corrected flush bridge visuals, subsequent foundation run passed |
| `python3 tools/check.py` | Reproducible combined import / behavioral checks, logs in artifacts |
| `tools/godot.sh -- --play --capture` | Graphical scene captured with real renderer; initial exposure corrected |
| `tools/godot.sh -- --capture` | Title captured and inspected; focus contrast correction followed |
| Built-in imagegen, six separate calls, `cp` outputs to concept-art | Six PNG references, no API key required |
| `zip -r build/duskroot-m1-source.zip ...` using the complete command in README; `unzip -t build/duskroot-m1-source.zip` | Source/reference archive assembled and ZIP integrity checked; not a standalone executable |

Routine source creation used small `apply_patch` operations. Local `mkdir`,
`chmod +x tools/godot.sh tools/check.py`, file reads and non-destructive copies
prepared artifacts. Nothing was committed, deployed, published or sent to
another person. Existing master brief was preserved.

The extended full-route test first attempted to cross the solid workshop; its
waypoints were corrected to use the open route around it. The workshop approach
then stopped at its raised doorstep slightly outside the test's waypoint
tolerance; the destination was moved to the walkable ground within sign range.
Collision checks were preserved. The final run is recorded in the validation
status and artifacts, rather than treating earlier partial checks as full proof.
The narrow passage beside the workshop also required waypoints to account for
the character capsule radius. Final combined run: **20 checks, zero failures**.

## Historical M1 changelog
Created the engine project, original placeholder world/art, true isometric
camera, screen-relative character physics, local exploration UI and discovery
walk, test runner, roadmap/risk/release documentation and six PNG references.
No functionality from M2–M6 is advertised as implemented.

## Tooling license / portability
Godot 4.5.2 is MIT licensed; source/license:
https://github.com/godotengine/godot/tree/4.5.2-stable and
https://godotengine.org/license/. The ignored `.tools` binary is macOS universal;
other PCs use the same version for their OS via `GODOT_BIN`. Remove the local
engine/archive to reclaim disk space; source and game data are independent.
The prototype uses no added third-party runtime library. Preserve Godot and its
third-party notices in future binary distribution; M6 includes this release gate.

## Historical M1 limitations / assumptions
M1 was an intentionally bounded local foundation, per the requested sequence.
The current M2 follow-up above supersedes its feature-status description. Source
execution is validated; binary export templates and signing are not set up.
English text and default engine font are provisional. No production rights,
online safety, stable target-PC FPS or store compliance certification is claimed.

## Follow-up audit and design update — 2026-09-05

Inspected the current repository, Godot scene scripts, local data systems,
project-state documentation and the M2 graphical captures
(`artifacts/m2-inventory.png`, `artifacts/m2-menu.png` and
`artifacts/m2-grown-crop.png`). The actual implementation is a local M2
farming foundation: buildings/environment are 3D, the farmer is a single SVG
billboard with movement bobbing, crops are temporary 3D meshes, and the local
HUD/menu/inventory are functional but prototype-like. No NPC, animal, ENet or
production sprite-sheet runtime was found.

`python3 tools/check.py` was rerun through the bundled Godot 4.5.2 engine:
**110 checks, 0 failures** (20 foundation, 71 domain/persistence/security and
19 playable-farm checks). This validates local behavior only; it does not prove
animation quality, polished UI, multiplayer behavior or release readiness.

Updated `Farming_Game_Master_Prompt.md` with the strict 2D entity/item and 3D
building/environment contract, authored sprite-sheet animation requirements,
premium-but-restrained inventory guidance and the rule that release UI must not
look like a demo/debug prototype. Updated architecture, milestone, module,
current-state, validation, open-work, risk, integration and concept-reference
documentation to distinguish the current M2 implementation from that target.

## Art/UI rebuild and Claude Code review attempt — 2026-09-06

The user requested a complete rebuild of the farmer sprite sheet, seed/item
visuals, inventory and remaining local UI surfaces, with Claude Code via CLI
used as an additional implementation/review pass. The local Claude executable
was found (`2.1.261`), but both the read-only review and edit-mode invocation
failed before project access because its OAuth session had expired and no
`ANTHROPIC_API_KEY` was configured. No Claude output was treated as evidence.

Implemented locally instead:

- replaced the old farmer art with the supplied
  `game/art/2d/characters/player/char_farmer_male.svg` plus the manifest-driven character and
  animal atlas set;
- added `farm_asset_catalog.gd` and extended `sprite_animation_system.gd` so
  high-resolution SVG regions and authored frame metadata are consumed directly;
- instantiated all supplied character and animal sheets in the running valley as
  temporary sprite/animation test fixtures only; final NPC/animal domain
  integration is intentionally deferred;
- initially retained `crop_sheet.svg` and `item_icons.svg`; this was superseded
  by the later sprite refresh below, where `items_atlas.svg` became canonical;
- changed the HUD, menu and inventory to warm walnut/brass surfaces, parchment
  controls, atlas-backed icons and deliberate modal scrims for both menu and
  satchel states;
- added `game/tests/test_art_ui.gd` and included it in `tools/check.py`.

The initial art/UI checkpoint passed **136 checks with zero failures**. Its
screenshots were inspected as integration evidence, not as final commercial
art approval. NPCs, animals, ENet multiplayer, export templates and target-PC
performance remained open at that checkpoint; the later sprite refresh is
documented below.

## Supplied sprite refresh — 2026-09-06

The newly added files were inventoried by filename, manifest category, SVG
dimensions and content structure. `farm_assets Kopie.json` was an expanded
manifest, not a duplicate; it is now the canonical `farm_assets.json`, and the
old duplicate filename was removed. The current physical runtime sheets are
four characters, three farm animals, one merchant NPC, one brown horse, one
T-Rex and one fire dragon. They all use the central animation catalog and are
instantiated only in the temporary sprite-test fixture scene.

`items_atlas.svg` is the new canonical 56-icon item atlas and replaced the old
`item_icons.svg`. Existing gameplay crop IDs resolve through explicit aliases;
no item or save IDs were changed. The `overview_*.svg` files are large visual
reference/contact sheets without runtime frame metadata and therefore remain
reference-only. The final refresh validation passed 287 checks with zero
failures, including 30 art/UI, 135 sprite-contract and 11 inventory-layout
checks. No Claude-owned Blender source, 3D export or 3D documentation was
modified. Stale Godot import-cache files for the retired farmer/item atlases
were moved out of `game/.godot/imported`; no active source remains for them.
