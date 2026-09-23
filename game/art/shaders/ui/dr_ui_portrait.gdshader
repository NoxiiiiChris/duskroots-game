shader_type canvas_item;
render_mode unshaded;

// The portrait frame is a CanvasItem layer, so this shader uses alpha-aware
// edge detection rather than a 3D stencil pass. The source ring stays crisp
// while the procedural effects add depth around it.
uniform vec4 shine_color : source_color = vec4(0.65, 0.82, 1.0, 1.0);
uniform float shine_speed = 0.65;
uniform float shine_width : hint_range(0.01, 0.5, 0.01) = 0.08;
uniform float parallax_strength : hint_range(0.0, 0.08, 0.001) = 0.018;
uniform vec2 mouse_offset = vec2(0.0);
uniform float inner_shadow_strength : hint_range(0.0, 1.0, 0.01) = 0.42;

void fragment() {
	vec2 shifted_uv = clamp(UV + mouse_offset * parallax_strength, vec2(0.0), vec2(1.0));
	vec4 source = texture(TEXTURE, shifted_uv);
	float alpha = source.a;
	float texel = 1.0 / 256.0;
	float neighbour_alpha = max(
		max(texture(TEXTURE, shifted_uv + vec2(texel, 0.0)).a, texture(TEXTURE, shifted_uv - vec2(texel, 0.0)).a),
		max(texture(TEXTURE, shifted_uv + vec2(0.0, texel)).a, texture(TEXTURE, shifted_uv - vec2(0.0, texel)).a)
	);
	float outer_edge = clamp(neighbour_alpha - alpha, 0.0, 1.0);
	float inner_edge = clamp(alpha - min(neighbour_alpha, alpha), 0.0, 1.0);

	// A diagonal moving line creates the metallic sweep on the ring edge.
	float diagonal = fract((UV.x + UV.y) * 0.5 - TIME * shine_speed);
	float shine = 1.0 - smoothstep(0.0, shine_width, abs(diagonal - 0.5));
	float edge_light = max(outer_edge, inner_edge) * shine;

	// The oval falloff adds a soft inner shadow and visually seats the portrait
	// behind the window without changing the avatar's authored pixels.
	vec2 centered = UV * 2.0 - 1.0;
	float vignette = smoothstep(0.55, 0.98, length(centered));
	vec3 colour = source.rgb;
	colour *= 1.0 - vignette * inner_shadow_strength;
	colour += shine_color.rgb * edge_light * 0.72;
	COLOR = vec4(colour, alpha);
}
