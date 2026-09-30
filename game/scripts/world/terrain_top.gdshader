shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
// Terrace tops with blended biomes (v2, 2026-09-23). Every biome has a
// seamless 256 px pixel-art base tile (8 m) plus a motif overlay that each
// 8 m block shows rotated, mirrored or not at all, and large stepped
// light/shade patches in world space. All lookups snap to the 32 px/m texel
// grid, so every change happens on whole pixels.
//
// Biome borders no longer follow the 2 m cell staircase: each biome in the
// 3x3 neighbourhood (same terrace level only) scores the sum of a soft kernel
// of its cells' signed distances. Summing rounds convex corners (the
// neighbours outvote a lone corner) and fills concave ones; a value-noise
// jitter plus an ordered dither turns the tie zone into an organic, dithered
// crossfade instead of a hard square edge.

// All biome tiles side by side (slot i at x = i*256 px): base and overlay.
// Two atlases instead of 14 samplers: the Compatibility renderer only has
// 16 texture units per shader and the engine needs some for shadows/lights.
uniform sampler2D base_atlas : source_color, filter_nearest, repeat_disable;
uniform sampler2D over_atlas : source_color, filter_nearest, repeat_disable;
uniform float atlas_slots = 7.0;
// This chunk's cells plus the border ring (10x10): R = biome index / 255,
// G = terrace level (0.25 m steps) + 64 (/ 255); TerrainPresenter.LEVEL_BIAS.
uniform sampler2D biome_map : filter_nearest, repeat_disable;
uniform vec2 chunk_origin = vec2(0.0);
uniform float cell_metres = 2.0;
// Per biome index: texture set (0..6) and tint (TerrainPresenter.BIOME_SLOTS).
uniform int set_of[16];
uniform vec3 tint_of[16];
uniform float tile_metres = 8.0;
uniform float overlay_chance = 0.7;
// Kernel reach beyond a cell edge (m) and the jitter that roughens it.
uniform float blend_metres = 0.9;
uniform float jitter = 0.32;
// Edge readability (2026-09-24): a dark outline where the terrace drops
// away, a light lip just inside it, and a stepped contact shade at the foot
// of the next wall up. Distances come from the contour mesher (metres).
uniform float outline_metres = 0.07;
uniform float lip_metres = 0.14;
uniform float outline_dark = 0.5;
uniform float lip_light = 1.16;
uniform float foot_metres = 0.5;
uniform float foot_shade = 0.3;

varying vec3 world_pos;
// Terrace level of this surface + 1 (from the contour mesher). Contoured
// edges do not follow cells, so a pixel's own cell may lie on another level;
// blending uses the surface's own level, never the cell's.
varying float surface_level;
// BIOME_INDEX of the lake bed ("water") in TerrainPresenter.
uniform int bed_biome = 9;
// Ash fields (fragment mobs, user 2026-09-29, mockup A): BIOME_INDEX of "ash".
// The stone set's moss is greyed to ash, and fine glowing cracks lie scattered
// over the ground: the edges of a cellular pattern (cells of crack_cell_metres),
// shown only inside noise patches and broken into segments; each patch pulses
// slowly in steps. They emit, so they read stronger at night.
uniform int ash_biome = 11;
uniform float crack_cell_metres = 1.7;
uniform float crack_width_metres = 0.032;
// The cell edges are warped by value noise (strength m, scale 1/m) so the
// cracks run jagged instead of straight.
uniform float crack_warp_metres = 0.28;
uniform float crack_warp_scale = 1.4;
uniform float crack_core_share = 0.35;
// More, evenly spread cracks (user 2026-09-29): small patches, low thresholds.
uniform float crack_patch_metres = 3.2;
uniform float crack_patch_threshold = 0.44;
uniform float crack_break_scale = 2.3;
uniform float crack_break_threshold = 0.34;
uniform vec3 crack_color : source_color = vec3(1.0, 0.42, 0.12);
uniform vec3 crack_core_color : source_color = vec3(1.0, 0.72, 0.32);
uniform vec3 crack_ember_color : source_color = vec3(0.35, 0.09, 0.04);
uniform float crack_glow = 1.3;
uniform float crack_pulse_speed = 0.6;
uniform float crack_pulse_steps = 3.0;
// Distance to this terrace's own drop edge, and to the next wall's foot.
varying float edge_metres;
varying float foot_metres_left;

float bayer4(vec2 px) {
	int index = int(mod(px.x, 4.0)) + int(mod(px.y, 4.0)) * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[index]) + 0.5) / 16.0;
}

// Edge distance (m) that never draws a crack.
const float NO_CRACK = 1.0e6;

// Distance (m) to the nearest edge of the ash crack cells at ground point p.
float ash_crack_edge(vec2 p) {
	vec2 warp = vec2(terrain_value_noise(p * crack_warp_scale), terrain_value_noise(p * crack_warp_scale + vec2(31.0, 17.0))) - 0.5;
	vec2 q = (p + warp * crack_warp_metres * 2.0) / crack_cell_metres;
	vec2 base = floor(q);
	float f1 = 9.0;
	float f2 = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = base + vec2(float(x), float(y));
			vec2 point = c + vec2(terrain_hash(c + vec2(41.0, 7.0)), terrain_hash(c + vec2(13.0, 57.0)));
			float d = length(q - point);
			if (d < f1) { f2 = f1; f1 = d; }
			else if (d < f2) { f2 = d; }
		}
	}
	return (f2 - f1) * 0.5 * crack_cell_metres;
}

vec3 base_color(int set, vec2 uv) {
	return texture(base_atlas, terrain_atlas_uv(set, uv, atlas_slots)).rgb;
}

vec4 overlay_color(int set, vec2 uv) {
	return texture(over_atlas, terrain_atlas_uv(set, uv, atlas_slots));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	surface_level = UV2.x;
	edge_metres = UV2.y;
	foot_metres_left = COLOR.a;
}

void fragment() {
	if (cutaway_discards(world_pos, FRAGCOORD.xy)) discard;
	// Screen-aligned texel grid (terrain_texel.gdshaderinc); drawn motifs
	// (grass blades) stand upright on screen.
	vec2 sp;
	vec2 p;
	vec2 px = terrain_texel(world_pos.xz, sp, p);
	vec2 cell = floor(p / cell_metres);
	vec2 local_cell = cell - floor(chunk_origin / cell_metres) + 1.0;
	vec4 own = texelFetch(biome_map, ivec2(clamp(local_cell, vec2(0.0), vec2(9.0))), 0);
	int own_biome = int(round(own.r * 255.0));
	// Negative UV2.x: flooded ground (player edits) draws the lake bed.
	bool bed = surface_level < -0.5;
	float surface = abs(surface_level);
	// UV2.x = level + 64 + 1 (TerrainPresenter.LEVEL_BIAS), map G = level + 64.
	float own_level = surface > 0.5 ? (surface - 1.0) / 255.0 : own.g;
	// Score each biome of the same-level 3x3 neighbourhood.
	int ids[9];
	float scores[9];
	int count = 0;
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -1; dx <= 1; dx++) {
			vec2 at = local_cell + vec2(float(dx), float(dy));
			if (at.x < 0.0 || at.y < 0.0 || at.x > 9.0 || at.y > 9.0) continue;
			vec4 texel = texelFetch(biome_map, ivec2(at), 0);
			if (abs(texel.g - own_level) > 0.001) continue;
			int biome = int(round(texel.r * 255.0));
			vec2 centre = (cell + vec2(float(dx), float(dy)) + 0.5) * cell_metres;
			vec2 q = abs(p - centre) - 0.5 * cell_metres;
			float signed_distance = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
			float weight = clamp(0.5 - signed_distance / (2.0 * blend_metres), 0.0, 1.0);
			if (weight <= 0.0) continue;
			int slot = -1;
			for (int k = 0; k < 9; k++) {
				if (k < count && ids[k] == biome) slot = k;
			}
			if (slot < 0) { slot = count; ids[slot] = biome; scores[slot] = 0.0; count++; }
			scores[slot] += weight;
		}
	}
	// Winner with organic jitter and an ordered dither in the tie zone.
	int biome = own_biome;
	float best = -1.0;
	float dither = bayer4(px) - 0.5;
	for (int k = 0; k < 9; k++) {
		if (k >= count) break;
		float organic = terrain_value_noise(p * 1.1 + vec2(float(ids[k]) * 7.31, float(ids[k]) * 3.17)) - 0.5;
		float score = scores[k] + organic * jitter + dither * 0.12;
		if (score > best) { best = score; biome = ids[k]; }
	}
	if (bed) biome = bed_biome;
	int set = set_of[biome];
	vec3 color = base_color(set, sp / tile_metres);
	// Overlay: per-block mirror or hidden (motifs are drawn upright on
	// screen, so they are never turned).
	vec2 block = floor(sp / tile_metres);
	vec2 local = fract(sp / tile_metres);
	float pick = terrain_hash(block + vec2(17.0, 3.0));
	if (pick < overlay_chance) {
		if (terrain_hash(block + vec2(9.0, 29.0)) < 0.5) local.x = 1.0 - local.x;
		vec4 over = overlay_color(set, local);
		if (over.a > 0.5) color = over.rgb;
	}
	float macro = terrain_macro(p);
	// Edges on whole texels: the outline and lip read as pixel lines.
	float edge = floor(edge_metres * TERRAIN_TEXELS + 0.5) / TERRAIN_TEXELS;
	float shade = 1.0;
	// Flooded ground keeps no outline/lip: it would shine through the water.
	if (bed) shade = 1.0;
	else if (edge < outline_metres) shade = outline_dark;
	else if (edge < lip_metres) shade = lip_light;
	// Two-step contact shade toward the foot of a higher wall.
	float foot = foot_metres_left;
	if (foot < foot_metres * 0.45) shade *= 1.0 - foot_shade;
	else if (foot < foot_metres) shade *= 1.0 - foot_shade * 0.5;
	vec3 albedo = color * tint_of[biome] * COLOR.rgb * macro * shade;
	if (biome == ash_biome && !bed) {
		float grey = dot(color, vec3(0.299, 0.587, 0.114));
		albedo = vec3(grey) * tint_of[biome] * COLOR.rgb * macro * shade;
		// The cheap patch tests first, the cellular edge only where they pass.
		float edge_m = NO_CRACK;
		if (terrain_value_noise(p / crack_patch_metres) > crack_patch_threshold
				&& terrain_value_noise(p * crack_break_scale) > crack_break_threshold) edge_m = ash_crack_edge(p);
		if (edge_m < crack_width_metres) {
			float phase = terrain_hash(floor(p / crack_patch_metres) + vec2(5.0, 23.0));
			float pulse = floor((0.5 + 0.5 * sin(TIME * crack_pulse_speed + phase * 6.2831853)) * crack_pulse_steps) / crack_pulse_steps;
			vec3 glow_color = edge_m < crack_width_metres * crack_core_share ? crack_core_color : crack_color;
			albedo = crack_ember_color;
			EMISSION = glow_color * crack_glow * mix(0.45, 1.0, pulse);
		}
	}
	ALBEDO = albedo;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
