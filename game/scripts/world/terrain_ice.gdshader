shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Pixel-art ice for frozen lakes (snow biome). Same rounded shoreline and
// bank-distance field as the lake water; bands go from a snow-dusted rim over
// pale ice to clear blue ice in the middle. Hairline cracks and frost streaks are fixed per world
// pixel (no animation beyond a slow, stepped sheen).

uniform sampler2D shore_field : filter_linear, repeat_disable;
uniform vec2 chunk_origin = vec2(0.0);
uniform float cell_metres = 2.0;
uniform float px_per_metre = 24.0;
uniform vec3 snow_color : source_color = vec3(0.941, 0.965, 0.992);
uniform vec3 pale_color : source_color = vec3(0.780, 0.894, 0.953);
uniform vec3 ice_color : source_color = vec3(0.620, 0.800, 0.910);
uniform vec3 deep_color : source_color = vec3(0.435, 0.659, 0.839);
uniform vec3 crack_color : source_color = vec3(0.925, 0.973, 1.0);
uniform vec3 sheen_color : source_color = vec3(0.976, 0.992, 1.0);

varying vec3 world_pos;
// Distance to the contoured shoreline (metres, from the mesh; 2 = open ice).
varying float shore_distance;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n) * (1.0 / 4294967295.0);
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
	float d = edge < cell_metres ? edge : max(field, cell_metres);
	vec3 color = deep_color;
	if (d < 0.25) color = snow_color;
	else if (d < 1.2) color = pale_color;
	else if (d < 2.8) color = ice_color;
	// Cracks: straight pixel lines along one of two diagonals inside 12 px
	// cells, only in some cells, so they read as sparse hairline fractures.
	vec2 cell = floor(px / 12.0);
	vec2 local = px - cell * 12.0;
	float h = hash(cell);
	if (d >= 0.25 && h < 0.22) {
		bool on_line = h < 0.11 ? local.x == local.y : local.x + local.y == 11.0;
		if (on_line && local.x > 1.0 && local.x < 10.0) color = crack_color;
	}
	// Stepped sheen: a screen-horizontal streak band that slides slowly.
	float row = px.x + px.y;
	float sweep = mod(floor(TIME * 2.0) * 2.0, 160.0);
	if (d >= 0.25 && abs(mod(row, 160.0) - sweep) < 1.0 && hash(vec2(floor((px.x - px.y) / 10.0), 7.0)) < 0.5) color = sheen_color;
	ALBEDO = color;
	ROUGHNESS = 0.35;
	SPECULAR = 0.45;
}
