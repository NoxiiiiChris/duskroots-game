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
	ALPHA = c.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}
