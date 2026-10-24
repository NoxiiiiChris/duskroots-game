shader_type canvas_item;
render_mode unshaded, blend_mix;
// The clouds' shadows on the land (user 2026-10-24): the cloud cover of the
// planet's own cloud layer, sampled SHADOW_SHIFT pixels toward the light, so
// each cloud darkens the ground beside it on the side away from the light.
// Drawn between land and clouds (a cloud hides its own shadow under it).
// The cloud cover below is the vendored PixelPlanets Clouds.gdshader's
// (MIT, Copyright (c) 2020 Deep-Fold; circleNoise by Leukbaars,
// shadertoy 4tK3zR), with the same uniforms, which PlanetLayers copies from
// the cloud layer and keeps in time with it.
#include "res://art/shaders/ui/planet/dr_planet_common.gdshaderinc"

uniform float pixels = 100.0;
uniform float rotation = 0.0;
uniform float cloud_cover = 0.415;
uniform vec2 light_origin = vec2(0.39, 0.39);
uniform float time_speed = 0.2;
uniform float stretch = 2.0;
uniform float cloud_curve = 1.3;
uniform float size = 50.0;
uniform int OCTAVES = 2;
uniform float seed = 5.0;
uniform float time = 0.0;
uniform vec4 shadow_colour : source_color = vec4(0.05, 0.08, 0.16, 1.0);

const float SHADOW_SHIFT = 2.0;
const float SHADOW_ALPHA = 0.32;
const int CLOUD_TURBULENCE = 9;

float rand(vec2 coord) {
	coord = mod(coord, vec2(1.0, 1.0) * round(size));
	return fract(sin(dot(coord.xy, vec2(12.9898, 78.233))) * 15.5453 * seed);
}

float noise(vec2 coord) {
	vec2 i = floor(coord);
	vec2 f = fract(coord);
	float a = rand(i);
	float b = rand(i + vec2(1.0, 0.0));
	float c = rand(i + vec2(0.0, 1.0));
	float d = rand(i + vec2(1.0, 1.0));
	vec2 cubic = f * f * (3.0 - 2.0 * f);
	return mix(a, b, cubic.x) + (c - a) * cubic.y * (1.0 - cubic.x) + (d - b) * cubic.x * cubic.y;
}

float fbm(vec2 coord) {
	float value = 0.0;
	float scale = 0.5;
	for (int i = 0; i < OCTAVES; i++) {
		value += noise(coord) * scale;
		coord *= 2.0;
		scale *= 0.5;
	}
	return value;
}

float circle_noise(vec2 uv) {
	float uv_y = floor(uv.y);
	uv.x += uv_y * 0.31;
	vec2 f = fract(uv);
	float h = rand(vec2(floor(uv.x), floor(uv_y)));
	float m = length(f - 0.25 - (h * 0.5));
	float r = h * 0.25;
	return smoothstep(0.0, r, m * 0.75);
}

float cloud_alpha(vec2 uv) {
	float c_noise = 0.0;
	for (int i = 0; i < CLOUD_TURBULENCE; i++) {
		c_noise += circle_noise((uv * size * 0.3) + (float(i + 1) + 10.0) + vec2(time * time_speed, 0.0));
	}
	return fbm(uv * size + c_noise + vec2(time * time_speed, 0.0));
}

void fragment() {
	vec2 uv = planet_pixel_uv(UV, pixels);
	float inside = planet_disc(uv);
	vec2 toward_light = normalize(light_origin - vec2(0.5) + vec2(0.0001));
	vec2 sample_uv = uv + toward_light * SHADOW_SHIFT / pixels;
	sample_uv = planet_rotate(sample_uv, rotation);
	sample_uv = planet_spherify(sample_uv);
	sample_uv.y += smoothstep(0.0, cloud_curve, abs(sample_uv.x - 0.4));
	float c = cloud_alpha(sample_uv * vec2(1.0, stretch));
	COLOR = vec4(shadow_colour.rgb, step(cloud_cover, c) * inside * SHADOW_ALPHA);
}
