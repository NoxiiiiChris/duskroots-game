shader_type canvas_item;
render_mode unshaded;

// Applied to a Label, this samples the label's own glyph texture and adds a
// narrow moving glint without changing the font or requiring a bitmap font.
uniform vec4 shine_color : source_color = vec4(0.90, 0.96, 1.0, 1.0);
uniform float shine_speed = 0.42;
uniform float shine_width : hint_range(0.02, 0.5, 0.01) = 0.12;
uniform float shine_interval : hint_range(1.0, 12.0, 0.1) = 5.0;

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	if (source.a < 0.01) {
		discard;
	}
	float cycle = fract(TIME / shine_interval);
	float sweep_position = cycle * (1.0 + shine_width * 2.0) - shine_width;
	float distance_to_sweep = abs(UV.x - sweep_position);
	float glint = 1.0 - smoothstep(0.0, shine_width, distance_to_sweep);
	float pulse = 0.72 + 0.28 * sin(TIME * shine_speed * 6.28318);
	vec3 colour = mix(source.rgb, shine_color.rgb, glint * pulse * 0.48);
	COLOR = vec4(colour, source.a);
}
