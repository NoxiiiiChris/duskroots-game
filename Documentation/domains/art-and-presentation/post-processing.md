# Post-processing (open, must be rebuilt)

**State (user decision 2026-09-26): there is no full-frame post-processing in the game.**
The Duskroot filter was removed completely until post-processing is built in properly.
Nothing may reintroduce a screen overlay filter as a stopgap.

The full rebuild plan (atmosphere, lighting and post-processing in three tiers;
weather and thunderstorms, reflections, terrain surfaces, transitions and UI
motion; renderer support, exit criteria) is [alpha-plan §16 Visual finish](../../plan/visual-finish.md#16-visual-finish-user-decision-2026-09-28),
scheduled last by the user (2026-09-28).

## What was removed

| Item | Detail |
|---|---|
| Script | `game/scripts/presentation/post_process.gd`: a `CanvasLayer` (layer 100, below the HUD output layer) with one full-rect `ColorRect` named `FullFrameFilter` and a `ShaderMaterial` |
| Shader | `game/art/shaders/post/dr_post_duskroot.gdshader` (screen-texture filter) |
| Hook | `app.gd` created it as `GlobalPostProcess` after the menus |
| Tests | `test_art_ui.gd` checked the overlay, its shader and defaults; `test_hud.gd` checked that UI text renders above it. `test_art_ui.gd` now checks that no `GlobalPostProcess` node exists |
| Parameters | sharpness 0.20, grain_amount 0.035, contrast 1.04, saturation 1.05, warmth 0.06, vignette_strength 0.08, ambience_darkness 0.30, light_anchor_lift 0.12 |

Git history keeps both files: they were deleted in the commit that added this page on
branch `feature/slime-rebuild` (restore with `git show <commit>^:<path>`).

## Why

The overlay darkened and re-graded every pixel after the fact. Pipeline sprites (the
Rifthollow, the Slime v3 with its element palette ramp) lost contrast and colour: slimes
read almost black, their white eyes read grey. Colour decisions made per asset were
overridden by one global grade.

## Requirements for the proper rebuild

1. Build it as real post-processing, not as a UI overlay: `WorldEnvironment`/`Environment`
   adjustments (tonemap, brightness/contrast/saturation, glow) or a dedicated render
   path (SubViewport composition, or a `CompositorEffect` where the renderer supports
   it; the project currently runs on the Compatibility renderer, so check support first).
2. The HUD and all text stay outside the effect and stay crisp.
3. Pixel art stays pixel-exact: no blur or sharpening across sprite pixels, no grain on
   sprites unless the user asks for it.
4. Asset palettes survive: per-asset colour (palette ramps, energy lines, glowing eyes)
   must stay readable in day and night. Compare in-game captures with the pipeline
   comparison pages (`tools/blender_pixel/compare.py`) before and after.
5. Night mood comes from lighting and world shaders first; any global grade is a
   restrained final step. Every parameter is a user decision (ask with options).
6. Add tests for layering (HUD above), input pass-through and the chosen parameters.
