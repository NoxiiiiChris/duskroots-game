// The one water surface of the game (A4.8, user 2026-10-04: every water,
// lakes, model pools, ponds, puddles and streams, shows the same water):
// terrain_water.gdshader and terrain_stream.gdshader draw it.
// - Depth: the water's depth over its bed (m) picks three tones (shallow,
//   mid, deep) and how clearly the bed shows through, across an ordered 4x4
//   Bayer dither on the world texel grid; nothing else patterns the water.
// - Ripples: a height map of two layers of value noise, stretched along the
//   screen rows into wavelets and drifting slowly (stepped time; a stream's
//   are carried downstream). Its normal against the sun lights the
//   wavelets' sunward flanks and shades the others; the steepest sunward
//   texels glint.
// - Shore: a thin foam line and a one-pixel dark rim inside it.
// Include after terrain_texel.gdshaderinc.

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform float px_per_metre = 24.0;
uniform vec3 foam_color : source_color = vec3(0.886, 0.949, 0.918);
uniform vec3 rim_color : source_color = vec3(0.184, 0.408, 0.439);
uniform vec3 shallow_color : source_color = vec3(0.40, 0.78, 0.82);
uniform vec3 mid_color : source_color = vec3(0.17, 0.52, 0.70);
uniform vec3 deep_color : source_color = vec3(0.08, 0.30, 0.54);
uniform vec3 glint_color : source_color = vec3(0.847, 0.957, 0.933);
uniform float shallow_alpha = 0.45;
uniform float mid_alpha = 0.68;
uniform float deep_alpha = 0.88;
uniform float glint_alpha = 0.95;
uniform float foam_alpha = 0.9;
uniform float rim_alpha = 0.6;
// Water depth (m) where the mid and the deep tone begin, and the width (m)
// of each dithered transition.
uniform float mid_depth = 0.4;
uniform float deep_depth = 1.3;
uniform float depth_blend = 0.3;
// Distances (m) from the bank: the foam line, then the dark rim.
uniform float foam_depth = 0.07;
uniform float rim_depth = 0.13;
// Ripples: wavelengths (m) along and across the screen rows of the first
// (xy) and the second layer (zw), and how far each drifts per step (m);
// the slope (share of the steepest) from which a flank counts as lit or
// shaded and from which a lit one glints; the light and the shade (share of
// the tone toward glint_color, and darker).
uniform vec4 ripple_metres = vec4(1.6, 0.5, 0.9, 0.3);
uniform vec2 ripple_drift = vec2(0.04, 0.03);
// The first layer's share of the ripples' height; the direction the second
// layer drifts against (along, across the rows).
uniform float ripple_mix = 0.6;
uniform vec2 ripple_cross = vec2(0.4, -1.0);
uniform float ripple_cut = 0.3;
uniform float glint_cut = 0.85;
uniform float ripple_light = 0.25;
uniform float ripple_shade = 0.12;
uniform float step_fps = 4.0;
// Emission of foam and glints at full night (share of their tone).
uniform float shimmer = 0.35;
global uniform float night_factor;
global uniform vec3 sun_direction;

// The screen's row direction on the ground (iso view: rows run along x - z)
// and across it.
const vec2 WATER_ROWS = vec2(0.70710678, -0.70710678);
const vec2 WATER_ACROSS = vec2(0.70710678, 0.70710678);

// 0 below the transition at `start`, 1 above; dithered across `width`.
float water_dithered(float value, float start, float width, float threshold) {
	return step(threshold, clamp((value - start) / width + 0.5, 0.0, 1.0));
}

// The ripples' height (0..1) at a ground point at stepped time `t`.
float water_ripple(vec2 p, float t) {
	vec2 q = vec2(dot(p, WATER_ROWS), dot(p, WATER_ACROSS));
	return ripple_mix * terrain_value_noise((q + vec2(t * ripple_drift.x, 0.0)) / ripple_metres.xy)
		+ (1.0 - ripple_mix) * terrain_value_noise((q - ripple_cross * t * ripple_drift.y) / ripple_metres.zw);
}

// The depth (m) of water whose surface lies at height `surface` over the
// opaque scene under the fragment (`raw`: the depth texture there;
// Compatibility: depth in [0, 1], NDC in [-1, 1]).
float water_depth(float raw, vec2 screen_uv, mat4 inv_projection, mat4 inv_view, float surface) {
	vec4 view = inv_projection * vec4(screen_uv * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
	return max(surface - (inv_view * vec4(view.xyz / view.w, 1.0)).y, 0.0);
}

// The water's tone at texel `px` (its centre `at`, carried `carried` m by a
// flow) over `depth` m of water at stepped time `t`; `alpha` its opacity,
// `bright` whether it shimmers at night.
vec3 water_surface(vec2 px, vec2 at, vec2 carried, float depth, float t, out float alpha, out bool bright) {
	float threshold = bayer4(px);
	float to_mid = water_dithered(depth, mid_depth, depth_blend, threshold);
	float to_deep = water_dithered(depth, deep_depth, depth_blend, threshold);
	vec3 color = mix(mix(shallow_color, mid_color, to_mid), deep_color, to_deep);
	alpha = mix(mix(shallow_alpha, mid_alpha, to_mid), deep_alpha, to_deep);
	// The slope is measured along and across the rows in wavelengths, so
	// the wavelets read whatever the sun's side.
	vec2 p = at - carried;
	float e = 1.0 / px_per_metre;
	vec2 slope = vec2((water_ripple(p + WATER_ROWS * e, t) - water_ripple(p - WATER_ROWS * e, t)) * ripple_metres.x, (water_ripple(p + WATER_ACROSS * e, t) - water_ripple(p - WATER_ACROSS * e, t)) * ripple_metres.y) / (2.0 * e);
	vec2 sun = normalize(vec2(dot(sun_direction.xz, WATER_ROWS), dot(sun_direction.xz, WATER_ACROSS)) + vec2(1e-4));
	float facing = -dot(slope, sun);
	bright = false;
	if (facing > glint_cut) { color = glint_color; alpha = glint_alpha; bright = true; }
	else if (facing > ripple_cut) { color = mix(color, glint_color, ripple_light); alpha = mix(alpha, 1.0, ripple_light); }
	else if (facing < -ripple_cut) color *= 1.0 - ripple_shade;
	return color;
}

// The shoreline `d` m from the bank: the foam line, the dark rim inside it.
void water_shore(float d, bool foams, inout vec3 color, inout float alpha, inout bool bright) {
	if (foams && d < foam_depth) { color = foam_color; alpha = foam_alpha; bright = true; }
	else if (d < rim_depth) { color = rim_color; alpha = rim_alpha; bright = false; }
}
