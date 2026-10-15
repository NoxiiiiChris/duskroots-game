// Duskroot pixel fire, shared by the flame elemental's body and its fire effects (user
// 2026-10-15: real flames are partly transparent). A flame is drawn in a few exact heat colours
// from its rim inward (character.json cplus "fire", library runtime "fire_heats"); its rim heats
// are see-through ("Mittel": 35 %, 60 %, 85 %), its hotter heats opaque. Opaque heats draw in the
// opaque pass and write the sprite depth; see-through ones draw in a second, blended pass
// (next_pass) that only tests that depth, so the depth rule and the player's silhouette hold.
// Everything is stepped: on the texel grid and at the world's 100 ms beat.

const int DR_FIRE_HEATS = 6;
// How see-through each heat is, from the rim inward (the user's "Mittel"); past the list: opaque.
const float DR_FIRE_ALPHA[5] = float[](0.35, 0.6, 0.85, 1.0, 1.0);
// Intensity cuts of the heats from the rim inward (shader-drawn fire).
const float DR_FIRE_CUT[5] = float[](0.10, 0.28, 0.48, 0.68, 0.86);
const float DR_FIRE_BEAT_S = 0.1;

float dr_fire_alpha(int heat) {
	return heat < 0 ? 0.0 : (heat < 5 ? DR_FIRE_ALPHA[heat] : 1.0);
}

// Whether a heat draws in the blended pass (see-through) rather than the opaque one.
bool dr_fire_fringe(int heat) {
	return heat >= 0 && dr_fire_alpha(heat) < 1.0;
}

float dr_fire_linear_to_srgb(float c) {
	return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1.0 / 2.4) - 0.055;
}

vec3 dr_fire_srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float dr_fire_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

// Value noise; the fire quantises it, so its smooth steps never show as a gradient.
float dr_fire_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = dr_fire_hash(i);
	float b = dr_fire_hash(i + vec2(1.0, 0.0));
	float c = dr_fire_hash(i + vec2(0.0, 1.0));
	float d = dr_fire_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Upright tongues of fire along a base line. `x`: texels along the base, `up`: texels above it,
// `beat`: the world's beat, `height`: the tallest tongue (texels), `period`: texels a tongue,
// `seed`, `sway`: how far a tip wanders, `rise`: texels the flicker rises per beat. Each tongue
// takes its own height every other beat; its middle sways more toward its tip. Returns 0..1.
float dr_fire_tongues(float x, float up, float beat, float height, float period, float seed, float sway, float rise) {
	if (up < 0.0 || height <= 0.5) return 0.0;
	float lane = floor(x / period + seed);
	float reach = height * (0.45 + 0.55 * dr_fire_hash(vec2(lane + 3.1 * seed, floor(beat / 2.0) + seed)));
	float v = clamp(up / max(reach, 1.0), 0.0, 2.0);
	float wob = (dr_fire_noise(vec2(lane * 1.7 + seed, (up - beat * rise) / 9.0)) - 0.5) * sway * (0.3 + v) / period;
	float across = abs(fract(x / period + seed + wob) - 0.5) * 2.0;
	float body = 1.0 - 0.9 * pow(v, 1.3) - pow(across, 1.6) * (0.25 + 0.85 * v);
	float flick = dr_fire_noise(vec2(x / 4.0 + seed * 7.0, (up - beat * rise * 1.5) / 5.0)) - 0.5;
	return clamp(body + flick * 0.45 * (0.4 + v), 0.0, 1.0);
}

// The heat of an intensity: -1 none, 0 the rim .. 4 the heart.
int dr_fire_level(float intensity) {
	int heat = -1;
	for (int i = 0; i < 5; i++) {
		if (intensity >= DR_FIRE_CUT[i]) heat = i;
	}
	return heat;
}
