shader_type spatial;
render_mode cull_disabled;
// A lit, opaque structure face (dr_world_structure.gdshaderinc): rough and
// without specular, like the StandardMaterial3D it replaces. A glowing
// material's mask lights its accent pixels (the Dämmerstein's veins, A4.8
// part 8), `glow` stepped by StructureLooks.pulse; 0 for every other one.
#include "res://art/shaders/world/dr_world_structure.gdshaderinc"

uniform sampler2D glow_mask : filter_nearest, repeat_enable, hint_default_black;
uniform float glow = 0.0;

void fragment() {
	if (CUTAWAY_APPLIES && structure_discards(world_pos, FRAGCOORD.xy)) discard;
	ALBEDO = texture(albedo_texture, UV).rgb * albedo.rgb;
	EMISSION = cave_memory_emission(ALBEDO, world_pos.xz, FRAGCOORD.xy) + ALBEDO * glow * texture(glow_mask, UV).r;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
