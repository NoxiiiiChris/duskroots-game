shader_type spatial;
render_mode unshaded, cull_disabled;
// Look probe (visual-finish.md §16.11): what shines of itself (a lantern's
// shade, a lit window pane), unshaded like StructureLooks' "glow" looks.
// An energy above 1 draws it brighter than white in the 3D picture, which is
// what the engine glow's HDR threshold picks up (the glow A/B); at 1 it is
// the build kit's look.
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform vec4 colour : source_color = vec4(1.0);
uniform float energy = 1.0;

void fragment() {
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) discard;
	ALBEDO = colour.rgb * energy;
}
