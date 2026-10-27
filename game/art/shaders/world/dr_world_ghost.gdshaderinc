// The rift tool's ghosts (A4.8 part 8, build-rework.md §2.11): the block, row,
// piece and break boxes, Graben's track, the grid and the reach ring, drawn
// unshaded in their vertex colour and alpha like the StandardMaterial3D ghosts
// they replace, and cut per fragment like everything drawn in the world (the
// cave view, a home's cut, the depth and tunnel views, the Riss-Sog:
// cutaway.gdshaderinc, the structures' rule). dr_world_ghost.gdshader (GHOST_OWN_CELLS) goes
// behind what stands nearer outside the own space of the cell a fragment belongs to (each cell's
// vertices carry its column in UV and its span, m, in UV2; `own_column` a column's width,
// `own_margin` the space round it), dr_world_ghost_through is drawn through the ground.
#include "res://art/shaders/world/cutaway.gdshaderinc"

varying vec3 world_position;
#ifdef GHOST_OWN_CELLS
uniform float own_column = 0.5;
uniform vec3 own_margin = vec3(0.0);
varying vec3 own_low;
varying vec3 own_high;
// How much nearer (m, view depth) a surface must lie to count as in front of the ghost.
const float NEARER = 0.01;
#endif

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef GHOST_OWN_CELLS
	own_low = vec3(UV.x * own_column, UV2.x, UV.y * own_column) - own_margin;
	own_high = vec3((UV.x + 1.0) * own_column, UV2.y, (UV.y + 1.0) * own_column) + own_margin;
#endif
}

void fragment() {
	if (cutaway_discards(world_position, FRAGCOORD.xy)) discard;
#ifdef GHOST_OWN_CELLS
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
	vec3 scene = depth_surface_world(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	bool own = all(greaterThanEqual(scene, own_low)) && all(lessThanEqual(scene, own_high));
	if (seen.z / seen.w > VERTEX.z + NEARER && !own) discard;
#endif
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
