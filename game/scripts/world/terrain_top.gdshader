shader_type spatial;
render_mode cull_disabled;
// Terrace tops: a seamless 256 px pixel-art base tile per biome (8 m), plus
// variation that stops the repeat from reading: a motif overlay (same pixel
// density) that each 8 m block shows rotated, mirrored or not at all, and
// large stepped light/shade patches in world space. All lookups snap to the
// 32 px/m texel grid, so every change happens on whole pixels.

uniform sampler2D base_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D overlay_tex : source_color, filter_nearest, repeat_disable;
uniform float tile_metres = 8.0;
uniform float px_per_metre = 32.0;
uniform float overlay_chance = 0.7;
uniform float macro_metres = 24.0;
uniform float macro_strength = 0.07;

varying vec3 world_pos;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n) * (1.0 / 4294967295.0);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = (floor(world_pos.xz * px_per_metre) + 0.5) / px_per_metre;
	vec3 color = texture(base_tex, p / tile_metres).rgb;
	// Overlay: per-block orientation (4 rotations x mirror) or hidden.
	vec2 block = floor(p / tile_metres);
	vec2 local = fract(p / tile_metres);
	float pick = hash(block + vec2(17.0, 3.0));
	if (pick < overlay_chance) {
		int turn = int(floor(hash(block + vec2(5.0, 11.0)) * 4.0));
		if (turn == 1) local = vec2(local.y, 1.0 - local.x);
		else if (turn == 2) local = 1.0 - local;
		else if (turn == 3) local = vec2(1.0 - local.y, local.x);
		if (hash(block + vec2(9.0, 29.0)) < 0.5) local.x = 1.0 - local.x;
		vec4 over = texture(overlay_tex, local);
		if (over.a > 0.5) color = over.rgb;
	}
	// Macro patches: bilinear value noise over 24 m, cut into three steps.
	vec2 m = p / macro_metres;
	vec2 i = floor(m);
	vec2 f = fract(m);
	f = f * f * (3.0 - 2.0 * f);
	float n = mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
	float macro = n < 0.33 ? 1.0 - macro_strength : (n > 0.67 ? 1.0 + macro_strength : 1.0);
	ALBEDO = color * COLOR.rgb * macro;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
