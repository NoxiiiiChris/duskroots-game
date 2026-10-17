shader_type canvas_item;
render_mode unshaded, blend_add;
// The Rissgeflecht's drawn light (plan progression.md §6.2): stepped discs of
// the art's parts atlas whose alpha is the share of the light's colour added
// (light_node, light_core, light_panel); the colour comes from the draw call's
// modulate. Added onto bed and roots; drawn, never cast by a light node.

void fragment() {
	vec4 disc = texture(TEXTURE, UV);
	COLOR = vec4(COLOR.rgb * disc.a, 1.0);
}
