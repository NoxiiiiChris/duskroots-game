shader_type canvas_item;
render_mode unshaded, blend_mix;
// The sun's glint on the sea (user 2026-10-24): a small bright spot near the
// light, a checkered ring round it that twinkles in steps. It lies on the
// water layer, under the land, so the land hides it wherever it stands (only
// worlds with open sea, PixelPlanets' LandMasses, have this layer).
#include "res://art/shaders/ui/planet/dr_planet_common.gdshaderinc"

uniform float pixels = 100.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform vec4 glint_colour : source_color = vec4(0.94, 0.99, 1.0, 1.0);

// The glint sits this share of the way from the light origin to the centre.
const float TOWARD_CENTRE = 0.15;
// Radii in planet pixels: the solid core, the checkered ring, its faint rim.
const float CORE = 1.5;
const float RING = 3.5;
const float RIM = 5.0;
const float CORE_ALPHA = 0.85;
const float RING_ALPHA = 0.45;
const float RIM_ALPHA = 0.18;
// The ring twinkles in TWINKLE_STEPS steps per TWINKLE_SECONDS.
const float TWINKLE_SECONDS = 2.4;
const float TWINKLE_STEPS = 3.0;
const float TWINKLE_SWING = 0.35;

void fragment() {
	vec2 uv = planet_pixel_uv(UV, pixels);
	vec2 spot = mix(light_origin, vec2(0.5), TOWARD_CENTRE);
	float d = distance(uv, spot) * pixels;
	bool checker = planet_checker(UV, pixels);
	float step_now = floor(fract(TIME / TWINKLE_SECONDS) * TWINKLE_STEPS) / (TWINKLE_STEPS - 1.0);
	float twinkle = 1.0 - TWINKLE_SWING * step_now;
	float alpha = 0.0;
	if (d < CORE) alpha = CORE_ALPHA;
	else if (d < RING && checker) alpha = RING_ALPHA * twinkle;
	else if (d < RIM && checker) alpha = RIM_ALPHA * twinkle;
	COLOR = vec4(glint_colour.rgb, alpha * planet_disc(uv));
}
