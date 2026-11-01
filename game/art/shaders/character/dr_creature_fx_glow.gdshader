// Duskroot creature effects, lit pass (the Firnhauer's frost, user 2026-11-01): the crack glow's lit pass for an FX layer
// that takes no shadows. Its pixels below the sprite's foot lie under the ground plane, where the sun's shadow map
// finds the terrain above them, so a bright cloud in front of the feet would go dark along a straight line. Lit like
// the ground all the same (dr_lighting_sprite_world.gdshaderinc). Chosen per export: runtime.fx_no_shadow.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled, shadows_disabled;

#include "res://art/shaders/character/dr_creature_crack_glow.gdshaderinc"
