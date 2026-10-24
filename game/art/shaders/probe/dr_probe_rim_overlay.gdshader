shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, ambient_light_disabled, shadows_disabled;
// Look probe (visual-finish.md §16.3 item 10, §16.11): the rim light of a
// creature as an overlay pass over its own sprite (the creature keeps its
// own shader and glow band; A8.5 moves the rim into the shared sprite
// lighting). The same upright billboard as the creature
// (dr_lighting_sprite_world), its current frame and its depth
// (dr_sprite_depth with the creature's radius), so only rim texels the
// creature itself shows light up, added on top (dr_probe_rim, probe_rim.x).
#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_rim.gdshaderinc"

uniform sampler2D frame_texture : source_color, filter_nearest, hint_default_transparent;
// The sprite is drawn flipped (its mesh's UVs already are; the rim steps
// the other way across the texture).
uniform bool mirrored = false;

void vertex() {
	DR_SPRITE_WORLD_VERTEX
}

void fragment() {
	if (probe_rim.x <= 0.0 || texture(frame_texture, UV).a < 0.5) discard;
	ALBEDO = vec3(0.0);
	DR_SPRITE_WORLD_NORMAL
	DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}

void light() {
	float att = dr_probe_attenuation(ATTENUATION, LIGHT_IS_DIRECTIONAL, MODEL_MATRIX[3].xz);
	SPECULAR_LIGHT += dr_probe_rim(probe_rim.x, dr_probe_rim_edge(frame_texture, UV, vec2(textureSize(frame_texture, 0)), mirrored, LIGHT), LIGHT_COLOR, att, LIGHT_IS_DIRECTIONAL);
}
