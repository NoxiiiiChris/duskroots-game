shader_type spatial;
render_mode unshaded, blend_mul, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled;
// A burn mark on the ground (ults, Documentation/plan/ults.md; user 2026-10-20: the Dragon-Storm's
// impact chars the ground under its glowing cracks and the mark fades after seconds; visual-finish
// §16.5 W7: GL Compatibility has no Decal node, so a box rebuilds the ground under it from the depth
// texture, as the water's depth does, terrain_water_surface.gdshaderinc). The box is a unit cube
// scaled to the mark; a fragment finds the opaque ground behind it, keeps to the box and to faces
// that look up (a figure or a cliff face standing in it is never charred), and multiplies it
// darker in whole terrain texels (TerrainTexel, 32 a metre): a charred core, a scorched ring and
// speckles at its ragged rim. `life` (1 fresh .. 0 gone) dithers it away texel by texel (user
// 2026-10-21: allowed beside the rule of no see-through dithering, nothing turns see-through, the
// mark itself crumbles in whole texels). It goes
// with the cave and home cuts, the depth views and the Riss-Sog by its ground (`piece_foot`).
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float texel = 0.03125;
uniform vec3 piece_foot = vec3(0.0);
// The bands as shares of the radius (the rim ragged by up to RAGGED of it), what each keeps of
// the ground's light, and how much a face must look up to be charred (its normal's y).
const float CORE = 0.38;
const float SCORCH = 0.72;
const float RAGGED = 0.22;
const vec3 CORE_KEEP = vec3(0.16, 0.13, 0.12);
const vec3 SCORCH_KEEP = vec3(0.38, 0.32, 0.29);
const vec3 SPECKLE_KEEP = vec3(0.6, 0.55, 0.52);
const float SPECKLES = 0.45;
const float UP = 0.8;
// How much bigger the rim's noise cells are than a texel.
const float RIM_CELL = 6.0;

#include "res://art/shaders/world/cutaway.gdshaderinc"

float burn_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	if (piece_discards(piece_foot, FRAGCOORD.xy, false)) discard;
	float raw = texture(depth_texture, SCREEN_UV).r;
	// Compatibility: depth in [0, 1], NDC in [-1, 1].
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	vec3 local = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	if (any(greaterThan(abs(local), vec3(0.5)))) discard;
	vec3 normal = normalize(cross(dFdy(world), dFdx(world)));
	if (abs(normal.y) < UP) discard;
	// Whole texels of the ground, and where each lies in the mark (0 middle .. 1 its radius).
	vec2 cell = floor(world.xz / texel);
	vec2 snapped = (cell + 0.5) * texel;
	vec2 centre = (inverse(MODEL_MATRIX) * vec4(snapped.x, world.y, snapped.y, 1.0)).xz;
	float r = length(centre) * 2.0;
	float rim = 1.0 - RAGGED * burn_hash(floor(cell / RIM_CELL));
	if (r > rim) discard;
	float dot_noise = burn_hash(cell);
	// It fades texel by texel.
	if (dot_noise > life) discard;
	vec3 keep = SPECKLE_KEEP;
	if (r < CORE * rim) keep = CORE_KEEP;
	else if (r < SCORCH * rim) keep = SCORCH_KEEP;
	else if (burn_hash(cell + 17.0) > SPECKLES) discard;
	ALBEDO = keep;
}
