shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://scripts/world/terrain_moss.gdshaderinc"
#include "res://scripts/world/terrain_stone_moss.gdshaderinc"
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

// All biome tiles side by side (slot i at x = i*256 px): base, overlay and
// bare ground. Atlases instead of one sampler per tile: the Compatibility renderer only has
// 16 texture units per shader and the engine needs some for shadows/lights.
uniform sampler2D base_atlas : source_color, filter_nearest, repeat_disable;
uniform sampler2D over_atlas : source_color, filter_nearest, repeat_disable;
uniform float atlas_slots = 7.0;
// Bare ground (A4.7, TerrainBare, which sets all of these): what lies under
// the cover; per biome its bare slot (-1: none) and the share of open ground
// left bare in noise patches, plus an eroded band along real edges (drops of
// 0.5 m and more; UV.x: distance to one, from the mesher) that noise widens,
// narrows and breaks into gaps. A dither roughens the borders on whole texels.
uniform sampler2D bare_atlas : source_color, filter_nearest, repeat_disable;
uniform float bare_slots = 6.0;
uniform int bare_of[12];
uniform float bare_share[12];
uniform float bare_patch_metres = 6.0;
uniform float bare_detail_metres = 1.3;
uniform float bare_detail = 0.22;
uniform vec2 bare_patch_shift = vec2(0.0);
uniform vec2 bare_detail_shift = vec2(0.0);
uniform float bare_edge_metres = 0.55;
uniform float bare_edge_limit = 0.76;
uniform float bare_edge_gaps = 0.5;
uniform float bare_edge_gap_metres = 3.0;
uniform vec2 bare_gap_shift = vec2(0.0);
uniform float bare_dither = 0.05;
// Beds under water (TerrainBare.stream_bed / lake_bed; user 2026-09-30: no
// gravel in sand, no sand in the stone biome): bare slots per biome under
// stream water and per climate under lake water; -1 the lakes' sand.
uniform int stream_bed_of[12];
uniform int lake_bed_of[12];
// Under a lake the bed's climate is read bed_wobble cells off, bent by
// value noise over bed_wobble_metres, so beds of two climates meet along an
// organic line, not a cell edge.
uniform float bed_wobble = 0.6;
uniform float bed_wobble_metres = 1.3;
// This chunk's cells plus the border ring (10x10): R = biome index / 255,
// G = terrace level (0.25 m steps) + 64 (/ 255, a float map); TerrainPresenter.LEVEL_BIAS;
// B = 0.5 on stream cells with their own water, 0.625 on lava cells, 1 on
// stream cells whose water is the lake's (TerrainPresenter.STREAM_OWN /
// STREAM_LAVA / STREAM_LAKE; read against STREAM_FLAG / LAKE_FLAG and
// LAVA_MARK within LAVA_SPAN), A = the cell's climate index (it picks
// the bed under lake water).
uniform sampler2D biome_map : filter_nearest, repeat_disable;
const float STREAM_FLAG = 0.25;
const float LAKE_FLAG = 0.75;
const float LAVA_MARK = 0.625;
const float LAVA_SPAN = 0.06;
// A bed slot meaning: no bed under water here (the ground as drawn).
const int NO_BED = -2;
uniform vec2 chunk_origin = vec2(0.0);
uniform float cell_metres = 2.0;
// Per biome index: texture set (0..6) and tint (TerrainPresenter.BIOME_SLOTS).
uniform int set_of[12];
uniform vec3 tint_of[12];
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
// slowly in steps. They emit, so they read stronger at night. Next to lava
// (user 2026-09-30: "dense at the lava's rim, loose elsewhere") they close up
// into a dense, brighter net: the heat falls off over lava_heat_metres from
// the lava cells (at most a cell: the 3x3 neighbourhood is scanned) and
// lowers the patch thresholds by heat_threshold_drop.
uniform int ash_biome = 11;
uniform float lava_heat_metres = 1.0;
uniform float heat_threshold_drop = 0.45;
uniform float heat_glow = 0.5;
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
// Distance to the nearest real edge (a drop of 0.5 m or more).
varying float real_edge_metres;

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
	real_edge_metres = UV.x;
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
	// Score each biome of the same-level 3x3 neighbourhood; on the way, the
	// lava heat of the ash cracks: 1 on lava cells (any level), falling off
	// over lava_heat_metres around them.
	int ids[9];
	float scores[9];
	int count = 0;
	float heat = 0.0;
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -1; dx <= 1; dx++) {
			vec2 at = local_cell + vec2(float(dx), float(dy));
			if (at.x < 0.0 || at.y < 0.0 || at.x > 9.0 || at.y > 9.0) continue;
			vec4 texel = texelFetch(biome_map, ivec2(at), 0);
			vec2 centre = (cell + vec2(float(dx), float(dy)) + 0.5) * cell_metres;
			vec2 q = abs(p - centre) - 0.5 * cell_metres;
			if (abs(texel.b - LAVA_MARK) <= LAVA_SPAN) heat = max(heat, 1.0 - clamp(length(max(q, vec2(0.0))) / lava_heat_metres, 0.0, 1.0));
			if (abs(texel.g - own_level) > 0.001) continue;
			int biome = int(round(texel.r * 255.0));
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
	int bare_slot = bed ? -1 : bare_of[biome];
	bool bare = false;
	// A stream's cut bed: a stream cell's own, lowered level, also where it
	// reaches over into a higher neighbour or a stream cell of another level
	// (the rule of TerrainContourStream.bed_at). Its water may be the lake's.
	bool on_bed = own.b > STREAM_FLAG && abs(own.g - own_level) < 0.001;
	bool lake_water = own.b > LAKE_FLAG;
	if (!on_bed && (own.b > STREAM_FLAG || own.g > own_level + 0.001)) {
		for (int k = 0; k < 4; k++) {
			vec2 at = local_cell + vec2(k == 1 ? 1.0 : (k == 3 ? -1.0 : 0.0), k == 0 ? -1.0 : (k == 2 ? 1.0 : 0.0));
			vec4 side = texelFetch(biome_map, ivec2(clamp(at, vec2(0.0), vec2(9.0))), 0);
			if (side.b > STREAM_FLAG && abs(side.g - own_level) < 0.001) { on_bed = true; lake_water = side.b > LAKE_FLAG; }
		}
	}
	// The bed under water: under the lake's (lake cells, streams at lake
	// level) its climate's, under a stream's its biome's; -1 the lakes' sand
	// with their motifs, NO_BED the ground as drawn.
	int bed_slot = NO_BED;
	int climate = 0;
	if (!bed && (on_bed || biome == bed_biome)) {
		vec2 bent = vec2(terrain_value_noise(p / bed_wobble_metres + vec2(3.1, 7.7)), terrain_value_noise(p / bed_wobble_metres + vec2(11.3, 1.9))) - 0.5;
		vec2 there = floor(p / cell_metres + bent * bed_wobble) - floor(chunk_origin / cell_metres) + 1.0;
		climate = int(round(texelFetch(biome_map, ivec2(clamp(there, vec2(0.0), vec2(9.0))), 0).a * 255.0));
		if (on_bed) bed_slot = lake_water || own_biome == bed_biome ? lake_bed_of[climate] : stream_bed_of[biome];
		else if (lake_bed_of[climate] >= 0) bed_slot = lake_bed_of[climate];
	}
	if (bed_slot >= 0) {
		bare = true;
		color = texture(bare_atlas, terrain_atlas_uv(bed_slot, sp / tile_metres, bare_slots)).rgb;
		// A lake's rock or mud bed takes its climate's tint, not the sand's.
		if (biome == bed_biome) biome = climate;
	} else if (bed_slot != NO_BED) {
		biome = bed_biome;
		set = set_of[bed_biome];
		color = base_color(set, sp / tile_metres);
	} else if (bare_slot >= 0) {
		// TerrainBare.bare_at without the dither.
		float wobble = terrain_value_noise(p / bare_detail_metres + bare_detail_shift) - 0.5;
		float bare_field = terrain_value_noise(p / bare_patch_metres + bare_patch_shift) + wobble * bare_detail;
		float bare_jitter = dither * bare_dither;
		float edge_band = min(bare_edge_metres * (1.0 + wobble), bare_edge_limit);
		bare = bare_field + bare_jitter > 1.0 - bare_share[biome];
		if (!bare && real_edge_metres + bare_jitter < edge_band)
			bare = terrain_value_noise(p / bare_edge_gap_metres + bare_gap_shift) > bare_edge_gaps;
		if (bare) color = texture(bare_atlas, terrain_atlas_uv(bare_slot, sp / tile_metres, bare_slots)).rgb;
	}
	if (!bare && set == moss_slot && biome != ash_biome) color = terrain_stone_moss(color, px, p);
	// Overlay: per-block mirror or hidden (motifs are drawn upright on
	// screen, so they are never turned).
	vec2 block = floor(sp / tile_metres);
	vec2 local = fract(sp / tile_metres);
	float pick = terrain_hash(block + vec2(17.0, 3.0));
	if (pick < overlay_chance && !bare) {
		if (terrain_hash(block + vec2(9.0, 29.0)) < 0.5) local.x = 1.0 - local.x;
		vec4 over = overlay_color(set, local);
		if (over.a > 0.5) color = over.rgb;
	}
	float macro = terrain_macro(p);
	// Edges on whole texels: the outline and lip read as pixel lines.
	float edge = floor(edge_metres * TERRAIN_TEXELS + 0.5) / TERRAIN_TEXELS;
	float shade = 1.0;
	// Flooded ground keeps no outline/lip: it would shine through the water.
	// Neither does the lake's own bed, nor a stream's where the lake holds
	// its water.
	if (bed || (own_biome == bed_biome && abs(own.g - own_level) < 0.001) || (on_bed && lake_water)) shade = 1.0;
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
		float drop = heat * heat_threshold_drop;
		float width = crack_width_metres * (1.0 + heat);
		// The cheap patch tests first, the cellular edge only where they pass.
		float edge_m = NO_CRACK;
		if (terrain_value_noise(p / crack_patch_metres) > crack_patch_threshold - drop
				&& terrain_value_noise(p * crack_break_scale) > crack_break_threshold - drop) edge_m = ash_crack_edge(p);
		if (edge_m < width) {
			float phase = terrain_hash(floor(p / crack_patch_metres) + vec2(5.0, 23.0));
			float pulse = floor((0.5 + 0.5 * sin(TIME * crack_pulse_speed + phase * 6.2831853)) * crack_pulse_steps) / crack_pulse_steps;
			vec3 glow_color = edge_m < width * crack_core_share ? crack_core_color : crack_color;
			albedo = crack_ember_color;
			EMISSION = glow_color * crack_glow * mix(0.45, 1.0, pulse) * (1.0 + heat * heat_glow);
		}
	}
	ALBEDO = albedo;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
