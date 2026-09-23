# Legacy runtime 2D assets

Status: `Deprecated` as an authoring source, retained for compatibility.

This directory contains the original runtime 2D art. It remains read-only input
for the migration bridge and existing behavior; new generated assets belong
under `game/assets/`. The canonical runtime registry is
`game/assets/registry/assets.json`, loaded by
`game/scripts/assets/asset_loader.gd`. Source/reference material remains under
[`../references/`](../references/README.md).

```text
2d/
├── animals/                 supplied and future farm-animal sheets
├── characters/
│   ├── player/              playable farmer sheets
│   ├── villagers/           non-player character sheets
│   └── portraits/           future character portraits
├── creatures/               companion and creature sheets
├── items/                   inventory and world-item atlases
├── npcs/                    named service-NPC sheets
└── duskroot_asset_manifest.json  legacy migration manifest
```

Most supplied character, animal, NPC and creature sheets are authored at 4×
import resolution and contain 64×64 logical frames in 8-column sheets. The
active Duskroot player is a 256×256 per-frame image sequence with one idle and
nine walk frames for each of eight directions. `items/items_atlas.svg` is an
8×7 atlas of 56 logical 32×32 item icons.

`duskroot_asset_manifest.json` preserves the old asset-relative atlas/image-
sequence contract. Rebuild the new registry with
`python3 tools/pixellab/cli.py registry import-legacy`; do not make it the
authoring target for new assets. Gameplay code must use stable IDs through the
new loader and must not hardcode paths here.

Currently supplied runtime sheets are grouped as follows:

- `characters/player/duskroot/variants/default/` — active playable Duskroot
  variant; eight idle directions and nine walk frames per direction
- `characters/player/char_farmer_male.svg` — preserved legacy/player-fixture
  atlas, no longer selected by `player.gd`
- `characters/villagers/` — female farmer and teen presentation actors
- `animals/` — cow, sheep and chicken presentation actors
- `npcs/npc_merchant_spritesheet.svg` — merchant presentation actor
- `creatures/` — brown horse, T-Rex and fire-dragon presentation actors
- `items/items_atlas.svg` — retained legacy inventory/item atlas

The legacy manifest also reserves paths for unsupplied animals, creatures, NPCs
and portraits. Those entries remain in the new registry with
`runtime_compatible: false`. Add future assets through the controlled registry
pipeline rather than filling these paths directly.

## Placement scope in the current M2 build

The character and animal actors listed above are deliberately placed in the
valley as temporary sprite-sheet and animation test fixtures only. Their
positions, composition and scene ownership are not final game content. Later
they will be instantiated through the domain-driven NPC/animal systems with
proper spawn rules, behavior, schedules, interactions and multiplayer state.
