// Duskroot creature palette ramp (Slime v3, user decision 2026-09-25).
// Frames carry grey value bands; each band maps onto the element ramp:
// grey g (sRGB) -> t = (g - lo) / (hi - lo); t < mid: tint * (dark .. 1);
// t >= mid: tint towards white by up to `white`. The outline stays black, eyes
// stay white and glow faintly. Ramp constants come from library.json
// "palette_ramp" (single source: tools/blender_pixel/characters/<id>/character.json),
// the tint from Entity.ELEMENT_TINTS. Upright Y billboard, lit like the ground it
// stands on (dr_lighting_sprite_world.gdshaderinc).
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
#include "res://art/shaders/character/dr_frame_texel.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/character/dr_creature_water.gdshaderinc"

// Measured 2026-10-03: in the Compatibility renderer the sampler returns the
// stored sRGB values (with and without source_color) and ALBEDO is read as sRGB.
// The linear_to_srgb below and the srgb_to_linear on ALBEDO are each one too many
// here and partly cancel; the approved Slime look is this output
// (docs/pipeline/README.md "Frame colours in creature shaders").
uniform sampler2D frame_texture : source_color, filter_nearest;
uniform vec4 element_tint = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float eye_glow = 0.35;
uniform float ramp_lo = 36.0;
uniform float ramp_hi = 216.0;
uniform float ramp_dark = 0.28;
uniform float ramp_mid = 0.5;
uniform float ramp_white = 0.75;
uniform float outline_max = 8.0;
uniform float eye_min = 240.0;
// A form's glow band (SlimeForm; character.json palette_ramp glow_lo, glow_hi: the band "hot", e.g. the
// magma form's cracks). Greys in it are not ramped: they glow in glow_colour, unlit, by day and by night.
// With glow_flow the glow runs down through the band in waves between glow_colour and glow_ember, stepped
// in time (the world's beat) and in brightness (glow_steps levels): pixel art, never a smooth gradient.
// The colours are sRGB values as they are meant to show. Unset (glow_lo above every grey) nothing glows.
uniform float glow_lo = 256.0;
uniform float glow_hi = -1.0;
uniform vec4 glow_colour = vec4(1.0);
uniform vec4 glow_ember = vec4(1.0);
uniform float glow_flow = 0.0;          // waves a second (0: a steady glow)
uniform float glow_wave_texels = 16.0;  // a wave's length down the body
uniform float glow_steps = 3.0;
const float FLOW_BEAT = 0.1;            // s: the world's beat
const float FLOW_SWAY = 0.18;           // how far a wave's front leans from column to column (waves)
const float FLOW_COLUMNS = 0.9;         // how fast that lean changes along the texel columns (rad per texel)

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
	// The frame through the one texel reader (dr_frame_texel: a frame of its own or a sheet's cell).
	vec4 c = dr_frame_read(frame_texture, UV);
	float g = floor(linear_to_srgb(c.r) * 255.0 + 0.5);
	vec3 tint = element_tint.rgb;
	float t = clamp((g - ramp_lo) / (ramp_hi - ramp_lo), 0.0, 1.0);
	vec3 body = t < ramp_mid
		? tint * (ramp_dark + (1.0 - ramp_dark) * t / ramp_mid)
		: mix(tint, vec3(1.0), ramp_white * (t - ramp_mid) / (1.0 - ramp_mid));
	float eye = step(eye_min, g);
	vec3 col = mix(body, vec3(1.0), eye) * (1.0 - step(g, outline_max - 0.5));
	col = mix(col, vec3(1.0), flash * 0.7);
	// The glow band: its waves run down the frame's texel rows (on its canvas), a step every beat.
	float glow = step(glow_lo, g) * step(g, glow_hi);
	vec2 texel = floor(UV * frame_canvas);
	float beat = floor(TIME / FLOW_BEAT) * FLOW_BEAT;
	float wave = 0.5 + 0.5 * sin(6.2831853 * (texel.y / glow_wave_texels - beat * glow_flow + sin(texel.x * FLOW_COLUMNS) * FLOW_SWAY));
	float level = glow_flow > 0.0 ? floor(wave * glow_steps + 0.5) / glow_steps : 1.0;
	vec3 hot = mix(mix(glow_ember.rgb, glow_colour.rgb, level), vec3(1.0), flash * 0.7);
	ALBEDO = srgb_to_linear(col) * (1.0 - glow);
	EMISSION = vec3(eye * eye_glow) + hot * glow;
	// Under water it is tinted like the swimming player (dr_creature_water).
	float wet = dr_creature_under_water();
	ALBEDO = mix(ALBEDO, water_tint, wet);
	EMISSION *= 1.0 - wet;
	DR_SPRITE_WORLD_NORMAL
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// Never sinks into what stands behind or beside it (dr_sprite_depth).
	DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}
