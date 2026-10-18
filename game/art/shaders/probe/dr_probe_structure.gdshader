shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Look probe (visual-finish.md §16.11): the look of StructureLooks' box
// materials (a StandardMaterial3D: nearest pattern texture times its colour,
// UV1 scale, rough, no specular, Burley diffuse) with the probe's light
// (dr_probe_light.gdshaderinc) and rain (dr_probe_wet.gdshaderinc), for the
// probe's house and lantern. With the probe's switches off it draws as the
// build kit does.
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_wet.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable, hint_default_white;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec3 uv1_scale = vec3(1.0);
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	UV = UV * uv1_scale.xy;
}

void fragment() {
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, IN_SHADOW_PASS)) discard;
	vec3 colour = dr_probe_wet_tone(texture(albedo_texture, UV).rgb * albedo.rgb);
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
	ALBEDO = colour;
	EMISSION = dr_probe_mask_emission(colour, world_pos.xz) * up + dr_probe_wet_streaks(world_pos, VIEW_MATRIX, up);
	ROUGHNESS = dr_probe_wet_roughness(1.0);
	SPECULAR = dr_probe_wet_specular(0.0);
}

void light() {
	DR_PROBE_LIGHT(world_pos.xz, dr_probe_wet_specular(0.0), true)
}
