shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
// An unshaded world piece (dr_world_piece.gdshaderinc): alpha cut at 0.5
// like the sprite and StandardMaterial3D looks it replaces.
#include "res://art/shaders/world/dr_world_piece.gdshaderinc"

void fragment() {
	vec4 colour;
	if (!world_piece(NODE_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS, UV, COLOR, colour)) discard;
	ALBEDO = colour.rgb;
	ALPHA = colour.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
