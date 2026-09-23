shader_type canvas_item;
render_mode unshaded;

// Procedural panel material: the alpha stays low enough to preserve the
// gameplay world underneath the HUD while the vignette prevents flat black.
uniform vec4 base_color : source_color = vec4(0.025, 0.04, 0.09, 0.72);
uniform vec4 edge_color : source_color = vec4(0.13, 0.24, 0.46, 1.0);
uniform float noise_strength : hint_range(0.0, 0.25, 0.01) = 0.07;
uniform float vignette_strength : hint_range(0.0, 1.0, 0.01) = 0.42;

float hash21(vec2 point) {
	point = fract(point * vec2(123.34, 456.21));
	point += dot(point, point + 45.32);
	return fract(point.x * point.y);
}

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float vignette = smoothstep(0.2, 1.05, length(centered));
	float grain = hash21(floor(UV * vec2(96.0, 32.0)));
	float edge = 1.0 - smoothstep(0.03, 0.12, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	vec3 colour = base_color.rgb;
	colour += (grain - 0.5) * noise_strength;
	colour = mix(colour, colour * 0.52, vignette * vignette_strength);
	colour += edge_color.rgb * edge * 0.10;
	COLOR = vec4(colour, base_color.a);
}
