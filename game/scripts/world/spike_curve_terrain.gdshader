shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert, specular_disabled;

// Test-only subdivided terrain. Uniforms come from a validated local profile.
uniform float strength = 0.0;
uniform float flat_radius = 8.0;
uniform float radius_limit = 64.0;
uniform float max_drop = 1.5;
uniform vec3 curve_focus = vec3(0.0);
uniform bool probe_enabled = false;
uniform vec2 probe_xz = vec2(0.0, -18.0);
varying vec2 logical_xz;

void vertex() {
	logical_xz = VERTEX.xz;
	vec2 offset = VERTEX.xz - curve_focus.xz;
	float distance = length(offset);
	float bend = max(0.0, min(distance, radius_limit) - flat_radius);
	float drop = min(max_drop, strength * bend * bend);
	vec2 gradient = vec2(0.0);
	if (distance > flat_radius && distance < radius_limit && strength * bend * bend < max_drop) {
		gradient = offset * (2.0 * strength * bend / distance);
	}
	VERTEX.y -= drop;
	NORMAL = normalize(vec3(NORMAL.x + gradient.x * NORMAL.y, NORMAL.y, NORMAL.z + gradient.y * NORMAL.y));
}

void fragment() {
	// Logical-space checker is a diagnostic deformation cue, not production art.
	float checker = mod(floor(logical_xz.x) + floor(logical_xz.y), 2.0);
	ALBEDO = mix(vec3(0.15, 0.23, 0.26), vec3(0.23, 0.33, 0.36), checker);
	if (probe_enabled && distance(logical_xz, probe_xz) < 0.3) {
		ALBEDO = vec3(1.0, 0.0, 0.0);
		EMISSION = vec3(1.0, 0.0, 0.0);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
