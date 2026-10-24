// Edge cues (W3, the user's pick of 2026-10-23 from captures): a terrace
// edge whose wall faces away from the camera hides that wall behind its own
// top, so the top and the lower ground beyond it meet on screen with
// nothing between them (user 2026-10-23: such edges read as ground that
// goes on). terrain_top.gdshader and terrain_material_top.gdshader draw all
// three cues:
//   1. Foot shadow: a two-step shadow band on the lower ground right behind
//      such an edge, where the ground shows again past the top. A point
//      looks toward the camera through terrain_edge_heights (the floors'
//      levels, TerrainEdgeHeights) and is shaded while a rise of
//      foot_shadow_min_drop or more would still hide it from a view
//      foot_shadow_metres further back. Ground the cutaway hides (a tunnel's
//      roof over its open window, a cave's rock above its cut, the near wall
//      of the depth view) shades nothing. It reaches walls up to about
//      (EDGE_CUE_SHADOW_STEPS * foot_shadow_step - foot_shadow_metres) *
//      EDGE_CUE_VIEW_SLOPE high (3.1 m). Every shader that includes this
//      includes cutaway.gdshaderinc before it.
//   2. Strong rim: the outline and lip grow wider and stronger on rims whose
//      drop faces away from the camera (the shader's own rim stays on rims
//      facing it, where the wall shows), and single 0.25 m steps draw a
//      softer one.
//   3. Height tint: ground above the camera's focus (the player) lighter,
//      below it darker, tint_per_step per tint_step_metres, at most
//      tint_max_steps; it follows the focus as the camera eases after it.

// The fixed view (App.CAMERA_OFFSET (22, 22, 22), as terrain_texel's grid):
// toward the camera on the ground, and the view's fall per metre of ground
// (tan 35.26 deg).
const vec2 EDGE_CUE_TOWARD_CAMERA = vec2(0.70710678);
const float EDGE_CUE_VIEW_SLOPE = 0.70710678;
// Height map texels: level + LEVEL_BIAS (TerrainPresenter) in 0.25 m steps.
const float EDGE_CUE_LEVEL_BIAS = 64.0;
const float EDGE_CUE_STEP = 0.25;
const int EDGE_CUE_SHADOW_STEPS = 24;
// Two edge distances closer than this are the same rim.
const float EDGE_CUE_SAME_RIM = 0.02;

// The floors' levels in chunk squares wrapped round the world
// (TerrainEdgeHeights), terrain_edge_texels texels a metre; 0 while no
// world filled it.
global uniform sampler2D terrain_edge_heights : filter_linear, repeat_enable;
global uniform float terrain_edge_texels;

uniform float foot_shadow_metres = 0.45;
uniform float foot_shadow_core = 0.2;
uniform float foot_shadow_shade = 0.38;
uniform float foot_shadow_min_drop = 0.5;
uniform float foot_shadow_step = 0.2;

uniform float far_outline_metres = 0.14;
uniform float far_lip_metres = 0.26;
uniform float far_outline_dark = 0.36;
uniform float far_lip_light = 1.24;
uniform float step_outline_dark = 0.7;
uniform float step_lip_light = 1.1;

uniform float tint_per_step = 0.04;
uniform float tint_step_metres = 0.5;
uniform float tint_max_steps = 3.0;
// The camera's height above its focus (App.CAMERA_OFFSET.y).
uniform float tint_camera_rise = 22.0;

// How far (m along the view) the point at `p`, height `y`, lies past the
// ground a rise toward the camera hides; 1e6 where none rises. A rise counts
// only where the cutaway keeps its top (frag: FRAGCOORD.xy).
float edge_cue_hidden_by(vec2 p, float y, vec2 frag) {
	if (terrain_edge_texels <= 0.0) return 1e6;
	vec2 size = vec2(textureSize(terrain_edge_heights, 0));
	float least = 1e6;
	for (int k = 1; k <= EDGE_CUE_SHADOW_STEPS; k++) {
		float s = float(k) * foot_shadow_step;
		vec2 q = p + EDGE_CUE_TOWARD_CAMERA * s;
		float top = (texture(terrain_edge_heights, q * terrain_edge_texels / size).r * 255.0 - EDGE_CUE_LEVEL_BIAS) * EDGE_CUE_STEP;
		float rise = top - y;
		if (rise >= foot_shadow_min_drop && !cutaway_discards(vec3(q.x, top, q.y), frag)) least = min(least, s - rise / EDGE_CUE_VIEW_SLOPE);
	}
	return least;
}

// The foot shadow's factor at ground point `p`, height `y` (frag:
// FRAGCOORD.xy): two steps like the contact shade.
float edge_cue_foot_shadow(vec2 p, float y, vec2 frag) {
	float past = edge_cue_hidden_by(p, y, frag);
	if (past < foot_shadow_core) return 1.0 - foot_shadow_shade;
	if (past < foot_shadow_metres) return 1.0 - foot_shadow_shade * 0.5;
	return 1.0;
}

// How far a rim's drop faces away from the camera (0 toward or across, 1
// straight away), from the screen derivatives of the distance to it at
// ground point `ground`. Call it before any discard: derivatives need the
// whole pixel quad.
float edge_cue_far_share(float distance, vec2 ground) {
	vec2 dx = dFdx(ground);
	vec2 dy = dFdy(ground);
	float det = dx.x * dy.y - dx.y * dy.x;
	if (abs(det) < 1e-12) return 0.0;
	float ex = dFdx(distance);
	float ey = dFdy(distance);
	vec2 rising = vec2(ex * dy.y - ey * dx.y, ey * dx.x - ex * dy.x) / det;
	if (dot(rising, rising) < 1e-8) return 0.0;
	// The rim lies against the distance's rise.
	return clamp(dot(normalize(-rising), -EDGE_CUE_TOWARD_CAMERA), 0.0, 1.0);
}

// The strong rim's outline/lip factor: `real_edge` the distance to a drop of
// 0.5 m or more, `step_edge` to the top's own drop (a single step too),
// `far` from edge_cue_far_share, `near_*` the shader's own rim, distances
// snapped to `texels` per metre.
float edge_cue_rim(float real_edge, float step_edge, float far, float texels,
		float near_outline, float near_lip, float near_dark, float near_light) {
	bool step_only = step_edge < real_edge - EDGE_CUE_SAME_RIM;
	float edge = floor(min(real_edge, step_edge) * texels + 0.5) / texels;
	if (edge < mix(near_outline, far_outline_metres, far)) return step_only ? step_outline_dark : mix(near_dark, far_outline_dark, far);
	if (edge < mix(near_lip, far_lip_metres, far)) return step_only ? step_lip_light : mix(near_light, far_lip_light, far);
	return 1.0;
}

// The height tint's factor for ground at `height` under a camera at `camera_y`.
float edge_cue_tint(float height, float camera_y) {
	float steps = (height - (camera_y - tint_camera_rise)) / tint_step_metres;
	return 1.0 + clamp(steps, -tint_max_steps, tint_max_steps) * tint_per_step;
}
