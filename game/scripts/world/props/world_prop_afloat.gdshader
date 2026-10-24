shader_type spatial;
render_mode depth_draw_opaque;
#include "res://scripts/world/wind_gusts.gdshaderinc"
#include "res://scripts/world/liquid_waves.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"
// Floating leaves (water lilies, duckweed: WorldPropScatter's lying water
// props): a pixel-art quad lying on the water, lit like the ground. The
// leaves ride the water (user 2026-10-08: props answer the water and the
// weather): the whole quad moves by whole texels, to and fro along the
// screen's right with the wind's strength and a little up and down the
// view, each patch on its own phase (from its world position); a gust band
// pushes it a texel further, and in rain it twitches. The surface waves
// (W0, liquid_waves.gdshaderinc) carry it wave_push_px texels per unit of
// their slope, across and along the view.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
// A sprite texel on the water (m), along the quad's width and its depth.
uniform vec2 texel_metres = vec2(0.0417, 0.0722);
uniform float step_fps = 8.0;
uniform float bob_px = 1.0;
uniform float wave_push_px = 6.0;
// Yaw of the (fixed) game camera, CardinalFacing.SCREEN_YAW (the quad's own turn).
uniform float view_yaw = 0.7853982;

void vertex() {
	float stepped = floor(TIME * step_fps) / step_fps;
	float phase = dot(NODE_POSITION_WORLD.xz, vec2(0.37, 0.23));
	vec2 right = vec2(cos(view_yaw), -sin(view_yaw));
	float gust = wind_gust(NODE_POSITION_WORLD.xz, stepped, 0.0) * wind_side(right);
	float rain = world_rain * sin(stepped * 9.0 + phase * 5.0);
	vec2 waves = liquid_wave_slope(NODE_POSITION_WORLD.xz) * wave_push_px;
	vec2 ahead = vec2(-right.y, right.x);
	float across = floor((sin(stepped * 1.1 * world_wind + phase) + gust + rain * 0.6) * bob_px + dot(waves, right) + 0.5);
	float along = floor(sin(stepped * 0.7 + phase * 1.7) * bob_px * 0.6 + dot(waves, ahead) + 0.5);
	VERTEX.x += across * texel_metres.x;
	VERTEX.z += along * texel_metres.y;
}

void fragment() {
	vec4 texel = texture(albedo_tex, UV);
	if (texel.a < 0.5) discard;
	// A plant goes whole with the water it lies on (the cuts, the depth and
	// tunnel views, the Riss-Sog).
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) discard;
	ALBEDO = texel.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
