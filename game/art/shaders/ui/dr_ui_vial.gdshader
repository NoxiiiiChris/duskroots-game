shader_type canvas_item;
render_mode unshaded;
// A vial of the player HUD (user 2026-10-11): a round glass of GRID x GRID
// texels filled to `level`, its surface rocking and rippling in steps like
// liquid in a carried vessel. `agitation` (0..1) is raised by the HUD when
// the amount changes or the body moves and decays there.

uniform vec4 liquid : source_color = vec4(0.85, 0.23, 0.33, 1.0);
uniform float level : hint_range(0.0, 1.0, 0.001) = 0.8;
uniform float agitation : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float phase = 0.0;
// 1 while the amount is low: the liquid flashes on the world's beat.
uniform float low : hint_range(0.0, 1.0, 1.0) = 0.0;

const float GRID = 48.0;
// Steps per second of the surface (the HUD's stepped motion).
const float STEPS = 8.0;
// Texels the surface tilts at rest and at full agitation, and ripples.
const float REST_TILT = 1.0;
const float AGITATED_TILT = 5.0;
const float REST_RIPPLE = 0.6;
const float AGITATED_RIPPLE = 1.6;
const float TILT_SPEED = 2.6;
const float RIPPLE_SPEED = 5.2;
const float RIPPLE_WAVE = 0.35;
// Rows of the bright surface line and of the darker ground of the glass.
const float SURFACE_ROWS = 2.0;
const float DEEP_ROW = 40.0;
const float EMPTY_SHADE = 0.2;
const float SURFACE_SHADE = 1.4;
const float DEEP_SHADE = 0.75;
const float LOW_FLASH = 0.22;
const float LOW_BEATS = 2.0;

void fragment() {
	vec2 cell = floor(UV * GRID);
	vec2 from_centre = (cell + 0.5) / GRID - 0.5;
	if (dot(from_centre, from_centre) > 0.25) {
		discard;
	}
	float time = floor(TIME * STEPS) / STEPS;
	float tilt = sin(time * TILT_SPEED + phase) * mix(REST_TILT, AGITATED_TILT, agitation);
	float ripple = sin(time * RIPPLE_SPEED + cell.x * RIPPLE_WAVE + phase * 2.0) * mix(REST_RIPPLE, AGITATED_RIPPLE, agitation);
	float surface = round((1.0 - level) * GRID + tilt * (cell.x - GRID * 0.5 + 0.5) / (GRID * 0.5) + ripple);
	vec3 colour = liquid.rgb * EMPTY_SHADE;
	if (level > 0.0 && cell.y >= surface) {
		colour = liquid.rgb;
		if (cell.y - surface < SURFACE_ROWS) {
			colour = min(liquid.rgb * SURFACE_SHADE, vec3(1.0));
		} else if (cell.y >= DEEP_ROW) {
			colour = liquid.rgb * DEEP_SHADE;
		}
		colour = mix(colour, vec3(1.0), low * LOW_FLASH * step(0.5, fract(TIME * LOW_BEATS)));
	}
	COLOR = vec4(colour, 1.0);
}
