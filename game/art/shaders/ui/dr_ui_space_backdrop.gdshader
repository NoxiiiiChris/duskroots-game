shader_type canvas_item;
// Title/world-selection backdrop (2026-09-24): pixel-art space. Three
// parallax star layers drift slowly and twinkle; now and then a calm
// shooting star crosses. Everything is drawn on a coarse pixel grid
// (`grid` = screen / pixel scale) and derived from TIME only.
// Nebula (menu codex mockup v3, user 2026-10-07): purple fbm clouds behind
// the stars, with a checker dither on their thin outer edge.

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
	float m = 0.0;
	for (float slot = 0.0; slot < 2.0; slot += 1.0) m = max(m, meteor(px, slot, t));
	col = mix(col, vec3(1.0, 0.97, 0.9), m);
	COLOR = vec4(col, 1.0);
}
