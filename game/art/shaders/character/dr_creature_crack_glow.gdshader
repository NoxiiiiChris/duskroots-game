// Duskroot creature crack glow, lit pass (Moosling rebuild, user decision 2026-09-26).
// Full-colour frames: the body keeps its pixel colours and is lit like the ground it
// stands on (dr_lighting_sprite_world.gdshaderinc; dark at
// night); pixels in the exact crack colour (character.json bands "crack") are unlit and
// glow in the element tint (Entity.ELEMENT_TINTS). The soft halo is the additive next
// pass dr_creature_crack_halo.gdshader. Upright Y billboard like every world sprite.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
#include "res://art/shaders/character/dr_frame_texel.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/character/dr_creature_water.gdshaderinc"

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
uniform vec2 texel_size = vec2(0.01);   // 1 / strip size, set per frame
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

float linear_to_srgb(float c) {
	return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1.0 / 2.4) - 0.055;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	DR_SPRITE_WORLD_VERTEX
	DR_CREATURE_WATER_VERTEX
}

void fragment() {
	// It goes with the Riss-Sog's raster at its place; its cut is its root's
	// (CutawayPieces: the sprite stands lifted off the ground).
	if (!IN_SHADOW_PASS && sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	if (dr_creature_cut()) discard;
	// The frame through the one texel reader (dr_frame_texel: on for a kind whose look is CreatureLook,
	// a frame of its own or a sheet's cell; off it is the sampler as before).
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
	// Under water it is tinted like the swimming player (dr_creature_water).
	float wet = dr_creature_under_water();
	ALBEDO = mix(ALBEDO, water_tint, wet);
	EMISSION *= 1.0 - wet;
	DR_SPRITE_WORLD_NORMAL
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// Never sinks into what stands behind or beside it (dr_sprite_depth).
	DEPTH = ground_depth
		? dr_sprite_depth_grounded(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0 + depth_bias,
			(frame_reader ? dr_frame_column_rows(frame_texture, UV, column_scan) : dr_column_rows(frame_texture, UV, texel_size, column_scan)) * texel_world)
		: dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}
