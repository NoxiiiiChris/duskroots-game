// Duskroot creature crack glow, lit pass (Moosling rebuild, user decision 2026-09-26).
// Full-colour frames: the body keeps its pixel colours and is lit like the ground it
// stands on (dr_lighting_sprite_world.gdshaderinc; dark at
// night); pixels in the exact crack colour (character.json bands "crack") are unlit and
// glow in the element tint (Entity.ELEMENT_TINTS). The soft halo is the additive next
// pass dr_creature_crack_halo.gdshader. Upright Y billboard like every world sprite.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

#include "res://art/shaders/character/dr_creature_crack_glow.gdshaderinc"
