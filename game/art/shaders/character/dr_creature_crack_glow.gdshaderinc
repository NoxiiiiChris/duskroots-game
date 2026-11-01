// The body of dr_creature_crack_glow.gdshader (lit pass), shared with the fish flock's pass (DR_FLOCK defined,
// dr_fish_flock.gdshaderinc): a sprite's place is NODE_POSITION_WORLD, a flock instance's its own.

#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
#include "res://art/shaders/character/dr_frame_texel.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/character/dr_creature_water.gdshaderinc"
#ifdef DR_FLOCK
#include "res://art/shaders/character/dr_fish_flock.gdshaderinc"
#else
#define DR_NODE_ORIGIN NODE_POSITION_WORLD
#define DR_FLOCK_VERTEX
#endif

// The exact crack colour is matched both on the sampled values and after
// linear_to_srgb: depending on the renderer the source_color sampler returns the
// stored sRGB values (Compatibility, measured 2026-10-03) or linearised ones.
// Unset (before the first frame is handed over) it draws nothing, never a white quad.
uniform sampler2D frame_texture : source_color, filter_nearest, hint_default_transparent;
uniform vec4 element_tint = vec4(1.0);
// An Ancient's FX layer (AncientActor): every pixel sorts at the foot of its
// column (dr_sprite_depth_grounded), pulled depth_bias toward the camera over its body.
uniform bool ground_depth = false;
uniform float depth_bias = 0.0;
// World metres per texel row and the column scan (texels) of that layer.
uniform float texel_world = 0.0;
uniform int column_scan = 0;
uniform vec3 crack_colour = vec3(238.0, 182.0, 116.0);   // sRGB 0..255
uniform float crack_white : hint_range(0.0, 1.0) = 0.35;  // core lightened toward white
uniform float crack_glow : hint_range(0.0, 4.0) = 1.4;    // emission strength of the core
// Key ramp (KeyRamp; self-modelled creatures, user 2026-10-09): pixels in the exact
// colours of swap_from show the colour of swap_to at the same step (sRGB 0..255; the
// Erzknacker's ore per vein, the Hohlspinne's mark by the rift's element, the rock
// splinters' stone by the ground). swap_glow lets the swapped tones shine (Daemmererz).
uniform int swap_count : hint_range(0, 9) = 0;
uniform vec3 swap_from[9];
uniform vec3 swap_to[9];
uniform float swap_glow : hint_range(0.0, 4.0) = 0.0;
// A body lit from inside (a coded page's lit pixels, user 2026-10-31): each keeps its painted tone, hardly lit by the
// sun, and shines in its own colour by its crystal's gain this moment.
uniform float inner_glow : hint_range(0.0, 4.0) = 1.0;
uniform float inner_albedo : hint_range(0.0, 1.0) = 0.25;
// A long figure's pixels below its foot row lie under the ground plane, where the sun's shadow map finds the terrain
// above them. The quad is moved this far along the view ray toward the camera (m; the orthographic picture does not
// change, dr_sprite_depth still sorts on its plane): its pixels then read the light of the ground they stand on.
uniform float light_lift = 0.0;

float linear_to_srgb(float c) {
	return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1.0 / 2.4) - 0.055;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	DR_FLOCK_VERTEX
	DR_SPRITE_WORLD_VERTEX
	MODELVIEW_MATRIX[3].z += light_lift;
	DR_CREATURE_WATER_VERTEX
}

void fragment() {
	// It goes with the Riss-Sog's raster at its place; its cut is its root's
	// (CutawayPieces: the sprite stands lifted off the ground).
	if (!IN_SHADOW_PASS && sog_discards(DR_NODE_ORIGIN, FRAGCOORD.xy)) discard;
	if (dr_creature_cut()) discard;
	// The frame through the one texel reader (dr_frame_texel): a frame of its own or a sheet's cell.
	vec4 c = dr_frame_read(frame_texture, UV);
	vec3 s = vec3(linear_to_srgb(c.r), linear_to_srgb(c.g), linear_to_srgb(c.b)) * 255.0;
	float crack = max(step(distance(s, crack_colour), 2.5), step(distance(c.rgb * 255.0, crack_colour), 2.5)) * step(0.5, c.a);
	vec3 core = mix(element_tint.rgb, vec3(1.0), crack_white);
	// The key ramp's tone, matched like the crack colour, in the space the sampler returned.
	vec3 body = c.rgb;
	float swapped = 0.0;
	for (int i = 0; i < swap_count; i++) {
		if (distance(c.rgb * 255.0, swap_from[i]) < 2.5) {
			body = swap_to[i] / 255.0;
			swapped = 1.0;
			break;
		}
		if (distance(s, swap_from[i]) < 2.5) {
			body = srgb_to_linear(swap_to[i] / 255.0);
			swapped = 1.0;
			break;
		}
	}
	ALBEDO = mix(body, srgb_to_linear(core) * 0.25, crack);
	EMISSION = srgb_to_linear(core) * crack_glow * crack + body * swap_glow * swapped * (1.0 - crack);
	float inner = dr_frame_lit_gain(frame_texture, UV);
	if (inner > 0.0) {
		ALBEDO = body * inner_albedo;
		EMISSION = body * inner_glow * inner;
	}
	// Under water it is tinted like the swimming player (dr_creature_water).
	float wet = dr_creature_under_water();
	ALBEDO = mix(ALBEDO, water_tint, wet);
	EMISSION *= 1.0 - wet;
	DR_SPRITE_WORLD_NORMAL
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// Never sinks into what stands behind or beside it (dr_sprite_depth).
	DEPTH = ground_depth
		? dr_sprite_depth_grounded(VERTEX, DR_NODE_ORIGIN, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0 + depth_bias,
			dr_frame_column_rows(frame_texture, UV, column_scan) * texel_world)
		: dr_sprite_depth(VERTEX, DR_NODE_ORIGIN, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}
