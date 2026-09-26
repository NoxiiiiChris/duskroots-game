// Duskroot generic lit world sprite: full-colour frame, lit like the terrain it
// stands on (ground normal, dr_lighting_sprite_world.gdshaderinc). The default for
// every future mob, animal or sprite prop without special colour handling; attach
// with WorldSpriteLight.attach(sprite) (scripts/presentation/world_sprite_light.gd).
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"

// The sampler colour space is renderer dependent; the frame is shown as authored.
uniform sampler2D frame_texture : source_color, filter_nearest;
uniform vec4 modulate = vec4(1.0);

void vertex() {
	DR_SPRITE_WORLD_VERTEX
}

void fragment() {
	vec4 c = texture(frame_texture, UV) * modulate;
	ALBEDO = c.rgb;
	DR_SPRITE_WORLD_NORMAL
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
