// Look probe (visual-finish.md §16.5 W5/W6, §16.6 R4/R6, §16.11): rain on
// the world's surfaces. Off while probe_wet is zero, so the picture stays
// today's. Set by LookProbeRain:
//   probe_wet: x the wetness (0 dry .. 1 soaked: darker, glossier ground),
//     y the rain (splashes on the ground, rings on water), z and w the soft
//     reflection streaks' length and width (m on screen).
//   probe_streak_light0..3: a pooled light's position (xyz) and strength (w,
//     0: none); probe_streak_colour0..3 its colour. Global uniform arrays do
//     not exist, so four of each.
//   probe_mirror: the share of the streaks calm water shows (dry or not).
// A wet surface mirrors each pooled light as a soft streak round its mirror
// image below the ground (a gaussian stretched down the screen, Graytail's
// wet lamp reflection).
// Include after terrain_texel.gdshaderinc.

global uniform vec4 probe_wet;
global uniform vec4 probe_streak_light0;
global uniform vec4 probe_streak_light1;
global uniform vec4 probe_streak_light2;
global uniform vec4 probe_streak_light3;
global uniform vec4 probe_streak_colour0;
global uniform vec4 probe_streak_colour1;
global uniform vec4 probe_streak_colour2;
global uniform vec4 probe_streak_colour3;
global uniform float probe_mirror;

// How much darker soaked ground reads, and the gloss it takes (the
// material's SPECULAR and ROUGHNESS at full wetness).
const float WET_DARKEN = 0.34;
const float WET_SPECULAR = 0.45;
const float WET_ROUGHNESS = 0.42;
// Rain on water: ring cells (m), how often a cell rings (per second), the
// ring's greatest radius and its line (m). Splashes on the ground: their
// cells (m), how long one shows (share of its cycle) and its size (m).
const float RING_CELL = 0.55;
const float RING_RATE = 0.85;
const float RING_RADIUS = 0.42;
const float RING_LINE = 0.03;
const float SPLASH_CELL = 0.34;
const float SPLASH_LIFE = 0.16;
const float SPLASH_SIZE = 0.035;
const float SPLASH_RATE = 1.3;
const float RAIN_STEP_FPS = 10.0;
// A splash's light over its ground's albedo; how far a ring lifts the water
// toward its glint colour.
const float SPLASH_LIGHT = 1.4;
const float RING_GLINT = 0.55;

float dr_probe_wetness() {
	return clamp(probe_wet.x, 0.0, 1.0);
}

vec3 dr_probe_wet_tone(vec3 albedo) {
	return albedo * (1.0 - WET_DARKEN * dr_probe_wetness());
}

float dr_probe_wet_specular(float dry) {
	return mix(dry, WET_SPECULAR, dr_probe_wetness());
}

float dr_probe_wet_roughness(float dry) {
	return mix(dry, WET_ROUGHNESS, dr_probe_wetness());
}

vec3 dr_probe_streak(vec4 light, vec4 tint, vec3 world, mat4 view) {
	if (light.w <= 0.0) return vec3(0.0);
	vec3 mirror = vec3(light.x, 2.0 * world.y - light.y, light.z);
	vec2 d = (view * vec4(world, 1.0)).xy - (view * vec4(mirror, 1.0)).xy;
	float across = d.x / max(probe_wet.w, 0.01);
	float along = d.y / max(probe_wet.z, 0.01);
	return tint.rgb * light.w * exp(-across * across - along * along);
}

vec3 dr_probe_streaks(vec3 world, mat4 view) {
	vec3 sum = dr_probe_streak(probe_streak_light0, probe_streak_colour0, world, view);
	sum += dr_probe_streak(probe_streak_light1, probe_streak_colour1, world, view);
	sum += dr_probe_streak(probe_streak_light2, probe_streak_colour2, world, view);
	sum += dr_probe_streak(probe_streak_light3, probe_streak_colour3, world, view);
	return sum;
}

// The soft reflection streaks of the pooled lights on a wet, upward-facing
// surface at `world` (an emission term); `up` how much the surface faces up.
vec3 dr_probe_wet_streaks(vec3 world, mat4 view, float up) {
	float wet = dr_probe_wetness() * clamp(up, 0.0, 1.0);
	if (wet <= 0.0) return vec3(0.0);
	return dr_probe_streaks(world, view) * wet;
}

// The streaks calm water mirrors, wet or dry.
vec3 dr_probe_mirror_streaks(vec3 world, mat4 view) {
	if (probe_mirror <= 0.0) return vec3(0.0);
	return dr_probe_streaks(world, view) * probe_mirror;
}

// Rain rings on water at a ground point (0..1).
float dr_probe_rain_rings(vec2 ground, float time) {
	if (probe_wet.y <= 0.0) return 0.0;
	float t = floor(time * RAIN_STEP_FPS) / RAIN_STEP_FPS;
	vec2 cell = floor(ground / RING_CELL);
	float ring = 0.0;
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -1; dx <= 1; dx++) {
			vec2 id = cell + vec2(float(dx), float(dy));
			vec2 centre = (id + vec2(terrain_hash(id * 3.0 + 11.0), terrain_hash(id * 5.0 + 23.0))) * RING_CELL;
			float life = fract(t * RING_RATE + terrain_hash(id * 7.0 + 3.0));
			float d = abs(distance(ground, centre) - life * RING_RADIUS);
			ring = max(ring, (1.0 - smoothstep(0.0, RING_LINE, d)) * (1.0 - life));
		}
	}
	return ring * clamp(probe_wet.y, 0.0, 1.0);
}

// Splashes on the ground at a ground point (0..1): a drop's short bright
// dot per cell and cycle.
float dr_probe_rain_splash(vec2 ground, float time) {
	if (probe_wet.y <= 0.0) return 0.0;
	float t = floor(time * RAIN_STEP_FPS) / RAIN_STEP_FPS;
	vec2 id = floor(ground / SPLASH_CELL);
	vec2 centre = (id + vec2(terrain_hash(id * 3.0 + 5.0), terrain_hash(id * 5.0 + 13.0))) * SPLASH_CELL;
	float life = fract(t * SPLASH_RATE + terrain_hash(id * 7.0 + 1.0));
	if (life > SPLASH_LIFE) return 0.0;
	float d = distance(ground, centre) - life / SPLASH_LIFE * SPLASH_SIZE;
	return (1.0 - smoothstep(0.0, SPLASH_SIZE, abs(d))) * (1.0 - life / SPLASH_LIFE) * clamp(probe_wet.y, 0.0, 1.0);
}

// What rain adds to wet ground (an emission term): the streaks and the
// splashes, on what faces up.
vec3 dr_probe_wet_emission(vec3 albedo, vec3 world, mat4 view, float up, float time) {
	if (probe_wet.x <= 0.0 && probe_wet.y <= 0.0) return vec3(0.0);
	return dr_probe_wet_streaks(world, view, up) + albedo * SPLASH_LIGHT * dr_probe_rain_splash(world.xz, time) * clamp(up, 0.0, 1.0);
}
