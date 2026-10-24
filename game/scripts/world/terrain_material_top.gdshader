shader_type spatial;
render_mode cull_disabled;
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"
#include "res://scripts/world/terrain_edge_cues.gdshaderinc"
// Built terrain tops per material (A3, look variant C, user decision
// 2026-09-26): one pixel-art tile (a pack texture, optionally recoloured,
// or a 16 px material pattern) snapped to the 32 px/m texel grid, with the
// same edge readability as the biome tops (outline, lip, foot shade).
uniform sampler2D tile : source_color, filter_nearest, repeat_enable;
uniform float tile_metres = 8.0;
uniform float px_per_metre = 32.0;
// rgb: recolour target, a: strength (0 keeps the texture as it is).
uniform vec4 recolour = vec4(0.0);
uniform float outline_metres = 0.07;
uniform float lip_metres = 0.14;
uniform float outline_dark = 0.5;
uniform float lip_light = 1.16;
uniform float foot_metres = 0.5;
uniform float foot_shade = 0.3;

varying vec3 world_pos;
varying float edge_metres;
varying float foot_metres_left;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	edge_metres = UV2.y;
	foot_metres_left = COLOR.a;
}

void fragment() {
	// Before the discard: the rim's facing comes from screen derivatives.
	float rim_far = edge_cue_far_share(edge_metres, world_pos.xz);
	if (CUTAWAY_APPLIES && cutaway_discards(world_pos, FRAGCOORD.xy)) discard;
	vec2 px = floor(world_pos.xz * px_per_metre);
	vec2 p = (px + 0.5) / px_per_metre;
	vec3 color = texture(tile, fract(p / tile_metres)).rgb;
	float grey = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(color, recolour.rgb * (0.45 + 0.9 * grey), recolour.a);
	// Built tops draw every step's rim (UV2.y) as a real edge's, stronger
	// where the drop faces away (terrain_edge_cues.gdshaderinc).
	float shade = edge_cue_rim(edge_metres, edge_metres, rim_far, px_per_metre, outline_metres, lip_metres, outline_dark, lip_light);
	float foot = foot_metres_left;
	if (foot < foot_metres * 0.45) shade *= 1.0 - foot_shade;
	else if (foot < foot_metres) shade *= 1.0 - foot_shade * 0.5;
	shade *= edge_cue_foot_shadow(p, world_pos.y, FRAGCOORD.xy) * edge_cue_tint(world_pos.y, CAMERA_POSITION_WORLD.y);
	ALBEDO = color * COLOR.rgb * shade;
	EMISSION = cave_memory_emission(ALBEDO, world_pos.xz, FRAGCOORD.xy);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
