shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.56, 0.20, 0.20);

void fragment() {
	vec2 centred_uv = UV - vec2(0.5);
	float distance_from_center = length(centred_uv) * 2.0;
	float halo = smoothstep(1.0, 0.0, distance_from_center);
	halo *= halo;
	ALBEDO = glow_color.rgb;
	EMISSION = glow_color.rgb * 1.8;
	ALPHA = halo * glow_color.a;
}
