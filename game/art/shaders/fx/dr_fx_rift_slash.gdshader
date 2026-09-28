shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
// Rift energy ribbon (A2): the fight slash and the tool beam. UV.x runs along
// the ribbon, UV.y from its inner (0) to its outer (1) edge. Everything is
// quantised to a texel grid and dithered with a 4x4 Bayer matrix, so the
// geometry reads as 2D pixel art (reference:
// Documentation/domains/rift-energy/tool-designs/references/). Element traits:
// spikes (flame tongues), shards (ice splinters), sparks (storm), wisps
// (shadow veils), segments (nature leaves), glow (light).
uniform vec3 core : source_color = vec3(0.90, 1.0, 0.97);
uniform vec3 mid : source_color = vec3(0.35, 0.88, 0.82);
uniform vec3 edge : source_color = vec3(0.12, 0.45, 0.60);
uniform float progress = 0.5;      // 0 -> 1 over the slash's life
uniform float beam = 0.0;          // 1: dashed travelling beam
uniform float spikes = 0.0;
uniform float shards = 0.0;
uniform float sparks = 0.0;
uniform float wisps = 0.0;
uniform float segments = 0.0;
uniform float glow = 0.0;
uniform vec2 texels = vec2(56.0, 10.0);

float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[x + y * 4]) + 0.5) / 16.0;
}

float hash(float n) { return fract(sin(n * 91.345) * 47453.21); }

void fragment() {
	vec2 cell = floor(UV * texels);
	vec2 q = (cell + 0.5) / texels;
	float along = q.x;
	float across = q.y;
	float threshold = bayer(cell);
	if (beam > 0.5) {
		float dash = step(0.45, fract(along * texels.x * 0.25 - TIME * 3.0));
		float body = 1.0 - abs(across - 0.5) * 2.0;
		float a = dash * step(threshold, body * 1.2);
		ALBEDO = body > 0.6 ? core : mid;
		ALPHA = a;
	} else {
		// Crescent: thick in the middle, thin at the ends, bright outer rim.
		float thickness = (0.18 + 0.62 * pow(sin(3.14159 * along), 0.7)) * (1.0 + glow * 0.3);
		float inner = 0.72 - thickness;
		// The crescent sweeps in within ~45 % of its life, then dithers away.
		float reveal = progress * 2.4;
		float life = clamp((reveal - along) * 4.0, 0.0, 1.0) * clamp((1.0 - progress) * 2.5, 0.0, 1.0);
		float inside = step(inner, across) * step(across, 0.72);
		float depth = (across - inner) / max(thickness, 0.001);
		if (segments > 0.5 && fract(along * 7.0) > 0.72) inside = 0.0;
		float extra = 0.0;
		// Flame tongues licking out past the rim.
		if (spikes > 0.0 && across > 0.72) {
			float h = hash(floor(along * 26.0));
			extra = step(across, 0.72 + h * 0.28 * spikes * sin(3.14159 * along));
		}
		// Ice splinters and storm sparks: sparse loose texels off the crescent.
		if ((shards > 0.0 || sparks > 0.0) && inside < 0.5) {
			float h = hash(cell.x * 13.0 + cell.y * 7.0 + floor(progress * 6.0) * (sparks > 0.0 ? 1.0 : 0.0));
			extra = max(extra, step(1.0 - 0.06 * max(shards, sparks), h));
		}
		// Shadow veils trailing inward.
		if (wisps > 0.0 && across < inner && across > inner - 0.25) {
			extra = max(extra, step(0.55, hash(floor(along * 18.0) + cell.y)) * 0.8);
		}
		float mask = max(inside, extra) * life;
		float a = step(threshold, mask * (0.8 + 0.4 * depth + glow * 0.3));
		vec3 c = depth > 0.72 ? core : (depth > 0.38 ? mid : edge);
		if (extra > 0.0 && inside < 0.5) c = spikes > 0.0 ? mid : core;
		ALBEDO = c;
		ALPHA = a;
	}
}
