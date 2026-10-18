shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Look probe (visual-finish.md §16.3 item 5, §16.11): a light shaft through
// a canopy as a mesh with soft alpha (no volumetric fog in Compatibility).
// A quad turned round its own axis to face the camera: the node's Y axis is
// the shaft from the canopy (UV.y 0) to the ground (UV.y 1), its X axis the
// width. Soft across and at both ends, a few streaks drifting down it at the
// world's 100 ms beat, and it fades where it meets the ground or anything
// in it (the depth texture), so no hard line shows.
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec4 colour : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float strength = 0.25;
// The soft share of the width at each edge, the fades at the top and foot
// (shares of the length).
uniform float edge = 0.5;
uniform float top_fade = 0.25;
uniform float foot_fade = 0.3;
// Streaks: across the shaft, how strong, how fast they drift (shaft lengths
// per second).
uniform float streaks = 3.0;
uniform float streak_depth = 0.45;
uniform float drift = 0.06;
uniform float step_fps = 10.0;
// Depth (m) over which it fades into what it meets.
uniform float meet_fade = 0.5;
// The streak noise: features across per streak and along per shaft length.
const float STREAK_ACROSS = 2.0;
const float STREAK_ALONG = 1.5;

void vertex() {
	vec3 axis = MODEL_MATRIX[1].xyz;
	float width = length(MODEL_MATRIX[0].xyz);
	vec3 toward = normalize(MAIN_CAM_INV_VIEW_MATRIX[2].xyz);
	vec3 side = cross(axis, toward);
	// Seen along its own axis the quad has no side: any perpendicular does.
	if (dot(side, side) < 0.000001) side = cross(axis, vec3(0.0, 1.0, 0.0));
	vec3 right = normalize(side) * width;
	vec3 world = MODEL_MATRIX[3].xyz + right * VERTEX.x - axis * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(toward, 0.0)).xyz;
}

void fragment() {
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, false)) discard;
	float across = abs(UV.x * 2.0 - 1.0);
	float a = 1.0 - smoothstep(1.0 - edge, 1.0, across);
	a *= smoothstep(0.0, top_fade, UV.y) * (1.0 - smoothstep(1.0 - foot_fade, 1.0, UV.y));
	float t = floor(TIME * step_fps) / step_fps;
	float n = terrain_value_noise(vec2(UV.x * streaks * STREAK_ACROSS, (UV.y - t * drift) * STREAK_ALONG));
	a *= 1.0 - streak_depth + streak_depth * n;
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	scene.xyz /= scene.w;
	a *= clamp((VERTEX.z - scene.z) / meet_fade, 0.0, 1.0);
	ALBEDO = colour.rgb * strength * a;
}
