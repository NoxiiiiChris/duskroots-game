shader_type spatial;
render_mode cull_disabled;
// Terrain and built walls (A4): the look of the former StandardMaterial3D
// (nearest pixel texture x vertex colour, rough, no specular) plus the
// housing cutaway (cutaway.gdshaderinc); the cut surfaces are real geometry
// (StructurePresenter cut caps).
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"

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
	ALBEDO = tex.rgb * albedo.rgb * COLOR.rgb;
	EMISSION = cave_memory_emission(ALBEDO, world_pos.xz, FRAGCOORD.xy);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
