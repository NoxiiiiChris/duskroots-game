// Duskroot shadow twin read through the frame reader (SpriteSunShadow.read_frames; performance package 6s):
// the twin casts the silhouette of the frame its sprite shows, read as the sprite's own shaders read it
// (dr_frame_texel.gdshaderinc), so a sheet's frame casts the shadow its single frame casts. Shadows only.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://art/shaders/character/dr_frame_texel.gdshaderinc"

uniform sampler2D frame_texture : source_color, filter_nearest, hint_default_transparent;

void fragment() {
	vec4 c = dr_frame_read(frame_texture, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
