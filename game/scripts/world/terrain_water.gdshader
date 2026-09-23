shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Pixel-art water for terrain v2. Every sample is snapped to the 20 px/m
// world texel grid and quantised into hard colour bands by distance from the
// shore (per-chunk 9x9 corner field, continuous across chunks). Foam and
// glints step in time, so the surface stays clean: no gradients, no noise.

uniform sampler2D shore_field : filter_linear, repeat_disable;
uniform vec2 chunk_origin = vec2(0.0);
uniform float px_per_metre = 20.0;
uniform float cell_metres = 2.0;
uniform vec3 foam_color : source_color = vec3(0.886, 0.953, 0.937);
uniform vec3 edge_color : source_color = vec3(0.412, 0.745, 0.765);
uniform vec3 shallow_color : source_color = vec3(0.235, 0.573, 0.659);
uniform vec3 mid_color : source_color = vec3(0.157, 0.412, 0.553);
uniform vec3 deep_color : source_color = vec3(0.106, 0.267, 0.420);
uniform vec3 glint_color : source_color = vec3(0.620, 0.855, 0.882);
// Band limits in metres from the nearest bank.
uniform float edge_band = 0.7;
uniform float shallow_band = 1.9;
uniform float mid_band = 3.6;
uniform float step_fps = 6.0;

varying vec3 world_pos;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n) * (1.0 / 4294967295.0);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 px = floor(world_pos.xz * px_per_metre);
	vec2 snapped = (px + 0.5) / px_per_metre;
	vec2 corner = (snapped - chunk_origin) / cell_metres;
	float d = texture(shore_field, (corner + 0.5) / 9.0).r;
	float t = floor(TIME * step_fps);
	// Foam line breathes by whole pixels in 3 px clusters along the bank.
	float cluster = hash(floor(px / 3.0) + vec2(floor(t / 3.0), 0.0));
	float foam = 0.18 + 0.05 * floor(2.0 * (0.5 + 0.5 * sin(t * 0.35 + (px.x + px.y) * 0.07))) + (cluster > 0.75 ? 0.05 : 0.0);
	float rim = foam + 0.1;
	vec3 color = deep_color;
	if (d < foam) color = foam_color;
	// One-pixel rim under the foam separates it cleanly from the shallows.
	else if (d < rim) color = edge_color * 0.82;
	else if (d < edge_band) color = edge_color;
	else if (d < shallow_band) color = shallow_color;
	else if (d < mid_band) color = mid_color;
	// Glints: short screen-horizontal dashes. The iso camera's screen rows run
	// along world pixel diagonals (x + y constant), so dashes stay crisp. They
	// drift a pixel per step in alternating directions and blink on their own phase.
	// Two adjacent diagonals together read as one solid screen row.
	float row = px.x + px.y - mod(px.x + px.y, 2.0);
	if (d >= rim + 0.25 && mod(row, 8.0) == 0.0) {
		float dir = mod(row, 16.0) == 0.0 ? 1.0 : -1.0;
		float x = px.x - px.y + mod(px.x + px.y, 2.0) + dir * 2.0 * floor(t * 0.5);
		float seg = floor(x / 32.0);
		float h = hash(vec2(seg, row));
		float len = 6.0 + 2.0 * mod(floor(h * 1000.0), 4.0);
		float life = fract(h * 13.0 + t / 40.0);
		if (h < 0.14 && mod(x, 32.0) < len && life < 0.55) color = d < edge_band ? foam_color : glint_color;
	}
	ALBEDO = color;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
