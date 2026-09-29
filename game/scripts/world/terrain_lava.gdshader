shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_disabled;
// Pixel-art lava lake of the ash fields (fragment mobs, user 2026-09-29): the
// rounded, lobed outline of TerracedWorldGenerator.pool_distance (shared with
// the gameplay damage), a black basalt crust at the shore, cooling crust plates
// drifting on the molten centre in stepped motion, hot streaks and spots, and
// glowing cracks that run out into the ash around the lake (the ember-field
// part of the ash look). Molten parts and cracks emit, so they glow at night.

instance uniform vec2 pool_center = vec2(0.0);
instance uniform float pool_radius = 2.0;
instance uniform vec3 pool_phase = vec3(0.0);
uniform float px_per_metre = 24.0;
uniform vec3 crust_color : source_color = vec3(0.110, 0.086, 0.086);
uniform vec3 plate_color : source_color = vec3(0.290, 0.118, 0.078);
uniform vec3 molten_color : source_color = vec3(0.878, 0.345, 0.094);
uniform vec3 streak_color : source_color = vec3(1.000, 0.612, 0.220);
uniform vec3 hot_color : source_color = vec3(1.000, 0.878, 0.541);
uniform vec3 crack_color : source_color = vec3(1.000, 0.471, 0.157);
uniform vec3 crack_end_color : source_color = vec3(0.627, 0.196, 0.094);
uniform float glow = 1.6;
// Metres inside the rim of the shore crust and the cooling band.
uniform float crust_metres = 0.12;
uniform float cooling_metres = 0.32;
// Cracks run this far out (radius units) in `cracks` jagged spokes.
uniform float crack_reach = 0.32;
uniform float cracks = 7.0;
// Stepped flow: position updates per second and drift speed (m/s).
uniform float flow_steps = 4.0;
uniform float flow_speed = 0.12;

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

// Blocky value noise on a grid of `cell` pixels (no gradients: pixel art).
float cells(vec2 px, float cell) {
	return hash(floor(px / cell) + pool_phase.xy * 17.0);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 px = floor(world_pos.xz * px_per_metre);
	vec2 p = (px + 0.5) / px_per_metre;
	float d = pool_distance(p);                 // radius units, < 0 inside
	vec3 color;
	float emit = 0.0;
	float alpha = 1.0;
	if (d > 0.0) {
		// Cracks into the ash: jagged spokes that thin out with distance.
		if (d > crack_reach) discard;
		vec2 offset = p - pool_center;
		float turn = atan(offset.y, offset.x) / 6.2831853 * cracks + pool_phase.z;
		float jag = (hash(floor(px / 2.0)) - 0.5) * 0.18;
		float spoke = abs(fract(turn + jag) - 0.5);
		float width = mix(0.07, 0.015, d / crack_reach);
		if (spoke > width || hash(floor(px / 3.0) + 7.0) < 0.12) discard;
		color = mix(crack_color, crack_end_color, step(0.5, d / crack_reach));
		emit = 1.0 - 0.5 * step(0.5, d / crack_reach);
	} else {
		float metres = -d * pool_radius;
		float t = floor(TIME * flow_steps) / flow_steps;
		vec2 drift = vec2(cos(pool_phase.y), sin(pool_phase.y)) * flow_speed * t * px_per_metre;
		if (metres < crust_metres) {
			color = crust_color;
		} else if (metres < cooling_metres && cells(px, 3.0) < 0.55) {
			color = plate_color;
		} else {
			float plates = cells(px + drift, 5.0);
			float streak = cells(px + drift * 1.6 + vec2(11.0, 3.0), 2.0);
			color = molten_color;
			emit = 1.0;
			if (plates < 0.16) { color = plate_color; emit = 0.2; }
			else if (streak > 0.86) { color = hot_color; emit = 1.3; }
			else if (streak > 0.66) { color = streak_color; emit = 1.1; }
		}
	}
	ALBEDO = color;
	EMISSION = color * glow * emit;
	ALPHA = alpha;
	ROUGHNESS = 0.9;
}
