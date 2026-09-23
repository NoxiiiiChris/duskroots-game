# Duskroots asset system

Active Default: `runtime/characters/duskroot_default/quality_v5/`; reusable
parts/placements: `source/duskroot_default/quality_v5/` with `.gdignore`.
See [integration contract](../../Documentation/domains/characters/animation-integration.md).

This directory is the canonical asset registry and controlled runtime boundary.
PixelLab and other development tools may write only to `staging/`; the game
loads approved or explicitly registered legacy assets through
`registry/assets.json`. See `Documentation/asset-pipeline/README.md`.

Future GPT Image 2.0 world assets follow the canonical
[world-asset production contract](../../Documentation/asset-pipeline/world-asset-production.md):
`references/world`, `source/world`, `staging/gpt-image-2`, `runtime/world` and
`previews/world`, grouped by category, stable asset ID and version. These paths
are a planned ownership contract; do not create empty quota folders or bulk-move
existing imports. Existing files are inventoried and registered in place before
any individually validated relocation.

The development-only Asset Lab is the interactive front end: its `Generate`
tab binds direct instructions to the v2 staging style, a body preset and either
the complete eight-view default Rifthollow or an explicit from-scratch strategy,
then invokes the local CLI. A pasted PixelLab key is masked, held in memory only
for child-process startup and never belongs in this directory.
