shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// A lit world piece (dr_world_piece.gdshaderinc), lit like a default
// StandardMaterial3D: a prop's decal, nest or lying quad (roughness 1,
// specular 0) and a cave find's shards that do not glow (the defaults).
#include "res://art/shaders/world/dr_world_piece.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 1.0;
uniform float specular : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	vec4 colour;
	if (!world_piece(NODE_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS, UV, COLOR, colour)) discard;
	ALBEDO = colour.rgb;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	ALPHA = colour.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
