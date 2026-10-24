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
//   * probe_clouds.w > 0: cloud shadows (§16.2 item 3) drift over the
//     ground and darken the sun and moon on everything that reads them
//     (LookProbeClouds): one tiling noise texture, read once per pixel.
//   * probe_water.x > 0: water caustics. Under the water (the water map's
//     red over the mask's square, below probe_water.y) every light falls in
//     a drifting web of bright lines; just above the water near it (the
//     map's green) the light the water throws back plays on banks, walls
//     and rocks (LookProbeWater). The world point comes from the screen and
//     the fragment's depth, so the hosts' DR_PROBE_LIGHT lines stay as they
//     are.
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
#include "res://art/shaders/probe/dr_probe_wind.gdshaderinc"
// Clouds: xy the field's drift now (m, added to a ground point), z its
// features per metre, w the cover (0: no clouds, 1: overcast). Their
// shadow: x how much a cloud takes of the sun or moon, y the edges'
// softness (share of the noise range), zw the sun's slant (m: where on the
// cloud layer a ground point looks up toward the sun or moon).
global uniform vec4 probe_clouds;
global uniform vec4 probe_cloud_shade;
global uniform sampler2D probe_cloud_noise : filter_linear, repeat_enable;
// Water: x the caustics' strength (0: none), y the water's level (m), z how
// high over it the thrown-back light climbs (m), w the web's cells per
// metre; the two layers' drift now (xy, zw); the web (a tiling texture);
// the water map over the mask's square (R under water, G near it).
global uniform vec4 probe_water;
global uniform vec4 probe_caustic_at;
global uniform sampler2D probe_caustic_tex : filter_linear, repeat_enable;
global uniform sampler2D probe_water_map : filter_linear, repeat_disable;

// The mask's alpha that keeps the sun and moon as the engine lit them (the
// texture stores it as 128 of 255).
const float MASK_NEUTRAL = 128.0 / 255.0;
// The caustic web: the light under water between its lines and on them
// (the mean stays near the light's own), the second layer's scale, and the
// share of a light the water throws back onto what stands above it.
const float CAUSTIC_GAP = 0.55;
const float CAUSTIC_LINE = 2.4;
const float CAUSTIC_SECOND = 1.21;
const float CAUSTIC_THROWN = 0.6;
// Under the water: this far (m) below its level.
const float CAUSTIC_BELOW = 0.02;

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

// How much of the sky a cloud covers over a point of the cloud field
// (a ground point plus the field's drift): 0 clear .. 1 cloud.
float dr_probe_cloud(vec2 field) {
	if (probe_clouds.w <= 0.0) return 0.0;
	float n = texture(probe_cloud_noise, (field + probe_clouds.xy) * probe_clouds.z).r;
	float edge = 1.0 - probe_clouds.w;
	return smoothstep(edge - probe_cloud_shade.y, edge + probe_cloud_shade.y, n);
}

// The share of the sun or moon a cloud's shadow leaves at a ground point.
float dr_probe_cloud_light(vec2 ground) {
	if (probe_clouds.w <= 0.0) return 1.0;
	return 1.0 - probe_cloud_shade.x * dr_probe_cloud(ground + probe_cloud_shade.zw);
}

// The sun or moon's attenuation (its shadow included) under the mask, then
// under the clouds (a cloud dims the leaf dapples too).
float dr_probe_sun(float attenuation, vec2 ground) {
	float masked = attenuation;
	if (light_mask_rect.z > 0.0) {
		float share = dr_probe_mask(ground).a;
		masked = share <= MASK_NEUTRAL ? attenuation * share / MASK_NEUTRAL : mix(attenuation, 1.0, (share - MASK_NEUTRAL) / (1.0 - MASK_NEUTRAL));
	}
	return masked * dr_probe_cloud_light(ground);
}

// A fragment's world point in light(), from its screen UV and window depth
// (the Compatibility renderer's depth runs 0..1, its clip space -1..1; the
// screen UV, not FRAGCOORD, matches the projection on a flipped target).
vec3 dr_probe_world(vec2 screen_uv, float depth, mat4 inv_projection, mat4 inv_view) {
	vec4 view = inv_projection * vec4(screen_uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	return (inv_view * vec4(view.xyz / view.w, 1.0)).xyz;
}

// The caustic web at a ground point: 0 between its lines .. 1 on them (two
// drifting nets laid over each other).
float dr_probe_web(vec2 ground) {
	vec2 p = ground * probe_water.w;
	return max(texture(probe_caustic_tex, p + probe_caustic_at.xy).r, texture(probe_caustic_tex, p * CAUSTIC_SECOND + probe_caustic_at.zw).r);
}

// What the water makes of a light at world point `world`: x a factor on
// the light (the web under the water), y the share thrown back onto what
// stands just above the water near it.
vec2 dr_probe_caustics(vec3 world) {
	if (probe_water.x <= 0.0 || light_mask_rect.z <= 0.0) return vec2(1.0, 0.0);
	vec2 uv = (world.xz - light_mask_rect.xy) * light_mask_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec2(1.0, 0.0);
	vec2 map = texture(probe_water_map, uv).rg;
	if (map.r + map.g <= 0.0) return vec2(1.0, 0.0);
	float web = dr_probe_web(world.xz);
	float over = world.y - probe_water.y;
	float below = over < -CAUSTIC_BELOW ? map.r : 0.0;
	float above = over >= -CAUSTIC_BELOW ? map.g * (1.0 - smoothstep(0.0, probe_water.z, over)) : 0.0;
	return vec2(mix(1.0, mix(CAUSTIC_GAP, CAUSTIC_LINE, web), below * probe_water.x), above * web * probe_water.x * CAUSTIC_THROWN);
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
// the material's SPECULAR (0: none), `BURLEY` its diffuse_burley mode. The
// caustics' thrown-back light comes from below, so it ignores N.L.
#define DR_PROBE_LIGHT(GROUND, SPEC, BURLEY) \
	float dr_att = dr_probe_attenuation(ATTENUATION, LIGHT_IS_DIRECTIONAL, GROUND); \
	vec2 dr_water = probe_water.x > 0.0 ? dr_probe_caustics(dr_probe_world(SCREEN_UV, FRAGCOORD.z, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX)) : vec2(1.0, 0.0); \
	if (METALLIC < 1.0) DIFFUSE_LIGHT += LIGHT_COLOR * (dr_probe_diffuse_nl(NORMAL, LIGHT, VIEW, ROUGHNESS, BURLEY) * dr_water.x + dr_water.y / PI) * dr_att; \
	if (SPEC > 0.0) SPECULAR_LIGHT += dr_probe_specular_nl(NORMAL, LIGHT, VIEW, ROUGHNESS, METALLIC, SPEC, ALBEDO) * LIGHT_COLOR * dr_att * dr_water.x * SPECULAR_AMOUNT;
