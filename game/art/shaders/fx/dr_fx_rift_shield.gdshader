shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
// The Rissschild's shell (spells v1, Documentation/plan/spells.md §5): real
// geometry round the figure with flat pixel-art banding like the rift focus.
// Only its rim shows (the faces that turn away from the camera), quantised
// into three tones of the element; the figure stays seen through it. The rim
// breathes in hard steps on the world's 100 ms beat; `flash` widens it to
// nearly the whole shell for the frames of a block or a parry.
uniform vec3 core : source_color = vec3(0.86, 1.0, 0.96);
uniform vec3 mid : source_color = vec3(0.33, 0.86, 0.80);
uniform vec3 edge : source_color = vec3(0.10, 0.36, 0.48);
uniform float beat_hz = 10.0;
uniform float rim_from = 0.58;
uniform float flash = 0.0;

#include "res://art/shaders/world/cutaway.gdshaderinc"

void fragment() {
	if (sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float beat = floor(TIME * beat_hz);
	float rim = 1.0 - facing + 0.04 * sin(beat * 1.7);
	if (rim < rim_from - flash * 0.45) discard;
	ALBEDO = rim > 0.86 ? core : (rim > 0.72 ? mid : edge);
}
