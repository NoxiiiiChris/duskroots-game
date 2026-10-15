shader_type canvas_item;
render_mode unshaded;
// A vial of the player HUD (user 2026-10-11; liquid B "lively" of
// 2026-10-14): a round glass of GRID x GRID texels filled to `level`. The
// liquid stands in stepped tone bands with a 2x2 dither by depth and side,
// its top surface seen as an ellipse between its back and front edge, slow
// swirls and rising bubbles, all on the HUD's beat of STEPS per second; the
// glass has a gleam arc and stripe at the top left and a shaded rim at the
// bottom right. `kind` sets the vital's temper: health slower and thicker
// (wide bubbles), rift energy sparkles, stamina foams. The vital's symbol is
// an etching in the glass: its dark outline stays, its light parts are a
// white veil, the rest shows the liquid. `agitation` (0..1) is raised by
// the HUD when the amount changes or the body moves and decays there.

uniform vec4 liquid : source_color = vec4(0.85, 0.23, 0.33, 1.0);
uniform float level : hint_range(0.0, 1.0, 0.001) = 0.8;
uniform float agitation : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float phase = 0.0;
// 1 while the amount is low: the liquid flashes on the world's beat.
uniform float low : hint_range(0.0, 1.0, 1.0) = 0.0;
// 0 health, 1 rift energy, 2 stamina.
uniform int kind : hint_range(0, 2) = 0;
// The vital's symbol (texels at one per cell), centred in the glass; none
// is etched while has_symbol is off.
uniform sampler2D symbol : filter_nearest, repeat_disable;
uniform bool has_symbol = false;

const float GRID = 48.0;
const float STEPS = 8.0;
// The pace of each kind's motion: health, rift energy, stamina.
const vec3 KIND_SPEED = vec3(0.75, 1.0, 1.35);
// Texels the surface tilts at rest and at full agitation, and ripples.
const float REST_TILT = 1.0;
const float AGITATED_TILT = 5.0;
const float REST_RIPPLE = 0.6;
const float AGITATED_RIPPLE = 1.6;
const float TILT_SPEED = 2.6;
const float RIPPLE_SPEED = 5.2;
const float RIPPLE_WAVE = 0.35;
// The top surface: its depth at rest and stirred (texels at the middle,
// none at the rim), its back edge's own wave.
const float REST_DEPTH = 2.0;
const float AGITATED_DEPTH = 4.0;
const float BACK_TILT = 0.5;
const float BACK_SPEED = 4.1;
const float BACK_WAVE = 0.5;
const float BACK_RIPPLE = 0.6;
const float SURFACE_SHADE = 1.22;
const float BACK_LIGHT = 0.5;
// The empty glass: a dark trace of the liquid.
const float EMPTY_SHADE = 0.14;
const vec3 EMPTY_TINT = vec3(0.02, 0.02, 0.04);
// The body: tone bands darker by depth (over DEPTH_ROWS) and to the right.
const float TONE_STEPS = 5.0;
const float DEPTH_DARKEN = 0.5;
const float DEPTH_ROWS = 30.0;
const float SIDE_DARKEN = 0.2;
const float TONE_MIN = 0.4;
const float TONE_MAX = 1.1;
const float FRONT_SHADE = 1.5;
// Swirls: where the sum of two slow waves passes SWIRL_LEVEL the liquid lightens.
const vec4 SWIRL_WAVE_A = vec4(0.32, 0.21, 1.6, 0.0);
const vec4 SWIRL_WAVE_B = vec4(0.13, -0.27, -1.1, 0.0);
const float SWIRL_LEVEL = 1.3;
const float SWIRL_LIGHT = 1.22;
// Bubbles rise from BUBBLE_FLOOR to the surface over their own period.
const int BUBBLES = 5;
const float BUBBLE_PERIOD = 2.0;
const float BUBBLE_PERIOD_SPREAD = 1.8;
const float BUBBLE_LEFT = 9.0;
const float BUBBLE_SPAN = 30.0;
const float BUBBLE_FLOOR = 46.0;
const float BUBBLE_LIGHT = 0.55;
// Rift energy sparkles: a share of the cells, four new ones per second.
const float SPARKLE_RATE = 4.0;
const float SPARKLE_SHARE = 0.988;
const float SPARKLE_LIGHT = 0.7;
// Stamina foams: rows of foam under its front.
const float FOAM_ROWS = 2.0;
const float FOAM_LIGHT = 0.45;
// The glass: the gleam arc (radius in texels, angle in radians, y down),
// the gleam stripe (column and rows) and the shaded rim.
const vec2 GLEAM_RADII = vec2(16.5, 18.3);
const vec2 GLEAM_ANGLES = vec2(-2.7, -1.95);
const float GLEAM_LIGHT = 0.5;
const vec3 STRIPE = vec3(13.0, 13.0, 22.0);
const float STRIPE_LIGHT = 0.3;
const float RIM_RADIUS = 18.6;
const vec2 RIM_ANGLES = vec2(0.25, 1.85);
const float RIM_SHADE = 0.72;
// The etching: a symbol texel darker than OUTLINE_LUMA stays as it is, one
// lighter than VEIL_LUMA is a white veil of VEIL_ALPHA, the rest is clear.
const float OUTLINE_LUMA = 0.3;
const float VEIL_LUMA = 0.72;
const float VEIL_ALPHA = 0.431;
const float SOLID_ALPHA = 0.5;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);
const float LOW_FLASH = 0.22;
const float LOW_BEATS = 2.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// The 2x2 Bayer threshold of a cell (0..1).
float bayer(vec2 cell) {
	vec2 m = mod(cell, 2.0);
	return (mod(m.x * 2.0 + m.y * 3.0, 4.0) + 0.5) / 4.0;
}

vec3 body(vec2 cell, float x, float front, float time, float speed) {
	float depth = cell.y - front;
	float shade = 1.0 - DEPTH_DARKEN * clamp(depth / DEPTH_ROWS, 0.0, 1.0) - SIDE_DARKEN * x;
	float tone = floor(shade * TONE_STEPS + bayer(cell) - 0.5) / TONE_STEPS;
	vec3 colour = liquid.rgb * clamp(tone, TONE_MIN, TONE_MAX);
	float swirl = sin(dot(cell, SWIRL_WAVE_A.xy) + time * SWIRL_WAVE_A.z * speed)
		+ sin(dot(cell, SWIRL_WAVE_B.xy) + time * SWIRL_WAVE_B.z * speed);
	if (swirl > SWIRL_LEVEL) {
		colour = min(colour * SWIRL_LIGHT, vec3(1.0));
	}
	float kind_id = float(kind);
	for (int index = 0; index < BUBBLES; index++) {
		float bubble = float(index);
		float period = BUBBLE_PERIOD + hash(vec2(bubble, kind_id)) * BUBBLE_PERIOD_SPREAD;
		float offset = hash(vec2(bubble, 7.0)) * period;
		float cycle = floor((time + offset) / period);
		float risen = fract((time + offset) / period);
		float bx = BUBBLE_LEFT + floor(hash(vec2(bubble, cycle + kind_id * 13.0)) * BUBBLE_SPAN);
		float by = floor(BUBBLE_FLOOR - risen * (BUBBLE_FLOOR - front));
		// Health's bubbles are thick: two cells wide.
		bool hit = cell.y == by && (cell.x == bx || (kind == 0 && cell.x == bx + 1.0));
		if (hit && by > front + 1.0) {
			colour = mix(colour, vec3(1.0), BUBBLE_LIGHT);
		}
	}
	if (kind == 1 && hash(cell + floor(time * SPARKLE_RATE) * 1.7) > SPARKLE_SHARE) {
		colour = mix(colour, vec3(1.0), SPARKLE_LIGHT);
	}
	if (depth < 1.0) {
		colour = min(liquid.rgb * FRONT_SHADE, vec3(1.0));
	}
	if (kind == 2 && depth < FOAM_ROWS) {
		colour = mix(liquid.rgb, vec3(1.0), FOAM_LIGHT);
	}
	return mix(colour, vec3(1.0), low * LOW_FLASH * step(0.5, fract(TIME * LOW_BEATS)));
}

void fragment() {
	vec2 cell = floor(UV * GRID);
	vec2 from_centre = (cell + 0.5) / GRID - 0.5;
	float r2 = dot(from_centre, from_centre);
	if (r2 > 0.25) {
		discard;
	}
	float speed = kind == 0 ? KIND_SPEED.x : (kind == 1 ? KIND_SPEED.y : KIND_SPEED.z);
	float time = floor(TIME * STEPS) / STEPS;
	float x = (cell.x - GRID * 0.5 + 0.5) / (GRID * 0.5);
	float tilt = sin(time * TILT_SPEED * speed + phase) * mix(REST_TILT, AGITATED_TILT, agitation);
	float ripple = sin(time * RIPPLE_SPEED * speed + cell.x * RIPPLE_WAVE + phase * 2.0) * mix(REST_RIPPLE, AGITATED_RIPPLE, agitation);
	float rest = (1.0 - level) * GRID;
	float front = floor(rest + tilt * x + ripple + 0.5);
	float surface_depth = mix(REST_DEPTH, AGITATED_DEPTH, agitation) * sqrt(max(0.0, 1.0 - x * x));
	float back = floor(rest - tilt * x * BACK_TILT - surface_depth
		+ sin(time * BACK_SPEED * speed + cell.x * BACK_WAVE + phase) * BACK_RIPPLE * (0.5 + agitation) + 0.5);
	vec3 colour = liquid.rgb * EMPTY_SHADE + EMPTY_TINT;
	if (level > 0.0 && cell.y >= back && cell.y < front) {
		colour = cell.y == back ? mix(liquid.rgb, vec3(1.0), BACK_LIGHT) : min(liquid.rgb * SURFACE_SHADE, vec3(1.0));
	}
	if (level > 0.0 && cell.y >= front) {
		colour = body(cell, x, front, time, speed);
	}
	// The glass: gleam top left, shade bottom right (angles with y down).
	float angle = atan(from_centre.y, from_centre.x);
	float radius = sqrt(r2) * GRID;
	if (radius > GLEAM_RADII.x && radius < GLEAM_RADII.y && angle > GLEAM_ANGLES.x && angle < GLEAM_ANGLES.y) {
		colour = mix(colour, vec3(1.0), GLEAM_LIGHT);
	}
	if (cell.x == STRIPE.x && cell.y >= STRIPE.y && cell.y <= STRIPE.z) {
		colour = mix(colour, vec3(1.0), STRIPE_LIGHT);
	}
	if (radius > RIM_RADIUS && angle > RIM_ANGLES.x && angle < RIM_ANGLES.y) {
		colour *= RIM_SHADE;
	}
	// The etching, one symbol texel per cell, centred on whole cells.
	if (has_symbol) {
		ivec2 extent = textureSize(symbol, 0);
		ivec2 texel = ivec2(cell) - (ivec2(int(GRID)) - extent) / 2;
		if (all(greaterThanEqual(texel, ivec2(0))) && all(lessThan(texel, extent))) {
			vec4 mark = texelFetch(symbol, texel, 0);
			float luma = dot(mark.rgb, LUMA);
			if (mark.a >= SOLID_ALPHA && luma < OUTLINE_LUMA) {
				colour = mark.rgb;
			} else if (mark.a >= SOLID_ALPHA && luma > VEIL_LUMA) {
				colour = mix(colour, vec3(1.0), VEIL_ALPHA);
			}
		}
	}
	COLOR = vec4(colour, 1.0);
}
