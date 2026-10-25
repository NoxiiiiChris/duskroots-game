// Shared helpers of the planet's look layers (2026-10-24, PlanetLayers).
// The pixel grid, the disc, spherify() and rotate() follow the vendored
// PixelPlanets shaders (MIT, Copyright (c) 2020 Deep-Fold;
// art/vendor/pixelplanets) exactly, so every layer sits pixel for pixel on
// the planet it decorates.

// The top-left corner of this pixel of the planet, 0..1 (the vendor's grid).
vec2 planet_pixel_uv(vec2 uv, float pixels) {
	return floor(uv * pixels) / pixels;
}

// 1 inside the planet's disc, 0 outside (stepping at 0.49999 like the vendor).
float planet_disc(vec2 uv) {
	return step(length(uv - vec2(0.5)), 0.49999);
}

vec2 planet_spherify(vec2 uv) {
	vec2 centered = uv * 2.0 - 1.0;
	float z = sqrt(max(0.0, 1.0 - dot(centered, centered)));
	vec2 sphere = centered / (z + 1.0);
	return sphere * 0.5 + 0.5;
}

vec2 planet_rotate(vec2 coord, float angle) {
	coord -= 0.5;
	coord *= mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	return coord + 0.5;
}

// Every other pixel of the planet's grid (an ordered 2x2 checker).
bool planet_checker(vec2 uv, float pixels) {
	vec2 cell = floor(uv * pixels);
	return mod(cell.x + cell.y, 2.0) < 0.5;
}

float planet_hash(vec2 cell, float seed) {
	return fract(sin(dot(cell, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
}
