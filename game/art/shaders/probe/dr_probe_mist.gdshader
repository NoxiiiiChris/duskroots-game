shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Look probe (visual-finish.md §16.2 item 2, §16.11): ground mist and haze
// as world planes near the focus, never stacked full-screen layers. A
// horizontal plane of drifting value noise, thickest over the lake and
// thinning out with the distance from the focus; it fades where it meets
// the ground or anything in it (the depth texture). It scatters light from
// every side: lamps light it with the probe's soft islands (no N.L), the
// sun and moon a little, the ambient light by itself.
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec4 colour : source_color = vec4(0.62, 0.68, 0.82, 1.0);
uniform float density = 0.3;
// Noise: features per metre, the drift (m/s) at the world's 100 ms beat,
// and the noise band that turns into mist (low, high).
uniform float scale = 0.18;
uniform vec2 wind = vec2(0.06, 0.025);
uniform vec2 band = vec2(0.38, 0.85);
uniform float step_fps = 10.0;
// Over the lake (centre x, z, radius m, extra density).
uniform vec4 lake = vec4(0.0, 0.0, 0.0, 0.0);
// The focus (centre x, z) and the radius (m) where it begins to thin out
// over `rim` metres.
uniform vec4 focus = vec4(0.0, 0.0, 14.0, 8.0);
// Depth (m) over which it fades into what it meets; the sun and moon's
// share in its light.
uniform float meet_fade = 0.7;
uniform float sky_share = 0.5;
varying vec3 world_pos;
// Two noise octaves (the second's frequency, offset and share) and the
// lake's reach in shares of its radius (full inside, none outside).
const float OCTAVE_SCALE = 2.3;
const vec2 OCTAVE_SHIFT = vec2(7.1, 3.7);
const float OCTAVE_SHARE = 0.35;
const vec2 LAKE_REACH = vec2(0.6, 1.25);

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, false)) discard;
	float t = floor(TIME * step_fps) / step_fps;
	vec2 p = (world_pos.xz + wind * t) * scale;
	float n = terrain_value_noise(p) * (1.0 - OCTAVE_SHARE) + terrain_value_noise(p * OCTAVE_SCALE + OCTAVE_SHIFT) * OCTAVE_SHARE;
	float a = smoothstep(band.x, band.y, n);
	float over_lake = lake.z > 0.0 ? 1.0 - smoothstep(lake.z * LAKE_REACH.x, lake.z * LAKE_REACH.y, distance(world_pos.xz, lake.xy)) : 0.0;
	a *= density * (1.0 + lake.w * over_lake);
	a *= 1.0 - smoothstep(focus.z, focus.z + focus.w, distance(world_pos.xz, focus.xy));
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	scene.xyz /= scene.w;
	a *= clamp((VERTEX.z - scene.z) / meet_fade, 0.0, 1.0);
	ALBEDO = colour.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void light() {
	float att = dr_probe_attenuation(ATTENUATION, LIGHT_IS_DIRECTIONAL, world_pos.xz);
	DIFFUSE_LIGHT += LIGHT_COLOR * att * (1.0 / PI) * (LIGHT_IS_DIRECTIONAL ? sky_share : 1.0);
}
