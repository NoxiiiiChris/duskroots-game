shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
// Bruchwelle's dome over its circle: the rift bubble as light added, so it never darkens the
// ground under it (dr_fx_rift_bubble).
#define DOME

#include "res://art/shaders/fx/dr_fx_rift_bubble.gdshaderinc"
