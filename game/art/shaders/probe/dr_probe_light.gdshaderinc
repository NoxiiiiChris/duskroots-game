// Look probe (visual-finish.md §16.11, scene 1): one light for the world's
// shaders, a light() body. With every probe switch off it is the engine's
// own light (drivers/gles3/shaders/scene.glsl light_compute: Lambert, or
// Burley where the material asks for it, plus Schlick-GGX), so the picture
// stays today's. The switches (global uniforms, set by the probe only):
//   * probe_light.x: soft islands. A local light falls off as
//     (1 - t^2)^probe_light.y over its distance share t. Probe lights carry
//     decay 0 and no shadow, so the engine's ATTENUATION is (1 - t^4)^2 and
//     gives t back.
//   * light_mask_rect.z > 0: the world-space light mask (LookProbeLightMask)
//     on the sun and moon: its alpha keeps them (MASK_NEUTRAL), darkens them
//     below it and lifts them toward full light above it (leaf dapples inside
//     a crown's shadow); its colour is light falling in a pattern (window
//     stripes), added in the fragment (dr_probe_mask_emission).
//   * probe_light.z > 0 (scene 2): the mask's colour glows by itself on the
//     ground at that energy (glowing moss, dr_probe_mask_ground) instead of
//     falling on what stands there.
// The probe's local lights are unshadowed omni lights (the warm-up's light
// set-up); spot lights would add their cone and are not used.
//
// Usage in a spatial shader with a varying world position:
//   #include "res://art/shaders/probe/dr_probe_light.gdshaderinc"
//   void fragment() { ... EMISSION += dr_probe_mask_emission(ALBEDO, world_pos.xz); }
//   void light() { DR_PROBE_LIGHT(world_pos.xz, <material SPECULAR>, <burley>) }
// light() cannot read the material's SPECULAR, so the shader passes it.

global uniform vec4 probe_light;
global uniform sampler2D light_mask : filter_linear, repeat_disable;
// x, y: the mask's low corner on the ground (m); z, w: one over its size
// (m); off while z is 0.
global uniform vec4 light_mask_rect;

// The mask's alpha that keeps the sun and moon as the engine lit them (the
// texture stores it as 128 of 255).
const float MASK_NEUTRAL = 128.0 / 255.0;

float dr_probe_schlick(float u) {
	float m = 1.0 - u;
	float m2 = m * m;
	return m2 * m2 * m;
}

// The mask at a ground point (x, z): RGB the pattern's light, A the sun
// and moon's share.
vec4 dr_probe_mask(vec2 ground) {
	if (light_mask_rect.z <= 0.0) return vec4(0.0, 0.0, 0.0, MASK_NEUTRAL);
	vec2 uv = (ground - light_mask_rect.xy) * light_mask_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec4(0.0, 0.0, 0.0, MASK_NEUTRAL);
	return texture(light_mask, uv);
}

// The pattern's light on a surface of `albedo` at a ground point: an
// emission term (the Compatibility renderer limits the lights per mesh).
// Nothing while the pattern glows by itself (probe_light.z > 0): a sprite
// standing on glowing moss does not take its glow.
vec3 dr_probe_mask_emission(vec3 albedo, vec2 ground) {
	if (light_mask_rect.z <= 0.0 || probe_light.z > 0.0) return vec3(0.0);
	return albedo * dr_probe_mask(ground).rgb;
}

// The pattern on the ground itself: light falling on it, or its own glow at
// probe_light.z (glowing moss).
vec3 dr_probe_mask_ground(vec3 albedo, vec2 ground) {
	if (light_mask_rect.z <= 0.0) return vec3(0.0);
	vec3 pattern = dr_probe_mask(ground).rgb;
	return probe_light.z > 0.0 ? pattern * probe_light.z : albedo * pattern;
}

// The sun or moon's attenuation (its shadow included) under the mask.
float dr_probe_sun(float attenuation, vec2 ground) {
	if (light_mask_rect.z <= 0.0) return attenuation;
	float share = dr_probe_mask(ground).a;
	if (share <= MASK_NEUTRAL) return attenuation * share / MASK_NEUTRAL;
	return mix(attenuation, 1.0, (share - MASK_NEUTRAL) / (1.0 - MASK_NEUTRAL));
}

// A local light's attenuation as a soft island.
float dr_probe_soft(float attenuation) {
	if (probe_light.x < 0.5) return attenuation;
	float window = sqrt(clamp(attenuation, 0.0, 1.0));
	float t = pow(clamp(1.0 - window, 0.0, 1.0), 0.25);
	return pow(clamp(1.0 - t * t, 0.0, 1.0), max(probe_light.y, 0.01));
}

float dr_probe_attenuation(float attenuation, bool directional, vec2 ground) {
	return directional ? dr_probe_sun(attenuation, ground) : dr_probe_soft(attenuation);
}

// The engine's diffuse BRDF times N.L for a light of size 0: Lambert, or
// Burley.
float dr_probe_diffuse_nl(vec3 n, vec3 l, vec3 v, float roughness, bool burley) {
	float cnl = clamp(dot(n, l), 0.0, 1.0);
	if (!burley) return cnl * (1.0 / PI);
	vec3 h = normalize(v + l);
	float clh = clamp(dot(l, h), 0.0, 1.0);
	float cnv = max(dot(n, v), 1e-4);
	float fd90 = 2.0 * clh * clh * roughness - 0.5;
	return (1.0 / PI) * (1.0 + fd90 * dr_probe_schlick(cnv)) * (1.0 + fd90 * dr_probe_schlick(cnl)) * cnl;
}

// The engine's Schlick-GGX specular times N.L (f0 from the material's
// specular, metallic and albedo).
vec3 dr_probe_specular_nl(vec3 n, vec3 l, vec3 v, float roughness, float metallic, float specular, vec3 albedo) {
	if (roughness <= 0.0) return vec3(0.0);
	float cnl = clamp(dot(n, l), 0.0, 1.0);
	vec3 h = normalize(v + l);
	float cnh = clamp(dot(n, h), 0.0, 1.0);
	float clh = clamp(dot(l, h), 0.0, 1.0);
	float cnv = max(dot(n, v), 1e-4);
	float alpha = roughness * roughness;
	float a = cnh * alpha;
	float k = alpha / (1.0 - cnh * cnh + a * a);
	float d = k * k * (1.0 / PI);
	float g = 0.5 / mix(2.0 * cnl * cnv, cnl + cnv, alpha);
	vec3 f0 = mix(vec3(0.16 * specular * specular), albedo, vec3(metallic));
	float f90 = clamp(50.0 * f0.g, 0.0, 1.0);
	vec3 f = f0 + (f90 - f0) * dr_probe_schlick(clh);
	return cnl * d * f * g;
}

// The body of light(): `GROUND` the fragment's ground point (x, z), `SPEC`
// the material's SPECULAR (0: none), `BURLEY` its diffuse_burley mode.
#define DR_PROBE_LIGHT(GROUND, SPEC, BURLEY) \
	float dr_att = dr_probe_attenuation(ATTENUATION, LIGHT_IS_DIRECTIONAL, GROUND); \
	if (METALLIC < 1.0) DIFFUSE_LIGHT += LIGHT_COLOR * dr_probe_diffuse_nl(NORMAL, LIGHT, VIEW, ROUGHNESS, BURLEY) * dr_att; \
	if (SPEC > 0.0) SPECULAR_LIGHT += dr_probe_specular_nl(NORMAL, LIGHT, VIEW, ROUGHNESS, METALLIC, SPEC, ALBEDO) * LIGHT_COLOR * dr_att * SPECULAR_AMOUNT;
