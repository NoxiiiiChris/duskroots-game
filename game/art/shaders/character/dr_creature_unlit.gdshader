// Duskroot creature look, unlit (creature look part, package 1, 2026-10-16): the frame's own colours, drawn
// exactly as an AnimatedSprite3D's built-in unshaded look draws them (BaseMaterial3D::get_material_for_2d with
// unshaded, alpha scissor, both sides, a Y billboard that keeps its scale; Godot 4.6 material.cpp), but read
// through the one texel reader (dr_frame_texel.gdshaderinc), so a sheet's frame shows as its single frame.
// The things flung that showed the built-in look (IceShard, WebLump) wear it (CreatureLookProfile.UNLIT).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx, unshaded;

#include "res://art/shaders/character/dr_frame_texel.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/character/dr_creature_water.gdshaderinc"

uniform sampler2D frame_texture : source_color, filter_nearest, repeat_disable, hint_default_transparent;
// SpriteBase3D's alpha_scissor_threshold default.
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0, 0.001) = 0.5;

void vertex() {
	// Vertex colour is sRGB (the sprite's modulate), as in the built-in look.
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(
				pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)),
				COLOR.rgb * (1.0 / 12.92),
				lessThan(COLOR.rgb, vec3(0.04045)));
	}
	// Y billboard; MAIN_CAM_INV_VIEW_MATRIX keeps it facing the camera in the shadow pass too.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
	// The billboard keeps the node's scale.
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	DR_CREATURE_WATER_VERTEX
}

void fragment() {
	// It goes with the Riss-Sog's raster at its place; as a thrown thing its
	// cut is its thrower's ground (CutawayPieces.follow in Flinging.throw).
	if (!IN_SHADOW_PASS && sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	vec4 albedo_tex = dr_frame_read(frame_texture, UV);
	albedo_tex *= COLOR;
	// Under water it is tinted like the swimming player (dr_creature_water).
	ALBEDO = mix(albedo_tex.rgb, water_tint, dr_creature_under_water());
	ALPHA *= albedo_tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;
}
