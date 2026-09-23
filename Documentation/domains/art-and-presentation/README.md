# Art and presentation

## Binding architecture

The [2026-09-20 global decision](../../architecture.md#binding-sprite-driven-presentation-architecture--2026-09-20)
makes 2D-sprite-driven 2.5D presentation binding and Sprite Fusion central where
applicable. True visible 3D is not a default or class-wide exception; any later
use needs a concrete documented technical exception. This decision is not
runtime or asset implementation. Older provider, Blender/bake and exception
statements are retained implementation/reference evidence or later migration
input; item 5 repairs their active terminology without performing items 7 or
18.

## Purpose

Own the sprite-driven spatial 2.5D asset contract, retained diagnostic bake
metadata, sprite animation, semantic tile presentation, collision/shadow
proxies, sprite-/sheet-/decal-/mask-based energy-tool visuals, camera,
lighting, curve shader and visual readability.

## Boundaries

Presentation never owns domain truth, save state or authority. Existing art
direction remains useful only where it does not conflict with the new Rifthollow
identity.

## Current paths

`game/assets/`, retained `tools/pixellab/`, `game/scripts/assets/`, `game/art/2d/`
(legacy), `game/art/3d/`, `sprite_actor.gd`, `app.gd` and existing art-direction
documentation. `Documentation/asset-pipeline/README.md` is the conductor for
new generated 2D art. The isolated diagnostic renderer spike is
`Partially Implemented`; existing Blender sources remain protected references.
Production environment objects must be high-quality 2D pixel-art sprites in
isometric 2.5D; diagnostic bakes are not production art. The former class-wide
real-3D energy-tool/magic exception is superseded; a specific later technical
exception is required for any true visible 3D use.

The inherited [GPT Image 2.0 world-asset contract](../../asset-pipeline/world-asset-production.md)
remains a planned 0/500 migration input rather than target provider authority,
including its first-100 reference
tranche, QA, shader and directory gates. Chronological item 18 owns provider
migration to Sprite Fusion; item 3 authorizes no generation.
