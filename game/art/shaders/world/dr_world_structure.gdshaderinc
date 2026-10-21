// A4.8 part 8 (build-rework.md §2.8): the look of blocks, plates and the
// merged boxes of pieces (StructureLooks: a 16 px pattern or a pack tile on
// box UVs, a flat colour, glass), plus per fragment, as the ground has them,
// the cave view, the depth and tunnel views and the Riss-Sog of
// cutaway.gdshaderinc, and the cave memory's grey. The home's own cut is
// CPU geometry with real caps and whole collision (StructureCutaway.cut_top),
// so it is left out here, its cellar's dither too: its rect holds the
// cellar's room, whose furniture stays whole.
// dr_world_structure.gdshader draws a face lit and opaque, _glass lit and
// see-through, _flat unshaded (the outline, lamp shades and crystals).
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable, hint_default_white;
uniform vec4 albedo : source_color = vec4(1.0);
// Box UVs run one per 0.5 m column; pack art spans more (StructureLooks).
uniform vec2 uv1_scale = vec2(1.0);
varying vec3 world_pos;

// A face lying on a cut's height (a block's top at the cave cut, 1.5 m over
// the floor) stays whole: its fragments' heights scatter round that height
// by the interpolation's rounding. Built faces lie on 0.25 m steps, so
// nothing else stands this close over a cut.
const float STRUCTURE_CUT_SLACK = 0.01;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	UV = UV * uv1_scale;
}

// Hidden by the cave view, or on the discarded part of the depth and tunnel
// views' or the Riss-Sog's raster (frag: FRAGCOORD.xy).
bool structure_discards(vec3 at, vec2 frag) {
	vec3 p = at - vec3(0.0, STRUCTURE_CUT_SLACK, 0.0);
	if (p.y > cave_cut) return true;
	return cutaway_view_discards(p, frag);
}
