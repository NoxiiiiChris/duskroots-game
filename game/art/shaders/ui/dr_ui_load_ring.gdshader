shader_type canvas_item;
render_mode unshaded, blend_mix;
// Rift energy ring round the world planet (user 2026-10-24: no bronze frame,
// a thin teal ring that is itself the load progress, a soft halo, one glint).
// One quad over the orbit's grid of logical pixels: every value is decided
// per logical pixel (floor(UV * grid)), so the ring stays on the planet's
// pixel grid, while the fill still moves smoothly: the pixel at the head of
// the arc takes the fractional share of the progress as its brightness.
// Layers, bottom to top: the planet's halo (stepped bands, wider and brighter
// toward the light), the dim track, the arc's glow, the lit arc (brighter
// toward its head), the phase notches outside the ring, the glint at the
// head. Nothing reads TIME: the script feeds every changing value, so the
// rest state stands still and tests read the same numbers.

uniform float grid = 160.0;
uniform float planet_radius = 50.0;
uniform float ring_radius = 58.0;
// Shown fill, 0..1 (the script eases it toward the load).
uniform float progress = 0.0;
// The glint's angle, clockwise from the top (rad).
uniform float head = 0.0;
// 0..1: the ring reveals itself clockwise from the top; the glint shows at 1.
uniform float birth = 1.0;
// 0..1: the slow swell of halo and track.
uniform float breath = 0.5;
// 0..1: a flash of track, halo and notches that the script lets fade.
uniform float pulse = 0.0;
// Phase borders 0..1 (a notch each); a negative entry is no border.
uniform vec4 borders = vec4(-1.0);
// Unit vector from the planet's centre toward its light (y down).
uniform vec2 light_dir = vec2(-0.7071, -0.7071);
uniform vec4 track_colour : source_color = vec4(0.275, 0.784, 0.729, 0.32);
uniform vec4 arc_colour : source_color = vec4(0.278, 0.749, 0.702, 1.0);
uniform vec4 head_colour : source_color = vec4(0.498, 0.969, 0.902, 1.0);
uniform vec4 glint_colour : source_color = vec4(0.914, 1.0, 0.984, 1.0);
uniform vec4 notch_colour : source_color = vec4(0.435, 0.949, 0.878, 1.0);
uniform vec4 halo_colour : source_color = vec4(0.561, 0.831, 1.0, 1.0);

// Halo: bands of HALO_BAND pixels out to HALO_REACH (lit side) or
// HALO_REACH * HALO_SHADE_REACH (far side); alpha falls band by band.
const float HALO_BAND = 2.0;
const float HALO_REACH = 6.0;
const float HALO_SHADE_REACH = 0.5;
const float HALO_ALPHA = 0.34;
const float HALO_SHADE_ALPHA = 0.35;
// The halo starts this far inside the planet's edge (the planet covers it).
const float HALO_INSET = 1.0;
// The light side is told in this many steps (pixel art: no smooth falloff).
const float LIGHT_STEPS = 3.0;
const float BREATH_SWING = 0.3;
const float PULSE_GAIN = 0.6;
// Ring bands round ring_radius: the 1 px core, the glow 1 px either side.
const float CORE_HALF = 0.5;
const float GLOW_HALF = 1.5;
const float GLOW_ALPHA = 0.3;
// The arc brightens toward its head over TRAIL_RAD, in TRAIL_STEPS steps.
const float TRAIL_RAD = 1.1;
const float TRAIL_STEPS = 3.0;
// Notches: NOTCH_LENGTH pixels outward, starting NOTCH_GAP outside the ring.
const float NOTCH_GAP = 2.0;
const float NOTCH_LENGTH = 2.0;
const float NOTCH_DIM = 0.35;
// Glint: the head pixel, its four neighbours, a cross arm at distance two.
const float GLINT_RIM_ALPHA = 0.85;
const float GLINT_ARM_ALPHA = 0.45;

vec4 over(vec4 below, vec4 above) {
	float alpha = above.a + below.a * (1.0 - above.a);
	if (alpha <= 0.0) return vec4(0.0);
	vec3 rgb = (above.rgb * above.a + below.rgb * below.a * (1.0 - above.a)) / alpha;
	return vec4(rgb, alpha);
}

// Clockwise angle from the top, 0..TAU (y runs down).
float sweep_of(vec2 p) {
	float angle = atan(p.x, -p.y);
	return angle < 0.0 ? angle + TAU : angle;
}

vec2 on_ring(float angle, float radius) {
	return vec2(sin(angle), -cos(angle)) * radius;
}

void fragment() {
	vec2 cell = floor(UV * grid);
	vec2 p = cell + 0.5 - vec2(grid * 0.5);
	float d = length(p);
	float sweep = sweep_of(p);
	bool revealed = sweep <= birth * TAU;
	vec4 colour = vec4(0.0);

	// Halo of the planet's air, lit side wider and brighter.
	float lit = floor((dot(p / max(d, 0.001), light_dir) * 0.5 + 0.5) * LIGHT_STEPS) / (LIGHT_STEPS - 1.0);
	lit = clamp(lit, 0.0, 1.0);
	float reach = HALO_REACH * mix(HALO_SHADE_REACH, 1.0, lit);
	float out_of_planet = d - planet_radius + HALO_INSET;
	if (out_of_planet >= 0.0 && out_of_planet < reach) {
		float band = floor(out_of_planet / HALO_BAND);
		float bands = ceil(reach / HALO_BAND);
		float alpha = HALO_ALPHA * (1.0 - band / bands) * mix(HALO_SHADE_ALPHA, 1.0, lit);
		alpha *= (1.0 - BREATH_SWING + BREATH_SWING * breath) * (1.0 + pulse * PULSE_GAIN) * birth;
		colour = over(colour, vec4(halo_colour.rgb, clamp(alpha, 0.0, 1.0)));
	}

	float away = abs(d - ring_radius);
	if (revealed) {
		// The lit share of this pixel: 1 behind the head, the fraction at it.
		float cell_angle = 1.0 / ring_radius;
		float behind = progress * TAU - sweep;
		float share = clamp(behind / cell_angle + 0.5, 0.0, 1.0);
		if (away < CORE_HALF) {
			float track = track_colour.a * (1.0 - BREATH_SWING + BREATH_SWING * breath + pulse * PULSE_GAIN);
			colour = over(colour, vec4(track_colour.rgb, clamp(track, 0.0, 1.0)));
		}
		if (share > 0.0) {
			float trail = floor((1.0 - clamp(behind / TRAIL_RAD, 0.0, 1.0)) * TRAIL_STEPS) / TRAIL_STEPS;
			vec3 rgb = mix(arc_colour.rgb, head_colour.rgb, trail);
			if (away < CORE_HALF) colour = over(colour, vec4(rgb, share));
			else if (away < GLOW_HALF) colour = over(colour, vec4(rgb, share * GLOW_ALPHA));
		}
		// Phase notches: a short radial line outside the ring at each border.
		for (int index = 0; index < 4; index++) {
			float border = borders[index];
			if (border <= 0.0 || border >= 1.0) continue;
			vec2 outward = on_ring(border * TAU, 1.0);
			float radial = dot(p, outward);
			float side = abs(dot(p, vec2(-outward.y, outward.x)));
			float start = ring_radius + NOTCH_GAP;
			if (side < CORE_HALF && radial >= start && radial < start + NOTCH_LENGTH) {
				float alpha = progress >= border ? 1.0 : NOTCH_DIM * (1.0 + pulse * PULSE_GAIN);
				colour = over(colour, vec4(notch_colour.rgb, clamp(alpha, 0.0, 1.0)));
			}
		}
	}

	// The glint rides at the head, once the ring is whole.
	if (birth >= 1.0) {
		vec2 head_cell = floor(on_ring(head, ring_radius) + vec2(grid * 0.5));
		vec2 offset = abs(cell - head_cell);
		float steps = offset.x + offset.y;
		if (steps < 0.5) colour = over(colour, glint_colour);
		else if (steps < 1.5) colour = over(colour, vec4(head_colour.rgb, GLINT_RIM_ALPHA));
		else if (steps < 2.5 && min(offset.x, offset.y) < 0.5) colour = over(colour, vec4(head_colour.rgb, GLINT_ARM_ALPHA * (0.5 + 0.5 * breath + pulse)));
	}

	COLOR = colour;
}
