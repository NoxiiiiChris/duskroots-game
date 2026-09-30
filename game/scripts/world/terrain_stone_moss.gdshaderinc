// Stone moss on the tops (A4.7 with the ground-cover session, user
// 2026-09-29: moss grown naturally, the rock readable under it; 2026-09-30:
// textured with small organic height, no pimply grain): the stone set's
// tile is moss-free; where the world moss field (terrain_moss.gdshaderinc,
// the ground cover's TerrainMoss reads the same) holds, moss paints over it
// as low mounds. A height field (the moss field's thickness, highest inside
// a patch, plus domain-warped value noise for the mounds) is cut into
// MOSS_LEVELS calm steps like the tiles' tone patches: each step a tone
// lighter, lit on its upper-left rim and shaded below a higher step (light
// from the upper left). Darker rock under the moss darkens it a step (the
// rock stays readable); the tile's cracks show in the deepest tone (the moss
// creeps a little further along them). terrain_top.gdshader and the cliff
// rims (terrain_cliff.gdshader) paint the same texels. Include after
// terrain_texel.gdshaderinc and terrain_moss.gdshaderinc. Tones in the
// tile's own colour values, as the atlas samples them (TerrainPresenter
// moss_parameters).

// Atlas slot of the stone set (-1: none), the tile's crack tone, the split
// tone and the moss tones, deep to high.
uniform int moss_slot = -1;
uniform vec3 moss_crack;
uniform vec3 moss_split;
uniform vec3 moss_tones[5];
// Largest squared colour distance of a texel still in the crack tone (the
// tile's nearest other tone lies well beyond it).
const float TERRAIN_MOSS_TONE_MATCH = 0.00002;
const vec3 TERRAIN_MOSS_LUMA = vec3(0.2126, 0.7152, 0.0722);
// Height: the moss field above its threshold reaches full thickness over
// THICK_RANGE and weighs THICK_WEIGHT; mounds of MOUND_METRES (a finer
// octave at half the size weighs FINE_WEIGHT), bent by a warp of
// WARP_METRES noise moving them up to WARP_AMOUNT mound cells.
const float TERRAIN_MOSS_THICK_RANGE = 0.14;
const float TERRAIN_MOSS_THICK_WEIGHT = 0.25;
const float TERRAIN_MOSS_MOUND_METRES = 0.5;
const float TERRAIN_MOSS_FINE_WEIGHT = 0.35;
const float TERRAIN_MOSS_WARP_METRES = 1.1;
const float TERRAIN_MOSS_WARP_AMOUNT = 0.6;
// Height cuts between the steps (low, mid, high), and the tone of the lowest.
const vec2 TERRAIN_MOSS_CUTS = vec2(0.38, 0.55);
const int TERRAIN_MOSS_LOW_TONE = 1;
// Noise offsets: warp x and y, fine octave.
const vec2 TERRAIN_MOSS_SALT_X = vec2(11.0, 3.0);
const vec2 TERRAIN_MOSS_SALT_Y = vec2(5.0, 23.0);
const vec2 TERRAIN_MOSS_SALT_FINE = vec2(41.0, 7.0);

// The moss step (0 low .. 2 high) at a texel.
int terrain_moss_level(vec2 px) {
	vec2 ground = terrain_texel_ground(px);
	float thick = clamp((terrain_moss(ground) - TERRAIN_MOSS_THRESHOLD) / TERRAIN_MOSS_THICK_RANGE, 0.0, 1.0);
	vec2 warp = vec2(terrain_value_noise(ground / TERRAIN_MOSS_WARP_METRES + TERRAIN_MOSS_SALT_X),
		terrain_value_noise(ground / TERRAIN_MOSS_WARP_METRES + TERRAIN_MOSS_SALT_Y)) - 0.5;
	vec2 at = ground / TERRAIN_MOSS_MOUND_METRES + warp * TERRAIN_MOSS_WARP_AMOUNT;
	float mound = mix(terrain_value_noise(at), terrain_value_noise(at * 2.0 + TERRAIN_MOSS_SALT_FINE), TERRAIN_MOSS_FINE_WEIGHT);
	float height = mix(mound, thick, TERRAIN_MOSS_THICK_WEIGHT);
	return height < TERRAIN_MOSS_CUTS.x ? 0 : (height < TERRAIN_MOSS_CUTS.y ? 1 : 2);
}

// A stone texel's colour with the moss (texel index `px`, centre `ground`
// of terrain_texel).
vec3 terrain_stone_moss(vec3 base, vec2 px, vec2 ground) {
	vec3 off = base - moss_crack;
	bool joint = dot(off, off) < TERRAIN_MOSS_TONE_MATCH;
	if (!terrain_moss_at(px, ground, joint)) return base;
	if (joint) return moss_tones[0];
	int own = terrain_moss_level(px);
	int toward_light = terrain_moss_level(px - vec2(1.0));
	int tone = TERRAIN_MOSS_LOW_TONE + own;
	if (toward_light > own) tone -= 1;
	else if (toward_light < own) tone += 1;
	if (dot(base, TERRAIN_MOSS_LUMA) < dot(moss_split, TERRAIN_MOSS_LUMA)) tone -= 1;
	return moss_tones[clamp(tone, 0, moss_tones.length() - 1)];
}
