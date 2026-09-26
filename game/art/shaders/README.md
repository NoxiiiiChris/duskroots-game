# Duskroot shader package

All runtime shaders use `dr_<domain>_<name>.gdshader` and live below their
consumer domain. Godot runs with the OpenGL Compatibility renderer; shaders in
this package avoid renderer-specific compute or Forward+ features.

- `character/`: billboard halo and white-rift overlay; world-sprite shaders
  (`dr_character_world_sprite` generic, `dr_creature_palette_ramp`,
  `dr_creature_crack_glow` + `dr_creature_crack_halo`).
- `environment/`: water and world environment effects.
- `lighting/`: flashlight/light-volume presentation;
  `dr_lighting_sprite_world.gdshaderinc` = the binding world-sprite lighting.
- `post/`: full-frame colour treatment.
- `ui/`: HUD-only canvas shaders.
- `world/`: reusable 3D surfaces. `dr_world_duskroot_surface.gdshader` uses
  nearest-filtered world-space triplanar sampling, quantised colour bands and
  restrained indigo/amber response.

The 3D surface resources and generated texture provenance are documented in
`../3d/textures/README.md`. Shader compilation is part of Godot import and the
art/UI regression suite.

## World-sprite lighting (binding, user request 2026-09-26)

Every lit world sprite (mobs, animals, sprite props) is lit like the terrain it
stands on: its shader includes `lighting/dr_lighting_sprite_world.gdshaderinc`
(`DR_SPRITE_WORLD_VERTEX` = upright Y billboard, `DR_SPRITE_WORLD_NORMAL` = ground
normal). A camera-facing billboard normal caught almost no sun and left sprites
dark and grey next to the terrain. Never use `SpriteBase3D.shaded` for world
sprites; plain full-colour sprites use `WorldSpriteLight.attach(sprite)`
(`scripts/presentation/world_sprite_light.gd`, generic shader
`character/dr_character_world_sprite.gdshader`). `tests/test_art_ui.gd` guards both
rules. Unlit overlays (glow halos) only use `DR_SPRITE_WORLD_VERTEX`.
