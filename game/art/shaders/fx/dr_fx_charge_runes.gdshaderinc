// A charge's runes at the caster's feet (spells v1, Documentation/plan/spells.md §5; user
// 2026-10-18: every charged spell shows its charge at the feet, five rune segments lighting up in
// turn, the first standing for the least share a release gives, all flashing once it is full).
// Drawn flat on a ground quad (UV over `size` metres), in whole texels of `texel` metres: a ring
// between `inner` and `outer` (m) cut into SEGMENTS with gaps between them, each with a notch in
// its middle and a thin line along its inner edge, the rune's strokes. Segment 0 sits toward the
// top of the screen (the camera looks along -(1, 1, 1)) and they run clockwise. `lit` segments
// glow in the element's tones, the rest show dim; `full` flashes them all on the world's beat.
// Shared by the charge runes (dr_fx_charge_runes) and a spell's impact ring (SpellAimPreview), whose
// second pass (dr_fx_aim_runes_ghost, AIM_GHOST) draws it thinly over what covers it (grass, cover;
// user 2026-10-18: the aim must stay readable under ground cover): every other 2x2 texel block, at
// GHOST_ALPHA.
uniform vec3 core : source_color = vec3(0.86, 1.0, 0.96);
uniform vec3 mid : source_color = vec3(0.33, 0.86, 0.80);
uniform vec3 edge : source_color = vec3(0.10, 0.36, 0.48);
uniform float size = 1.6;
uniform float inner = 0.5;
uniform float outer = 0.72;
uniform float texel = 0.0158;
uniform float lit = 0.0;
uniform float full = 0.0;
uniform float beat_hz = 10.0;
const float SEGMENTS = 5.0;
// The gap between two segments and the notch in a segment's middle (shares of a segment), the
// notch's depth (share of the band from outside), the inner stroke (texels), a dim segment's
// alpha.
const float GAP = 0.08;
const float NOTCH = 0.05;
const float NOTCH_DEPTH = 0.5;
const float STROKE_TEXELS = 1.0;
const float DIM_ALPHA = 0.35;
// A dim segment's inner stroke, a lit segment's outer share drawn in the heart's tone.
const float DIM_STROKE_ALPHA = 0.5;
const float HEART_BAND = 0.34;
// The top of the screen and its right on the ground (x, z).
const vec2 SCREEN_TOP = vec2(-0.70710678, -0.70710678);
const vec2 SCREEN_RIGHT = vec2(0.70710678, -0.70710678);
// The ghost pass: its alpha and the texel blocks of its checker.
const float GHOST_ALPHA = 0.45;
const float GHOST_BLOCK_TEXELS = 2.0;

#include "res://art/shaders/world/cutaway.gdshaderinc"

void fragment() {
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, false)) discard;
	vec2 at = ((floor((UV - 0.5) * size / texel)) + 0.5) * texel;
	float r = length(at);
	if (r < inner || r > outer) discard;
	float turn = atan(dot(at, SCREEN_RIGHT), dot(at, SCREEN_TOP));
	float around = fract(turn / TAU) * SEGMENTS;
	float segment = floor(around);
	float within = fract(around);
	if (within < GAP * 0.5 || within > 1.0 - GAP * 0.5) discard;
	float band = (outer - r) / (outer - inner);
	if (abs(within - 0.5) < NOTCH * 0.5 && band < NOTCH_DEPTH) discard;
	bool stroke = r - inner < STROKE_TEXELS * texel;
	bool on = segment < lit;
#ifdef AIM_GHOST
	vec2 block = floor(at / (texel * GHOST_BLOCK_TEXELS));
	if (mod(block.x + block.y, 2.0) > 0.5) discard;
#endif
	if (full > 0.5) {
		bool bright = mod(floor(TIME * beat_hz), 2.0) < 1.0;
		ALBEDO = bright ? core : mid;
		ALPHA = 1.0;
	} else if (on) {
		ALBEDO = stroke || band < HEART_BAND ? core : mid;
		ALPHA = 1.0;
	} else {
		ALBEDO = edge;
		ALPHA = stroke ? DIM_STROKE_ALPHA : DIM_ALPHA;
	}
#ifdef AIM_GHOST
	ALPHA *= GHOST_ALPHA;
#endif
}
