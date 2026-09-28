shader_type spatial;
render_mode cull_disabled;
// Terrain and built walls (A4): the look of the former StandardMaterial3D
// (nearest pixel texture x vertex colour, rough, no specular) plus the
// housing cutaway; where a wall is cut, its inside shows as a dark cap.
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 cap_colour : source_color = vec3(0.02, 0.035, 0.09);
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	UV = UV * uv1_scale.xy;
}

void fragment() {
	if (cutaway_hides(world_pos)) discard;
	vec4 tex = texture(albedo_texture, UV);
	ALBEDO = tex.rgb * albedo.rgb * COLOR.rgb;
	// The mesher's wall normals point into the solid side, so a face whose
	// normal turns toward the camera is seen from inside a wall: only
	// possible where the wall in front was cut. That inside shows as the
	// cap (near the cut rect only).
	vec3 toward_camera = INV_VIEW_MATRIX[2].xyz;
	if (cutaway_rect.z > cutaway_rect.x && dot(world_normal, toward_camera) > 0.05
		&& world_pos.x > cutaway_rect.x - 0.6 && world_pos.x < cutaway_rect.z + 0.6
		&& world_pos.z > cutaway_rect.y - 0.6 && world_pos.z < cutaway_rect.w + 0.6
		&& world_pos.y > cutaway_floor) ALBEDO = cap_colour;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
