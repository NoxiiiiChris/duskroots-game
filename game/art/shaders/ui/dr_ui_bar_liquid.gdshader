shader_type canvas_item;
render_mode unshaded;
// The liquid fill of a bar (user 2026-10-15: "liquid like the vitals,
// performant"): the HUD's experience bar and the loading screen's bar. The
// node's texture is the bar's fill art (bars/v1, one texel per cell); the
// liquid stands in it up to `level` of its width, its front rocking row by
// row, with slow swirls and rising bubbles, all on the world's beat of STEPS
// per second, so the bar never needs a redraw from the CPU. `tint` colours
// the art (the experience bar's neutral silver takes the element's colour),
// `agitation` (0..1, raised by the HUD when the value changes) widens the
// rock, `sparkle` lights single cells like the rift energy's vial.

uniform float level : hint_range(0.0, 1.0, 0.001) = 0.5;
uniform vec4 tint : source_color = vec4(1.0);
uniform float agitation : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float phase = 0.0;
uniform bool sparkle = false;

const float STEPS = 8.0;
// Texels the front rocks at rest and stirred, its pace and its lag per row.
const float REST_ROCK = 0.6;
const float AGITATED_ROCK = 2.0;
const float ROCK_SPEED = 3.1;
const float ROCK_ROW = 0.9;
const float FRONT_LIGHT = 0.35;
// Swirls: where the sum of two slow waves passes SWIRL_LEVEL the liquid lightens.
const vec3 SWIRL_WAVE_A = vec3(0.32, 0.61, 1.6);
const vec3 SWIRL_WAVE_B = vec3(0.13, -0.77, -1.1);
const float SWIRL_LEVEL = 1.3;
const float SWIRL_LIGHT = 1.18;
// Bubbles rise from the bottom row to the top over their own period.
const int BUBBLES = 3;
const float BUBBLE_PERIOD = 1.6;
const float BUBBLE_PERIOD_SPREAD = 1.4;
const float BUBBLE_LIGHT = 0.5;
// Sparkles: a share of the cells, four new ones per second.
const float SPARKLE_RATE = 4.0;
const float SPARKLE_SHARE = 0.985;
const float SPARKLE_LIGHT = 0.6;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 grid = vec2(textureSize(TEXTURE, 0));
	vec2 cell = floor(UV * grid);
	float time = floor(TIME * STEPS) / STEPS;
	// A full or an empty bar stands still.
	float moving = level > 0.0 && level < 1.0 ? 1.0 : 0.0;
	float rock = sin(time * ROCK_SPEED + cell.y * ROCK_ROW + phase) * mix(REST_ROCK, AGITATED_ROCK, agitation) * moving;
	float front = clamp(floor(level * grid.x + rock + 0.5), 0.0, grid.x);
	if (level <= 0.0 || cell.x >= front) {
		discard;
	}
	vec4 art = texelFetch(TEXTURE, ivec2(cell), 0);
	vec3 colour = art.rgb * tint.rgb;
	float swirl = sin(dot(cell, SWIRL_WAVE_A.xy) + time * SWIRL_WAVE_A.z + phase)
		+ sin(dot(cell, SWIRL_WAVE_B.xy) + time * SWIRL_WAVE_B.z);
	if (swirl > SWIRL_LEVEL) {
		colour = min(colour * SWIRL_LIGHT, vec3(1.0));
	}
	for (int index = 0; index < BUBBLES; index++) {
		float bubble = float(index);
		float period = BUBBLE_PERIOD + hash(vec2(bubble, 3.0)) * BUBBLE_PERIOD_SPREAD;
		float offset = hash(vec2(bubble, 7.0)) * period;
		float cycle = floor((time + offset) / period);
		float risen = fract((time + offset) / period);
		float bx = floor(hash(vec2(bubble, cycle + phase)) * max(front - 1.0, 1.0));
		float by = grid.y - 1.0 - floor(risen * grid.y);
		if (cell.x == bx && cell.y == by) {
			colour = mix(colour, vec3(1.0), BUBBLE_LIGHT);
		}
	}
	if (sparkle && hash(cell + floor(time * SPARKLE_RATE) * 1.7) > SPARKLE_SHARE) {
		colour = mix(colour, vec3(1.0), SPARKLE_LIGHT);
	}
	if (cell.x == front - 1.0 && moving > 0.0) {
		colour = mix(colour, vec3(1.0), FRONT_LIGHT);
	}
	COLOR = vec4(colour, art.a * tint.a);
}
