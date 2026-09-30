// The lakes' per-chunk shore field (TerrainShore.distances:
// distance to dry land at the chunk's 9x9 cell corners) at `corner` (in cell
// units from the chunk origin), for the water and ice shaders' deep tones. A
// smoothstep between the corners instead of the bilinear diamonds on the
// 2 m grid (user 2026-09-30: no staircase in the lakes); unchanged on the
// corners, so neighbouring chunks join.
float terrain_shore_field(sampler2D field, vec2 corner) {
	vec2 whole = floor(corner);
	vec2 part = fract(corner);
	part = part * part * (3.0 - 2.0 * part);
	return texture(field, (whole + part + 0.5) / 9.0).r;
}
