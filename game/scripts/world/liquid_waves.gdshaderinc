// The waves bodies stir up on the water (W0 "reactive water", user
// 2026-10-24): LiquidWake keeps a few wave sources (LiquidRipples) and hands
// them over as the global texture `liquid_waves`, one source in two texels:
//   ring (kind 0): (x, z, start s, amplitude m), (wavelength m, 0, 0, 0)
//   body (kind 1): (x, z, radius m, 0),          (0, 1, moving 0/1, 0)
// A ring runs out from where it began at LIQUID_WAVE_SPEED, a short train of
// crests that fades with its age and its spread, so the waves of several
// bodies overlap and run out where the water ends (only water draws them).
// A body standing in the water is drawn its waterline: a foam rim round it,
// in a current a pile-up in front of it and, while it moves, a wake's two
// arms downstream;
// where the water cuts its figure, the edge laps and foams within
// LIQUID_CONTACT_REACH of it (terrain_water_surface water_contact).
// `liquid_waves_now` is the sources' clock (s); everything steps at
// LIQUID_WAVE_FPS. Read by the one water surface (terrain_water_surface),
// the floating leaves and the water plants. Presentation only.

global uniform sampler2D liquid_waves : filter_nearest, repeat_disable;
global uniform float liquid_waves_now;

const int LIQUID_WAVE_SOURCES = 32;          // LiquidRipples.RINGS + LiquidRipples.BODIES
const float LIQUID_WAVE_FPS = 8.0;
const float LIQUID_WAVE_SPEED = 0.8;         // m/s a crest runs out
const float LIQUID_WAVE_LIFE = 3.0;          // s (LiquidRipples.RING_LIFE)
const float LIQUID_WAVE_CRESTS = 2.0;        // crests in a ring's train
const float LIQUID_WAVE_SPREAD = 0.6;        // m: the train weakens with its radius beyond this
// The waterline: rim width (m), how much it breathes (share of the radius)
// and how fast (rad/s), and in a current the pile-up's radius (share) and
// the share of the radius behind the body's middle where it starts, the
// wake arms' half angle (rad, as LiquidWake.ARM_ANGLE), their length (m per
// unit of current), dash length (m) and the dashes' share at the body
// (thinning out to LIQUID_ARM_TAIL at the arms' end).
const float LIQUID_RIM_WIDTH = 0.045;
const float LIQUID_RIM_BREATH = 0.12;
const float LIQUID_RIM_PACE = 3.0;
const float LIQUID_PILE_RADIUS = 1.35;
const float LIQUID_PILE_FRONT = 0.3;
const float LIQUID_ARM_ANGLE = 0.36;
const float LIQUID_ARM_LENGTH = 1.6;
const float LIQUID_ARM_DASH = 0.22;
const float LIQUID_ARM_DUTY = 0.6;
const float LIQUID_ARM_TAIL = 0.2;
const float LIQUID_MIN_WAVELENGTH = 0.05;
// How far round a body (shares of its waterline radius) the water's cut on
// its figure laps and foams: the card stands in front of its feet and is
// wider than its waterline.
const float LIQUID_CONTACT_REACH = 6.0;

float liquid_waves_time() {
	return floor(liquid_waves_now * LIQUID_WAVE_FPS) / LIQUID_WAVE_FPS;
}

// A body's own phase (rad) from where it stands: its rim breathes and its
// cut laps out of step with the others'.
float liquid_body_phase(vec2 at) {
	return at.x * 1.7 + at.y * 1.3;
}

// A ring source's crest train at ground point `p` at time `now`: its
// height (x) and d(height)/d(radius) (y) times the fade; z its radius (0:
// the point lies outside the train or the slot holds no ring).
vec3 liquid_ring(vec4 a, vec4 b, vec2 p, float now) {
	if (b.y > 0.5 || a.w <= 0.0) return vec3(0.0);
	float age = now - a.z;
	if (age < 0.0 || age > LIQUID_WAVE_LIFE) return vec3(0.0);
	float r = length(p - a.xy);
	float behind = age * LIQUID_WAVE_SPEED - r;
	float wavelength = max(b.x, LIQUID_MIN_WAVELENGTH);
	if (behind < 0.0 || behind > LIQUID_WAVE_CRESTS * wavelength || r < 1e-3) return vec3(0.0);
	float fade = (1.0 - age / LIQUID_WAVE_LIFE) / sqrt(1.0 + r / LIQUID_WAVE_SPREAD);
	float k = 6.28318531 / wavelength;
	// the radius grows away from the source: d(behind)/d(radius) is -1
	return vec3(a.w * sin(k * behind) * fade, -a.w * k * cos(k * behind) * fade, r);
}

// The slope (along x and z) the rings give the water at ground point `p`.
vec2 liquid_wave_slope(vec2 p) {
	float now = liquid_waves_time();
	vec2 slope = vec2(0.0);
	for (int i = 0; i < LIQUID_WAVE_SOURCES; i++) {
		vec4 a = texelFetch(liquid_waves, ivec2(i * 2, 0), 0);
		vec3 ring = liquid_ring(a, texelFetch(liquid_waves, ivec2(i * 2 + 1, 0), 0), p, now);
		if (ring.z > 0.0) slope += (p - a.xy) / ring.z * ring.y;
	}
	return slope;
}

// How far (m) the rings lift the water at `p` (what floats on it bobs).
float liquid_wave_height(vec2 p) {
	float now = liquid_waves_time();
	float height = 0.0;
	for (int i = 0; i < LIQUID_WAVE_SOURCES; i++) {
		height += liquid_ring(texelFetch(liquid_waves, ivec2(i * 2, 0), 0), texelFetch(liquid_waves, ivec2(i * 2 + 1, 0), 0), p, now).x;
	}
	return height;
}

// Whether ground point `p` lies on a body's waterline; `current` the water's
// drawn flow there (direction times strength 0..1, zero in still water).
bool liquid_waterline(vec2 p, vec2 current) {
	float now = liquid_waves_time();
	float flow = length(current);
	vec2 down = flow > 0.0 ? current / flow : vec2(0.0);
	for (int i = 0; i < LIQUID_WAVE_SOURCES; i++) {
		vec4 b = texelFetch(liquid_waves, ivec2(i * 2 + 1, 0), 0);
		if (b.y < 0.5) continue;
		vec4 a = texelFetch(liquid_waves, ivec2(i * 2, 0), 0);
		if (a.z <= 0.0) continue;
		vec2 d = p - a.xy;
		float r = length(d);
		float breath = 1.0 + LIQUID_RIM_BREATH * sin(now * LIQUID_RIM_PACE + liquid_body_phase(a.xy));
		if (abs(r - a.z * breath) < LIQUID_RIM_WIDTH) return true;
		if (flow <= 0.0) continue;
		float along = dot(d, down);
		float across = dot(d, vec2(-down.y, down.x));
		// the pile-up in front of the body, against the current
		if (along < -LIQUID_PILE_FRONT * a.z && abs(r - a.z * LIQUID_PILE_RADIUS) < LIQUID_RIM_WIDTH) return true;
		// the wake's two arms trailing downstream, in dashes drifting with it,
		// only while the body moves (user 2026-10-26: treading water in a
		// current shows its rim and pile-up alone)
		if (b.z < 0.5) continue;
		float reach = LIQUID_ARM_LENGTH * flow;
		if (along > 0.0 && along < reach) {
			float arm = abs(abs(across) - (a.z + along * tan(LIQUID_ARM_ANGLE)));
			float duty = mix(LIQUID_ARM_DUTY, LIQUID_ARM_TAIL, along / reach);
			if (arm < LIQUID_RIM_WIDTH && fract((along - now * flow) / LIQUID_ARM_DASH) < duty) return true;
		}
	}
	return false;
}

// The body within whose contact reach ground point `p` lies: its x, z and 1,
// or zero when it lies near none.
vec3 liquid_contact_body(vec2 p) {
	for (int i = 0; i < LIQUID_WAVE_SOURCES; i++) {
		vec4 b = texelFetch(liquid_waves, ivec2(i * 2 + 1, 0), 0);
		if (b.y < 0.5) continue;
		vec4 a = texelFetch(liquid_waves, ivec2(i * 2, 0), 0);
		if (a.z > 0.0 && length(p - a.xy) < a.z * LIQUID_CONTACT_REACH) return vec3(a.xy, 1.0);
	}
	return vec3(0.0);
}
