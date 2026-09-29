shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
// Pixel-art puddle (Pfuetze): a thin film over the ground with a dark wet
// rim, a pale sky reflection and one fixed highlight streak. Rounded outline
// shared with TerracedWorldGenerator.pool_distance; per-instance shape.

instance uniform vec2 pool_center = vec2(0.0);
instance uniform float pool_radius = 0.8;
instance uniform vec3 pool_phase = vec3(0.0);
uniform float px_per_metre = 24.0;
uniform vec3 wet_color : source_color = vec3(0.235, 0.224, 0.188);
// Film, sky and highlight in the lake palette's family (user 2026-09-29:
// the lakes are the water look's model).
uniform vec3 film_color : source_color = vec3(0.255, 0.420, 0.450);
uniform vec3 sky_color : source_color = vec3(0.380, 0.620, 0.610);
uniform vec3 highlight_color : source_color = vec3(0.847, 0.957, 0.933);

varying vec3 world_pos;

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
	float d = pool_distance(p);
	if (d > 0.0) discard;
	float metres = -d * pool_radius;
	vec3 color = film_color;
	float alpha = 0.55;
	if (metres < 0.07) { color = wet_color; alpha = 0.6; }
	// Sky reflection: the half of the puddle facing the camera (screen top).
	vec2 local = p - pool_center;
	if (metres >= 0.07 && local.x + local.y < -0.15 * pool_radius) { color = sky_color; alpha = 0.6; }
	// One short screen-horizontal highlight, fixed: two pixel rows.
	float row = px.x + px.y - (pool_center.x + pool_center.y) * px_per_metre;
	float along = (px.x - px.y) - (pool_center.x - pool_center.y) * px_per_metre;
	if (metres >= 0.1 && row > -0.5 * pool_radius * px_per_metre - 2.0 && row < -0.5 * pool_radius * px_per_metre
			&& abs(along) < 0.45 * pool_radius * px_per_metre) { color = highlight_color; alpha = 0.85; }
	ALBEDO = color;
	ALPHA = alpha;
	ROUGHNESS = 0.4;
	SPECULAR = 0.35;
}
