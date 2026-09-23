shader_type canvas_item;
render_mode unshaded;

uniform vec4 liquid_color : source_color = vec4(0.78, 0.07, 0.16, 1.0);
uniform vec4 highlight_color : source_color = vec4(1.0, 0.55, 0.48, 1.0);
uniform float fill_level : hint_range(0.0, 1.0) = 0.82;
uniform vec2 resolution = vec2(106.0, 10.0);
// Inner window in native pixels: x,y,width,height, from the sliced mask.
uniform vec4 inner_rect = vec4(3.0, 3.0, 86.0, 5.0);
uniform float wave_frequency : hint_range(1.0, 40.0) = 16.0;
uniform float wave_speed : hint_range(0.0, 8.0) = 2.0;
uniform float wave_amplitude : hint_range(0.0, 3.0) = 1.0;
uniform float bubble_speed : hint_range(0.0, 12.0) = 3.0;
uniform float phase = 0.0;
// Local emissive shading also works in Compatibility without screen bloom.
uniform float glow_intensity : hint_range(0.0, 2.0) = 0.15;
uniform bool enable_pulse = false;
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.5;
uniform vec4 critical_color : source_color = vec4(1.0, 0.31, 0.40, 1.0);
uniform bool animate = true;
// Deterministic render QA / reduced-motion still; negative uses TIME.
uniform float preview_time = -1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	// Sample at cell centers, never between cells. All movement is stepped.
	vec2 pixel = floor(UV * resolution);
	vec2 p = pixel - inner_rect.xy;
	float t = animate ? floor((preview_time < 0.0 ? TIME : preview_time) * 12.0) / 12.0 : 0.0;
	float level = clamp(fill_level, 0.0, 1.0);
	float x = p.x / inner_rect.z;
	// Horizontal gauges retain an honest percentage. Their vertical meniscus
	// ripples with y; a second sine band flows along x through the liquid.
	float edge_wave = sin(t * wave_speed + p.y * 0.85 + phase);
	float edge = floor(level * inner_rect.z + edge_wave * wave_amplitude);
	float filled = 1.0 - step(edge, p.x);
	if (level <= 0.0) { filled = 0.0; }
	if (level >= 1.0) { filled = 1.0; }
	float surface = floor(1.0 + sin(t * wave_speed + x * wave_frequency + phase) * wave_amplitude);
	float wave_band = 1.0 - step(1.0, abs(p.y - surface));
	// Cell bubbles rise by whole pixels; no noise sampler or blurred motion.
	vec2 rising = vec2(p.x, p.y + floor(t * bubble_speed));
	vec2 cell = floor(rising / vec2(9.0, 6.0));
	vec2 local = mod(rising, vec2(9.0, 6.0));
	float bubble = step(0.73, hash(cell + phase)) * (1.0-step(1.0, local.x)) * (1.0-step(1.0, local.y));
	float depth = floor(clamp(p.y / max(inner_rect.w, 1.0), 0.0, 1.0)*3.0)/3.0;
	vec3 liquid = liquid_color.rgb * (1.0-depth*0.36);
	liquid = mix(liquid, highlight_color.rgb, max(wave_band*0.48, bubble*0.7));
	float meniscus = filled * step(edge-1.0, p.x) * step(0.001, level) * (1.0-step(1.0, level));
	liquid = mix(liquid, highlight_color.rgb, meniscus*0.85);
	// Parent TextureRect CLIP_CHILDREN_ONLY supplies the exact alpha mask.
	float pulse = enable_pulse ? 0.5 + 0.5*sin(t*pulse_speed) : 0.0;
	liquid = mix(liquid, critical_color.rgb, pulse*0.22);
	liquid *= 1.0 + glow_intensity*(wave_band*0.4 + bubble*0.6 + pulse);
	COLOR = vec4(mix(vec3(0.027,0.063,0.106), liquid, filled), 1.0);
}
