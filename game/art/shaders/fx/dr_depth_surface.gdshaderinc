// The surface behind a screen pixel, rebuilt from the depth texture (GL Compatibility has no Decal
// node): what a projection draws on is the world's own drawn surface, so it follows rock relief,
// contours and cover exactly. Shared by a spell's impact ring (dr_fx_charge_runes.gdshaderinc,
// AIM_DECAL) and the rift tool's cell projection (dr_world_build_projection.gdshader). Compatibility:
// depth in [0, 1], NDC in [-1, 1]. The fragment's matrices are passed in (they exist only there).
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

vec3 depth_surface_world(vec2 screen_uv, mat4 inv_projection, mat4 inv_view) {
	float raw = texture(depth_texture, screen_uv).r;
	vec4 view = inv_projection * vec4(screen_uv * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
	return (inv_view * vec4(view.xyz / view.w, 1.0)).xyz;
}
