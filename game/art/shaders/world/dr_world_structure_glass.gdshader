shader_type spatial;
render_mode cull_disabled;
// A lit, see-through structure face (dr_world_structure.gdshaderinc): glass
// panes and the see-through material patterns, alpha blended like the
// StandardMaterial3D it replaces.
#include "res://art/shaders/world/dr_world_structure.gdshaderinc"

void fragment() {
	if (CUTAWAY_APPLIES && structure_discards(world_pos, FRAGCOORD.xy)) discard;
	vec4 colour = texture(albedo_texture, UV) * albedo;
	ALBEDO = colour.rgb;
	ALPHA = colour.a;
	EMISSION = cave_memory_emission(ALBEDO, world_pos.xz, FRAGCOORD.xy);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
