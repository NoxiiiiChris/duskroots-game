shader_type canvas_item;
render_mode unshaded;

uniform vec4 tint : source_color = vec4(0.48, 0.70, 1.0, 1.0);
uniform float phase = 0.0;
uniform float strength : hint_range(0.0, 2.0, 0.01) = 0.75;

void fragment() {
	vec2 wobble = vec2(sin(TIME * 1.4 + phase), cos(TIME * 1.1 + phase)) * 0.004;
	vec4 source = texture(TEXTURE, UV + wobble);
	if (source.a < 0.015) {
		discard;
	}
	float pulse = 0.80 + 0.20 * sin(TIME * 2.2 + phase);
	float shimmer = 0.86 + 0.14 * sin((UV.x + UV.y) * 24.0 - TIME * 2.6 + phase);
	vec3 colour = mix(source.rgb, tint.rgb, 0.26) * (pulse * shimmer + strength * 0.20);
	COLOR = vec4(colour, source.a * (0.55 + pulse * 0.45) * strength);
}
