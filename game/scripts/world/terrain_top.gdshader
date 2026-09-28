shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/world/cutaway.gdshaderinc"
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
// Per biome index: texture set (0..6) and tint.
uniform int set_of[12];
uniform vec3 tint_of[12];
uniform float tile_metres = 8.0;
uniform float px_per_metre = 32.0;
// Ground depth per screen row relative to width: the iso view shows depth at
// sin(35.26 deg) and the props' vertical metres at cos(35.26 deg), so a
// ground texel is 1/0.7071 as deep as wide to match the props' pixel aspect.
uniform float screen_squash = 0.70710678;
uniform float overlay_chance = 0.7;
uniform float macro_metres = 24.0;
uniform float macro_strength = 0.07;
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
// Distance to this terrace's own drop edge, and to the next wall's foot.
varying float edge_metres;
varying float foot_metres_left;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n) * (1.0 / 4294967295.0);
}

float value_noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float bayer4(vec2 px) {
	int index = int(mod(px.x, 4.0)) + int(mod(px.y, 4.0)) * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[index]) + 0.5) / 16.0;
}

vec2 atlas_uv(int set, vec2 uv) {
	return vec2((float(set) + fract(uv.x)) / atlas_slots, fract(uv.y));
}

vec3 base_color(int set, vec2 uv) {
	return texture(base_atlas, atlas_uv(set, uv)).rgb;
}

vec4 overlay_color(int set, vec2 uv) {
	return texture(over_atlas, atlas_uv(set, uv));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	surface_level = UV2.x;
	edge_metres = UV2.y;
	foot_metres_left = COLOR.a;
}

void fragment() {
	if (cutaway_discards(world_pos, FRAGCOORD.xy)) discard;
	// Screen-aligned texel grid (user 2026-09-28): u runs along the screen's
	// x axis, v down the screen, squashed so a texel shows with the props'
	// pixel aspect; drawn motifs (grass blades) stand upright on screen.
	vec2 screen = vec2(world_pos.x - world_pos.z, (world_pos.x + world_pos.z) * screen_squash) * 0.70710678;
	vec2 px = floor(screen * px_per_metre);
	vec2 sp = (px + 0.5) / px_per_metre;
	// The texel centre back in world metres (biomes, edges, noise).
	float along = sp.x * 1.41421356;
	float toward = sp.y * 1.41421356 / screen_squash;
	vec2 p = vec2(along + toward, toward - along) * 0.5;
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
		float organic = value_noise(p * 1.1 + vec2(float(ids[k]) * 7.31, float(ids[k]) * 3.17)) - 0.5;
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
	float pick = hash(block + vec2(17.0, 3.0));
	if (pick < overlay_chance) {
		if (hash(block + vec2(9.0, 29.0)) < 0.5) local.x = 1.0 - local.x;
		vec4 over = overlay_color(set, local);
		if (over.a > 0.5) color = over.rgb;
	}
	// Macro patches: bilinear value noise over 24 m, cut into three steps.
	float n = value_noise(p / macro_metres);
	float macro = n < 0.33 ? 1.0 - macro_strength : (n > 0.67 ? 1.0 + macro_strength : 1.0);
	// Edges on whole texels: the outline and lip read as pixel lines.
	float edge = floor(edge_metres * px_per_metre + 0.5) / px_per_metre;
	float shade = 1.0;
	// Flooded ground keeps no outline/lip: it would shine through the water.
	if (bed) shade = 1.0;
	else if (edge < outline_metres) shade = outline_dark;
	else if (edge < lip_metres) shade = lip_light;
	// Two-step contact shade toward the foot of a higher wall.
	float foot = foot_metres_left;
	if (foot < foot_metres * 0.45) shade *= 1.0 - foot_shade;
	else if (foot < foot_metres) shade *= 1.0 - foot_shade * 0.5;
	ALBEDO = color * tint_of[biome] * COLOR.rgb * macro * shade;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
