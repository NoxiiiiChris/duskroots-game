shader_type spatial;
render_mode unshaded, cull_disabled;
// The contact shadow at the foot of a sprite (ContactShadow): its two-step
// ellipse, drawn flat on the ground. It goes with the ground it lies on:
// where the depth view or the Riss-Sog (cutaway.gdshaderinc) thin the ground
// out, the shadow is cut as a whole by its centre, like a prop by its foot
// (user 2026-10-09: a prop's shadow stayed behind while the Sog took the
// ground).
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform sampler2D ellipse : source_color, filter_nearest, repeat_disable;
varying vec3 foot;

void vertex() {
	foot = MODEL_MATRIX[3].xyz;
}

void fragment() {
	if (cutaway_view_discards(foot, FRAGCOORD.xy)) discard;
	vec4 texel = texture(ellipse, UV);
	ALBEDO = texel.rgb;
	ALPHA = texel.a;
}
