// Duskroot player sprite (A4, sprite depth rule 2026-09-27): exactly the look of
// the SpriteBase3D default material the player had (unshaded, camera-facing
// billboard, nearest texels, alpha scissor 0.5, modulate from the vertex colour),
// plus the depth rule of dr_sprite_depth.gdshaderinc so the camera-tilted card
// never leans into walls, objects or blocks behind the figure. The frame arrives
// in `sprite_texture` (player.gd sets it on every frame change).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, specular_disabled;

#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"

uniform sampler2D sprite_texture : source_color, filter_nearest;
// 0 whole, 1 gone: the share of sprite texels dropped in an ordered 4x4
// pattern (the death dissolve and the respawn, Player.set_figure_dissolve).
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

const mat4 DISSOLVE_ORDER = mat4(
	vec4(0.0, 8.0, 2.0, 10.0), vec4(12.0, 4.0, 14.0, 6.0),
	vec4(3.0, 11.0, 1.0, 9.0), vec4(15.0, 7.0, 13.0, 5.0));

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// Camera-facing billboard (BILLBOARD_ENABLED), as the default material did it.
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 c = texture(sprite_texture, UV);
	// The sprite's modulate comes in as an sRGB vertex colour.
	ALBEDO = c.rgb * srgb_to_linear(COLOR.rgb);
	ivec2 texel = ivec2(UV * vec2(textureSize(sprite_texture, 0)));
	float order = (DISSOLVE_ORDER[texel.x & 3][texel.y & 3] + 0.5) / 16.0;
	ALPHA = c.a * COLOR.a * step(dissolve, order);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}
