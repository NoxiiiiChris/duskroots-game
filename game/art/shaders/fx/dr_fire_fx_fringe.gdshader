// Duskroot shader-drawn fire effects, blended pass (next_pass of dr_fire_fx): the see-through
// heats of the flames and the trail's scorch. They test the sprite depth and write none, so what
// the opaque pass drew and the player's silhouette stay as they are.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, specular_disabled, blend_mix, depth_draw_never;

#include "res://art/shaders/fx/dr_fire_fx.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"

void fragment() {
	// It goes with the Riss-Sog's raster at its place (an elemental's fire;
	// the cave's cut of its effects comes with the elementals in caves).
	if (!IN_SHADOW_PASS && sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	DrFire fire = dr_fire(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, TIME);
	if (fire.alpha <= 0.0 || fire.alpha >= 1.0) discard;
	DR_FIRE_SHADE(fire)
	ALPHA = fire.alpha;
	DR_FIRE_DEPTH(fire)
}
