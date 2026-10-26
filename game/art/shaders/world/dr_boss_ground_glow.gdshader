shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
// The glow of a boss room's flat piece (BossRoomLook: the rune circle's
// runes, the lava crusts' seams): its sprite's glowing texels (the glow mask
// of the bossroom prop set) laid over its ground quad, unshaded, as the
// standing props' glow does (world_prop_wind.gdshader). It goes with the
// cave's cut like the rock (cutaway.gdshaderinc).
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform sampler2D glow_tex : filter_nearest;
uniform float glow_strength = 0.8;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (cutaway_discards(world_position, FRAGCOORD.xy)) discard;
	float mask = texture(glow_tex, UV).r * texture(albedo_tex, UV).a;
	if (mask < 0.5) discard;
	ALBEDO = texture(albedo_tex, UV).rgb * glow_strength;
}
