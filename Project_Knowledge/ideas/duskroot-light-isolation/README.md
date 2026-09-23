# Duskroot — Licht & Isolation ideas

This folder contains later ideas derived from the Duskroot art direction. Every
item below is `Planned` or `Ideas`; none is part of the current M2 acceptance
unless the implementation and validation documents explicitly say otherwise.

## Active baseline

Implemented in the current prototype:

- dominant full-viewport dark HD-2D-inspired filter with sharpening, grain,
  grading and vignette;
- cold night ambience with warm NPC/animal light anchors and a player-only
  white-detail/outline glow shader;
- automatic night flashlight with a mouse-ground target and one compact,
  bounded shader cone;
- Duskroot title logo integration;
- character reference documentation without treating the reference sheet as a
  runtime atlas.

The active presentation remains local and reversible. It does not change
movement, farming, saves, network state or world visibility.

## Later systems

- **Planned — Normal maps for 2D sprites:** directional response to the
  flashlight while preserving the sprite/atlas contract.
- **Planned — Cel shading and outline materials:** controlled treatment for
  selected 3D environment objects; validate compatibility and readability
  before broad adoption.
- **Planned — Volumetric fog and God Rays:** visible light shafts and layered
  ground mist; requires renderer and frame-pacing profiling.
- **Planned — Fog-of-War and real visibility culling:** actual sight boundaries
  only after a gameplay/privacy decision; never infer it from the current
  presentation darkness.
- **Ideas — Storm presentation:** heavy rain, wetness response and lightning
  flashes, with no weather-rule changes until a separate gameplay pass.
- **Ideas — Eerie night events:** blood moon and rare night-state events,
  requiring authored content and a safe save contract.
- **Ideas — Dynamic fear treatment:** panic vignette and chromatic aberration,
  gated by readability and accessibility review.
- **Planned — Animal fear:** searching, flight and return behavior only after
  the domain-driven animal system exists.
- **Planned — Enemies and threats:** darkness threats are explicitly outside
  the current peaceful farming slice and require a dedicated gameplay design.
- **Planned — Additional Duskroot variants and actions:** keep the active
  eight-direction runtime image-sequence contract while adding authored
  interaction clips and named variants through
  `game/assets/registry/assets.json`. The former
  `duskroot_asset_manifest.json` is retained only as the legacy import source.

## Gate for promotion

An idea may move into an active milestone only with an implementation note,
runtime-path evidence, regression coverage and visual captures at both supported
review sizes (`1280×800` and `960×600`).
