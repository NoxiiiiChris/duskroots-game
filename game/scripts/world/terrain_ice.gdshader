shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://scripts/world/terrain_shore.gdshaderinc"
#include "res://scripts/world/terrain_pool_outline.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_glint.gdshaderinc"
// Pixel-art ice for frozen lakes (snow biome), on the lake water's rounded
// shoreline: a snow-dusted rim and pale ice along the bank (the mesh's
// shore distance, exact near the shore), blue ice further out and clear
// deep-blue ice far from land (the chunk's shore field on the 2 m corner
// grid: its border is dithered wide, so it draws no cell-shaped patches;
// A4.8 2026-10-03). Hairline cracks and frost streaks are fixed per world
// pixel (no animation beyond a slow, stepped sheen). A frozen pond is the
// same ice on a flat decal (terrain_pool_outline.gdshaderinc).

uniform sampler2D shore_field : filter_linear, repeat_disable;
uniform vec2 chunk_origin = vec2(0.0);
uniform float cell_metres = 2.0;
uniform float px_per_metre = 24.0;
uniform vec3 snow_color : source_color = vec3(0.941, 0.965, 0.992);
uniform vec3 pale_color : source_color = vec3(0.780, 0.894, 0.953);
uniform vec3 ice_color : source_color = vec3(0.620, 0.800, 0.910);
uniform vec3 deep_color : source_color = vec3(0.435, 0.659, 0.839);
uniform vec3 crack_color : source_color = vec3(0.925, 0.973, 1.0);
uniform vec3 sheen_color : source_color = vec3(0.976, 0.992, 1.0);
// Distances (m) from the bank: the snow rim, then pale ice (dithered into
// the blue ice over pale_blend); deep-blue ice from deep_metres on, dithered
// over deep_blend.
uniform float snow_metres = 0.25;
uniform float pale_metres = 0.6;
uniform float pale_blend = 0.3;
uniform float deep_metres = 3.6;
uniform float deep_blend = 2.4;

// The ice's gloss (the light() body passes its SPECULAR on).
const float ICE_ROUGHNESS = 0.35;
const float ICE_SPECULAR = 0.45;

varying vec3 world_pos;
// Distance to the contoured shoreline (metres, from the mesh; 2 = open ice).
varying float shore_distance;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore_distance = UV2.y;
}

void fragment() {
	if (CUTAWAY_APPLIES && cutaway_discards(world_pos, FRAGCOORD.xy)) discard;
	vec2 px = floor(world_pos.xz * px_per_metre);
	vec2 snapped = (px + 0.5) / px_per_metre;
	vec2 corner = (snapped - chunk_origin) / cell_metres;
	float d = shore_distance;
	bool pool = pool_radius > 0.0;
	if (pool) {
		d = pool_inside(snapped);
		if (d < 0.0) discard;
	}
	float threshold = bayer4(px);
	vec3 color = ice_color;
	if (d < snow_metres) color = snow_color;
	else if ((d - pale_metres) / pale_blend + 0.5 < threshold) color = pale_color;
	else if (!pool && d >= cell_metres && (terrain_shore_field(shore_field, corner) - deep_metres) / deep_blend + 0.5 > threshold) color = deep_color;
	// Cracks: straight pixel lines along one of two diagonals inside 12 px
	// cells, only in some cells, so they read as sparse hairline fractures.
	vec2 cell = floor(px / 12.0);
	vec2 local = px - cell * 12.0;
	float h = terrain_hash(cell);
	if (d >= snow_metres && h < 0.22) {
		bool on_line = h < 0.11 ? local.x == local.y : local.x + local.y == 11.0;
		if (on_line && local.x > 1.0 && local.x < 10.0) color = crack_color;
	}
	// Stepped sheen: a screen-horizontal streak band that slides slowly.
	float row = px.x + px.y;
	float sweep = mod(floor(TIME * 2.0) * 2.0, 160.0);
	if (d >= snow_metres && abs(mod(row, 160.0) - sweep) < 1.0 && terrain_hash(vec2(floor((px.x - px.y) / 10.0), 7.0)) < 0.5) color = sheen_color;
	ALBEDO = color;
	// Seen ice keeps the floor's cold memory grey (A4.8 cave waters).
	EMISSION = cave_memory_emission(ALBEDO, world_pos.xz, FRAGCOORD.xy);
	ROUGHNESS = ICE_ROUGHNESS;
	SPECULAR = ICE_SPECULAR;
}

void light() {
	// Look probe (visual-finish.md §16.11): the engine's own light while the
	// probe is off; its soft islands, clouds and caustics, and the ice's
	// stepped glints (R5) while it is on.
	DR_PROBE_LIGHT(world_pos.xz, ICE_SPECULAR, false)
	if (probe_glint.z > 0.0) SPECULAR_LIGHT += LIGHT_COLOR * dr_att * probe_glint.z * dr_probe_glint(floor(world_pos.xz * px_per_metre), NORMAL, LIGHT, VIEW, TIME, 1.0);
}
