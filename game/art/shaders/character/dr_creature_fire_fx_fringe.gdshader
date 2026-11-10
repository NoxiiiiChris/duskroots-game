// Duskroot creature fire, see-through pass of an FX layer that takes no shadows: dr_creature_fire_fringe.gdshader
// with `shadows_disabled`, the last pass after dr_creature_fire_fx_glow.gdshader. Chosen per export:
// runtime.fx_no_shadow.
shader_type spatial;
render_mode cull_disabled, specular_disabled, blend_mix, depth_draw_never, shadows_disabled;

#include "res://art/shaders/character/dr_creature_fire_fringe.gdshaderinc"
