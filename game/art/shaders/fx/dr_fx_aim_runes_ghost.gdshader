shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled;
// A spell's impact ring seen through what covers it (dr_fx_charge_runes.gdshaderinc, AIM_GHOST): flat
// on the face it meets, drawn before the projected ring, plainly translucent, only in the sectors
// with that face under them (nothing past an edge).
#define AIM_GHOST
#include "res://art/shaders/fx/dr_fx_charge_runes.gdshaderinc"
