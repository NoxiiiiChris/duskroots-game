shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
// Bruchwelle's pressure wave over its circle: a thin bright outline opening over a faint glow,
// light added so it never darkens the ground under it (dr_fx_rift_bubble, user 2026-10-18).
#define DOME

#include "res://art/shaders/fx/dr_fx_rift_bubble.gdshaderinc"
