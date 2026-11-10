// Duskroot creature fire, lit pass of an FX layer that takes no shadows (the flame elemental's effects, user
// 2026-11-10): dr_creature_fire_glow.gdshader with `shadows_disabled`. An effect's pixels below the sprite's foot lie
// under the ground plane, where the sun's shadow map finds the terrain above them, so the cracked ground under a slam
// went dark (dr_creature_fx_glow.gdshader is the crack glow's twin). Chosen per export: runtime.fx_no_shadow.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled, shadows_disabled;

#include "res://art/shaders/character/dr_creature_fire_glow.gdshaderinc"
