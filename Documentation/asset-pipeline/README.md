# Duskroots asset pipeline

Local Default animation revisions: [review, integration and backup contract](../domains/characters/animation-integration.md).
The active quality_v5 revision uses existing registry ID and source-preserving
local edits, independently of the rejected PixelLab candidate.

Status: `Partially Implemented` (updated 2026-09-12).

Target override (2026-09-21): all future direction-dependent production uses
only North, South, East and West. Diagonal movement remains normalized and
resolves by the binding dominant-axis/last-facing rule. The eight-view PixelLab
UI/profile/validator details below describe retained pre-migration tooling and
current evidence only; they are not a future acceptance requirement and do not
  authorize a live call. Item 7 has migrated skill contracts only; items 8–9
  still own adapter/auth while active quality_v5 awaits separate integration.

This directory is the canonical operational documentation for generated 2D
game assets. The old farming manifest is retained as a legacy import source; it
is no longer the runtime source of truth.

## Implemented now

- `game/assets/registry/assets.json` is the only registry read by new runtime
  code.
- Runtime activation remains on production profile `duskroots_rifthollow_v1`.
  `duskroots_rifthollow_v2` is mandatory only for new staging generation. It
  binds the complete eight-view default reference, explicit body presets and the
  no-cleft rear-head anatomy rule.
- The local `tools/pixellab/` CLI is dry-run by default and reads a live token
  only from `PIXELLAB_API_TOKEN`.
- Standard is the default. A Standard default-reference variant uses PixelLab's
  state-edit flow on the existing eight-direction character; Pro uses the same
  character as an explicit eight-direction style reference. From-scratch v3 is
  available only as a deliberate alternative.
- PixelLab jobs, ZIP extraction, frame normalization, technical validation,
  staging and provenance are isolated from gameplay.
- The standalone Godot Asset Lab uses the same registry loader and actor class
  as the player runtime.
- Its `Generate` tab accepts direct asset instructions, a binding body preset,
  the eight-view/default or from-scratch reference strategy, standard/Pro mode,
  dimensions, an optional seed and a masked in-memory API key. It can save a
  dry-run or start the same local CLI asynchronously after explicit confirmation.
- Promotion is manual. Validation never activates a candidate by itself. In the
  Asset Lab, Promote remains disabled until a reviewer separately confirms the
  smooth rear head and the selected body preset across all eight views.
- All 95 old manifest records remain in the new registry as `legacy`; 68 have
  complete files and can currently load through the compatibility path.
- The player and isolated presentation actors use the loader with stable IDs.
  R2 removed the gameplay item-icon adapter and inventory; retained art is not
  active gameplay.
- CLI promotion has a hash-bound recovery journal, immutable stage and
  registry commit point. [Recovery contract and limits](promotion-recovery.md).

## Not yet completed

- The first authenticated PixelLab run returned one character plus all 192
  requested animation frames. It was retained as
  `rifthollow-player-female-v1-20260908-181628` and rejected: the rear head read
  as a split two-lobed form and the requested slender feminine silhouette was
  not visible. No generated Rifthollow player has been approved.
- The corrected v2 eight-view/body-preset path is covered offline, but has not
  yet been exercised by another live generation. A token and an explicitly
  confirmed live UI action or `--live` invocation are required for that run.
- `duskroot_default` retains its stable ID and integrated local quality_v5
  revision; it is distinct from the rejected generated candidate. Reviewer UI
  attribution and registry runtime ownership/type-hardening remain open.
- NPC, monster, animal and item generation commands are prepared by the registry
  shape but are not implemented in this first character slice.
- Full project import and the aggregate regression suite pass after all active
  art consumers were moved to the registry loader.

## Canonical flow

```text
PixelLab -> game/assets/staging -> validator -> Godot Asset Lab
         -> manual promote -> game/assets/runtime -> registry -> runtime
```

Gameplay must never call PixelLab or scan staging. Rejected candidates remain
in staging for provenance and are excluded from runtime-compatible listings.

## Directory ownership

| Path | Ownership |
|---|---|
| `game/assets/registry/` | Stable IDs, active selection, technical metadata and binding style profiles |
| `game/assets/references/` | Curated copied references and provenance records; never runtime art |
| `game/assets/staging/` | Immutable request/export/candidate review records |
| `game/assets/runtime/` | Manually approved generated frame sets plus future compatibility assets |
| `game/assets/previews/` | Non-runtime contact sheets or review outputs |
| `tools/pixellab/` | Development-only PixelLab client, importer, prompts, validator and CLI |
| `game/scripts/assets/` | Runtime registry, loader, contract, actor and Asset Lab |

## Documents

- [Style system](style-system.md)
- [Import and registry contract](import-contract.md)
- [PixelLab operations](pixellab-operations.md)
- [Sprite-Fusion-target world-asset production contract](world-asset-production.md)
- [Asset-generation masterprompt](../archive/duskroots-asset-generation-masterprompt.md)

## Verification

```sh
python3 tools/check_asset_pipeline.py
tools/godot.sh --resolution 1280x800 res://scenes/asset_lab.tscn -- --capture-asset-lab --capture-name=asset-lab-1280x800
tools/godot.sh --resolution 960x600 res://scenes/asset_lab.tscn -- --capture-asset-lab --capture-name=asset-lab-960x600
tools/godot.sh --resolution 1280x800 res://scenes/asset_lab.tscn -- --generator-tab --capture-asset-lab --capture-name=asset-lab-generator-1280x800
tools/godot.sh --resolution 960x600 res://scenes/asset_lab.tscn -- --generator-tab --capture-asset-lab --capture-name=asset-lab-generator-960x600
```

The focused check is offline and does not contact PixelLab. The graphical
commands create review evidence under `artifacts/`; captures support visual
review but never perform promotion.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../../Documentation/domains/ui-and-input/typography.md).
