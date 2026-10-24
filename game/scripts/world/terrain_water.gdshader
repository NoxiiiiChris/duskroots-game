shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://scripts/world/terrain_water_surface.gdshaderinc"
#include "res://scripts/world/terrain_water_fill.gdshaderinc"
#include "res://scripts/world/terrain_pool_outline.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_wet.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_water.gdshaderinc"
// Still water (A4.8; user 2026-10-01: clear, no blotches but its bed's,
// with normal and height maps; 2026-10-04: one water everywhere): lakes,
// the pools of the water model, flood water, and as flat decals the ponds
// and puddles (terrain_pool_outline.gdshaderinc), all the surface of
// terrain_water_surface.gdshaderinc. A meshed surface reads its depth from
// the scene under it and its shoreline from the mesh; a decal lies on flat
// ground, so its depth grows from its outline inward (pool_slope m per m: a
// puddle stays a film, a pond reaches the mid tone). The fresh water of an
// edit fills in (terrain_water_fill.gdshaderinc). A river's water flows
// (user 2026-10-07): its current from the mesh carries the ripples and
// draws streaks (water_current).

// A decal's depth per metre inside its outline.
instance uniform float pool_slope = 0.0;

varying vec3 world_pos;
// Distance to the contoured shoreline (metres, from the mesh; 2 = open water).
varying float shore_distance;
// A river's current (TerrainContourWater.polygon: COLOR.rg, COLOR.a 0; a
// decal's white is still water).
varying vec2 current;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sink = water_fill_sink(world_pos.xz);
	VERTEX.y -= sink;
	world_pos.y -= sink;
	shore_distance = UV2.y;
	current = (COLOR.rg * 2.0 - 1.0) * (1.0 - COLOR.a);
}

void fragment() {
	if (cutaway_discards(world_pos, FRAGCOORD.xy)) discard;
	vec2 px = floor(world_pos.xz * px_per_metre);
	vec2 at = (px + 0.5) / px_per_metre;
	if (water_fill_hidden(px, px_per_metre)) discard;
	float depth;
	float shore = shore_distance;
	if (pool_radius > 0.0) {
		shore = pool_inside(at);
		if (shore < 0.0) discard;
		depth = shore * pool_slope;
	} else {
		depth = water_depth(texture(depth_texture, SCREEN_UV).r, SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, world_pos.y);
	}
	float alpha;
	bool bright;
	float t = floor(TIME * step_fps);
	float speed;
	float bin;
	vec2 dir = water_current(current, px, speed, bin);
	vec3 color = water_surface(px, at, water_carried(dir, speed, t), depth, t, alpha, bright);
	water_streaks(at, dir, speed, bin, t, color, alpha);
	water_shore(shore, true, color, alpha, bright);
	// Look probe (visual-finish.md §16.11): rain rings, the sky mirror, the
	// gusts and the pooled lights' soft streaks on the water; nothing while
	// its switches are off.
	color = mix(color, glint_color, dr_probe_rain_rings(at, TIME) * RING_GLINT);
	vec3 probe_sky_light = dr_probe_water(color, alpha, at, t, INV_VIEW_MATRIX, TIME);
	ALBEDO = color;
	ALPHA = alpha;
	if (bright) EMISSION = color * shimmer * night_factor;
	// Seen water keeps the floor's cold memory grey (A4.8 cave waters).
	EMISSION += cave_memory_emission(ALBEDO, world_pos.xz, FRAGCOORD.xy);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	EMISSION += dr_probe_mirror_streaks(world_pos, VIEW_MATRIX) + probe_sky_light;
}

void light() {
	DR_PROBE_LIGHT(world_pos.xz, 0.2, false)
}
