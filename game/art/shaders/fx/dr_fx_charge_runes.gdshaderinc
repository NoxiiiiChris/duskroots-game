// A charge's runes at the caster's feet (spells v1, Documentation/plan/spells.md §5; user
// 2026-10-18: every charged spell shows its charge at the feet, five rune segments lighting up in
// turn, the first standing for the least share a release gives, all flashing once it is full).
// Drawn flat on a ground quad (UV over `size` metres), in whole texels of `texel` metres: a ring
// between `inner` and `outer` (m) cut into SEGMENTS with gaps between them, each with a notch in
// its middle and a thin line along its inner edge, the rune's strokes. Segment 0 sits toward the
// top of the screen (the camera looks along -(1, 1, 1)) and they run clockwise. `lit` segments
// glow in the element's tones, the rest show dim; `full` flashes them all on the world's beat.
// Shared by the charge runes (dr_fx_charge_runes) and a spell's impact ring (SpellAimPreview,
// dr_fx_aim_runes_decal, AIM_DECAL): projected onto what lies in its box, as the burn mark is (GL
// Compatibility has no Decal node): the ground's own surface under it rebuilt from the depth
// texture, on whatever faces its box's up axis (a floor, a wall where a spell meets one) and on
// whatever stands up from that face within the box (the grass and cover over the ground, so the aim
// stays readable under cover, user 2026-10-18; Codex 2026-10-24), cut where the surface leaves the
// box (an edge: nothing hangs over it) or falls away below the face (an edge's own face: user
// 2026-10-24: projected right, nothing standing over, no flicker at a wall or an edge). Cover in
// front of the ring hides it as it hides the ground, so a second pass (dr_fx_aim_runes_ghost,
// AIM_GHOST) draws it flat on its face over everything, plainly translucent at GHOST_ALPHA (user
// 2026-10-21: no see-through dithering), only in the sectors whose face SpellAimPreview found
// under them (`sectors_held`: a bit a sector), so past an edge nothing stands over either.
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
#ifdef AIM_GHOST
// The sectors (SECTORS_HELD round the ring, from the face's across axis toward its ahead axis) with
// the face under them, a bit each; the ghost's alpha.
uniform int sectors_held = 65535;
const float SECTORS_HELD = 16.0;
const float GHOST_ALPHA = 0.3;
#endif
#ifdef AIM_DECAL
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
// How far the box reaches below and above the face along its up axis (m): little below (a lower
// step past an edge stays bare), more above (the cover standing on the face).
uniform float below_m = 0.25;
uniform float above_m = 0.8;
// How much a surface must face the box's up axis to wear the ring below its face (its normal
// against it); one standing up from the face (grass, cover) wears it whatever way it faces.
const float DECAL_FACING = 0.7;
#endif

#include "res://art/shaders/world/cutaway.gdshaderinc"

void fragment() {
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, false)) discard;
#ifdef AIM_DECAL
	// The surface behind this pixel (Compatibility: depth in [0, 1], NDC in [-1, 1]), in the box's
	// own space: a unit cube, its up axis the surface's at the impact, scaled `size` across.
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	vec3 local = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	if (any(greaterThan(abs(local), vec3(0.5)))) discard;
	vec3 facing = normalize(cross(dFdy(world), dFdx(world)));
	float rise = (local.y + 0.5) * (below_m + above_m) - below_m;
	if (rise < 0.0 && abs(dot(facing, normalize(MODEL_MATRIX[1].xyz))) < DECAL_FACING) discard;
	vec2 at = ((floor(local.xz * size / texel)) + 0.5) * texel;
#else
	vec2 at = ((floor((UV - 0.5) * size / texel)) + 0.5) * texel;
#endif
#ifdef AIM_GHOST
	// Its sector in the face's own axes (x across, z ahead), as SpellAimPreview probes them.
	vec3 on_face = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	int sector = int(floor(fract(atan(on_face.z, on_face.x) / TAU) * SECTORS_HELD));
	if (((sectors_held >> sector) & 1) == 0) discard;
#endif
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
