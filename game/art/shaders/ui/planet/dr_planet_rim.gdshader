shader_type canvas_item;
render_mode unshaded, blend_mix;
// The planet's air at its edge (user 2026-10-24): a rim of RIM_PIXELS
// inside the disc, bright on the side toward the light, faint on the night
// side, in whole steps on the planet's pixel grid. The halo outside the
// disc is drawn by the ring round the planet (dr_ui_load_ring).
#include "res://art/shaders/ui/planet/dr_planet_common.gdshaderinc"

uniform float pixels = 100.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform vec4 rim_colour : source_color = vec4(0.62, 0.88, 1.0, 1.0);

const float RIM_PIXELS = 2.0;
// The outermost pixel and the one inside it.
const float OUTER_ALPHA = 0.6;
const float INNER_ALPHA = 0.28;
// Facing the light: lit above LIT_FROM, half above HALF_FROM, faint below.
const float LIT_FROM = 0.3;
const float HALF_FROM = -0.25;
const float HALF_SHARE = 0.5;
const float NIGHT_SHARE = 0.15;

void fragment() {
	vec2 uv = planet_pixel_uv(UV, pixels);
	float inside = planet_disc(uv);
	vec2 from_centre = uv - vec2(0.5);
	float edge = (0.5 - length(from_centre)) * pixels;
	float alpha = 0.0;
	if (inside > 0.0 && edge < RIM_PIXELS) {
		vec2 toward_light = light_origin - vec2(0.5);
		float facing = dot(normalize(from_centre + vec2(0.0001)), normalize(toward_light + vec2(0.0001)));
		float share = facing > LIT_FROM ? 1.0 : (facing > HALF_FROM ? HALF_SHARE : NIGHT_SHARE);
		alpha = (edge < 1.0 ? OUTER_ALPHA : INNER_ALPHA) * share;
	}
	COLOR = vec4(rim_colour.rgb, alpha);
}
