shader_type spatial;
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://scripts/world/cover/ground_cover_actors.gdshaderinc"
#include "res://scripts/world/terrain_ash_cracks.gdshaderinc"
#include "res://scripts/world/terrain_edge_cues.gdshaderinc"
// A continuous ground layer: thick snow, desert sand (user 2026-09-29:
// natural snow, small hills, tracks that stay for a while and drift shut,
// feet sink in). The mesh (GroundCoverLayer) lifts the ground by the
// layer's depth (UV.x): a base plus fBm hills, tapering to nothing at its
// edges. Prints come from the trail map (GroundCoverTrail): every texel
// knows when it was pressed and how deep, so a print refills on its own
// over drift_seconds. The surface shows the set's own ground texels (the
// tops' screen-aligned grid) and is shaded in whole steps by its slope, so
// hills and prints read as hand-shaded pixel art. It stands in front of
// feet and prop bases like real snow or sand: whatever lies below its
// surface is hidden by the depth test.

uniform sampler2D ground_tile : source_color, filter_nearest, repeat_enable;
uniform float tile_metres = 8.0;
uniform sampler2D trail_map : filter_nearest, repeat_enable;
uniform float trail_texels = 512.0;
uniform float trail_px_per_metre = 16.0;
// Tile code factors (GroundCoverTrail.TILE_X, TILE_Z): a texel is a world
// point's only while the code of its map tile matches.
uniform vec2 trail_tile = vec2(31.0, 17.0);
uniform float now_ticks = 0.0;
uniform float stamp_ticks = 4.0;
uniform float time_wrap = 65536.0;
uniform float drift_seconds = 30.0;
// A print's full depth (m), never below the ground.
uniform float dent_metres = 0.16;
uniform float view_yaw = 0.785398;
// Stepped slope shading: a fixed key light (world, toward the light), the
// thresholds relative to the flat layer's light (above each -> its step factor,
// below the last -> the last factor).
uniform vec3 key_dir = vec3(-0.5, 0.8, 0.3);
uniform vec3 light_thresholds = vec3(0.025, -0.025, -0.08);
uniform vec4 light_steps = vec4(1.05, 1.0, 0.93, 0.86);
// Defaults are snow's (its style overrides nothing); other layers override
// them through their style's "layer_shader".
// Fresh prints are tinted at the bottom (snow: a little bluer).
uniform vec3 dent_tint : source_color = vec3(0.86, 0.9, 1.0);
// The layer ends where it is thinner than this (m), frayed by noise.
uniform float edge_metres = 0.035;
uniform float edge_fray = 0.03;
uniform float edge_fray_metres = 0.6;
// A hollow round a sinking actor (actor_cap) keeps at least this much of
// the layer (m, above the frayed edge), so its floor never shows the ground.
uniform float cap_keep_metres = 0.08;
// The layer's own tint over its ground tile, the tile greyed first by
// `grey` (ash: the stone tile in grey, lighter than the rock under it).
uniform vec3 tint : source_color = vec3(1.0);
uniform float grey = 0.0;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);
// Ash (user 2026-10-01): the ground's glowing cracks stay cut out of the
// layer, crack_cut_widths crack widths wide, so they glow through the ash.
uniform bool crack_cut = false;
uniform float crack_cut_widths = 2.5;
// Test aid (tests/capture_cover_props.gd): the layer flat magenta.
uniform bool debug_flat = false;

varying vec3 world_pos;
varying float depth;
varying float baked;
// The layer's smooth slope (per-vertex normals from GroundCoverLayer, world).
varying vec3 slope;
// How far the layer is lowered round sinking actors (actor_cap, m).
varying float capped;
// The ground's height under the layer, taken before prints and sinking
// actors lower it (the edge cues read the ground, W3).
varying float ground_y;

// The trail map texel under world texel w: remaining depth share (0..1).
float print_at(vec2 w) {
	vec4 t = texelFetch(trail_map, ivec2(mod(w, trail_texels)), 0);
	float tile = mod(floor(w.x / trail_texels) * trail_tile.x + floor(w.y / trail_texels) * trail_tile.y, 256.0);
	if (abs(t.a * 255.0 - tile) > 0.5) return 0.0;
	float stamped = floor(t.r * 255.0 + 0.5) + floor(t.g * 255.0 + 0.5) * 256.0;
	float age = mod(now_ticks - stamped, time_wrap) / stamp_ticks;
	return t.b * clamp(1.0 - age / drift_seconds, 0.0, 1.0);
}

// Bilinear remaining print depth (m) at ground point p: soft bowls.
float dent_at(vec2 p) {
	vec2 w = p * trail_px_per_metre - 0.5;
	vec2 i = floor(w);
	vec2 f = w - i;
	float a = mix(print_at(i), print_at(i + vec2(1.0, 0.0)), f.x);
	float b = mix(print_at(i + vec2(0.0, 1.0)), print_at(i + vec2(1.0, 1.0)), f.x);
	return mix(a, b, f.y) * dent_metres;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	depth = UV.x;
	ground_y = world_pos.y - depth;
	baked = COLOR.r;
	slope = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float dent = min(dent_at(world_pos.xz), depth);
	capped = clamp(world_pos.y - dent - actor_cap(world_pos.xz, view_yaw), 0.0, max(depth - dent - cap_keep_metres, 0.0));
	VERTEX.y -= dent + capped;
	world_pos.y -= dent + capped;
}

void fragment() {
	if (cutaway_discards(world_pos, FRAGCOORD.xy)) discard;
	vec2 p = world_pos.xz;
	float dent = dent_at(p);
	float left = depth - dent - capped;
	float fray = terrain_value_noise(p / edge_fray_metres) * edge_fray;
	if (left < edge_metres + fray) discard;
	// Slope of the layer's hills plus the print's own slope.
	vec3 n = normalize(slope);
	// The print's slope only inside a print (four more taps).
	if (dent > 0.0) {
		float e = 1.0 / trail_px_per_metre;
		float gx = (dent_at(p + vec2(e, 0.0)) - dent_at(p - vec2(e, 0.0))) / (2.0 * e);
		float gz = (dent_at(p + vec2(0.0, e)) - dent_at(p - vec2(0.0, e))) / (2.0 * e);
		n = normalize(vec3(n.x + gx, n.y, n.z + gz));
	}
	vec3 key = normalize(key_dir);
	float light = dot(n, key) - key.y;
	float step_shade = light > light_thresholds.x ? light_steps.x : (light > light_thresholds.y ? light_steps.y : (light > light_thresholds.z ? light_steps.z : light_steps.w));
	vec2 sp;
	vec2 ground;
	terrain_texel(p, sp, ground);
	if (crack_cut && ash_crack(ground, 0.0) < crack_width_metres * crack_cut_widths) discard;
	vec3 colour = texture(ground_tile, fract(sp / tile_metres)).rgb;
	colour = mix(colour, vec3(dot(colour, LUMA)), grey);
	float fresh = clamp(dent / dent_metres * 2.0, 0.0, 1.0);
	// The layer drawn in front of an actor's feet (bias below) lies against
	// its body, in the light: no contact shadow on it.
	float bias = actor_depth_bias(world_pos, view_yaw);
	float shade = bias > 0.0 ? 1.0 : actor_shade(p, view_yaw);
	ALBEDO = colour * tint * terrain_macro(ground) * step_shade * baked * shade * mix(vec3(1.0), dent_tint, step(0.5, fresh));
	// The foot shadow and height tint of the ground under the layer (W3).
	ALBEDO *= edge_cue_foot_shadow(ground, ground_y, FRAGCOORD.xy) * edge_cue_tint(ground_y, CAMERA_POSITION_WORLD.y);
	if (debug_flat) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(1.0, 0.0, 1.0);
	}
	// Seen ground keeps its cold memory grey in a cave (CaveMemory).
	else EMISSION = cave_memory_emission(ALBEDO, world_pos.xz, FRAGCOORD.xy);
	// The layer in front of an actor's feet (between them and its sprite plane)
	// is drawn nearer, so the feet sink into it (as the standing cover).
	if (bias > 0.0) {
		vec4 clip_position = PROJECTION_MATRIX * vec4(VERTEX + vec3(0.0, 0.0, bias), 1.0);
		float projected_depth = clip_position.z / clip_position.w;
		DEPTH = CLIP_SPACE_FAR < 0.0 ? projected_depth * 0.5 + 0.5 : projected_depth;
	} else {
		DEPTH = FRAGCOORD.z;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
