// A thrown spell's way to its predicted impact (bolt v2; spells improvement plan, user 2026-10-21:
// the aim preview shows a dotted arc to the impact; SpellArcPreview): square dots facing the
// camera, in one of the element's tones. Each dot is a quad whose four corners lie on
// its centre (the mesh's vertex); they are spread here in view space by their UV, so the dots stay
// square and crisp at every zoom of the orthographic camera. Each dot goes with the views by its
// own place (piece_discards) and tests the depth like the world: no pass through what covers it
// (user 2026-10-21: no see-through dithering).
shader_type spatial;
render_mode unshaded, cull_disabled, specular_disabled, shadows_disabled, skip_vertex_transform;

#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.33, 0.86, 0.80);
// A dot's side (m).
uniform float dot_m = 0.07;

varying vec3 dot_at;

void vertex() {
	dot_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz + vec3((UV.x - 0.5) * dot_m, (0.5 - UV.y) * dot_m, 0.0);
}

void fragment() {
	if (piece_discards(dot_at, FRAGCOORD.xy, false)) discard;
	ALBEDO = colour;
}
