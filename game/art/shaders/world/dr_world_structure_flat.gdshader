shader_type spatial;
render_mode unshaded, cull_disabled;
// An unshaded structure face (dr_world_structure.gdshaderinc): the navy
// outline along the tops, lamp shades and crystals that shine in the dark.
// Its colour is its own in any light, so it takes no memory grey.
#include "res://art/shaders/world/dr_world_structure.gdshaderinc"

void fragment() {
	if (CUTAWAY_APPLIES && structure_discards(world_pos, FRAGCOORD.xy)) discard;
	ALBEDO = albedo.rgb;
}
