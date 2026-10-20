// FROZEN for the window A/B of creature package 6 (tests/capture_elemental_look.gd): the shader as it was
// at 2c1984a8b, before the fire passes read through dr_frame_texel. Never used by the game.
// Duskroot creature fire, see-through pass (flame elemental, user 2026-10-15: real flames are
// partly transparent). The last pass of a figure of fire with `fire_fringe` (AncientLook): its rim
// heats, blended at their share (dr_fire_heat), unlit and emitting like the lit pass's fire. It
// tests the sprite depth and writes none, so the opaque heart keeps the depth rule and the
// player's silhouette.
shader_type spatial;
render_mode cull_disabled, specular_disabled, blend_mix, depth_draw_never;

#include "res://tests/look_ab/elemental_old/dr_creature_fire.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"

void vertex() {
	DR_SPRITE_WORLD_VERTEX
}

void fragment() {
	// It goes with the Riss-Sog's raster at its place; its cut is its root's
	// (CutawayPieces: the sprite stands lifted off the ground).
	if (!IN_SHADOW_PASS && sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	vec4 c = texture(frame_texture, UV);
	int heat = dr_creature_heat(c, UV, TIME);
	if (!fire_fringe || !dr_fire_fringe(heat)) discard;
	vec3 burning = srgb_to_linear(fire_heats[heat] / 255.0);
	ALBEDO = burning * 0.25;
	EMISSION = burning * fire_glow;
	DR_SPRITE_WORLD_NORMAL
	ALPHA = dr_fire_alpha(heat);
	DEPTH = dr_creature_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, UV);
}
