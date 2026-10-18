shader_type spatial;
render_mode cull_disabled;
// Terrain and built walls (A4): the look of the former StandardMaterial3D
// (nearest pixel texture x vertex colour, rough, no specular) plus the
// housing cutaway (cutaway.gdshaderinc); the cut surfaces are real geometry
// (StructurePresenter cut caps).
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_wet.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec3 uv1_scale = vec3(1.0);
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	UV = UV * uv1_scale.xy;
}

void fragment() {
	if (CUTAWAY_APPLIES && cutaway_discards(world_pos, FRAGCOORD.xy)) discard;
	vec4 tex = texture(albedo_texture, UV);
	// Look probe (visual-finish.md §16.11): wet walls; the light mask and the
	// streaks on what faces up. Nothing while its switches are off.
	ALBEDO = dr_probe_wet_tone(tex.rgb * albedo.rgb * COLOR.rgb);
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
	EMISSION = cave_memory_emission(ALBEDO, world_pos.xz, FRAGCOORD.xy);
	EMISSION += dr_probe_mask_emission(ALBEDO, world_pos.xz) * up + dr_probe_wet_emission(ALBEDO, world_pos, VIEW_MATRIX, up, TIME);
	ROUGHNESS = dr_probe_wet_roughness(1.0);
	METALLIC = 0.0;
	SPECULAR = dr_probe_wet_specular(0.0);
}

void light() {
	DR_PROBE_LIGHT(world_pos.xz, dr_probe_wet_specular(0.0), false)
}
