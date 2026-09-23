shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D albedo_map : source_color, filter_nearest, repeat_disable;
uniform sampler2D normal_map : filter_nearest, repeat_disable;
uniform sampler2D position_map : filter_nearest, repeat_disable;
uniform vec3 object_origin = vec3(0.0);
uniform vec4 interaction_tint : source_color = vec4(1.0);
uniform float curve_drop = 0.0;

void vertex() {
	// Rigid foot-anchor displacement preserves the authored sprite silhouette.
	// A vector (w=0), not a point: the quad has an isometric local basis.
	VERTEX += (inverse(MODEL_MATRIX) * vec4(0.0, -curve_drop, 0.0, 0.0)).xyz;
}

void fragment() {
	vec4 colour = texture(albedo_map, UV);
	if (colour.a < 0.5) { discard; }
	vec3 world_position = object_origin + texture(position_map, UV).xyz;
	world_position.y -= curve_drop;
	vec4 view_position = VIEW_MATRIX * vec4(world_position, 1.0);
	vec4 clip_position = PROJECTION_MATRIX * view_position;
	// Compatibility uses -1..1 clip Z; other renderers use 0..1.
	float projected_depth = clip_position.z / clip_position.w;
	DEPTH = CLIP_SPACE_FAR < 0.0 ? projected_depth * 0.5 + 0.5 : projected_depth;
	LIGHT_VERTEX = view_position.xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(texture(normal_map, UV).xyz * 2.0 - 1.0, 0.0)).xyz);
	ALBEDO = colour.rgb * interaction_tint.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
