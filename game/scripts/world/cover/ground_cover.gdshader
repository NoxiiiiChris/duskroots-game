shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://scripts/world/cover/ground_cover_actors.gdshaderinc"
#include "res://scripts/world/wind_gusts.gdshaderinc"
#include "res://scripts/world/terrain_edge_cues.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"
// Standing ground cover (user 2026-09-28): upright pixel tufts that
// everything standing in the grass really stands in (depth-correct: tufts in
// front of a foot cover it). Each instance is one tuft facing the screen,
// drawn from a tuft atlas in the props' pixel grid. Wind sways it in whole
// pixels, actors push it aside and flatten it in steps, and their trail stays
// flattened for a few seconds (GroundCoverField feeds the uniforms). Lit like
// the ground (up normal), so it matches the terrain exactly.

uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
// Atlas layout: one row of cells of cell_px (incl. the bend pad both sides).
uniform vec2 cell_px = vec2(18.0, 16.0);
// Screen axis on the ground (iso yaw) and a wind like the props'.
uniform float view_yaw = 0.785398;
uniform float step_fps = 6.0;
uniform float wind_px = 1.0;
// Actors, their depth windows and contact shadows:
// ground_cover_actors.gdshaderinc.
// Trail: x, z, time stamp, radius (0 = unused).
uniform vec4 trail[48];
uniform float now = 0.0;
uniform float trail_seconds = 5.0;
// Scars: where a blow struck the ground (GroundCoverField.scar), same layout
// as the trail; the cover lies flat there and stands up again over
// scar_seconds.
uniform vec4 scars[12];
uniform float scar_seconds = 40.0;
uniform float bend_px = 3.0;
uniform float flatten_most = 0.6;
// Test aid (tests/capture_cover_props.gd): every tuft pixel flat magenta, so
// coverage is read exactly whatever the light and shadows.
uniform bool debug_flat = false;
// Liveliness (user 2026-09-28: "mehr Schattierung"), all in whole-pixel
// steps like hand-shaded pixel art:
// - the ground's large light/shade patches (terrain_macro, the tops' own),
//   so grass and ground stay one colour;
// - a cooler, darker root band (ambient occlusion near the ground, rows
//   counted from the root) and a warm light on every blade tip;
uniform vec3 root_shade : source_color = vec3(0.74, 0.8, 0.92);
uniform float root_px = 2.0;
uniform vec3 tip_light : source_color = vec3(1.12, 1.1, 0.9);
// - per tuft a small shift in value and hue, the odd tuft drier;
uniform float tuft_variation = 0.07;
uniform float dry_share = 0.08;
uniform vec3 dry_tint : source_color = vec3(1.1, 1.04, 0.74);
// - gusts: bands travelling with the wind (wind_gusts.gdshaderinc, shared
//   with the props) bend the tufts one pixel further and light their tips;
//   the weather's wind strengthens the sway.
uniform vec3 gust_light : source_color = vec3(1.1, 1.1, 0.96);
// - glowing tips (magic, user 2026-09-29): on this share of the tufts the
//   blade tips light up in tip_glow (real emission, alpha-plan §16: glow only
//   for magic); 0 strength = none.
uniform float glow_share = 0.0;
uniform float glow_strength = 0.0;
uniform vec3 tip_glow : source_color = vec3(0.17, 0.72, 0.93);

varying float shift_px;
varying float shade;
varying float squash;
varying float variant;
varying float mirrored;
varying vec3 tuft_tint;
varying float gust;
varying float glowing;
varying vec3 root;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	root = origin;
	vec2 right = vec2(cos(view_yaw), -sin(view_yaw));
	vec2 push = vec2(0.0);
	float flat_amount = 0.0;
	for (int i = 0; i < actor_count; i++) {
		vec4 a = actors[i];
		if (a.w <= 0.0 || abs(a.y - origin.y) > 1.2) continue;
		vec2 d = origin.xz - a.xz;
		float dist = length(d);
		if (dist >= a.w) continue;
		float amount = 1.0 - dist / a.w;
		push += (dist > 0.001 ? d / dist : right) * amount;
		flat_amount = max(flat_amount, amount);
	}
	for (int i = 0; i < 48; i++) {
		vec4 t = trail[i];
		if (t.w <= 0.0) continue;
		float age = now - t.z;
		if (age < 0.0 || age > trail_seconds) continue;
		float dist = distance(origin.xz, t.xy);
		if (dist >= t.w) continue;
		flat_amount = max(flat_amount, (1.0 - dist / t.w) * (1.0 - age / trail_seconds) * 0.8);
	}
	for (int i = 0; i < 12; i++) {
		vec4 s = scars[i];
		if (s.w <= 0.0) continue;
		float age = now - s.z;
		if (age < 0.0 || age > scar_seconds) continue;
		float dist = distance(origin.xz, s.xy);
		if (dist >= s.w) continue;
		// Flat all over the struck ground, standing up from its rim inward.
		flat_amount = max(flat_amount, min(1.0, (1.0 - dist / s.w) * 3.0) * (1.0 - age / scar_seconds));
	}
	// Stepped: whole pixels sideways, a few squash steps.
	float stepped = floor(TIME * step_fps) / step_fps;
	float phase = dot(origin.xz, vec2(0.37, 0.23));
	float wave = 0.65 * sin(stepped * 1.3 + phase) + 0.35 * sin(stepped * 2.9 + phase * 1.7);
	// A gust band passes: its front travels with the wind, its edge frayed
	// by noise across it, so it never reads as a straight line.
	vec2 along = wind_along();
	float fray = terrain_value_noise(vec2(dot(origin.xz, vec2(-along.y, along.x)), stepped * 0.3) / 3.0) * 0.35;
	gust = wind_gust(origin.xz, stepped, fray) * min(wind_px, 1.0);
	float with_wind = wind_side(right);
	// Stiff kinds (INSTANCE_CUSTOM.w: moss, gravel) neither bend nor sway.
	float sway = 1.0 - INSTANCE_CUSTOM.w;
	gust *= sway;
	shift_px = (clamp(dot(push, right), -1.0, 1.0) * bend_px + wave * wind_px * world_wind + gust * with_wind) * sway;
	squash = floor(clamp(flat_amount, 0.0, 1.0) * flatten_most * 4.0 + 0.5) / 4.0 * sway;
	variant = INSTANCE_CUSTOM.x;
	mirrored = INSTANCE_CUSTOM.y;
	float depth_bias = max(INSTANCE_CUSTOM.z, actor_depth_bias(origin, view_yaw));
	// The ground's patches plus this tuft's own value/hue step.
	float macro = terrain_macro(origin.xz);
	float own = terrain_hash(floor(origin.xz * 97.0));
	float step_value = (floor(own * 3.0) - 1.0) * tuft_variation;
	tuft_tint = vec3(macro + step_value) * vec3(1.0 - step_value * 0.4, 1.0, 1.0 + step_value * 0.6);
	if (terrain_hash(floor(origin.xz * 131.0) + 7.0) < dry_share) tuft_tint *= dry_tint;
	glowing = glow_strength > 0.0 && terrain_hash(floor(origin.xz * 173.0) + 3.0) < glow_share ? 1.0 : 0.0;
	// Contact shadows of the actors fall on the grass they stand in (the
	// flat shadow under them is hidden by the tufts). Props' are baked into
	// the instance colour (GroundCover).
	shade = actor_shade(origin.xz, view_yaw);
	// Rim tufts on a prop's bottom contour and tufts at an actor's feet: nearer
	// by depth_bias along the view ray (view space z), in front of the base row
	// they root on (world_prop_wind.gdshader base_clearance). Depth only: the
	// tuft is lit at its root, so sun shadows fall on it where it grows. Given
	// to the vertex (2026-10-13): written per fragment, the depth kept the GPU
	// from rejecting hidden tufts early and was half of the cover's cost.
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, depth_bias, 0.0));
}

void fragment() {
	// A tuft goes with the ground it stands on (housing cutaway, depth view).
	if (cutaway_discards(root, FRAGCOORD.xy)) discard;
	float tx = floor(UV.x * cell_px.x);
	float ty = floor(UV.y * cell_px.y);
	// 0 at the bottom row, 1 at the top.
	float up = 1.0 - (ty + 0.5) / cell_px.y;
	// Flattened: the tuft's rows are pulled down toward the ground.
	float keep = 1.0 - squash;
	float from_bottom = (cell_px.y - 1.0 - ty) / max(keep, 0.001);
	float sy = cell_px.y - 1.0 - floor(from_bottom + 0.5);
	float sx = tx - floor(shift_px * pow(up, 1.4) + 0.5);
	if (mirrored > 0.5) sx = cell_px.x - 1.0 - sx;
	if (sy < 0.0 || sx < 0.0 || sx >= cell_px.x) discard;
	vec4 c = texelFetch(atlas, ivec2(int(variant * cell_px.x + sx), int(sy)), 0);
	if (c.a < 0.5) discard;
	vec3 tone = c.rgb * tuft_tint;
	// Root band (rows from the ground, after flattening) and blade tips (no
	// blade texel above): whole-pixel shading steps.
	float row = cell_px.y - 1.0 - ty;
	if (row < root_px) tone *= root_shade;
	else if (row < root_px * 2.0) tone *= mix(root_shade, vec3(1.0), 0.5);
	bool tip = sy < 1.0 || texelFetch(atlas, ivec2(int(variant * cell_px.x + sx), int(sy) - 1), 0).a < 0.5;
	if (tip) tone *= tip_light;
	if (gust > 0.5 && (tip || up > 0.6)) tone *= gust_light;
	ALBEDO = tone * COLOR.rgb * shade;
	// The ground's foot shadow and height tint at the tuft's root (W3).
	ALBEDO *= edge_cue_foot_shadow(root.xz, root.y, FRAGCOORD.xy) * edge_cue_tint(root.y, CAMERA_POSITION_WORLD.y);
	// A tuft is remembered with its ground (cave discovery).
	EMISSION = cave_memory_emission(ALBEDO, root.xz, FRAGCOORD.xy);
	if (tip && glowing > 0.5) {
		ALBEDO = tip_glow;
		EMISSION = tip_glow * glow_strength;
	}
	if (debug_flat) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(1.0, 0.0, 1.0);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	// Look probe (visual-finish.md §16.11): the light mask's pattern at the
	// root; nothing while its switches are off.
	EMISSION += dr_probe_mask_emission(ALBEDO, root.xz);
}

void light() {
	// Look probe (visual-finish.md §16.11): the engine's own light while the
	// probe is off; its soft islands, clouds and caustics at the root while
	// it is on.
	DR_PROBE_LIGHT(root.xz, 0.0, false)
}
