shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D orm_texture : filter_nearest, repeat_enable;
uniform float texture_scale : hint_range(0.25, 8.0, 0.05) = 1.75;
uniform float colour_bands : hint_range(2.0, 12.0, 1.0) = 6.0;
uniform float dusk_factor : hint_range(0.0, 1.0, 0.01) = 0.35;
uniform float amber_response : hint_range(0.0, 1.0, 0.01) = 0.18;
uniform vec3 indigo_tint : source_color = vec3(0.22, 0.25, 0.46);
uniform vec3 amber_tint : source_color = vec3(1.0, 0.56, 0.20);

varying vec3 dr_world_position;
varying vec3 dr_world_normal;

void vertex() {
	dr_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dr_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec4 dr_triplanar(sampler2D source, vec3 position, vec3 weights) {
	vec4 x_axis = texture(source, position.yz * texture_scale);
	vec4 y_axis = texture(source, position.xz * texture_scale);
	vec4 z_axis = texture(source, position.xy * texture_scale);
	return x_axis * weights.x + y_axis * weights.y + z_axis * weights.z;
}

void fragment() {
	vec3 weights = pow(abs(normalize(dr_world_normal)), vec3(4.0));
	weights /= max(weights.x + weights.y + weights.z, 0.0001);
	vec3 surface = dr_triplanar(albedo_texture, dr_world_position, weights).rgb;
	vec3 orm = dr_triplanar(orm_texture, dr_world_position, weights).rgb;
	vec3 sampled_normal = dr_triplanar(normal_texture, dr_world_position, weights).rgb;
	float bands = max(colour_bands, 2.0);
	surface = floor(surface * bands + 0.5) / bands;
	float luminance = dot(surface, vec3(0.2126, 0.7152, 0.0722));
	vec3 dusk_colour = mix(surface, surface * indigo_tint * 1.65, dusk_factor * (1.0 - luminance * 0.35));
	vec3 amber_colour = dusk_colour + amber_tint * luminance * amber_response * 0.16;
	ALBEDO = clamp(amber_colour, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(orm.g, 0.20, 1.0);
	METALLIC = clamp(orm.b, 0.0, 0.85);
	NORMAL_MAP = sampled_normal;
	NORMAL_MAP_DEPTH = 0.22;
}
