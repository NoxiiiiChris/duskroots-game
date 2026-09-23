shader_type canvas_item;
render_mode unshaded;

uniform vec4 rift_colour : source_color = vec4(0.25, 0.48, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 2.0, 0.01) = 0.8;

void fragment() {
	vec2 uv = UV;
	float edge_distance = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float edge = 1.0 - smoothstep(0.015, 0.07, edge_distance);
	float sweep = 0.5 + 0.5 * sin((uv.x * 18.0) + (uv.y * 8.0) - TIME * 1.6);
	float glint = pow(max(0.0, sin((uv.x + uv.y) * 20.0 - TIME * 2.0)), 18.0);
	float alpha = edge * (0.10 + sweep * 0.08 + glint * 0.24) * intensity;
	COLOR = vec4(rift_colour.rgb * (0.55 + sweep * 0.45), alpha);
}
