// Duskroot creature fire: what the lit pass (dr_creature_fire_glow) and the see-through pass
// (dr_creature_fire_fringe) of a figure of fire share: its frames, its heats and the stepped
// rising noise that moves a pixel one heat up or down (see dr_creature_fire_glow).

#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
#include "res://art/shaders/fx/dr_fire_heat.gdshaderinc"
// The frame through the one texel reader (off, its default: the sampler, as the flame impact of the
// spells and a layered figure's strips are handed it; creature-architecture.md 10.3.1).
#include "res://art/shaders/character/dr_frame_texel.gdshaderinc"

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
uniform bool flat_depth = false;   // lying flat on the ground (dr_sprite_depth_flat): a spell's burning mark
uniform float depth_bias = 0.0;
uniform float texel_world = 0.0;
uniform int column_scan = 0;
uniform vec2 texel_size = vec2(0.01);   // 1 / strip size, set per frame
// With the reader on: the strip texel its canvas began on (LookContract effect_origin), so the noise
// counts the texels it counted on the strip (user 2026-10-16; creature-architecture.md 6.6.1, 13.2).
uniform ivec2 effect_origin = ivec2(0);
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

// Its rim heats are see-through, drawn by the fringe pass (user 2026-10-15; dr_fire_heat).
uniform bool fire_fringe = false;

// The texel the fire's noise counts: the strip's (the sampler, as the flame impact of the spells is
// handed it), or through the reader the canvas texel moved by the frame's effect coordinates.
vec2 dr_creature_heat_texel(vec2 uv) {
	return frame_reader ? floor(uv * frame_canvas) + vec2(effect_origin) : floor(uv / texel_size);
}

// The heat of a texel of the frame: -1 none, 0 the rim .. fire_count - 1 the heart, moved by the
// living fire's noise while `fire_alive`.
int dr_creature_heat(vec4 c, vec2 uv, float time) {
	vec3 s = vec3(linear_to_srgb(c.r), linear_to_srgb(c.g), linear_to_srgb(c.b)) * 255.0;
	vec3 raw = c.rgb * 255.0;
	int heat = -1;
	for (int i = 0; i < fire_count; i++) {
		if (distance(s, fire_heats[i]) <= MATCH || distance(raw, fire_heats[i]) <= MATCH) {
			heat = i;
		}
	}
	if (heat >= 0 && fire_alive) {
		vec2 px = dr_creature_heat_texel(uv);
		float n = cell_noise(floor(vec2(px.x, px.y + floor(time / BEAT_S) * RISE_PX) / CELL_PX));
		heat = clamp(heat + (n < COOLER_SHARE ? -1 : (n > 1.0 - HOTTER_SHARE ? 1 : 0)), min(heat, 1), fire_count - 1);
	}
	return c.a >= 0.5 ? heat : -1;
}

float dr_creature_depth(vec3 vertex, vec3 node, mat4 view, mat4 inv_view, mat4 projection, vec2 uv) {
	if (flat_depth) return dr_sprite_depth_flat(vertex, node, view, projection, depth_bias);
	return ground_depth
		? dr_sprite_depth_grounded(vertex, node, view, inv_view, projection, depth_radius, 0.0 + depth_bias,
			(frame_reader ? dr_frame_column_rows(frame_texture, uv, column_scan) : dr_column_rows(frame_texture, uv, texel_size, column_scan)) * texel_world)
		: dr_sprite_depth(vertex, node, view, inv_view, projection, depth_radius, 0.0);
}
