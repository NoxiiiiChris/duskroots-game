shader_type canvas_item;
render_mode unshaded;

// The bar fill is intentionally shader-authored. No static fill texture is
// required, so value changes stay crisp at every viewport size.
uniform vec4 fill_color : source_color = vec4(0.85, 0.24, 0.24, 1.0);
uniform vec4 bar_secondary : source_color = vec4(1.0, 0.74, 0.34, 1.0);
// A small tile texture adds a soft, scrolling material variation to the
// procedural liquid. The controller supplies a project-local texture.
uniform sampler2D noise_tex : repeat_enable, filter_nearest;
uniform vec2 scroll_speed = vec2(0.18, 0.0);
uniform float value : hint_range(0.0, 1.0, 0.001) = 0.75;
uniform float segment_count : hint_range(4.0, 20.0, 1.0) = 12.0;
uniform float phase = 0.0;
uniform float motion_speed = 0.55;
uniform float glow_intensity : hint_range(0.0, 3.0, 0.01) = 1.15;
uniform bool enable_pulse = false;
uniform float pulse_speed = 2.0;

void fragment() {
	vec2 uv = UV;
	float inner = step(0.045, uv.x) * step(uv.x, 0.955) * step(0.18, uv.y) * step(uv.y, 0.82);
	float border = 1.0 - step(0.07, uv.x) * step(uv.x, 0.93) * step(0.28, uv.y) * step(uv.y, 0.72);
	float filled = step(uv.x, value);
	float segment = step(fract(uv.x * segment_count), 0.84);
	float fill_mask = inner * filled * segment;
	float inactive_mask = inner * (1.0 - filled) * segment;
	// The texture sample is deliberately subtle; the large shapes remain
	// procedural so the bar does not look like a stretched bitmap.
	vec2 noise_uv = fract(uv * vec2(3.0, 5.0) + TIME * scroll_speed);
	float texture_noise = texture(noise_tex, noise_uv).r;
	float wave = 0.5 + 0.5 * sin((uv.x * 28.0) + (uv.y * 9.0) - TIME * motion_speed * 7.0 + phase);
	wave = mix(wave, texture_noise, 0.18);
	float scan = pow(max(0.0, sin((uv.x * 17.0) - TIME * motion_speed * 4.0 + phase)), 12.0);
	float edge_glow = exp(-abs(uv.x - value) * 90.0) * step(0.02, value);
	float pulse_wave = 0.5 + 0.5 * sin(TIME * pulse_speed + phase);
	float pulse = mix(1.0, 0.82 + pulse_wave * 0.18, float(enable_pulse));

	vec3 dark = fill_color.rgb * 0.16;
	vec3 base = dark;
	base = mix(base, fill_color.rgb * (0.78 + wave * 0.18), fill_mask * pulse);
	base = mix(base, bar_secondary.rgb, fill_mask * (0.12 + scan * 0.34));
	// Values above 1.0 are intentional: WorldEnvironment glow can pick this
	// highlight up without making the base bar itself look washed out.
	base += fill_color.rgb * edge_glow * glow_intensity * pulse;
	base += bar_secondary.rgb * scan * fill_mask * 0.12;
	base = mix(base, vec3(0.035, 0.045, 0.09), inactive_mask * 0.72);
	base = mix(base, vec3(0.62, 0.53, 0.38), border * 0.72);
	float alpha = max(inner * 0.92, border * 0.98);
	COLOR = vec4(base, alpha);
}
