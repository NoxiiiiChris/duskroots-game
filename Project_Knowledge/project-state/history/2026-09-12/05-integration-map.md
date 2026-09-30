# Deprecated historical record — archived 2026-09-12

This is the superseded contents of [05-integration-map.md](../2026-09-23/05-integration-map.md).
Do not use historical “current/latest” claims as present runtime evidence.
Relative Markdown links have been rebased; the original text and old results
are retained for traceability. See [archive policy](README.md).

---

# Integrations

## Clean-world target — planned 2026-09-10

Current `app -> valley/sprite_showcase/session -> inventory/farming/save/transport`
edges are deprecated removal paths. Target R1/R2 keeps
`app -> world_root + player + HUD + camera/post-process/flashlight`, removes all
main-world non-player placements and removes inventory/storage across every
layer. R3/R4 then add
`world_root -> chunk_manager -> world_generator -> chunk_presenter` with pure
global-coordinate Perlin data and bounded lifecycle. Exact gates are in
[`Documentation/rebaseline-clean-world-plan.md`](../../../../Documentation/archive/rebaseline-clean-world-plan.md).

Architecture-v2 target:
`WorldSeed -> hierarchical generator -> surfaces/connectors -> semantic tile resolver -> feature-flagged presenter`.
Stable integer `WorldAddress` values survive origin rebasing and presentation
changes. The binding presenter uses high-quality visible 2D pixel-art assets
over isometric spatial 2.5D data. Blender models are reference only; the
isolated 3D comparison is not a production alternative. Invisible collision/
shadow proxies remain spatial. Real-3D energy tools/magic remain the exception.
Dungeon integration is `RiftPortal -> atomic DungeonRun reservation -> exact active-run save -> closed claim ledger -> next visit index`.

Post-R4 local-world selection is
`WorldDescriptor -> validated immutable seed/config identity -> world catalogue
-> local load/create -> presentation-only preview globe`. It has no authority
edge into terrain simulation. M7 later adds an authoritative server-descriptor
handshake before any server catalogue or connection path.

Planned world-asset production is
`GPT Image 2.0 -> immutable staging/provenance -> technical pixel QA -> visual
review -> explicit acceptance -> semantic registry -> milestone-owned runtime`.
It starts only after accepted R3 and may run beside R4 without becoming a terrain
dependency. The first 100 accepted cross-category IDs become the frozen input
to the project-local `duskroot-world-assets` skill; total acceptance is at least
500 unique IDs. Existing assets are registered in place before any controlled
migration. Visual foliage motion is
`WorldAddress -> deterministic shader phase -> render only`; no edge reaches
generation, collision, persistence or authority. Active rift-tool/magic geometry
continues through the separate real-3D procedural mesh/shader contract; only its
2D icons, ground representations, decals, telegraphs and masks enter this
catalogue.

## Local character motion — 2026-09-10

`main.tscn → app._unhandled_input → player.start_punch/update_jump_pose →`
`asset_loader → sprite_animation_system → quality_v5 PNGs`. Existing registry
ID and scene own both movement and attacks. Authoring parts are excluded from
import via `.gdignore`. [Mapping and backup](../../../../Documentation/domains/characters/animation-integration.md).

## PixelLab development integration — 2026-09-08

Implemented: a standard-library HTTPS adapter for `GET /balance`,
`POST /create-character-state` for eight-view variants,
`POST /create-character-v3` for explicit from-scratch/single-view work,
explicit `POST /create-character-pro` with an eight-direction style character,
`POST /characters/animations`, background-job polling and character ZIP export.
The token is read only from `PIXELLAB_API_TOKEN`; dry-run is default. One v1 live
request exercised balance, jobs and ZIP download but was rejected; the corrected
v2 state/style path has not yet had a live run. The checked vendor contract is documented in
`Documentation/asset-pipeline/pixellab-operations.md`.

The development Asset Lab exposes the adapter through a direct-instruction
form. A pasted key is temporarily supplied to the local CLI child environment,
then cleared and never stored or passed in process arguments. Live generation
requires both cost acknowledgement and confirmation.

The runtime integration is deliberately one-way: normalized, manually approved
files enter the registry; Godot never contacts PixelLab. Existing art is
integrated via 95 `legacy` registry entries and the new loader. The former
catalog/manifest pair is retained only as migration compatibility.

Implemented runtime dependency: Godot 4.5.2, standard GDScript and bundled engine
classes only. Local domain simulation and atomic persistence are integrated; no
third-party gameplay plugin, web API, account, multiplayer service, analytics or
telemetry integration exists. Test runner uses Python 3 stdlib.

Development-only: built-in image generation produced six local concept PNGs;
they are not loaded by the game. Official Godot binary installed in ignored
`.tools/`; archive verified against release SHA512 manifest.

Legacy baseline: the retained `duskroot_asset_manifest.json` with supplied
2D character, animal, NPC and creature SVG atlases, player/test-fixture
`AnimatedSprite3D` presentation, the manifest-backed 56-icon `items_atlas.svg`,
crop SVG atlas and the shared `sprite_animation_system.gd` adapter. These now
resolve through `game/assets/registry/assets.json` and `asset_loader.gd`. Planned:
ENet behind the transport boundary plus domain-driven NPC/animal runtime.
Platform adapter,
matchmaking/NAT relay, accounts and storefront services remain explicit later
decisions with separate acceptance criteria.

The Duskroot 3D workstream is specified in
`Documentation/claude-code-3d-assets-goal.md`. Claude Code owns Blender sources,
3D materials, Blender scripts and export review. The controlled namespace pass
renamed the active source/export/tool identifiers to `DR_*` without an
intentional geometry or material change. Codex may read and later integrate
exports after an explicit placement/art-review decision.

2026-09-06 integration checkpoint: CLI exists but `claude auth status` reports
not logged in; no Claude review was performed. Three smoke-test GLBs arrived
during the pass (barrel, crate, crate LOD1); their headers/metadata were
inspected read-only. Blender 5.1.1 was available for the controlled namespace
rebuild; modules, buildings, farm, infrastructure, props and smoke completed
without geometry/material edits by intent. See
`Documentation/coordination-status.md`.

Subsequent import check: modular GLBs and Blender sources arrived during
inventory work. Direct Blender import is now disabled in Godot's project
settings, preserving the explicit export-review workflow and fixing the
headless import failure. GLB imports remain enabled; no new 3D models were
placed in the playable scene.

The Duskroot title logo and character reference are separate art inputs: the
logo is runtime-integrated, while `character_base.png` remains a reference
until a production eight-direction atlas exists. The deferred light-isolation
systems are listed in `Project_Knowledge/ideas/duskroot-light-isolation/`.

2026-09-06 sprite refresh: `farm_assets Kopie.json` was identified as an
expanded manifest rather than a duplicate and promoted to the canonical
`duskroot_asset_manifest.json`; the duplicate filename was removed. `items_atlas.svg`
replaced the old `item_icons.svg`. New physical runtime sheets for the merchant,
brown horse, T-Rex and fire dragon are loaded through the same catalog and kept
in the temporary test-fixture scene. `overview_*.svg` files remain reference
contact sheets because they have no runtime frame contract.
