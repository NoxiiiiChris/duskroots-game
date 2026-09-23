shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, blend_add;

uniform vec4 beam_colour : source_color = vec4(1.0, 0.84, 0.56, 1.0);
uniform float opacity : hint_range(0.0, 0.25, 0.01) = 0.16;

void fragment() {
	float distance_from_axis = abs(UV.x - 0.5);
	float cone_width = mix(0.10, 0.47, UV.y);
	float edge = 1.0 - smoothstep(cone_width - 0.045, cone_width + 0.045, distance_from_axis);
	float falloff = 1.0 - smoothstep(0.02, 1.0, UV.y);
	ALBEDO = beam_colour.rgb;
	EMISSION = beam_colour.rgb * 2.4;
	ALPHA = edge * falloff * opacity;
}
