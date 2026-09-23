shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Upright (Y-billboard) pixel-art prop with wind sway. Geometry never bends:
// each texel row is shifted by a whole number of texels, more towards the
// top (trunks stay planted), on stepped time, so the sprite keeps crisp
// pixels while crowns and bushes sway. Quads carry `pad` spare texels on both
// sides for the shifted rows. The phase comes from the world position (no
// per-instance uniforms: thousands of props share few materials).

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform float tex_width = 32.0;
uniform float tex_height = 32.0;
uniform float pad = 4.0;
// Global gust strength (set by the wind system; 1.0 = normal breeze).
uniform float wind_strength = 1.0;
uniform float max_sway_px = 3.0;
uniform float step_fps = 8.0;
uniform float sway = 1.0;
uniform bool mirrored = false;
varying float phase;

void vertex() {
	// Same basis as BaseMaterial3D's BILLBOARD_FIXED_Y.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	phase = dot(NODE_POSITION_WORLD.xz, vec2(0.37, 0.23));
}

void fragment() {
	float padded = tex_width + 2.0 * pad;
	float tx = floor(UV.x * padded) - pad;
	float ty = floor(UV.y * tex_height);
	float t = floor(TIME * step_fps) / step_fps;
	float wave = 0.65 * sin(t * 1.3 + phase) + 0.35 * sin(t * 2.9 + phase * 1.7);
	// 0 at the bottom row, 1 at the top row.
	float up = 1.0 - (ty + 0.5) / tex_height;
	float shift = floor(wave * sway * wind_strength * max_sway_px * pow(up, 1.8) + 0.5);
	float sx = tx - shift;
	if (mirrored) sx = tex_width - 1.0 - sx;
	if (sx < 0.0 || sx >= tex_width) discard;
	vec4 texel = texture(albedo_tex, vec2((sx + 0.5) / tex_width, (ty + 0.5) / tex_height));
	if (texel.a < 0.5) discard;
	ALBEDO = texel.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
