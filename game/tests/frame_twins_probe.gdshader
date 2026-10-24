// What a creature shader computes from its frame where the old strips and the one texel reader must
// agree (tests/test_frame_twins.gd; creature-architecture.md 13.2 and 13.4.5): the opaque rows below a
// texel (the effects' ground depth, the callers' expression) and the texel the fire's noise counts
// (dr_creature_heat_texel). Written as colours: rows in red, the noise texel's x and y (mod 256) in
// green and blue.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

#include "res://art/shaders/character/dr_creature_fire.gdshaderinc"

void fragment() {
	float rows = frame_reader ? dr_frame_column_rows(frame_texture, UV, column_scan) : dr_column_rows(frame_texture, UV, texel_size, column_scan);
	vec2 px = dr_creature_heat_texel(UV);
	COLOR = vec4(rows / 255.0, mod(px.x, 256.0) / 255.0, mod(px.y + 256.0, 256.0) / 255.0, 1.0);
}
