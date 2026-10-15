shader_type canvas_item;
// A part of the title scene (TitleScene, user 2026-10-15): pixel art on the
// scene's palette with its mask (red: rune light, green: water, blue: lit
// windows). The runes take the codex's glow, screened on in the rift tint at
// the book's breathing strength, so book and scene pulse as one. The water's
// light streaks run down one art pixel per beat (`flow`): a streak's head
// two steps up the water ramp, the row behind it one step.

uniform sampler2D mask : filter_nearest;
uniform vec2 art_size = vec2(1.0);
uniform vec4 glow_tint : source_color = vec4(0.47, 0.96, 0.88, 1.0);
uniform float glow_strength = 0.3;
uniform float flow = 0.0;

// The water ramp of tools/title_scene/title_scene_parts.py (WATER), dark to light.
const vec3 WATER[4] = vec3[4](vec3(92.0, 60.0, 180.0) / 255.0, vec3(140.0, 96.0, 238.0) / 255.0,
	vec3(196.0, 170.0, 250.0) / 255.0, vec3(246.0, 232.0, 255.0) / 255.0);
// A light streak every STREAK rows of a column, the columns out of step.
const float STREAK = 7.0;
const float COLUMN_SEED = 12.9898;
const float SEED_SCALE = 43758.5453;
const float MASK_ON = 0.5;

int water_step(vec3 colour) {
	int best = 0;
	float near = 1.0e9;
	for (int i = 0; i < 4; i++) {
		vec3 d = colour - WATER[i];
		float far = dot(d, d);
		if (far < near) {
			near = far;
			best = i;
		}
	}
	return best;
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	vec3 marks = texture(mask, UV).rgb;
	if (marks.g > MASK_ON && art.a > 0.5) {
		vec2 pixel = floor(UV * art_size);
		float phase = floor(fract(sin(pixel.x * COLUMN_SEED) * SEED_SCALE) * STREAK);
		float row = mod(pixel.y - flow + phase, STREAK);
		int lift = row < 1.0 ? 2 : (row < 2.0 ? 1 : 0);
		art.rgb = WATER[min(3, water_step(art.rgb) + lift)];
	}
	float lit = step(MASK_ON, marks.r) * glow_strength;
	art.rgb = 1.0 - (1.0 - art.rgb) * (1.0 - glow_tint.rgb * lit);
	COLOR = art;
}
