shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// A rift gate (A4.8 caves, user 2026-10-09; RiftGates lays it over the
// terrain meshes its rift reaches): a jagged tear of rift energy projected
// onto the terrain. A lying rift is projected straight down, so it lies on
// every terrace it crosses and runs down the risers between them; a wall
// rift is projected along its wall's normal. Its pixels are the terrain's
// own texels (terrain_texel.gdshaderinc), so it sits in the ground like the
// ash cracks do, also on ground the player shaped under it.
//   look 1  depth: the tear is an opening; the view ray is followed down to
//           the wall it meets, lit near the rim and dark toward the deep
//   look 2  depth plus broken ground: glowing hairline cracks round the tear
//           (hard rifts)
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_glint.gdshaderinc"

// Centre (world), the tear's long axis and its projection axis (unit), half
// length and half width (m), the seed of its zigzag.
uniform vec3 rift_origin;
uniform vec3 rift_along = vec3(1.0, 0.0, 0.0);
uniform vec3 rift_normal = vec3(0.0, 1.0, 0.0);
uniform vec2 rift_size;
uniform float rift_seed;
// A wall rift only marks terrain within this distance of its plane (m).
uniform float wall_slab = 1.3;
// It only marks faces turned this much toward its normal; a lying rift's
// glow only lies on ground steeper faces do not count as.
uniform float wall_facing = 0.3;
uniform float steep_below = 0.5;
uniform int look = 1;
// The tones of the rift's element (RiftFx.STYLES) and the deep below.
uniform vec3 rim_color : source_color = vec3(0.902, 1.0, 0.969);
uniform vec3 light_color : source_color = vec3(0.6, 0.94, 0.9);
uniform vec3 mid_color : source_color = vec3(0.353, 0.847, 0.784);
uniform vec3 low_color : source_color = vec3(0.2, 0.58, 0.66);
uniform vec3 edge_color : source_color = vec3(0.102, 0.353, 0.439);
uniform vec3 deep_color : source_color = vec3(0.06, 0.2, 0.31);
uniform vec3 abyss_color : source_color = vec3(0.027, 0.086, 0.165);
// Zigzag segment length (m), its sideways throw and the width's variation
// (shares of the half width).
uniform float segment_metres = 0.46;
uniform float throw_share = 0.85;
uniform float width_low = 0.6;
uniform float width_high = 1.3;
// Rim and light band (texels), the glow on the ground round the tear (m).
uniform float rim_texels = 2.0;
uniform float light_texels = 2.0;
uniform float halo_core_metres = 0.1;
uniform float halo_metres = 0.42;
uniform float halo_alpha = 0.34;
// Depth look: steps down the opening and their height (m).
uniform int depth_steps = 9;
uniform float depth_step_metres = 0.085;
// Broken ground: reach of the cracks (m), their cell size and width (m).
uniform float crack_reach = 1.3;
uniform float crack_cell = 0.55;
uniform float crack_width = 0.034;
global uniform float night_factor;

// The direction the camera looks (CardinalFacing: from (22, 22, 22)).
const vec3 VIEW_DIRECTION = vec3(-0.57735, -0.57735, -0.57735);
const float TIP_BIAS = 0.18;
const float PROFILE_POWER = 1.25;

varying vec3 world_pos;
varying vec3 world_normal;

float rift_hash(float n) {
	return fract(sin(n * 127.1 + 3.7) * 43758.5453);
}

// How far plane point q (x along, y across; m) lies inside the tear (m;
// negative: that far outside).
float tear(vec2 q, vec2 size, float seed) {
	float t = clamp(q.x / size.x, -1.0, 1.0);
	float tt = (t + TIP_BIAS) / (t < -TIP_BIAS ? 1.0 - TIP_BIAS : 1.0 + TIP_BIAS);
	float profile = pow(max(0.0, 1.0 - tt * tt), PROFILE_POWER);
	float s = clamp(q.x, -size.x, size.x) / segment_metres + seed * 17.0;
	float i = floor(s);
	float f = s - i;
	float from = (rift_hash(i) - 0.5) * 2.0;
	float to = (rift_hash(i + 1.0) - 0.5) * 2.0;
	float sway = size.y * throw_share;
	float centre = mix(from, to, f) * sway;
	float slope = (to - from) * sway / segment_metres;
	float wide = mix(width_low + (width_high - width_low) * rift_hash(i + 31.0), width_low + (width_high - width_low) * rift_hash(i + 32.0), f);
	float inside = (size.y * profile * wide - abs(q.y - centre)) / sqrt(1.0 + slope * slope);
	float beyond = abs(q.x) - size.x;
	if (beyond > 0.0) return -length(vec2(beyond, q.y - centre));
	return inside;
}

// Distance (m) to the nearest edge of the crack cells at plane point q.
float crack_edge(vec2 q) {
	vec2 p = q / crack_cell;
	vec2 base = floor(p);
	float f1 = 9.0;
	float f2 = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = base + vec2(float(x), float(y));
			vec2 point = c + vec2(terrain_hash(c + vec2(141.0, 107.0)), terrain_hash(c + vec2(113.0, 157.0)));
			float d = length(p - point);
			if (d < f1) { f2 = f1; f1 = d; }
			else if (d < f2) { f2 = d; }
		}
	}
	return (f2 - f1) * 0.5 * crack_cell;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	if (cutaway_discards(world_pos, FRAGCOORD.xy)) discard;
	float texel = 1.0 / TERRAIN_TEXELS;
	vec2 sp;
	vec2 ground;
	vec2 px = terrain_texel(world_pos.xz, sp, ground);
	vec3 facing = normalize(world_normal) * (FRONT_FACING ? 1.0 : -1.0);
	// Risers and rock faces under a lying rift carry the tear, not its glow.
	bool steep = facing.y < steep_below;
	vec4 result = vec4(0.0);
	// The tear's opening below its bright rim and its texel on the rift's
	// plane (the look probe's sparkle).
	bool core = false;
	vec2 spark = px;
	// One pass of a loop, so a finished fragment leaves it with break.
	for (int once = 0; once < 1; once++) {
		vec3 normal = rift_normal;
		vec3 along = rift_along;
		vec3 across = cross(normal, along);
		bool lying = normal.y > 0.9;
		vec3 from_origin = (lying ? vec3(ground.x, world_pos.y, ground.y) : world_pos) - rift_origin;
		if (!lying && (abs(dot(from_origin, normal)) > wall_slab || dot(facing, normal) < wall_facing)) break;
		vec2 q = vec2(dot(from_origin, along), dot(from_origin, across));
		if (!lying) q = (floor(q * TERRAIN_TEXELS) + 0.5) * texel;
		vec2 size = rift_size;
		float seed = rift_seed;
		float inside = tear(q, size, seed);
		if (inside < 0.0) {
			float out_metres = -inside;
			float reach = halo_metres * (1.0 + 0.5 * night_factor);
			if (look == 2 && out_metres < crack_reach) {
				float fade = 1.0 - out_metres / crack_reach;
				if (crack_edge(q + vec2(seed * 3.0, seed * 7.0)) < crack_width && terrain_value_noise(q * 2.1 + vec2(seed)) < fade * 1.25) {
					result = vec4(out_metres < crack_reach * 0.3 ? light_color : (out_metres < crack_reach * 0.62 ? mid_color : edge_color), 1.0);
					break;
				}
			}
			if (lying && steep) break;
			float glow = 0.0;
			if (out_metres < halo_core_metres) glow = halo_alpha * 1.5;
			else if (out_metres < reach && bayer4(px) < 1.0 - (out_metres - halo_core_metres) / (reach - halo_core_metres)) glow = halo_alpha;
			if (glow > result.a) result = vec4(mid_color, glow);
			break;
		}
		vec3 color;
		if (inside < rim_texels * texel) color = rim_color;
		else if (inside < (rim_texels + light_texels) * texel) color = light_color;
		else {
			core = true;
			spark = floor(q * TERRAIN_TEXELS);
			// The view ray below the rift's plane: per metre of depth it moves
			// this far in the plane.
			float sink = max(-dot(VIEW_DIRECTION, normal), 0.2);
			vec3 slide = (VIEW_DIRECTION - dot(VIEW_DIRECTION, normal) * normal) / sink;
			vec2 step_q = vec2(dot(slide, along), dot(slide, across)) * depth_step_metres;
			int hit = depth_steps;
			for (int k = 1; k < depth_steps; k++) {
				if (tear(q + step_q * float(k), size, seed) < rim_texels * texel) { hit = k; break; }
			}
			color = hit <= 1 ? light_color : (hit <= 2 ? mid_color : (hit <= 4 ? low_color : (hit <= 6 ? edge_color : (hit < depth_steps ? deep_color : abyss_color))));
		}
		result = vec4(color, 1.0);
	}
	if (result.a <= 0.0) discard;
	// Look probe (visual-finish.md §16.6 R5, §16.11): stepped sparkles in
	// the tear's opening; nothing while its switch is off.
	if (core && probe_glint.w > 0.0) result.rgb = mix(result.rgb, rim_color * (1.0 + probe_glint.w), dr_probe_sparkle(spark, TIME));
	ALBEDO = result.rgb;
	ALPHA = result.a;
}
