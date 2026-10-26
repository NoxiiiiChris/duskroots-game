// Duskroot creature crack glow, halo pass (next_pass of dr_creature_crack_glow).
// Additive, unlit: every frame texel within halo_radius texels of a crack pixel adds the
// element tint with a stepped falloff. The UV is snapped to the texel grid so the halo
// stays pixel art (one value per sprite pixel, halo_steps levels).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, specular_disabled, fog_disabled;

#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
#include "res://art/shaders/character/dr_frame_texel.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/character/dr_creature_water.gdshaderinc"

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
// What the halo surrounds: 0 the crack colour (the fragment mobs), 1 the frame's whole silhouette, drawn
// outside it alone (a Slime's sun form: a ring of light round the body), 2 a grey band of a palette-ramp
// frame (band_lo..band_hi, the encoded grey of dr_creature_palette_ramp: a Slime's magma cracks).
uniform int halo_source = 0;
uniform float band_lo = 256.0;
uniform float band_hi = -1.0;
uniform vec2 texel_size = vec2(0.008928571);   // 1 / 112, set from library.json frame_size
uniform float halo_radius : hint_range(1.0, 4.0, 1.0) = 2.0;
uniform float halo_strength : hint_range(0.0, 2.0) = 0.45;
uniform float halo_steps : hint_range(1.0, 6.0, 1.0) = 3.0;

float linear_to_srgb(float c) {
	return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1.0 / 2.4) - 0.055;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// The frame is read through dr_frame_texel (frame_reader on: a Slime's frame of its own or sheet cell; off:
// the sampler, as every other kind reads it).
float is_crack(vec2 uv) {
	vec4 c = dr_frame_read(frame_texture, uv);
	if (halo_source == 1) {
		return step(0.5, c.a);
	}
	if (halo_source == 2) {
		float g = floor(linear_to_srgb(c.r) * 255.0 + 0.5);
		return step(band_lo, g) * step(g, band_hi) * step(0.5, c.a);
	}
	vec3 s = vec3(linear_to_srgb(c.r), linear_to_srgb(c.g), linear_to_srgb(c.b)) * 255.0;
	// matched on the sampled and on the sRGB-converted values (renderer dependent)
	return max(step(distance(s, crack_colour), 2.5), step(distance(c.rgb * 255.0, crack_colour), 2.5)) * step(0.5, c.a);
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
	vec2 uv = (floor(UV / texel_size) + 0.5) * texel_size;
	float nearest = halo_radius + 1.0;
	int r = int(halo_radius);
	for (int y = -r; y <= r; y++) {
		for (int x = -r; x <= r; x++) {
			float d = length(vec2(float(x), float(y)));
			if (d <= halo_radius && is_crack(uv + vec2(float(x), float(y)) * texel_size) > 0.5) {
				nearest = min(nearest, d);
			}
		}
	}
	float falloff = clamp(1.0 - nearest / (halo_radius + 1.0), 0.0, 1.0);
	falloff = ceil(falloff * halo_steps) / halo_steps;
	if (halo_source == 1) {
		// a ring round the body, not a veil over it
		falloff *= 1.0 - step(0.5, dr_frame_read(frame_texture, uv).a);
	}
	// Under water its ring dims like its glow (dr_creature_water).
	ALBEDO = srgb_to_linear(element_tint.rgb) * halo_strength * falloff * (1.0 - dr_creature_under_water());
	ALPHA = 1.0;
	// Never sinks into what stands behind or beside it (dr_sprite_depth).
	DEPTH = ground_depth
		? dr_sprite_depth_grounded(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.01 + depth_bias,
			(frame_reader ? dr_frame_column_rows(frame_texture, UV, column_scan) : dr_column_rows(frame_texture, UV, texel_size, column_scan)) * texel_world)
		: dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.01);
}
