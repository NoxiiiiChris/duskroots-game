// Duskroot creature crack glow, lit pass (Moosling rebuild, user decision 2026-09-26).
// Full-colour frames: the body keeps its pixel colours and is lit by the scene (dark at
// night); pixels in the exact crack colour (character.json bands "crack") are unlit and
// glow in the element tint (Entity.ELEMENT_TINTS). The soft halo is the additive next
// pass dr_creature_crack_halo.gdshader. Upright Y billboard like every world sprite.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

// The exact crack colour is matched both on the sampled values and after
// linear_to_srgb: depending on the renderer the source_color sampler returns the
// stored sRGB values or linearised ones (verified in game 2026-09-26: stored values).
uniform sampler2D frame_texture : source_color, filter_nearest;
uniform vec4 element_tint = vec4(1.0);
uniform vec3 crack_colour = vec3(238.0, 182.0, 116.0);   // sRGB 0..255
uniform float crack_white : hint_range(0.0, 1.0) = 0.35;  // core lightened toward white
uniform float crack_glow : hint_range(0.0, 4.0) = 1.4;    // emission strength of the core

float linear_to_srgb(float c) {
	return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1.0 / 2.4) - 0.055;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	vec3 r = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 u = vec3(0.0, 1.0, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(r, 0.0), vec4(u, 0.0), vec4(cross(r, u), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 c = texture(frame_texture, UV);
	vec3 s = vec3(linear_to_srgb(c.r), linear_to_srgb(c.g), linear_to_srgb(c.b)) * 255.0;
	float crack = max(step(distance(s, crack_colour), 2.5), step(distance(c.rgb * 255.0, crack_colour), 2.5)) * step(0.5, c.a);
	vec3 core = mix(element_tint.rgb, vec3(1.0), crack_white);
	ALBEDO = mix(c.rgb, srgb_to_linear(core) * 0.25, crack);
	EMISSION = srgb_to_linear(core) * crack_glow * crack;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
