shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_test_disabled, depth_draw_never, shadows_disabled;
// A spell's impact ring projected onto what lies in its box (dr_fx_charge_runes.gdshaderinc,
// AIM_DECAL): drawn from the box's inner faces, over everything, but only where the rebuilt surface
// behind a pixel lies in the box and faces its up axis.
#define AIM_DECAL
#include "res://art/shaders/fx/dr_fx_charge_runes.gdshaderinc"
