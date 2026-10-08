// Duskroot see-through silhouette (A4, sprite depth rule 2026-09-27): only the
// part of the player that is really behind something (a wall, roof, block, tree)
// shows, half-transparent. The inverted depth test passes exactly where the
// scene in front is nearer than the player's own depth (same depth rule as
// dr_character_sprite.gdshader), so a visible figure is never tinted.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_inverted, shadows_disabled, fog_disabled;

#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"

uniform sampler2D sprite_texture : source_color, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0, 0.91, 0.65, 0.42);
// Ground cover (grass, reeds, snow) is no occluder to see through (user
// 2026-09-29): GroundCoverField sets the cover's height where the player
// stands (metres above the feet). A body part shows only where what hides
// it (read from the depth texture) rises above that height (user
// 2026-10-08: behind a wall the whole figure shows, not only the head that
// a cut at the cover's height on the tilted card left; in open grass the
// feet still never shine through).
uniform float floor_metres = 0.0;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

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
	if (c.a < 0.5) discard;
	if (floor_metres > 0.0) {
		vec4 hider = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r * 2.0 - 1.0, 1.0);
		if ((INV_VIEW_MATRIX * vec4(hider.xyz / hider.w, 1.0)).y - NODE_POSITION_WORLD.y < floor_metres) discard;
	}
	ALBEDO = c.rgb * tint.rgb;
	ALPHA = tint.a;
	DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.01);
}
