shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Look probe (visual-finish.md §16.5 W3, §16.11): a near lightning bolt, a
// camera-facing card standing on its strike point. The bolt is pixel art
// (LookProbeStorm.bolt: R its stepped, branching core, G a soft glow round
// it): `core` shows the core for the strike's frames, `after` the soft
// after-image that lingers once the core is gone (§16.11: soft gradients
// for the lightning's after-image). Additive light, no full-screen flash.

uniform sampler2D bolt : filter_nearest, repeat_disable;
uniform vec3 core_colour : source_color = vec3(0.96, 0.97, 1.0);
uniform vec3 glow_colour : source_color = vec3(0.62, 0.66, 1.0);
uniform float core = 0.0;
uniform float after = 0.0;
// The glow's share round the core while it strikes.
uniform float glow_share = 0.5;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec4 b = texture(bolt, UV);
	vec3 light = core_colour * b.r * core + glow_colour * b.g * (core * glow_share + after);
	if (dot(light, light) <= 0.0) discard;
	ALBEDO = light;
}
