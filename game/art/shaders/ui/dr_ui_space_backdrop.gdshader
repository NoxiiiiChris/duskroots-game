shader_type canvas_item;
// Title/world-selection backdrop (2026-09-24): pixel-art space. Three
// parallax star layers drift slowly and twinkle; now and then a calm
// shooting star crosses. Everything is drawn on a coarse pixel grid
// (`grid` = screen / pixel scale) and derived from TIME only.
// Nebula (menu codex mockup v3, user 2026-10-07): purple fbm clouds behind
// the stars, with a checker dither on their thin outer edge.
// Distant bodies (user 2026-10-25, livelier pass): small far worlds drift on
// curved paths round a corner of the sky (in at one edge, out at the next)
// or along the top or bottom band, both ways, never across the middle where
// the menus' planet stands; nearer ones are bigger and faster, surfaces turn: an ice or desert world, a lava world, a ringed
// gas giant, a cratered moon or a tumbling asteroid, lit from the upper left
// in three steps and dimmed toward the sky by the distance.

uniform vec2 grid = vec2(480.0, 300.0);
uniform vec4 sky_top : source_color = vec4(0.020, 0.024, 0.060, 1.0);
uniform vec4 sky_bottom : source_color = vec4(0.070, 0.045, 0.120, 1.0);
uniform vec4 nebula_color : source_color = vec4(0.28, 0.16, 0.42, 1.0);
uniform vec4 star_warm : source_color = vec4(1.00, 0.93, 0.80, 1.0);
uniform vec4 star_cool : source_color = vec4(0.72, 0.84, 1.00, 1.0);
uniform float drift = 1.6;
// Cloud size in grid pixels (wider than tall) and its drift in noise units
// per second: slower than the farthest star layer.
uniform vec2 nebula_scale = vec2(70.0, 50.0);
uniform float nebula_drift = 0.004;

const int NEBULA_OCTAVES = 4;
const float NEBULA_OCTAVE_OFFSET = 31.0;
// Clouds start at the noise mean; the gain sets how fast they thicken and
// the cap how much of the sky colour always shows through.
const float NEBULA_LEVEL = 0.5;
const float NEBULA_GAIN = 2.2;
const float NEBULA_CAP = 0.55;
const vec2 NEBULA_DITHER_BAND = vec2(0.02, 0.05);
// Bodies: BODY_SLOTS crossings at once at most; a slot's period and the
// share of it a crossing takes; radius range in grid pixels (asteroids
// smaller); how much of the sky shows through them.
const float BODY_SLOTS = 4.0;
const float BODY_PERIOD = 46.0;
const float BODY_CROSSING = 0.8;
// A crossing's time scales with its depth: near ones pass this much faster.
const float NEAR_SPEEDUP = 0.45;
// Share of crossings that round a corner (the rest follow a band).
const float CORNER_SHARE = 0.6;
// How far a corner path bows toward its corner, and a band path's sway.
const float CORNER_BOW = 0.55;
const float BAND_SWAY = 0.035;
const float SPIN = 0.25;
const vec2 BODY_RADIUS = vec2(3.0, 8.0);
const vec2 ASTEROID_RADIUS = vec2(1.5, 2.5);
const float BODY_DIM = 0.3;
// Bands of the sky (share of its height) a body may cross.
const vec2 TOP_BAND = vec2(0.06, 0.2);
const vec2 BOTTOM_BAND = vec2(0.8, 0.94);
const vec2 BODY_LIGHT = vec2(-0.6, -0.8);
const float BODY_KINDS = 6.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Value-noise fbm, normalised to 0..1.
float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	float total = 0.0;
	for (int octave = 0; octave < NEBULA_OCTAVES; octave++) {
		value += amplitude * noise(p + float(octave) * NEBULA_OCTAVE_OFFSET);
		total += amplitude;
		amplitude *= 0.5;
		p *= 2.0;
	}
	return value / total;
}

// One star layer: at most one star per `cell`, some with a small cross.
vec4 stars(vec2 px, float cell, float density, float speed, float layer, float t) {
	vec2 moved = px + vec2(t * speed, t * speed * 0.18);
	vec2 id = floor(moved / cell);
	float present = hash(id + layer * 17.0);
	if (present > density) return vec4(0.0);
	vec2 at = floor(vec2(hash(id + 3.1 + layer), hash(id + 7.7 + layer)) * (cell - 2.0)) + 1.0;
	vec2 local = floor(moved - id * cell);
	vec2 d = abs(local - at);
	float twinkle = 0.55 + 0.45 * sin(t * (0.6 + hash(id + 9.0) * 1.6) + hash(id) * 6.28);
	float bright = 0.0;
	if (d.x < 0.5 && d.y < 0.5) bright = 1.0;
	else if (layer > 1.5 && hash(id + 5.0) > 0.7 && d.x + d.y < 1.5) bright = 0.45 * twinkle;
	vec3 tint = mix(star_cool.rgb, star_warm.rgb, hash(id + 2.0));
	return vec4(tint, bright * mix(0.35, 1.0, twinkle) * (0.45 + 0.25 * layer));
}

// A shooting star slot: one calm streak per period, at a hashed place.
float meteor(vec2 px, float slot, float t) {
	float period = 11.0 + slot * 5.0;
	float shifted = t + slot * 3.7;
	float index = floor(shifted / period);
	float phase = shifted - index * period;
	float life = 1.6;
	if (phase > life || hash(vec2(index, slot)) < 0.35) return 0.0;
	vec2 start = vec2(hash(vec2(index, slot + 1.0)) * grid.x * 0.9 + grid.x * 0.1, hash(vec2(slot, index + 4.0)) * grid.y * 0.45);
	vec2 dir = normalize(vec2(-1.0, 0.42));
	vec2 head = start + dir * phase * 70.0;
	vec2 rel = px - head;
	float along = -dot(rel, dir);
	float across = abs(rel.x * dir.y - rel.y * dir.x);
	float tail = 16.0;
	if (along < 0.0 || along > tail || across > 0.6) return 0.0;
	float fade = 1.0 - smoothstep(life * 0.55, life, phase);
	return (1.0 - along / tail) * fade;
}

// Three lit steps of a body's colour from its surface value and its light.
vec3 body_shade(vec3 light, vec3 mid, vec3 dark, float lit) {
	return lit > 0.35 ? light : (lit > -0.25 ? mid : dark);
}

// One crossing slot: rgb and coverage of a distant body at `px`.
vec4 body(vec2 px, float slot, float t) {
	float shifted = t + slot * BODY_PERIOD / BODY_SLOTS + 13.0;
	float index = floor(shifted / BODY_PERIOD);
	vec2 key = vec2(index, slot * 7.0 + 1.0);
	float depth = hash(key + 6.0);
	float crossing = BODY_CROSSING * (1.0 - NEAR_SPEEDUP * depth);
	float phase = (shifted - index * BODY_PERIOD) / (BODY_PERIOD * crossing);
	if (phase > 1.0) return vec4(0.0);
	float kind = floor(hash(key) * BODY_KINDS);
	bool asteroid = kind > 4.5;
	vec2 range = asteroid ? ASTEROID_RADIUS : BODY_RADIUS;
	float radius = floor(mix(range.x, range.y, depth) + 0.5);
	float margin = radius * 3.0;
	bool reverse = hash(key + 5.0) < 0.5;
	float along = reverse ? 1.0 - phase : phase;
	vec2 from;
	vec2 to;
	vec2 bend;
	vec2 lo = vec2(-margin);
	vec2 hi = grid + margin;
	if (hash(key + 3.0) < CORNER_SHARE) {
		// Round a corner: in on one edge, out on the neighbouring edge.
		vec2 corner = vec2(hash(key + 4.0) < 0.5 ? lo.x : hi.x, hash(key + 8.0) < 0.5 ? lo.y : hi.y);
		vec2 inward = vec2(corner.x < 0.0 ? 1.0 : -1.0, corner.y < 0.0 ? 1.0 : -1.0);
		from = vec2(corner.x + inward.x * grid.x * mix(0.25, 0.42, hash(key + 9.0)), corner.y);
		to = vec2(corner.x, corner.y + inward.y * grid.y * mix(0.3, 0.45, hash(key + 10.0)));
		bend = mix((from + to) * 0.5, corner, CORNER_BOW);
	} else {
		vec2 band = hash(key + 4.0) < 0.5 ? TOP_BAND : BOTTOM_BAND;
		float y0 = mix(band.x, band.y, hash(key + 9.0)) * grid.y;
		float y1 = mix(band.x, band.y, hash(key + 10.0)) * grid.y;
		from = vec2(lo.x, y0);
		to = vec2(hi.x, y1);
		bend = (from + to) * 0.5 + vec2(0.0, (hash(key + 11.0) - 0.5) * 2.0 * BAND_SWAY * grid.y);
	}
	vec2 at = mix(mix(from, bend, along), mix(bend, to, along), along);
	float x = floor(at.x);
	float y = floor(at.y);
	vec2 rel = px - vec2(x, y) + 0.5;
	vec2 n = rel / radius;
	float d = length(n);
	float edge = 1.0;
	if (asteroid) edge = 0.7 + 0.45 * noise(vec2(atan(n.y, n.x) * 1.6 + t * 0.4, index));
	float lit = dot(n, normalize(BODY_LIGHT)) * 0.8 + (1.0 - d) * 0.3;
	// A gas giant's tilted ring: the half in front over the disc, the back half behind it.
	if (kind > 2.5 && kind < 3.5) {
		vec2 r = vec2(rel.x * 0.9 + rel.y * 0.4, rel.y * 0.9 - rel.x * 0.4) / radius;
		float e = length(r / vec2(1.9, 0.45));
		bool on_ring = e > 0.88 && e < 1.08;
		if (on_ring && (r.y > 0.0 || d >= 1.0)) return vec4(vec3(0.78, 0.70, 0.55), 1.0);
	}
	if (d >= edge) return vec4(0.0);
	float surface = noise(n * 2.6 + vec2(index * 3.1 + t * SPIN * (reverse ? -1.0 : 1.0), slot));
	vec3 colour;
	if (kind < 0.5) colour = body_shade(vec3(0.86, 0.94, 1.0), vec3(0.55, 0.70, 0.86), vec3(0.24, 0.30, 0.46), lit - (surface > 0.6 ? 0.3 : 0.0));
	else if (kind < 1.5) colour = body_shade(vec3(0.93, 0.74, 0.46), vec3(0.74, 0.50, 0.30), vec3(0.36, 0.22, 0.18), lit - (surface > 0.62 ? 0.3 : 0.0));
	else if (kind < 2.5) {
		colour = body_shade(vec3(0.42, 0.30, 0.30), vec3(0.26, 0.18, 0.22), vec3(0.12, 0.08, 0.12), lit);
		if (abs(surface - 0.5) < 0.04) colour = vec3(1.0, 0.55, 0.2);
	} else if (kind < 3.5) {
		float stripe = floor(fract(n.y * 2.2 + surface * 0.4) * 3.0);
		vec3 tone = stripe < 0.5 ? vec3(0.86, 0.72, 0.56) : (stripe < 1.5 ? vec3(0.70, 0.54, 0.44) : vec3(0.80, 0.64, 0.50));
		colour = body_shade(tone, tone * 0.72, tone * 0.38, lit);
	} else if (kind < 4.5) colour = body_shade(vec3(0.80, 0.80, 0.78), vec3(0.54, 0.54, 0.56), vec3(0.24, 0.24, 0.28), lit - (surface > 0.58 ? 0.35 : 0.0));
	else colour = body_shade(vec3(0.62, 0.56, 0.50), vec3(0.42, 0.37, 0.34), vec3(0.20, 0.18, 0.18), lit);
	return vec4(colour, 1.0);
}

void fragment() {
	vec2 px = floor(UV * grid);
	float t = TIME;
	vec2 uv = px / grid;
	vec3 col = mix(sky_top.rgb, sky_bottom.rgb, uv.y);
	// Drifting nebula; every second pixel of its thin edge stays sky.
	float cloud = max(0.0, fbm(px / nebula_scale + vec2(t * nebula_drift, 0.0)) - NEBULA_LEVEL) * NEBULA_GAIN;
	bool edge_gap = mod(px.x + px.y, 2.0) > 0.5 && cloud > NEBULA_DITHER_BAND.x && cloud < NEBULA_DITHER_BAND.y;
	if (!edge_gap) col = mix(col, nebula_color.rgb, min(NEBULA_CAP, cloud));
	for (float layer = 0.0; layer < 3.0; layer += 1.0) {
		vec4 s = stars(px, 5.0 + layer * 4.0, 0.34 - layer * 0.08, drift * (0.35 + layer * 0.45), layer, t);
		col = mix(col, s.rgb, s.a);
	}
	for (float slot = 0.0; slot < BODY_SLOTS; slot += 1.0) {
		vec4 b = body(px, slot, t);
		col = mix(col, mix(b.rgb, col, BODY_DIM), b.a);
	}
	float m = 0.0;
	for (float slot = 0.0; slot < 2.0; slot += 1.0) m = max(m, meteor(px, slot, t));
	col = mix(col, vec3(1.0, 0.97, 0.9), m);
	COLOR = vec4(col, 1.0);
}
