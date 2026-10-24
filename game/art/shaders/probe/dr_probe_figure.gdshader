shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, ambient_light_disabled;
// Look probe (visual-finish.md §16.11, "Figures' light"): the player's
// sprite (dr_character_sprite: camera-facing billboard, nearest texels,
// alpha scissor, the sprite depth rule, the dissolve) with local light on top.
// The frame keeps its authored look as its own light (an emission term,
// exactly what the unshaded sprite shows), so sun, moon and ambient change
// nothing about it, as today; the pooled local lights add their diffuse
// light, a glint and a rim, shaped by the figure's normal map (a camera-space
// normal pass rendered from Blender, tilted from the render camera's
// elevation to the game's). Without a normal map they light it with the
// ground normal (dr_lighting_sprite_world). The moon's rim (§16.3 item 10)
// comes from the directional light when `moon_rim` is on. Without normal
// maps the rim comes from the frame's silhouette (dr_probe_rim, probe_rim.x):
// a line of texels on the side facing each light. Under a cloud's shadow
// the frame's own light dims by `cloud_share` of what the ground loses.
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_rim.gdshaderinc"

uniform sampler2D sprite_texture : source_color, filter_nearest;
uniform sampler2D normal_texture : filter_nearest;
uniform bool has_normals = false;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
// The render camera's elevation against the game's (radians, 35.26 - 25 deg).
uniform float normal_tilt = 0.179;
// The local lights' diffuse share on the frame, their glint (strength and
// roughness) and the rim (strength, width in 1 - N.V) in the light's colour.
uniform float diffuse_share = 1.0;
uniform float glint = 0.5;
uniform float glint_roughness = 0.45;
uniform float rim = 0.6;
uniform float rim_width = 0.4;
uniform bool moon_rim = true;
uniform float moon_rim_share = 0.5;
uniform float cloud_share = 0.0;
varying vec3 shape_normal;
// The glint's share of the GGX highlight (it is added without the albedo).
const float GLINT_SCALE = 0.25;

const mat4 DISSOLVE_ORDER = mat4(
	vec4(0.0, 8.0, 2.0, 10.0), vec4(12.0, 4.0, 14.0, 6.0),
	vec4(3.0, 11.0, 1.0, 9.0), vec4(15.0, 7.0, 13.0, 5.0));

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 c = texture(sprite_texture, UV);
	vec3 colour = c.rgb * srgb_to_linear(COLOR.rgb);
	ivec2 texel = ivec2(UV * vec2(textureSize(sprite_texture, 0)));
	float order = (DISSOLVE_ORDER[texel.x & 3][texel.y & 3] + 0.5) / 16.0;
	ALPHA = c.a * COLOR.a * step(dissolve, order);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	EMISSION = colour * mix(1.0, dr_probe_cloud_light(NODE_POSITION_WORLD.xz), cloud_share);
	ALBEDO = colour * diffuse_share;
	ROUGHNESS = glint_roughness;
	vec3 ground = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = ground;
	shape_normal = ground;
	if (has_normals) {
		vec3 n = texture(normal_texture, UV).rgb * 2.0 - 1.0;
		float s = sin(normal_tilt);
		float k = cos(normal_tilt);
		n = vec3(n.x, n.y * k - n.z * s, n.y * s + n.z * k);
		if (dot(n, n) > 0.01) shape_normal = normalize(n);
	}
	DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}

void light() {
	float att = dr_probe_attenuation(ATTENUATION, LIGHT_IS_DIRECTIONAL, MODEL_MATRIX[3].xz);
	if (probe_rim.x > 0.0) SPECULAR_LIGHT += dr_probe_rim(probe_rim.x, dr_probe_rim_edge(sprite_texture, UV, vec2(textureSize(sprite_texture, 0)), false, LIGHT), LIGHT_COLOR, att, LIGHT_IS_DIRECTIONAL);
	float edge = smoothstep(1.0 - rim_width, 1.0, 1.0 - clamp(dot(shape_normal, VIEW), 0.0, 1.0));
	float toward = clamp(dot(shape_normal, LIGHT), 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		if (moon_rim) SPECULAR_LIGHT += LIGHT_COLOR * edge * toward * rim * moon_rim_share * att / PI;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * toward * att / PI;
		vec3 h = normalize(VIEW + LIGHT);
		float alpha = glint_roughness * glint_roughness;
		float nh = clamp(dot(shape_normal, h), 0.0, 1.0);
		float a = nh * alpha;
		float kk = alpha / (1.0 - nh * nh + a * a);
		float d = kk * kk / PI;
		SPECULAR_LIGHT += LIGHT_COLOR * d * toward * glint * att * GLINT_SCALE;
		SPECULAR_LIGHT += LIGHT_COLOR * edge * toward * rim * att / PI;
	}
}
