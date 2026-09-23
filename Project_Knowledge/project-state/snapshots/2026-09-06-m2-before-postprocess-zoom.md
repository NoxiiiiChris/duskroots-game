# M2 baseline before post-process and zoom — 2026-09-06

This snapshot records the runnable local M2 state immediately before adding the
global presentation filter and bounded camera zoom. It is an evidence checkpoint,
not a Git commit; this workspace does not contain a Git repository.

## Runtime baseline

- Godot `4.5.2.stable.official.6ce3de25a`
- Compatibility renderer (`gl_compatibility`), rendered locally through Metal
- Orthographic isometric camera with default `Camera3D.size = 26.0`
- Local farming, inventory, weather/time and versioned local saves available
- Existing world, player, sprite, save and input behavior unchanged at this point
- No global screen post-process or zoom input existed in the baseline

## Validation baseline

`python3 tools/check.py` completed with **287 checks and 0 failures**.

The run covered engine import, foundation/camera movement, local farming and
persistence, playable farm behavior, art/UI integration, sprite contracts and
inventory layout/focus behavior.

## Preserved captures

The exact pre-change PNGs were copied to
`artifacts/baseline-before-postprocess-zoom/`:

- `milestone-2.png` — `4508636f5c6bcb36224cf0e3ff54908c70cd0c695e8b69a50a53864dd8f966ec`
- `m2-menu.png` — `bb10015dd675c2b77759b2c7ed1cb4cf13c6167808ac40595c0451074ea052db`
- `m2-inventory.png` — `62d9c614a4f08d4b630289e566675caca6e60562a50f4c08cc2d8792d235164d`
- `inventory-full.png` — `3af5a13a2e457829de7eda0ebe76fa3bc45c30276238ef691e579e5d4dee1bcb`

This checkpoint intentionally contains no gameplay or UI feature change.
