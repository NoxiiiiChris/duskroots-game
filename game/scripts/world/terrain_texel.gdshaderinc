// Shared terrain texels (A4.7, 2026-09-29): the tops' screen-aligned texel
// grid, their integer hash and value noise, atlas slots and the stepped macro
// patches. terrain_top.gdshader draws the terrace tops with them;
// terrain_cliff.gdshader continues a top over its rim and onto rock ledges
// with the very same texels, so top and rim meet without a seam.

// Texels per metre (256 px tiles over 8 m; TerrainCliffRelief.TEXELS).
const float TERRAIN_TEXELS = 32.0;
// Ground depth per screen row relative to width: the iso view shows depth at
// sin(35.26 deg) and the props' vertical metres at cos(35.26 deg), so a
// ground texel is 1/0.7071 as deep as wide to match the props' pixel aspect
// (PropGroundDecal.SCREEN_SQUASH).
const float TERRAIN_SQUASH = 0.70710678;
// Macro light/shade patches: size (m) and strength.
const float TERRAIN_MACRO_METRES = 24.0;
const float TERRAIN_MACRO_STRENGTH = 0.07;

float terrain_hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n) * (1.0 / 4294967295.0);
}

float terrain_value_noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(terrain_hash(i), terrain_hash(i + vec2(1.0, 0.0)), f.x), mix(terrain_hash(i + vec2(0.0, 1.0)), terrain_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// A texel's centre (index `px`) back in world metres (terrain_texel's
// `ground`).
vec2 terrain_texel_ground(vec2 px) {
	vec2 centre = (px + 0.5) / TERRAIN_TEXELS;
	float along = centre.x * 1.41421356;
	float toward = centre.y * 1.41421356 / TERRAIN_SQUASH;
	return vec2(along + toward, toward - along) * 0.5;
}

// Screen-aligned texel of a ground point (x, z) (user 2026-09-28): u runs
// along the screen's x axis, v down the screen, squashed so a texel shows with
// the props' pixel aspect. Returns the texel index; `centre` is the texel
// centre in screen metres (the atlas lookup), `ground` it back in world
// metres (biomes, edges, noise).
vec2 terrain_texel(vec2 point, out vec2 centre, out vec2 ground) {
	vec2 screen = vec2(point.x - point.y, (point.x + point.y) * TERRAIN_SQUASH) * 0.70710678;
	vec2 px = floor(screen * TERRAIN_TEXELS);
	centre = (px + 0.5) / TERRAIN_TEXELS;
	ground = terrain_texel_ground(px);
	return px;
}

vec2 terrain_atlas_uv(int set, vec2 uv, float slots) {
	return vec2((float(set) + fract(uv.x)) / slots, fract(uv.y));
}

// Value noise `n` (0..1) cut into three light/shade steps of `strength`:
// the lowest and highest TERRAIN_STEP_SHARE darker and lighter.
const float TERRAIN_STEP_SHARE = 0.33;
float terrain_steps(float n, float strength) {
	return n < TERRAIN_STEP_SHARE ? 1.0 - strength : (n > 1.0 - TERRAIN_STEP_SHARE ? 1.0 + strength : 1.0);
}

// Large light/shade patches of the tops.
float terrain_macro(vec2 ground) {
	return terrain_steps(terrain_value_noise(ground / TERRAIN_MACRO_METRES), TERRAIN_MACRO_STRENGTH);
}

// Texel column (screen x) of a ground point.
int terrain_column(vec2 point) {
	vec2 centre;
	vec2 ground;
	return int(terrain_texel(point, centre, ground).x);
}

// 4x4 ordered (Bayer) dither threshold of a texel, in (0, 1): the tops', the
// lakes', the streams' and the lava's dithered borders share it.
float bayer4(vec2 px) {
	int index = int(mod(px.x, 4.0)) + int(mod(px.y, 4.0)) * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[index]) + 0.5) / 16.0;
}
