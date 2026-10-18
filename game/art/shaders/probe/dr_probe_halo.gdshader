shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Look probe (visual-finish.md §16.11, the glow A/B): a soft halo of its own
// round a light source (a lantern's shade, a lit window, the rift), against
// the engine's glow. A camera-facing quad adds the light's colour in a soft
// radial gradient; it stands `pull` metres in front of the light toward the
// camera, so only what stands in front of the light hides it, not the
// ground below it. No blur, so the pixel art beside it stays exact.
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform vec4 colour : source_color = vec4(1.0, 0.72, 0.42, 1.0);
uniform float strength = 0.6;
// The gradient's exponent: 1 a linear cone, higher a brighter core with a
// long faint rim.
uniform float softness = 2.0;
uniform float pull = 0.5;

void vertex() {
	vec3 toward = normalize(MAIN_CAM_INV_VIEW_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1], MAIN_CAM_INV_VIEW_MATRIX[2], vec4(MODEL_MATRIX[3].xyz + toward * pull, 1.0));
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, false)) discard;
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = colour.rgb * strength * pow(clamp(1.0 - r, 0.0, 1.0), softness);
}
