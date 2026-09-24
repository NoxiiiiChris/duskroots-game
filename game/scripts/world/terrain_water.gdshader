shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
// Clear pixel-art lake water, styled after the tile pack (v2, 2026-09-23).
// Lakes keep the 2 m cell grid as their outline. Three tones (shallow, mid,
// deep) follow the distance to the bank (per-chunk 9x9 corner field,
// continuous across chunks) and change through an ordered 4x4 Bayer dither on
// the world texel grid instead of hard stripes. The water is clearly
// translucent: the sand bed shows through the shallows and stays faintly
// visible in the deep. A thin, continuous foam line with a one-pixel dark rim
// follows the natural, contoured shoreline (distance carried by the mesh),
// like the pack's cube outlines. Sparse glints are
// screen-horizontal dashes (isometric screen rows run along world pixel
// diagonals) on slow steps.

uniform sampler2D shore_field : filter_linear, repeat_disable;
uniform vec2 chunk_origin = vec2(0.0);
uniform float cell_metres = 2.0;
uniform float px_per_metre = 24.0;
uniform vec3 foam_color : source_color = vec3(0.886, 0.949, 0.918);
uniform vec3 rim_color : source_color = vec3(0.184, 0.408, 0.439);
uniform vec3 shallow_color : source_color = vec3(0.459, 0.769, 0.745);
uniform vec3 mid_color : source_color = vec3(0.255, 0.576, 0.643);
uniform vec3 deep_color : source_color = vec3(0.145, 0.384, 0.502);
uniform vec3 glint_color : source_color = vec3(0.847, 0.957, 0.933);
uniform float shallow_alpha = 0.34;
uniform float mid_alpha = 0.58;
uniform float deep_alpha = 0.8;
// Distances in metres from the bank.
uniform float foam_depth = 0.07;
uniform float rim_depth = 0.13;
uniform float mid_start = 0.9;
uniform float deep_start = 2.4;
// Width of each dithered tone transition, in metres.
uniform float blend_metres = 0.22;
uniform float step_fps = 4.0;

varying vec3 world_pos;
// Distance to the contoured shoreline (metres, from the mesh; 2 = open water).
varying float shore_distance;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n) * (1.0 / 4294967295.0);
}

float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int index = x + y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[index]) + 0.5) / 16.0;
}

// 0 below the transition, 1 above; dithered across blend_metres.
float dithered(float d, float start, float threshold) {
	return step(threshold, clamp((d - start) / blend_metres + 0.5, 0.0, 1.0));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore_distance = UV2.y;
}

void fragment() {
	vec2 px = floor(world_pos.xz * px_per_metre);
	vec2 snapped = (px + 0.5) / px_per_metre;
	vec2 corner = (snapped - chunk_origin) / cell_metres;
	float edge = shore_distance;
	float field = texture(shore_field, (corner + 0.5) / 9.0).r;
	// Near the bank the exact cell-edge distance draws a clean shoreline; the
	// coarse corner field only shapes the deep water further out.
	float d = edge < cell_metres ? edge : max(field, cell_metres);
	float t = floor(TIME * step_fps);
	float threshold = bayer4(px);
	float to_mid = dithered(d, mid_start, threshold);
	float to_deep = dithered(d, deep_start, threshold);
	vec3 color = mix(shallow_color, mid_color, to_mid);
	color = mix(color, deep_color, to_deep);
	float alpha = mix(shallow_alpha, mid_alpha, to_mid);
	alpha = mix(alpha, deep_alpha, to_deep);
	// Clean, continuous shoreline: a light foam line and a dark rim inside it.
	if (d < foam_depth) { color = foam_color; alpha = 0.9; }
	else if (d < rim_depth) { color = rim_color; alpha = 0.6; }
	// Glints: sparse screen-horizontal dashes on every 10th diagonal row,
	// drifting a pixel every other step and blinking on their own phase.
	float row = px.x + px.y - mod(px.x + px.y, 2.0);
	if (d >= rim_depth + 0.4 && mod(row, 10.0) == 0.0) {
		float dir = mod(row, 20.0) == 0.0 ? 1.0 : -1.0;
		float x = px.x - px.y + mod(px.x + px.y, 2.0) + dir * 2.0 * floor(t * 0.5);
		float h = hash(vec2(floor(x / 40.0), row));
		float len = 4.0 + 2.0 * mod(floor(h * 1000.0), 3.0);
		float life = fract(h * 13.0 + t / 48.0);
		if (h < 0.1 && mod(x, 40.0) < len && life < 0.5) { color = glint_color; alpha = 0.95; }
	}
	ALBEDO = color;
	ALPHA = alpha;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
