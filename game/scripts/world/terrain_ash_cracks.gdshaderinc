// The ash fields' glowing cracks (fragment mobs, user 2026-09-29), shared by
// the tops (terrain_top.gdshader draws them) and the ash layer of the ground
// cover (ground_layer.gdshader cuts them out, so they glow through the ash):
// the edges of a cellular pattern (cells of crack_cell_metres), shown only
// inside noise patches and broken into segments.
// Include after terrain_texel.gdshaderinc (terrain_hash, terrain_value_noise).
uniform float crack_cell_metres = 1.7;
uniform float crack_width_metres = 0.032;
// The cell edges are warped by value noise (strength m, scale 1/m) so the
// cracks run jagged instead of straight.
uniform float crack_warp_metres = 0.28;
uniform float crack_warp_scale = 1.4;
// More, evenly spread cracks (user 2026-09-29): small patches, low thresholds.
uniform float crack_patch_metres = 3.2;
uniform float crack_patch_threshold = 0.44;
uniform float crack_break_scale = 2.3;
uniform float crack_break_threshold = 0.34;

// Edge distance (m) that never draws a crack.
const float NO_CRACK = 1.0e6;

// Distance (m) to the nearest edge of the ash crack cells at ground point p.
float ash_crack_edge(vec2 p) {
	vec2 warp = vec2(terrain_value_noise(p * crack_warp_scale), terrain_value_noise(p * crack_warp_scale + vec2(31.0, 17.0))) - 0.5;
	vec2 q = (p + warp * crack_warp_metres * 2.0) / crack_cell_metres;
	vec2 base = floor(q);
	float f1 = 9.0;
	float f2 = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = base + vec2(float(x), float(y));
			vec2 point = c + vec2(terrain_hash(c + vec2(41.0, 7.0)), terrain_hash(c + vec2(13.0, 57.0)));
			float d = length(q - point);
			if (d < f1) { f2 = f1; f1 = d; }
			else if (d < f2) { f2 = d; }
		}
	}
	return (f2 - f1) * 0.5 * crack_cell_metres;
}

// Distance (m) to the nearest crack at ground point p, NO_CRACK outside the
// crack patches; `drop` lowers the patch thresholds (lava heat: a denser net).
// The cheap patch tests first, the cellular edge only where they pass.
float ash_crack(vec2 p, float drop) {
	if (terrain_value_noise(p / crack_patch_metres) > crack_patch_threshold - drop
			&& terrain_value_noise(p * crack_break_scale) > crack_break_threshold - drop) return ash_crack_edge(p);
	return NO_CRACK;
}
