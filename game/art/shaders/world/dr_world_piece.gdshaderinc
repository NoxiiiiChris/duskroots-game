// A4.8 world pieces (user 2026-10-16: everything drawn in the world goes with
// the cave view and the Riss-Sog): the look a StandardMaterial3D or a
// sprite's own material gave a small thing standing in the world (a rift
// remnant's shards and rune, a cave find's shards, a prop's decal, nest or
// lying quad, the Hohlspinne's thread), plus the cut of cutaway.gdshaderinc
// (piece_discards at the node's place: the piece goes as one).
// dr_world_piece.gdshader draws it unshaded, dr_world_piece_lit.gdshader lit
// like a default StandardMaterial3D. WorldPieces builds the materials.
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform sampler2D texture_albedo : source_color, filter_nearest, repeat_disable, hint_default_white;
uniform vec4 albedo : source_color = vec4(1.0);
// An atlas region: the texture's part the quad shows (StandardMaterial3D's uv1).
uniform vec2 uv1_scale = vec2(1.0);
uniform vec2 uv1_offset = vec2(0.0);
// Faces the camera, keeping its scale (a Sprite3D's BILLBOARD_ENABLED).
uniform bool billboard = false;
// A sprite's modulate comes as an sRGB vertex colour.
uniform bool vertex_colour = false;
// Only the Riss-Sog: the piece is part of a creature, whose cut is its
// root's (CutawayPieces).
uniform bool sog_only = false;

void vertex() {
	if (vertex_colour && !OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
	UV = UV * uv1_scale + uv1_offset;
	if (billboard) {
		// The main camera's axes, in the shadow passes too (material.cpp).
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1], MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
				vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

// The piece's colour and alpha, or false where it is cut away.
bool world_piece(vec3 at, vec2 frag, bool shadow, vec2 uv, vec4 colour, out vec4 result) {
	if (sog_only ? (shadow ? sog_beyond(at) >= 0.5 : sog_discards(at, frag)) : piece_discards(at, frag, shadow)) return false;
	result = texture(texture_albedo, uv) * albedo;
	if (vertex_colour) result *= colour;
	return true;
}
