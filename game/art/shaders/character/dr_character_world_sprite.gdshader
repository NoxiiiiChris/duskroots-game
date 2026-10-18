// Duskroot generic lit world sprite: full-colour frame, lit like the terrain it
// stands on (ground normal, dr_lighting_sprite_world.gdshaderinc). The default for
// every future mob, animal or sprite prop without special colour handling; attach
// with WorldSpriteLight.attach(sprite) (scripts/presentation/world_sprite_light.gd).
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"

// The sampler colour space is renderer dependent; the frame is shown as authored.
uniform sampler2D frame_texture : source_color, filter_nearest;
uniform vec4 modulate = vec4(1.0);

void vertex() {
	DR_SPRITE_WORLD_VERTEX
}

void fragment() {
	// It goes with the Riss-Sog's raster at its place; its cut is its root's
	// (CutawayPieces: the sprite stands lifted off the ground).
	if (!IN_SHADOW_PASS && sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	vec4 c = texture(frame_texture, UV) * modulate;
	ALBEDO = c.rgb;
	DR_SPRITE_WORLD_NORMAL
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// Never sinks into what stands behind or beside it (dr_sprite_depth).
	DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}
