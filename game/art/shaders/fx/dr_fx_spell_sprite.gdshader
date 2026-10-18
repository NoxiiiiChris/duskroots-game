// Duskroot spell effect sprite (spells v1, package 3 clips: a bolt's launch and trail puffs, the
// impacts, their ground marks, Erdstoss's spikes; Documentation/plan/spells.md §5). The frames carry
// their own light and tones (the approved icon ramps), so they are drawn unshaded like the bolt's
// core. What differs is the depth (the sprite depth rule, dr_sprite_depth):
//   UPRIGHT  a puff or a burst in the air: the upright plane through its anchor;
//   GROUNDED an eruption or a spike rising from the ground: each pixel at the foot of its own
//            opaque column (an Ancient's ground effects), so it sorts at its base;
//   FLAT     a mark lying on the ground: each pixel where its view ray meets the ground plane
//            through the anchor, so whatever stands on the mark, in front or behind its middle,
//            is drawn over it; pulled `depth_bias` toward the camera against the terrain.
shader_type spatial;
render_mode unshaded, cull_disabled, specular_disabled;

#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"

const int UPRIGHT = 0;
const int GROUNDED = 1;
const int FLAT = 2;

uniform sampler2D frame_texture : source_color, filter_nearest, hint_default_transparent;
uniform vec2 texel_size = vec2(0.01);   // 1 / the frame's texture size, set per frame
uniform float texel_world = 0.0;   // world metres of a texel upright (the column scan's step)
uniform int depth_mode = 0;
uniform int column_scan = 0;
uniform float depth_bias = 0.0;
// The ground it goes with in the views (SpellSprites._stand; user 2026-10-16: everything drawn in
// the world goes with the cave and home cuts, the depth views and the Riss-Sog): thinned on their
// rasters as one piece by that ground.
uniform vec3 piece_foot = vec3(0.0);

void vertex() {
	DR_SPRITE_WORLD_VERTEX
}

void fragment() {
	if (piece_discards(piece_foot, FRAGCOORD.xy, false)) discard;
	vec4 c = texture(frame_texture, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	if (depth_mode == FLAT) {
		DEPTH = dr_sprite_depth_flat(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, PROJECTION_MATRIX, depth_bias);
	} else if (depth_mode == GROUNDED) {
		DEPTH = dr_sprite_depth_grounded(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius,
			depth_bias, dr_column_rows(frame_texture, UV, texel_size, column_scan) * texel_world);
	} else {
		DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
	}
}
