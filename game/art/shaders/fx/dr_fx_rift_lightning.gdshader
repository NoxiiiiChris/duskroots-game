shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
// Rift lightning (spells v1, Documentation/plan/spells.md §5; user 2026-10-17: the Rissentladung
// as dynamic lightning like the dark side's force lightning): thin ribbons that SpellLightning
// rebuilds on every beat. Across a ribbon (UV.y 0..1) its heart, its glow and its rim are three
// hard tones of the element; outside the rim it is gone (no blending: no sorting, cheap). `life`
// thins it toward its end, `flick` (stepped by the caller) lets it pulse beat by beat.
uniform vec3 core : source_color = vec3(0.86, 1.0, 0.96);
uniform vec3 mid : source_color = vec3(0.33, 0.86, 0.80);
uniform vec3 edge : source_color = vec3(0.10, 0.36, 0.48);
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float flick : hint_range(0.0, 1.0) = 1.0;

#include "res://art/shaders/world/cutaway.gdshaderinc"

void fragment() {
	if (sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	float across = abs(UV.y - 0.5) * 2.0;
	float width = clamp(life * (0.6 + 0.4 * flick), 0.0, 1.0);
	if (across > width) discard;
	float t = across / max(width, 0.001);
	ALBEDO = t < 0.34 ? core : (t < 0.7 ? mid : edge);
}
