// The rift tool's ghosts (A4.8 part 8, build-rework.md §2.11): the block, row,
// piece and break boxes, Graben's track, the grid and the reach ring, drawn
// unshaded in their vertex colour and alpha like the StandardMaterial3D ghosts
// they replace, and cut per fragment like everything drawn in the world (the
// cave view, a home's cut, the depth and tunnel views, the Riss-Sog:
// cutaway.gdshaderinc, the structures' rule). dr_world_ghost.gdshader is
// depth-tested, dr_world_ghost_through.gdshader drawn through the ground.
#include "res://art/shaders/world/cutaway.gdshaderinc"

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (cutaway_discards(world_position, FRAGCOORD.xy)) discard;
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
