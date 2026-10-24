shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://scripts/world/terrain_water_surface.gdshaderinc"
#include "res://scripts/world/terrain_water_fill.gdshaderinc"
// Pixel-art stream water (A4.7, TerrainContourStream): the one water
// surface (terrain_water_surface.gdshaderinc: depth tones over its cut bed,
// ripples, glints, the dark rim at the banks), its current carrying the
// ripples and streaks downstream, slower at the banks. Falling sheets (user 2026-09-29: a curtain)
// stream down in lanes of glint, shallow and mid streaks, each lane at its
// own pace, under a bright lip and over a foam foot; fallen water foams on.
// At night foam, glints and the lip shimmer faintly. Frozen streams take
// the ice tones of terrain_ice.gdshader. World texel grid, stepped time.
// The fresh water of an edit runs in (terrain_water_fill.gdshaderinc).

uniform vec3 snow_color : source_color = vec3(0.941, 0.965, 0.992);
uniform vec3 pale_color : source_color = vec3(0.780, 0.894, 0.953);
uniform vec3 ice_color : source_color = vec3(0.620, 0.800, 0.910);
uniform float ice_alpha = 0.8;
uniform float snow_alpha = 0.95;
// Frozen: pale ice within this distance (m) of the bank's foot.
uniform float pale_metres = 0.35;
// Falling stripe speed (texels per step). The current (water_current) runs
// at slow_share of its full speed at the bank, at full speed from
// fast_metres off it.
uniform float fall_texels = 2.0;
uniform float slow_share = 0.5;
uniform float fast_metres = 0.6;
// Foam foot and bright lip of a falling sheet (m); streak length of a lane
// (texels, x + lane share * y) and its extra pace (share of fall_texels).
uniform float foot_metres = 0.18;
uniform float lip_metres = 0.08;
uniform vec2 streak_texels = vec2(3.0, 5.0);
uniform float lane_pace = 1.0;
// Shares of a sheet's streak texels that are glints, then shallow tone (the
// rest mid tone).
uniform float sheet_glint = 0.36;
uniform float sheet_shallow = 0.8;
// Opacity of a falling sheet's streaks.
uniform float sheet_alpha = 0.85;

varying vec3 world_pos;
varying vec2 flow;
varying float foam;
varying float frozen;
varying float bank;
varying float sheet;
varying float height;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flow = COLOR.rg * 2.0 - 1.0;
	foam = COLOR.b;
	frozen = COLOR.a;
	bank = UV.x;
	sheet = UV2.x;
	height = UV2.y;
	// Level water rises with the pool it meets; a falling sheet only shows
	// once the water has reached it.
	if (sheet <= 0.5) {
		float sink = water_fill_sink(world_pos.xz);
		VERTEX.y -= sink;
		world_pos.y -= sink;
	}
}

void fragment() {
	if (cutaway_discards(world_pos, FRAGCOORD.xy)) discard;
	vec2 texel = floor(world_pos.xz * px_per_metre);
	if (water_fill_hidden(texel, px_per_metre)) discard;
	float t = floor(TIME * step_fps);
	vec2 dir = normalize(flow + vec2(1e-4));
	vec3 color;
	float alpha;
	bool bright = false;
	if (sheet > 0.5) {
		// Falling sheet: lanes of texels along the lip, each streaking down
		// the drop at its own pace (UV.x: the drop, UV2.y: height above the
		// water below).
		float u = floor(dot(world_pos.xz, vec2(-dir.y, dir.x)) * px_per_metre);
		float lane = terrain_hash(vec2(u, 7.0));
		float run = streak_texels.x + floor(lane * streak_texels.y);
		float v = floor((world_pos.y * px_per_metre + t * fall_texels * (1.0 + lane * lane_pace)) / run);
		float h = terrain_hash(vec2(u, v));
		color = h < sheet_glint ? glint_color : (h < sheet_shallow ? shallow_color : mid_color);
		bright = h < sheet_glint;
		alpha = sheet_alpha;
		if (bank - height < lip_metres) { color = glint_color; alpha = foam_alpha; bright = true; }
		if (height < foot_metres && bayer4(vec2(u, floor(world_pos.y * px_per_metre))) > height / foot_metres) { color = foam_color; alpha = foam_alpha; bright = true; }
		if (frozen > 0.5) { color = terrain_hash(vec2(u, floor(world_pos.y * px_per_metre / 4.0))) < 0.3 ? snow_color : pale_color; alpha = ice_alpha; }
	} else {
		vec2 px = texel;
		vec2 at = (px + 0.5) / px_per_metre;
		bool rim = bank < rim_depth;
		if (frozen > 0.5) {
			// Ice: a snow-dusted rim, pale edges, clear blue ice further out
			// with fixed frost streaks along the flow.
			color = rim ? snow_color : (bank < pale_metres ? pale_color : ice_color);
			alpha = rim ? snow_alpha : ice_alpha;
			float streak = floor(dot(px, dir) / 6.0);
			if (!rim && terrain_hash(vec2(streak, floor(dot(px, vec2(-dir.y, dir.x))))) < 0.05) color = snow_color;
		} else {
			float depth = water_depth(texture(depth_texture, SCREEN_UV).r, SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, world_pos.y);
			float speed;
			float bin;
			vec2 drawn = water_current(dir * mix(slow_share, 1.0, smoothstep(0.0, fast_metres, bank)), px, speed, bin);
			color = water_surface(px, at, water_carried(drawn, speed, t), depth, t, alpha, bright);
			water_streaks(at, drawn, speed, bin, t, color, alpha);
			water_waterline(at, drawn * speed, color, alpha, bright);
			water_shore(bank, false, color, alpha, bright);
			// Fallen water foams on, thinning out downstream.
			if (foam < 1.0 && bayer4(px) > foam) { color = foam_color; alpha = foam_alpha; bright = true; }
			if (water_contact(at, depth, SCREEN_UV, 1.0 / VIEWPORT_SIZE, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, color, alpha, bright)) discard;
		}
	}
	ALBEDO = color;
	ALPHA = alpha;
	if (bright && frozen < 0.5) EMISSION = color * shimmer * night_factor;
	// Seen water keeps the floor's cold memory grey (A4.8 cave waters).
	EMISSION += cave_memory_emission(ALBEDO, world_pos.xz, FRAGCOORD.xy);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
