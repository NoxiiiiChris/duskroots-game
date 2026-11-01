shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
// The Rissschild's bubble round the figure, its near side (the front faces), drawn after its far
// side (dr_fx_rift_shield's next pass): the outline, veins, ring, glint and tint over the figure
// (dr_fx_rift_bubble).
#define SHIELD_NEAR

#include "res://art/shaders/fx/dr_fx_rift_bubble.gdshaderinc"
