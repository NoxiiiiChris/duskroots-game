shader_type canvas_item;
render_mode unshaded;

// Lightweight alpha-aware polish for the health, stamina and energy icons.
// The shader is safe for transparent atlas regions and does not need a
// separate baked glow texture.
uniform vec4 rim_color : source_color = vec4(0.65, 0.82, 1.0, 1.0);
uniform float rim_thickness : hint_range(1.0, 3.0, 1.0) = 1.0;
uniform float sparkle_interval : hint_range(1.0, 12.0, 0.1) = 8.0;
uniform float phase = 0.0;

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	vec2 texel = TEXTURE_PIXEL_SIZE * rim_thickness;
	float neighbour = min(
		min(texture(TEXTURE, UV + vec2(texel.x, 0.0)).a, texture(TEXTURE, UV - vec2(texel.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, texel.y)).a, texture(TEXTURE, UV - vec2(0.0, texel.y)).a)
	);
	float inner_rim = clamp(source.a - neighbour, 0.0, 1.0);

	// A short diagonal highlight loops at a controlled interval.
	float cycle = mod(floor(TIME*12.0)/12.0 + phase, sparkle_interval);
	float sweep_position = cycle * 3.0 - 0.4;
	float sweep_distance = abs((UV.x + UV.y) - sweep_position);
	float sparkle = 1.0 - smoothstep(0.0, 0.12, sweep_distance);
	vec3 colour = source.rgb;
	colour += rim_color.rgb * inner_rim * 0.12;
	colour += rim_color.rgb * sparkle * source.a * 0.28;
	COLOR = vec4(colour, source.a);
}
