shader_type spatial;
render_mode cull_disabled;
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
// Actors: xyz = feet, w = push radius (0 = unused slot).
uniform vec4 actors[16];
// Their sprite depth radius (dr_sprite_depth.gdshaderinc): the sprite sorts
// on a plane this far in front of the feet. A tuft rooted between the feet
// and that plane (and within the push radius sideways) is drawn nearer by
// the gap, so grass really growing in front of the feet covers them; grass
// behind the feet stays behind.
uniform float actor_depth_radius[16];
uniform float feet_margin = 0.02;
// Their contact shadows on the grass: (centre x, centre z, half width,
// half depth), screen-aligned ellipses; 0 half width = none.
uniform vec4 actor_shadows[16];
// Two steps like ContactShadow (GroundCover sets its values).
uniform float actor_shadow_core = 0.34;
uniform float actor_shadow_rim = 0.18;
uniform float shadow_core_radius = 0.6;
uniform float shadow_rim_radius = 0.95;
// Trail: x, z, time stamp, radius (0 = unused).
uniform vec4 trail[48];
uniform float now = 0.0;
uniform float trail_seconds = 5.0;
uniform float bend_px = 3.0;
uniform float flatten_most = 0.6;
// Test aid (tests/capture_grass_props.gd): every tuft pixel flat magenta, so
// coverage is read exactly whatever the light and shadows.
uniform bool debug_flat = false;
// Liveliness (user 2026-09-28: "mehr Schattierung"), all in whole-pixel
// steps like hand-shaded pixel art:
// - the ground's large light/shade patches (same noise and values as
//   terrain_top.gdshader macro_*), so grass and ground stay one colour;
uniform float macro_metres = 24.0;
uniform float macro_strength = 0.07;
// - a cooler, darker root band (ambient occlusion near the ground, rows
//   counted from the root) and a warm light on every blade tip;
uniform vec3 root_shade : source_color = vec3(0.74, 0.8, 0.92);
uniform float root_px = 2.0;
uniform vec3 tip_light : source_color = vec3(1.12, 1.1, 0.9);
// - per tuft a small shift in value and hue, the odd tuft drier;
uniform float tuft_variation = 0.07;
uniform float dry_share = 0.08;
uniform vec3 dry_tint : source_color = vec3(1.1, 1.04, 0.74);
// - gusts: bands travelling with the wind (WindParticles.WIND) bend the
//   tufts one pixel further and light their tips.
uniform vec2 gust_dir = vec2(0.94, 0.33);
uniform float gust_metres = 11.0;
uniform float gust_speed = 2.4;
uniform float gust_width = 0.2;
uniform vec3 gust_light : source_color = vec3(1.1, 1.1, 0.96);

varying float shift_px;
varying float shade;
varying float depth_bias;
varying float squash;
varying float variant;
varying float mirrored;
varying vec3 tuft_tint;
varying float gust;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n) * (1.0 / 4294967295.0);
}

// terrain_top.gdshader's value noise (identical, so the patches match).
float value_noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 right = vec2(cos(view_yaw), -sin(view_yaw));
	vec2 push = vec2(0.0);
	float flat_amount = 0.0;
	for (int i = 0; i < 16; i++) {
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
	// Stepped: whole pixels sideways, a few squash steps.
	float stepped = floor(TIME * step_fps) / step_fps;
	float phase = dot(origin.xz, vec2(0.37, 0.23));
	float wave = 0.65 * sin(stepped * 1.3 + phase) + 0.35 * sin(stepped * 2.9 + phase * 1.7);
	// A gust band passes: its front travels with the wind, its edge frayed
	// by noise across it, so it never reads as a straight line.
	vec2 along = normalize(gust_dir);
	float fray = value_noise(vec2(dot(origin.xz, vec2(-along.y, along.x)), stepped * 0.3) / 3.0) * 0.35;
	gust = step(1.0 - gust_width, fract(dot(origin.xz, along) / gust_metres - stepped * gust_speed / gust_metres + fray)) * min(wind_px, 1.0);
	float with_wind = dot(along, right) >= 0.0 ? 1.0 : -1.0;
	shift_px = clamp(dot(push, right), -1.0, 1.0) * bend_px + wave * wind_px + gust * with_wind;
	squash = floor(clamp(flat_amount, 0.0, 1.0) * flatten_most * 4.0 + 0.5) / 4.0;
	variant = INSTANCE_CUSTOM.x;
	mirrored = INSTANCE_CUSTOM.y;
	depth_bias = INSTANCE_CUSTOM.z;
	// Along the view ray the ground distance grows by cos(elevation) per
	// metre, so the gap (radius - ahead) is (radius - ahead) / cos there.
	vec2 toward_view = vec2(sin(view_yaw), cos(view_yaw));
	float view_cos = 0.81649658;
	for (int i = 0; i < 16; i++) {
		vec4 a = actors[i];
		if (a.w <= 0.0 || abs(a.y - origin.y) > 1.2) continue;
		vec2 d = origin.xz - a.xz;
		float ahead = dot(d, toward_view);
		if (ahead <= 0.0 || ahead >= actor_depth_radius[i] || abs(dot(d, right)) >= a.w) continue;
		depth_bias = max(depth_bias, (actor_depth_radius[i] - ahead) / view_cos + feet_margin);
	}
	// The ground's patches plus this tuft's own value/hue step.
	float n = value_noise(origin.xz / macro_metres);
	float macro = n < 0.33 ? 1.0 - macro_strength : (n > 0.67 ? 1.0 + macro_strength : 1.0);
	float own = hash(floor(origin.xz * 97.0));
	float step_value = (floor(own * 3.0) - 1.0) * tuft_variation;
	tuft_tint = vec3(macro + step_value) * vec3(1.0 - step_value * 0.4, 1.0, 1.0 + step_value * 0.6);
	if (hash(floor(origin.xz * 131.0) + 7.0) < dry_share) tuft_tint *= dry_tint;
	// Contact shadows of the actors fall on the grass they stand in (the
	// flat shadow under them is hidden by the tufts). Props' are baked into
	// the instance colour (GroundCover).
	shade = 1.0;
	vec2 toward = vec2(sin(view_yaw), cos(view_yaw));
	for (int i = 0; i < 16; i++) {
		vec4 s = actor_shadows[i];
		if (s.z <= 0.0) continue;
		vec2 d = origin.xz - s.xy;
		vec2 e = vec2(dot(d, right) / s.z, dot(d, toward) / s.w);
		float r = length(e);
		shade = min(shade, r < shadow_core_radius ? 1.0 - actor_shadow_core : (r < shadow_rim_radius ? 1.0 - actor_shadow_rim : 1.0));
	}
}

void fragment() {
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
	if (debug_flat) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(1.0, 0.0, 1.0);
	}
	// Rim tufts on a prop's bottom contour: nearer by depth_bias along the
	// view ray (view space z), in front of the base row they root on
	// (world_prop_wind.gdshader base_clearance). Depth only: the tuft stays
	// at its root, so sun shadows fall on it where it grows.
	vec3 view_position = VERTEX + vec3(0.0, 0.0, depth_bias);
	vec4 clip_position = PROJECTION_MATRIX * vec4(view_position, 1.0);
	float projected_depth = clip_position.z / clip_position.w;
	DEPTH = CLIP_SPACE_FAR < 0.0 ? projected_depth * 0.5 + 0.5 : projected_depth;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
