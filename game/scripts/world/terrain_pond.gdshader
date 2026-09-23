shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
// Pixel-art pond (Tuempel): a rounded, lobed outline (same formula as
// TerracedWorldGenerator.pool_distance) with a muddy rim, reed-green shallows
// and a dark, still centre. Per-instance centre, radius and shape phases.
// Occasional algae specks and slow stepped ripple rings; no gradients.

instance uniform vec2 pool_center = vec2(0.0);
instance uniform float pool_radius = 2.0;
instance uniform vec3 pool_phase = vec3(0.0);
uniform float px_per_metre = 24.0;
uniform vec3 mud_color : source_color = vec3(0.337, 0.271, 0.176);
uniform vec3 rim_color : source_color = vec3(0.365, 0.557, 0.408);
uniform vec3 shallow_color : source_color = vec3(0.216, 0.435, 0.376);
uniform vec3 deep_color : source_color = vec3(0.114, 0.259, 0.255);
uniform vec3 algae_color : source_color = vec3(0.494, 0.667, 0.337);
uniform vec3 ripple_color : source_color = vec3(0.502, 0.722, 0.643);

varying vec3 world_pos;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n) * (1.0 / 4294967295.0);
}

float pool_distance(vec2 p) {
	vec2 offset = p - pool_center;
	float angle = atan(offset.y, offset.x);
	float shape = 1.0 + 0.16 * sin(3.0 * angle + pool_phase.x) + 0.09 * sin(5.0 * angle + pool_phase.y) + 0.06 * sin(2.0 * angle + pool_phase.z);
	return length(offset) / pool_radius - shape;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 px = floor(world_pos.xz * px_per_metre);
	vec2 p = (px + 0.5) / px_per_metre;
	float d = pool_distance(p);            // radius units, < 0 inside
	float metres = -d * pool_radius;       // approx. distance inside the rim
	if (d > 0.0) discard;
	vec3 color = deep_color;
	float alpha = 0.94;
	if (metres < 0.09) { color = mud_color; alpha = 1.0; }
	else if (metres < 0.22) { color = rim_color; alpha = 0.9; }
	else if (metres < 0.6) { color = shallow_color; alpha = 0.88; }
	// Algae specks: 2x1 pixel pairs, fixed in place.
	if (metres >= 0.22 && hash(floor(px / vec2(2.0, 1.0))) < 0.012) color = algae_color;
	// One ripple ring grows from the centre in whole-pixel steps, then rests.
	float cycle = mod(floor(TIME * 5.0), 40.0);
	float ring = cycle * 0.06;
	float from_centre = length(p - pool_center);
	if (cycle < 22.0 && metres >= 0.22 && abs(from_centre - ring) < 0.5 / px_per_metre) color = ripple_color;
	ALBEDO = color;
	ALPHA = alpha;
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
}
