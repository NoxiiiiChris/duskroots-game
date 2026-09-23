shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
// Clear pixel-art lake water. Lakes keep the 2 m cell grid as their outline;
// hard colour bands follow the distance to the bank (per-chunk 9x9 corner
// field, continuous across chunks). Every sample snaps to the world texel
// grid; shallow bands are translucent so the sand bed shows through, deep
// bands stay nearly opaque. Foam and glints step in whole pixels and whole
// time steps: no gradients, no noise.

uniform sampler2D shore_field : filter_linear, repeat_disable;
uniform vec2 chunk_origin = vec2(0.0);
uniform float cell_metres = 2.0;
uniform float px_per_metre = 24.0;
uniform vec3 foam_color : source_color = vec3(0.925, 0.973, 0.965);
uniform vec3 edge_color : source_color = vec3(0.490, 0.835, 0.824);
uniform vec3 shallow_color : source_color = vec3(0.290, 0.690, 0.765);
uniform vec3 mid_color : source_color = vec3(0.184, 0.510, 0.667);
uniform vec3 deep_color : source_color = vec3(0.114, 0.345, 0.522);
uniform vec3 glint_color : source_color = vec3(0.780, 0.941, 0.945);
// Band limits in metres from the bank.
uniform float foam_depth = 0.18;
uniform float edge_depth = 0.7;
uniform float shallow_depth = 1.9;
uniform float mid_depth = 3.6;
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
	// Foam line breathes by whole pixels in 3 px clusters along the shore.
	float cluster = hash(floor(px / 3.0) + vec2(floor(t / 3.0), 0.0));
	float foam = foam_depth + 0.05 * floor(2.0 * (0.5 + 0.5 * sin(t * 0.35 + (px.x + px.y) * 0.07))) + (cluster > 0.75 ? 0.05 : 0.0);
	vec3 color = deep_color;
	float alpha = 0.92;
	if (d < foam) { color = foam_color; alpha = 1.0; }
	else if (d < edge_depth) { color = edge_color; alpha = 0.5; }
	else if (d < shallow_depth) { color = shallow_color; alpha = 0.66; }
	else if (d < mid_depth) { color = mid_color; alpha = 0.8; }
	// Glints: screen-horizontal dashes (iso screen rows run along world pixel
	// diagonals), drifting a pixel per step and blinking on their own phase.
	float row = px.x + px.y - mod(px.x + px.y, 2.0);
	if (d >= foam + 0.3 && mod(row, 8.0) == 0.0) {
		float dir = mod(row, 16.0) == 0.0 ? 1.0 : -1.0;
		float x = px.x - px.y + mod(px.x + px.y, 2.0) + dir * 2.0 * floor(t * 0.5);
		float h = hash(vec2(floor(x / 32.0), row));
		float len = 6.0 + 2.0 * mod(floor(h * 1000.0), 4.0);
		float life = fract(h * 13.0 + t / 40.0);
		if (h < 0.14 && mod(x, 32.0) < len && life < 0.55) { color = glint_color; alpha = 1.0; }
	}
	ALBEDO = color;
	ALPHA = alpha;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}
