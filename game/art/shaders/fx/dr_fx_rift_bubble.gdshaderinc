// A bubble of rift energy (spells v1, Documentation/plan/spells.md §5; user 2026-10-18: the
// Rissschild as a whole sphere round the figure floating just above the ground, Bruchwelle's
// dome over its circle, after the user's pixel-art spell references), shared by
// dr_fx_rift_shield (a tinted glass, blended) and dr_fx_rift_dome (DOME defined: light added, so
// it never darkens the ground under it). Drawn on a sphere mesh a little larger than the
// bubble, but shaded analytically in whole texels of `texel` metres round the bubble's centre,
// so its outline and everything on
// it read as pixel art that moves with it like a sprite. A bright outline where it turns away,
// a band inside it, a faint see-through tint over its face, jagged arcs crackling across it that
// jump on the world's 100 ms beat, a glint and a ring that orbits it in steps; the half behind
// the figure is drawn dimmer (the back faces). Hard tones of the element and stepped alpha only.
// `flash` lights it for the frames of a block or a parry; `break_t` (0 whole .. 1 gone) lets it
// burst from the side the hit came from (`hit_dir`, world).
uniform vec3 core : source_color = vec3(0.86, 1.0, 0.96);
uniform vec3 mid : source_color = vec3(0.33, 0.86, 0.80);
uniform vec3 edge : source_color = vec3(0.10, 0.36, 0.48);
uniform float radius = 1.15;
uniform float texel = 0.0158;
uniform float beat_hz = 10.0;
uniform float flash = 0.0;
uniform float break_t = 0.0;
uniform vec3 hit_dir = vec3(0.0, 0.0, 1.0);
// The outline and the band inside it (texels), the tint's alpha on the near and the far side.
const float OUTLINE_TEXELS = 2.0;
const float BAND_TEXELS = 2.0;
const float TINT_NEAR = 0.16;
const float TINT_FAR = 0.12;
// A flash: the outline grows by this (texels), the face shines through at this alpha.
const float FLASH_TEXELS = 3.0;
const float FLASH_ALPHA = 0.55;
// Arcs crackling across it, drawn anew on every beat: how many, how thick (texels), how far
// each reaches from its middle (cos of the angle), its kinks over a half turn and how far a
// kink jumps aside (share of the radius); the far side's alpha.
const int ARCS = 4;
const float ARC_TEXELS = 1.5;
const float ARC_REACH = 0.6;
const float ARC_KINKS = 7.0;
const float ARC_JAG = 0.06;
const float FAR_ALPHA = 0.55;
// The glint: an arc of the near side toward its upper left, between these shares of the
// radius, this wide (cos of its half angle).
const vec2 GLINT_TOWARD = vec2(-0.62, 0.78);
const vec2 GLINT_BETWEEN = vec2(0.66, 0.8);
const float GLINT_WIDE = 0.93;
// The ring: its tilt off the horizontal, its width (texels), its turns a second, in steps of
// the beat.
const float RING_TILT = 0.42;
const float RING_TEXELS = 2.0;
const float RING_TURNS_S = 0.3;

#include "res://art/shaders/world/cutaway.gdshaderinc"

float hash1(float n) {
	return fract(sin(n * 91.345) * 47453.21);
}

vec3 direction(float seed) {
	float turn = hash1(seed) * TAU;
	float up = hash1(seed + 7.31) * 2.0 - 1.0;
	float round_part = sqrt(max(0.0, 1.0 - up * up));
	return vec3(round_part * cos(turn), up, round_part * sin(turn));
}

// Whether `n` lies on arc `k` of beat `beat`: a jagged piece of a great circle.
bool on_arc(vec3 n, float beat, int k, float width) {
	float seed = beat * 13.17 + float(k) * 3.71;
	vec3 axis = direction(seed);
	vec3 centre = normalize(cross(axis, direction(seed + 1.93)));
	if (dot(n, centre) < ARC_REACH) return false;
	vec3 side = cross(axis, centre);
	float along = atan(dot(n, side), dot(n, centre)) / PI * ARC_KINKS;
	float kink = floor(along);
	float jag = mix(hash1(seed + kink * 1.31), hash1(seed + (kink + 1.0) * 1.31), fract(along)) - 0.5;
	return abs(dot(n, axis) - jag * 2.0 * ARC_JAG) < width;
}

void fragment() {
	if (sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	// The texel this fragment falls in, round the bubble's centre in the view plane.
	vec2 from_centre = VERTEX.xy - NODE_POSITION_VIEW.xy;
	vec2 cell = (floor(from_centre / texel) + 0.5) * texel / radius;
	float r = length(cell);
	if (r > 1.0) discard;
	float depth = sqrt(max(0.0, 1.0 - r * r));
	vec3 view_normal = vec3(cell, FRONT_FACING ? depth : -depth);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(view_normal, 0.0)).xyz);
	if (break_t > 0.0 && acos(clamp(dot(n, normalize(hit_dir)), -1.0, 1.0)) / PI < break_t) discard;
	float texels_in = (1.0 - r) * radius / texel;
	// A flash and the outline with its band belong to the near side only.
	if (!FRONT_FACING && (flash > 0.5 || texels_in < OUTLINE_TEXELS + BAND_TEXELS)) discard;
	float beat = floor(TIME * beat_hz);
#ifdef DOME
	vec3 colour = mid;
#else
	vec3 colour = edge;
#endif
	float alpha = FRONT_FACING ? TINT_NEAR : TINT_FAR;
	float width = ARC_TEXELS * texel / radius;
	for (int k = 0; k < ARCS; k++) {
		if (on_arc(n, beat, k, width)) {
			colour = FRONT_FACING ? (k == 0 ? core : mid) : mid;
			alpha = FRONT_FACING ? 1.0 : FAR_ALPHA;
		}
	}
	// The ring, a tilted great circle turning in steps of the beat.
	float turn = beat / beat_hz * RING_TURNS_S * TAU;
	vec3 ring_axis = normalize(vec3(sin(turn) * RING_TILT, 1.0, cos(turn) * RING_TILT));
	if (abs(dot(n, ring_axis)) < RING_TEXELS * texel / radius) {
		colour = FRONT_FACING ? mid : edge;
		alpha = FRONT_FACING ? 1.0 : FAR_ALPHA;
	}
	if (FRONT_FACING && r > GLINT_BETWEEN.x && r < GLINT_BETWEEN.y && dot(cell / r, normalize(GLINT_TOWARD)) > GLINT_WIDE) {
		colour = core;
		alpha = 1.0;
	}
	// The outline and its band are the bubble's own edge.
	float outline = OUTLINE_TEXELS + (flash > 0.5 ? FLASH_TEXELS : 0.0);
	if (texels_in < outline) {
		colour = core;
		alpha = 1.0;
	} else if (texels_in < outline + BAND_TEXELS) {
		colour = mid;
		alpha = 1.0;
	} else if (flash > 0.5) {
		colour = mid;
		alpha = FLASH_ALPHA;
	}
	ALBEDO = colour;
	ALPHA = alpha;
}
