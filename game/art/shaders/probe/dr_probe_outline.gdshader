shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, skip_vertex_transform;
// Look probe (visual-finish.md §16.11, A/B 2): an outline from the depth
// alone (Compatibility has no normal buffer). A full-screen quad after the
// world: where the view depth jumps by more than `jump` metres to a
// neighbour one picture pixel away, the pixel is multiplied darker. It reads
// only the depth and multiplies what is drawn, so it never writes back a
// copy of the screen over transparent effects (Codex, 2026-10-18). `inner`
// draws the line on the near side of the jump (the object's own edge, like a
// sprite outline), otherwise on the far side (round the object).

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform float jump = 0.35;
uniform float darkness = 0.45;
uniform float thickness = 1.0;
uniform bool inner = true;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float view_depth(vec2 uv, mat4 inv_projection) {
	float depth = texture(depth_texture, uv).r;
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	return view.z / view.w;
}

void fragment() {
	vec2 pixel = thickness / VIEWPORT_SIZE;
	float here = view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float edge = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 offset = i == 0 ? vec2(pixel.x, 0.0) : (i == 1 ? vec2(-pixel.x, 0.0) : (i == 2 ? vec2(0.0, pixel.y) : vec2(0.0, -pixel.y)));
		float there = view_depth(SCREEN_UV + offset, INV_PROJECTION_MATRIX);
		// View z grows toward the camera: here nearer than there by `jump`.
		float near_side = here - there;
		edge = max(edge, step(jump, inner ? near_side : -near_side));
	}
	ALBEDO = vec3(1.0 - darkness * edge);
}
