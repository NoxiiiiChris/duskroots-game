// Duskroot creature fire, lit pass (flame elemental, user 2026-10-10: its body is real fire and
// must feel like it). dr_creature_crack_glow.gdshader with fire added: the frames carry every
// flame in a few exact heat colours, from its rim inward (character.json cplus "fire", library
// runtime "fire_heats"). Those pixels are unlit and emit their own colour, so fire never goes dark
// at night or in a cave, and while `fire_alive` a stepped noise rises through them at the world's
// 100 ms beat and moves a pixel one heat up or down: the flames lick upward even while a pose
// holds. The hottest heat is the crack colour (the glowing heart, with the halo pass). Everything
// else is lit like the ground, as in the crack shader. With `fire_fringe` its see-through rim
// heats are left to the fringe pass (dr_creature_fire_fringe, user 2026-10-15).
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

#include "res://art/shaders/character/dr_creature_fire.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/character/dr_creature_water.gdshaderinc"

void vertex() {
	DR_SPRITE_WORLD_VERTEX
	DR_CREATURE_WATER_VERTEX
}

void fragment() {
	// It goes with the Riss-Sog's raster at its place; its cut is its root's
	// (CutawayPieces: the sprite stands lifted off the ground).
	if (!IN_SHADOW_PASS && sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	vec4 c = dr_frame_read(frame_texture, UV);
	vec3 s = vec3(linear_to_srgb(c.r), linear_to_srgb(c.g), linear_to_srgb(c.b)) * 255.0;
	vec3 raw = c.rgb * 255.0;
	int heat = dr_creature_heat(c, UV, TIME);
	float fire = heat >= 0 ? 1.0 : 0.0;
	vec3 burning = heat >= 0 ? fire_heats[heat] / 255.0 : vec3(0.0);
	float crack = max(step(distance(s, crack_colour), MATCH), step(distance(raw, crack_colour), MATCH)) * step(0.5, c.a);
	crack = heat >= 0 ? step(distance(fire_heats[heat], crack_colour), MATCH) : crack;
	vec3 core = mix(element_tint.rgb, vec3(1.0), crack_white);
	vec3 lit = mix(c.rgb, srgb_to_linear(burning) * 0.25, fire);
	ALBEDO = mix(lit, srgb_to_linear(core) * 0.25, crack);
	EMISSION = mix(srgb_to_linear(burning) * fire_glow * fire, srgb_to_linear(core) * crack_glow, crack);
	// Under water it is tinted like the swimming player (dr_creature_water).
	float wet = dr_creature_under_water();
	ALBEDO = mix(ALBEDO, water_tint, wet);
	EMISSION *= 1.0 - wet;
	DR_SPRITE_WORLD_NORMAL
	// A see-through heat is the fringe pass's (dr_creature_fire_fringe).
	ALPHA = fire_fringe && dr_fire_fringe(heat) ? 0.0 : c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// Never sinks into what stands behind or beside it (dr_sprite_depth).
	DEPTH = dr_creature_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, UV);
}
