shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled;
// A spell's impact ring seen through what covers it (dr_fx_charge_runes.gdshaderinc, AIM_GHOST): drawn
// before the ring's own pass, so where nothing covers it the ring shows as usual.
#define AIM_GHOST
#include "res://art/shaders/fx/dr_fx_charge_runes.gdshaderinc"
