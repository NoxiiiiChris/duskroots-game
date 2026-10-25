shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
// A projectile's charge drawing in round the hand (spells improvement plan, package 4a, the ring
// variant; user 2026-10-23): a ring facing the camera, `radius` m to its band's middle, `band` m
// wide, counted in whole texels of `texel` m so its edges step like pixel art; its inner half in
// the element's core tone, its outer in its mid tone; opaque, never thinned on a raster. It goes with
// the cave and home cuts, the depth views and the Riss-Sog by the caster's feet (piece_foot).
uniform vec3 core : source_color = vec3(1.0);
uniform vec3 mid : source_color = vec3(0.6);
uniform float radius = 0.3;
uniform float band = 0.05;
uniform float texel = 0.0158;
uniform vec3 piece_foot = vec3(0.0);

#include "res://art/shaders/world/cutaway.gdshaderinc"

varying vec2 local;

void vertex() {
	// Facing the camera wherever it stands (a billboard), its size its mesh's.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	local = VERTEX.xy;
}

void fragment() {
	if (piece_discards(piece_foot, FRAGCOORD.xy, false)) discard;
	vec2 cell = (floor(local / texel) + 0.5) * texel;
	float away = length(cell) - radius;
	float half_band = max(band * 0.5, texel * 0.5);
	if (abs(away) > half_band) discard;
	ALBEDO = away < 0.0 ? core : mid;
}
