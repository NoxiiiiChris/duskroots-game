# Pre-Duskroot rename checkpoint — 2026-09-06

This checkpoint records the runnable local M2 state immediately before the
project-wide Duskroot naming migration. It is an evidence checkpoint, not a
Git commit; this workspace does not contain a Git repository.

## Runtime baseline

- Godot `4.5.2.stable.official.6ce3de25`
- Compatibility renderer (`gl_compatibility`), rendered locally through Metal
- Current display name: previous product title before the Duskroot migration
- Existing M2 presentation: dominant dark screen filter, warm character light
  anchors, bounded orthographic zoom, no mouse flashlight yet
- New references present at `game/art/references/game_style/main_logo.png` and
  `game/art/references/character/character_base.png`

## Migration inventory

- 19 active text/source files contain the former product name or subtitle.
- 263 3D files use the former project technical prefix.
- The Blender helper package is currently `game/art/3d/tools/hl/`.
- The save envelope currently writes the legacy project format identifier.

## Validation baseline

The latest recorded local validation before this migration was `310 checks,
0 failures`, including foundation, farming/persistence, playable farm,
art/UI, sprite-contract and inventory checks. The earlier pre-post-process/zoom
baseline remains recorded in
`2026-09-06-m2-before-postprocess-zoom.md`.

## Migration safety

The old save envelope will be converted by a separate one-time tool. New
runtime saves will use the Duskroot envelope identifier. Existing geometry and
materials are not intentionally changed; the legacy-prefix to `DR_` pass changes only
names, IDs and references.
