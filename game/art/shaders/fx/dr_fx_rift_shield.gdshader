shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_draw_never, shadows_disabled;
// The Rissschild's bubble round the figure, its far side (the back faces): a tinted glass with
// dimmer veins and the air behind shimmering (dr_fx_rift_bubble). dr_fx_rift_shield_near draws
// the near side after it (the material's next pass).
#define SHIELD_FAR

#include "res://art/shaders/fx/dr_fx_rift_bubble.gdshaderinc"
