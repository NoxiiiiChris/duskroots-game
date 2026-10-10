// Duskroot creature fire, lit pass (flame elemental, user 2026-10-10: its body is real fire and
// must feel like it). dr_creature_crack_glow.gdshader with fire added: the frames carry every
// flame in a few exact heat colours, from its rim inward (character.json cplus "fire", library
// runtime "fire_heats"). Those pixels are unlit and emit their own colour, so fire never goes dark
// at night or in a cave, and while `fire_alive` a stepped noise rises through them at the world's
// 100 ms beat and moves a pixel one heat up or down: the flames lick upward even while a pose
// holds. The hottest heat is the crack colour (the glowing heart, with the halo pass). Everything
// else is lit like the ground, as in the crack shader.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"

const int MAX_HEATS = 6;
// The noise: its cells (texels: upright streaks), how many texels it rises per beat, the beat (s)
// and the shares of cells that burn one heat cooler and one heat hotter. A flame's rim (the first
// heat) keeps its line: nothing inside cools down to it.
const vec2 CELL_PX = vec2(3.0, 5.0);
const float RISE_PX = 2.0;
const float BEAT_S = 0.1;
const float COOLER_SHARE = 0.14;
const float HOTTER_SHARE = 0.16;
const float MATCH = 2.5;   // how near a pixel must lie to a heat or the crack colour (sRGB 0..255)

uniform sampler2D frame_texture : source_color, filter_nearest, hint_default_transparent;
uniform vec4 element_tint = vec4(1.0);
uniform bool ground_depth = false;
uniform float depth_bias = 0.0;
uniform float texel_world = 0.0;
uniform int column_scan = 0;
uniform vec2 texel_size = vec2(0.01);   // 1 / strip size, set per frame
uniform vec3 crack_colour = vec3(238.0, 182.0, 116.0);   // sRGB 0..255
uniform float crack_white : hint_range(0.0, 1.0) = 0.35;
uniform float crack_glow : hint_range(0.0, 4.0) = 1.4;
// The heat colours from a flame's rim inward (sRGB 0..255) and how many there are.
uniform vec3 fire_heats[MAX_HEATS];
uniform int fire_count = 0;
uniform float fire_glow : hint_range(0.0, 4.0) = 1.0;   // emission strength of the fire
uniform bool fire_alive = true;

float linear_to_srgb(float c) {
	return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1.0 / 2.4) - 0.055;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float cell_noise(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	DR_SPRITE_WORLD_VERTEX
}

void fragment() {
	vec4 c = texture(frame_texture, UV);
	vec3 s = vec3(linear_to_srgb(c.r), linear_to_srgb(c.g), linear_to_srgb(c.b)) * 255.0;
	vec3 raw = c.rgb * 255.0;
	int heat = -1;
	for (int i = 0; i < fire_count; i++) {
		if (distance(s, fire_heats[i]) <= MATCH || distance(raw, fire_heats[i]) <= MATCH) {
			heat = i;
		}
	}
	float fire = heat >= 0 && c.a >= 0.5 ? 1.0 : 0.0;
	if (heat >= 0 && fire_alive) {
		vec2 px = floor(UV / texel_size);
		float n = cell_noise(floor(vec2(px.x, px.y + floor(TIME / BEAT_S) * RISE_PX) / CELL_PX));
		heat = clamp(heat + (n < COOLER_SHARE ? -1 : (n > 1.0 - HOTTER_SHARE ? 1 : 0)), min(heat, 1), fire_count - 1);
	}
	vec3 burning = heat >= 0 ? fire_heats[heat] / 255.0 : vec3(0.0);
	float crack = max(step(distance(s, crack_colour), MATCH), step(distance(raw, crack_colour), MATCH)) * step(0.5, c.a);
	crack = heat >= 0 ? step(distance(fire_heats[heat], crack_colour), MATCH) : crack;
	vec3 core = mix(element_tint.rgb, vec3(1.0), crack_white);
	vec3 lit = mix(c.rgb, srgb_to_linear(burning) * 0.25, fire);
	ALBEDO = mix(lit, srgb_to_linear(core) * 0.25, crack);
	EMISSION = mix(srgb_to_linear(burning) * fire_glow * fire, srgb_to_linear(core) * crack_glow, crack);
	DR_SPRITE_WORLD_NORMAL
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// Never sinks into what stands behind or beside it (dr_sprite_depth).
	DEPTH = ground_depth
		? dr_sprite_depth_grounded(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0 + depth_bias,
			dr_column_rows(frame_texture, UV, texel_size, column_scan) * texel_world)
		: dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}
