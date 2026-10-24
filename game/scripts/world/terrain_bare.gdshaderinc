// Bare spots of the tops (W4 look, 2026-10-23, under the user's review;
// TerrainBare.spot_at, which this mirrors): besides the patches, small
// spots of open ground in up to TerrainBare.MOST_KINDS kinds per biome,
// from a finer noise, their kind from a slower one. Needs
// terrain_texel.gdshaderinc. TerrainBare.spot_parameters feeds it.
uniform float spot_share[12];
// Per biome slot four kinds: the bare set drawn (-1: the cover shows it,
// -2: unused) and the kind field's value each reaches (cumulative).
uniform int spot_kinds[48];
uniform float spot_upto[48];
uniform float spot_metres = 2.6;
uniform float spot_detail_metres = 0.9;
uniform float spot_detail = 0.25;
uniform vec2 spot_shift = vec2(0.0);
uniform vec2 spot_detail_shift = vec2(0.0);
uniform float kind_metres = 7.0;
uniform vec2 kind_shift = vec2(0.0);

// The bare set a spot of `biome` draws at ground point p (`jitter` the
// patches' border dither), -1 where none is drawn.
int terrain_bare_spot(int biome, vec2 p, float jitter) {
	float share = spot_share[biome];
	if (share <= 0.0) return -1;
	float field = terrain_value_noise(p / spot_metres + spot_shift) + (terrain_value_noise(p / spot_detail_metres + spot_detail_shift) - 0.5) * spot_detail;
	if (field + jitter <= 1.0 - share) return -1;
	float pick = terrain_value_noise(p / kind_metres + kind_shift);
	// The last kind takes what rounding leaves past its reach (as _kind).
	int kind = -1;
	for (int k = 0; k < 4; k++) {
		int at = biome * 4 + k;
		if (spot_kinds[at] == -2) break;
		kind = spot_kinds[at];
		if (pick < spot_upto[at]) break;
	}
	return max(kind, -1);
}
