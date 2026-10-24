shader_type canvas_item;
render_mode unshaded, blend_mix;
// The planet's night side (user 2026-10-24): past the land's last light
// border a deeper shade (one checkered band, then solid, so the terminator
// reads clean), and on it thin rift veins glowing teal: the edges of a
// seeded cell net, a share of them lit, each pulsing in steps. The net is
// laid in the land's own coordinates (sphere, rotation, the land's
// time), so the veins turn with the continents; PlanetLayers copies the
// land's uniforms and keeps its time. The two vendored land shaders differ:
// the rivers' measures the light on the sphere and spherifies before it
// rotates (sphere_first), the land masses' the other way round.
#include "res://art/shaders/ui/planet/dr_planet_common.gdshaderinc"

uniform float pixels = 100.0;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float rotation = 0.0;
uniform float time_speed = 0.1;
uniform float size = 4.6;
uniform float time = 0.0;
// The land's last light border (distance from the light origin, 0..1).
uniform float night_border = 0.5;
uniform bool sphere_first = false;
uniform float vein_seed = 1.0;
uniform vec4 shade_colour : source_color = vec4(0.02, 0.03, 0.09, 1.0);
uniform vec4 vein_colour : source_color = vec4(0.498, 0.969, 0.902, 1.0);

// Shade: starts SHADE_START past the border, checkered for SHADE_BAND.
const float SHADE_START = 0.02;
const float SHADE_BAND = 0.05;
const float SHADE_ALPHA = 0.3;
// Veins: cells per unit of the land's noise space, the line's half width
// (cell units), the share of cells whose edges glow.
const float VEIN_DENSITY = 2.0;
const float VEIN_WIDTH = 0.06;
const float VEIN_SHARE = 0.45;
// Veins start VEIN_START past the border, at half strength for VEIN_FADE.
const float VEIN_START = 0.04;
const float VEIN_FADE = 0.06;
const float VEIN_ALPHA = 0.85;
const float VEIN_DIM = 0.35;
// Each cell pulses in PULSE_STEPS steps over PULSE_SECONDS.
const float PULSE_SECONDS = 3.2;
const float PULSE_STEPS = 3.0;

// Distance to the nearest edge of the cell net (cell units) and the cell
// it belongs to; the net repeats with `period` cells like the land's noise.
vec3 vein_net(vec2 g, vec2 period) {
	vec2 base = floor(g);
	vec2 f = fract(g);
	float f1 = 8.0;
	float f2 = 8.0;
	vec2 nearest = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 offset = vec2(float(x), float(y));
			vec2 cell = mod(base + offset, period);
			vec2 point = vec2(planet_hash(cell, vein_seed), planet_hash(cell + vec2(31.7, 11.3), vein_seed));
			vec2 r = offset + point - f;
			float d = dot(r, r);
			if (d < f1) {
				f2 = f1;
				f1 = d;
				nearest = cell;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec3(sqrt(f2) - sqrt(f1), nearest);
}

void fragment() {
	vec2 uv = planet_pixel_uv(UV, pixels);
	float inside = planet_disc(uv);
	vec2 lit_uv = sphere_first ? planet_spherify(uv) : uv;
	float past = distance(lit_uv, light_origin) - night_border;
	vec4 colour = vec4(0.0);
	if (past > SHADE_START + SHADE_BAND || (past > SHADE_START && planet_checker(UV, pixels))) {
		colour = vec4(shade_colour.rgb, SHADE_ALPHA);
	}
	if (past > VEIN_START) {
		vec2 sphere = sphere_first ? planet_rotate(planet_spherify(uv), rotation) : planet_spherify(planet_rotate(uv, rotation));
		vec2 land = sphere * size + vec2(time * time_speed, 0.0);
		vec2 period = vec2(2.0, 1.0) * round(size) * VEIN_DENSITY;
		vec3 net = vein_net(land * VEIN_DENSITY, period);
		float lit_cell = planet_hash(net.yz + vec2(5.3, 2.9), vein_seed);
		if (net.x < VEIN_WIDTH && lit_cell > VEIN_SHARE) {
			float phase = fract(TIME / PULSE_SECONDS + lit_cell);
			float level = floor(phase * PULSE_STEPS) / (PULSE_STEPS - 1.0);
			float alpha = VEIN_ALPHA * mix(VEIN_DIM, 1.0, level);
			if (past < VEIN_START + VEIN_FADE) alpha *= 0.5;
			colour = vec4(vein_colour.rgb, alpha);
		}
	}
	COLOR = vec4(colour.rgb, colour.a * inside);
}
