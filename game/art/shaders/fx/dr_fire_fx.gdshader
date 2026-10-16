// Duskroot shader-drawn fire effects, opaque pass: the opaque heats, the melt and the crust; they
// write the sprite depth. The see-through heats follow in dr_fire_fx_fringe (next_pass). The
// effects themselves: dr_fire_fx.gdshaderinc.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, specular_disabled;

#include "res://art/shaders/fx/dr_fire_fx.gdshaderinc"

void fragment() {
	DrFire fire = dr_fire(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, TIME);
	DR_FIRE_SHADE(fire)
	ALPHA = fire.alpha >= 1.0 ? 1.0 : 0.0;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	DR_FIRE_DEPTH(fire)
}
