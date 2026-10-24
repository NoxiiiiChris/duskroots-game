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
// - Current (user 2026-10-07, rivers and brooks): flowing water carries its
//   ripples downstream, faster in mid-channel, under thin light streaks
//   that drift with it (water_current, water_streaks). A current turns in
//   current_bins directions, dithered between the two nearest, and runs at
//   current_speeds speeds, so the pattern only ever slides along the flow
//   (no shear that tears it up over time).
// - Waves (W0, user 2026-10-24): the rings bodies stir up
//   (liquid_waves.gdshaderinc) add their slope to the ripples', so they
//   light and shade in the same steps; where a fresh ring stands steepest
//   it foams. A body standing in the water gets its waterline (a foam rim,
//   in a current a pile-up and a wake: water_waterline), and where the water
//   cuts its figure the edge laps in steps under a foam band instead of a
//   straight hard line (water_contact).
// Include after terrain_texel.gdshaderinc.

#include "res://scripts/world/liquid_waves.gdshaderinc"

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
// Current: metres a full current carries the ripples per step; directions
// and speeds it is drawn in; below min_current (strength) the water is
// still. Streaks: dash length along the flow and lane width across it (m),
// the share of lanes' dashes drawn, their share of a dash period, their
// pace (share of the ripples'), and their light (share toward glint_color).
uniform float current_metres = 0.05;
uniform float current_bins = 16.0;
uniform float current_speeds = 4.0;
uniform float min_current = 0.125;
uniform vec2 streak_metres = vec2(0.8, 0.3);
uniform float streak_share = 0.14;
uniform float streak_duty = 0.55;
uniform float streak_pace = 1.6;
uniform float streak_light = 0.7;
// Stepped time wraps after this many steps (float precision of the drift).
uniform float current_wrap = 65536.0;
// Emission of foam and glints at full night (share of their tone).
uniform float shimmer = 0.35;
// Waves: how strongly a wave's slope (m per m) counts against the ripples'
// (their slope is in wavelengths), and the counted slope from which a
// wave's crest foams.
uniform float wave_light = 4.0;
uniform float wave_foam_cut = 1.6;
// Contact: how far (m) under the water's edge on a figure the foam reaches
// (about one of its art pixels on the upright card), how far the edge laps
// down at most (m, in steps of the foam's), the lapping's wavelength along
// the rows (m) and pace (rad/s), how much a passing wave's height lifts the
// edge (share), and the height of the scene's normal from which it counts as
// the bed rather than a figure's card.
uniform float contact_foam = 0.05;
uniform float contact_swash = 0.1;
uniform float contact_metres = 0.4;
uniform float contact_pace = 2.5;
uniform float contact_rings = 3.0;
uniform float contact_steep = 0.6;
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

// The opaque scene's point (world) under screen point `screen_uv` (`raw`:
// the depth texture there; Compatibility: depth in [0, 1], NDC in [-1, 1]).
vec3 water_scene(float raw, vec2 screen_uv, mat4 inv_projection, mat4 inv_view) {
	vec4 view = inv_projection * vec4(screen_uv * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
	return (inv_view * vec4(view.xyz / view.w, 1.0)).xyz;
}

// The depth (m) of water whose surface lies at height `surface` over the
// opaque scene under the fragment.
float water_depth(float raw, vec2 screen_uv, mat4 inv_projection, mat4 inv_view, float surface) {
	return max(surface - water_scene(raw, screen_uv, inv_projection, inv_view).y, 0.0);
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
	// The waves ride on the water itself (not carried by its current).
	vec2 waves = liquid_wave_slope(at);
	waves = vec2(dot(waves, WATER_ROWS), dot(waves, WATER_ACROSS)) * wave_light;
	slope += waves;
	bright = false;
	if (length(waves) > wave_foam_cut) { alpha = foam_alpha; bright = true; return foam_color; }
	vec2 sun = normalize(vec2(dot(sun_direction.xz, WATER_ROWS), dot(sun_direction.xz, WATER_ACROSS)) + vec2(1e-4));
	float facing = -dot(slope, sun);
	if (facing > glint_cut) { color = glint_color; alpha = glint_alpha; bright = true; }
	else if (facing > ripple_cut) { color = mix(color, glint_color, ripple_light); alpha = mix(alpha, 1.0, ripple_light); }
	else if (facing < -ripple_cut) color *= 1.0 - ripple_shade;
	return color;
}

// The waterline of the bodies standing in the water at texel centre `at`
// (`current`: the flow drawn there, water_current's direction times speed).
void water_waterline(vec2 at, vec2 current, inout vec3 color, inout float alpha, inout bool bright) {
	if (liquid_waterline(at, current)) { color = foam_color; alpha = foam_alpha; bright = true; }
}

// Where the water cuts a body's figure at texel centre `at` (`depth`: the
// water's depth over the opaque scene under the fragment at `screen_uv`,
// `pixel`: one screen pixel in UV). Only near a body and over steep scene
// (its upright card, not the bed): the edge laps down in steps (true: the
// fragment is dropped, the figure shows dry there) under a foam band.
bool water_contact(vec2 at, float depth, vec2 screen_uv, vec2 pixel, mat4 inv_projection, mat4 inv_view, inout vec3 color, inout float alpha, inout bool bright) {
	if (depth >= contact_swash + contact_foam) return false;
	vec3 body = liquid_contact_body(at);
	if (body.z <= 0.0) return false;
	vec3 here = water_scene(texture(depth_texture, screen_uv).r, screen_uv, inv_projection, inv_view);
	vec2 below = screen_uv + vec2(0.0, pixel.y);
	vec2 beside = screen_uv + vec2(pixel.x, 0.0);
	vec3 normal = cross(water_scene(texture(depth_texture, below).r, below, inv_projection, inv_view) - here, water_scene(texture(depth_texture, beside).r, beside, inv_projection, inv_view) - here);
	float size = length(normal);
	if (size < 1e-8 || abs(normal.y) > contact_steep * size) return false;
	float lap = contact_swash * (0.5 + 0.5 * sin(dot(at, WATER_ROWS) / contact_metres * 6.28318531 + liquid_waves_time() * contact_pace + liquid_body_phase(body.xy))) - liquid_wave_height(at) * contact_rings;
	lap = clamp(floor(lap / contact_foam) * contact_foam, 0.0, contact_swash);
	if (depth < lap) return true;
	if (depth < lap + contact_foam) { color = foam_color; alpha = foam_alpha; bright = true; }
	return false;
}

// The shoreline `d` m from the bank: the foam line, the dark rim inside it.
void water_shore(float d, bool foams, inout vec3 color, inout float alpha, inout bool bright) {
	if (foams && d < foam_depth) { color = foam_color; alpha = foam_alpha; bright = true; }
	else if (d < rim_depth) { color = rim_color; alpha = rim_alpha; bright = false; }
}

// A current (direction times strength 0..1) at texel `px`, as drawn: one of
// current_bins directions (dithered between the two nearest; `bin` its
// index) and its speed in current_speeds steps (0: still water).
vec2 water_current(vec2 current, vec2 px, out float speed, out float bin) {
	float strength = length(current);
	speed = round(min(strength, 1.0) * current_speeds) / current_speeds;
	if (strength < min_current) { speed = 0.0; bin = 0.0; return vec2(0.0); }
	float turn = atan(current.y, current.x) / 6.28318531 * current_bins;
	bin = mod(floor(turn) + step(bayer4(px + vec2(2.0)), fract(turn)), current_bins);
	float angle = bin / current_bins * 6.28318531;
	return vec2(cos(angle), sin(angle));
}

// How far (m) a current drawn by water_current has carried its ripples at
// stepped time `t`.
vec2 water_carried(vec2 dir, float speed, float t) {
	return dir * mod(t, current_wrap) * current_metres * speed;
}

// Light streaks of a current at texel centre `at` (water_current's `dir`,
// `speed` and `bin`): one-texel lines along lanes of the flow, dashes drifting
// downstream. Lightens `color` toward glint_color.
void water_streaks(vec2 at, vec2 dir, float speed, float bin, float t, inout vec3 color, inout float alpha) {
	if (speed <= 0.0) return;
	vec2 frame = vec2(dot(at, dir), dot(at, vec2(-dir.y, dir.x)));
	float lane = floor(frame.y / streak_metres.y);
	if (fract(frame.y / streak_metres.y) * streak_metres.y * px_per_metre >= 1.0) return;
	float pace = mod(t, current_wrap) * current_metres * speed * streak_pace;
	float run = (frame.x - pace) / streak_metres.x + terrain_hash(vec2(lane, bin)) * 17.0;
	if (terrain_hash(vec2(lane * 7.0 + bin, floor(run))) < streak_share * speed && fract(run) < streak_duty) {
		color = mix(color, glint_color, streak_light);
		alpha = mix(alpha, 1.0, streak_light);
	}
}
