shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_disabled;
// Pixel-art lava lake of the ash fields (fragment mobs, user 2026-09-29): the
// rounded, lobed outline of TerracedWorldGenerator.pool_distance (shared with
// the gameplay damage), a black basalt crust at the shore, dark crust plates
// (cells of plate_metres) drifting slowly in steps with glowing seams between
// them that widen toward the hot core, yellow only in the thinnest seams and
// the core (calmer look, user 2026-09-29, mockup B), and glowing cracks that
// run out into the ash around the lake. Seams, core and cracks emit.

instance uniform vec2 pool_center = vec2(0.0);
instance uniform float pool_radius = 2.0;
instance uniform vec3 pool_phase = vec3(0.0);
uniform float px_per_metre = 24.0;
uniform vec3 crust_color : source_color = vec3(0.110, 0.086, 0.086);
uniform vec3 plate_color : source_color = vec3(0.180, 0.078, 0.060);
uniform vec3 plate_warm_color : source_color = vec3(0.330, 0.110, 0.060);
uniform vec3 molten_color : source_color = vec3(0.850, 0.310, 0.070);
uniform vec3 streak_color : source_color = vec3(1.000, 0.560, 0.180);
uniform vec3 hot_color : source_color = vec3(1.000, 0.800, 0.420);
uniform vec3 crack_color : source_color = vec3(1.000, 0.471, 0.157);
uniform vec3 crack_end_color : source_color = vec3(0.627, 0.196, 0.094);
uniform float glow = 1.1;
// Crust plates: cell size (m), the seam width at the rim and at the core (m),
// the share of the seam that is its bright middle, and the core (radius units
// inside the outline) where the molten lake shows between smaller plates.
uniform float plate_metres = 0.75;
uniform float seam_rim_metres = 0.02;
uniform float seam_core_metres = 0.075;
uniform float seam_hot_share = 0.25;
// The plate edges are warped by value noise (strength m, scale 1/m).
uniform float seam_warp_metres = 0.2;
uniform float seam_warp_scale = 2.0;
uniform float core_depth = 0.55;
// Metres inside the rim of the shore crust and the cooling band.
uniform float crust_metres = 0.12;
uniform float cooling_metres = 0.32;
// Cracks run this far out (radius units) in `cracks` jagged spokes.
uniform float crack_reach = 0.32;
uniform float cracks = 7.0;
// Stepped flow: position updates per second and drift speed (m/s).
uniform float flow_steps = 2.0;
uniform float flow_speed = 0.05;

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

// Smooth value noise in 0..1 (for the warp only; the look stays on pixels).
float value_noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 k = i * 5.0 + pool_phase.xy * 13.0;
	float a = hash(k);
	float b = hash(k + vec2(5.0, 0.0));
	float c = hash(k + vec2(0.0, 5.0));
	float d = hash(k + vec2(5.0, 5.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Distance (m) from p to the nearest seam between the crust plates.
float seam_distance(vec2 p) {
	vec2 warp = vec2(value_noise(p * seam_warp_scale), value_noise(p * seam_warp_scale + vec2(19.0, 7.0))) - 0.5;
	vec2 q = (p + warp * seam_warp_metres * 2.0) / plate_metres;
	vec2 base = floor(q);
	float f1 = 9.0;
	float f2 = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = base + vec2(float(x), float(y));
			vec2 cell_px = c * 7.0 + pool_phase.xy * 31.0;
			vec2 point = c + vec2(hash(cell_px), hash(cell_px + vec2(13.0, 5.0))) * 0.8 + 0.1;
			float d = length(q - point);
			if (d < f1) { f2 = f1; f1 = d; }
			else if (d < f2) { f2 = d; }
		}
	}
	return (f2 - f1) * 0.5 * plate_metres;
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
			// Heat: 0 at the cooling band, 1 at core_depth radius units inside.
			float heat = clamp(-d / core_depth, 0.0, 1.0);
			vec2 flowing = p + drift / px_per_metre;
			float seam = seam_distance(flowing);
			float width = mix(seam_rim_metres, seam_core_metres, heat * heat);
			if (seam < width * seam_hot_share && heat > 0.5) { color = hot_color; emit = 0.9; }
			else if (seam < width * seam_hot_share) { color = streak_color; emit = 0.75; }
			else if (seam < width) { color = molten_color; emit = 0.55; }
			else {
				// Plate: dark crust, warmer toward the core, a few ember speckles.
				color = mix(plate_color, plate_warm_color, step(0.6, heat));
				if (cells(px + drift, 2.0) > 0.93) { color = molten_color; emit = 0.5; }
			}
		}
	}
	ALBEDO = color;
	EMISSION = color * glow * emit;
	ALPHA = alpha;
	ROUGHNESS = 0.9;
}
