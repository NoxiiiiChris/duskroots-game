// The body of dr_creature_fire_fringe.gdshader (a figure of fire's see-through pass), shared with its twin for an FX
// layer that takes no shadows (dr_creature_fire_fx_fringe.gdshader).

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
	int heat = dr_creature_heat(c, UV, TIME);
	if (!fire_fringe || !dr_fire_fringe(heat)) discard;
	vec3 burning = srgb_to_linear(fire_heats[heat] / 255.0);
	ALBEDO = burning * 0.25;
	EMISSION = burning * fire_glow * (1.0 - dr_creature_under_water());
	DR_SPRITE_WORLD_NORMAL
	ALPHA = dr_fire_alpha(heat);
	DEPTH = dr_creature_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, UV);
}
