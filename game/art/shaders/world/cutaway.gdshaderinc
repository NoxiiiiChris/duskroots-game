// A4 housing cutaway (alpha-plan §7.1), per floor since A4.5 (§7.2, 3A):
// while the player stands in a home, terrain and structures inside
// `cutaway_rect` (world x0, z0, x1, z1; empty when x1 <= x0: the room and
// its camera-side walls) are hidden above `cutaway_floor` + 1 m, and inside
// `cutaway_outer` (the room with all its walls) above `cutaway_ceiling`, so
// the far walls end at the ceiling and every floor above disappears. In a
// cellar the camera-side terrain is not cut: inside `cutaway_fade` it is
// drawn half-transparent (a hard 50 % pixel dither, no blending) where it
// stands above the cellar floor + 1 m. Set by StructureCutaway.set_room.
// The two corner columns where a far wall meets a camera-side wall are cut
// with the camera-side wall (user 2026-09-29): `cutaway_near_row` and
// `cutaway_near_col` are the camera-side wall strips reaching out to those
// corners (StructureCutaway._in_cut).
global uniform vec4 cutaway_rect;
global uniform float cutaway_floor;
global uniform vec4 cutaway_outer;
global uniform float cutaway_ceiling;
global uniform vec4 cutaway_fade;
global uniform vec4 cutaway_near_row;
global uniform vec4 cutaway_near_col;
// A4.8 depth view (user 2026-10-01, 2026-10-08): while the player stands
// low in a gorge, crater, sinkhole or dug pit and the ground on the camera
// side hides them, what stands in front of them is dithered: a hard pixel
// raster like the cellar's, but only one pixel of each 2x2 cell is kept
// (user 2026-10-08: the cellar's half raster read as a glaring grid over
// snow), inside the band `cutaway_view_band` (the feet's world x, z, the
// band's half width across the view and its reach toward the camera, m;
// off when the reach is 0) where it stands more than 1 m over
// `cutaway_view_floor` and above the view ray from that floor (so open
// ground that hides nothing stays whole). Props, ground cover and liquids
// standing there dither with it. Set by DepthCutaway.
global uniform vec4 cutaway_view_band;
global uniform float cutaway_view_floor;
// A4.8 cave view (user 2026-10-01: the void): in a cave everything that
// stands above `cave_cut` (world y: the player's floor plus the cut height;
// far above the world when off) is hidden, so the rock mass round the
// passages disappears and the dark behind it shows. Set by DepthCutaway.
global uniform float cave_cut;
// The Riss-Sog (user 2026-10-09): stepping through a rift, a pixel raster
// spreads from it over the world. Terrain, cover and props are drawn only
// within `rift_sog.z` metres of the rift (x, z: its ground point) and thin
// out over the band `rift_sog.w` (m; 0: off) beyond it. Set by WorldSpaces.
global uniform vec4 rift_sog;
// The view ray's rise per metre toward the camera (CardinalFacing: the
// camera's elevation, tan 35.26 degrees) and the ground axis toward it.
const float CUTAWAY_VIEW_RISE = 0.70710678;
const vec2 CUTAWAY_VIEW_TOWARD = vec2(0.70710678, 0.70710678);

bool cutaway_in(vec4 rect, vec3 p) {
	return rect.z > rect.x && p.x >= rect.x && p.x < rect.z && p.z >= rect.y && p.z < rect.w;
}

// The room with its camera-side walls, the walls reaching the far corners.
bool cutaway_in_cut(vec3 p) {
	return cutaway_in(cutaway_rect, p) || cutaway_in(cutaway_near_row, p) || cutaway_in(cutaway_near_col, p);
}

bool cutaway_hides(vec3 p) {
	return p.y > cave_cut || (cutaway_in_cut(p) && p.y > cutaway_floor + 1.0) || (cutaway_in(cutaway_outer, p) && p.y > cutaway_ceiling);
}

// The discarded half of the cellar's hard 50 % pixel dither (frag:
// FRAGCOORD.xy).
bool cutaway_dither(vec2 frag) {
	ivec2 cell = ivec2(floor(frag * 0.5));
	return (cell.x + cell.y) % 2 == 0;
}

// Standing in the depth view's dithered ground (DepthCutaway).
bool cutaway_view_fades(vec3 p) {
	if (cutaway_view_band.w <= 0.0) return false;
	vec2 from_feet = p.xz - cutaway_view_band.xy;
	float along = dot(from_feet, CUTAWAY_VIEW_TOWARD);
	float across = dot(from_feet, vec2(CUTAWAY_VIEW_TOWARD.x, -CUTAWAY_VIEW_TOWARD.y));
	if (along < 0.0 || along > cutaway_view_band.w || abs(across) > cutaway_view_band.z) return false;
	return p.y > cutaway_view_floor + max(1.0, along * CUTAWAY_VIEW_RISE);
}

// The discarded three quarters of the depth view's raster.
bool cutaway_view_dither(vec2 frag) {
	ivec2 cell = ivec2(floor(frag * 0.5));
	return cell.x % 2 != 0 || cell.y % 2 != 0;
}

float sog_bayer2(vec2 a) {
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

// Beyond the Riss-Sog's reach, or on the discarded part of its raster (an
// ordered 4x4 raster of 2x2 pixel cells that thins out over the band).
bool sog_discards(vec3 p, vec2 frag) {
	if (rift_sog.w <= 0.0) return false;
	float beyond = (length(p.xz - rift_sog.xy) - rift_sog.z) / rift_sog.w;
	if (beyond <= 0.0) return false;
	if (beyond >= 1.0) return true;
	vec2 cell = floor(frag * 0.5);
	float threshold = sog_bayer2(floor(cell * 0.5)) * 0.25 + sog_bayer2(cell);
	return threshold < beyond;
}

// On the discarded part of the depth view's raster: for things standing on
// the ground (props, tufts), `p` is their foot, so they dither as a whole.
bool cutaway_view_discards(vec3 p, vec2 frag) {
	return sog_discards(p, frag) || (cutaway_view_fades(p) && cutaway_view_dither(frag));
}

// Hidden, or on the discarded part of the cellar's, the depth view's or the
// Riss-Sog's raster.
bool cutaway_discards(vec3 p, vec2 frag) {
	if (cutaway_hides(p)) return true;
	if (cutaway_in(cutaway_fade, p) && p.y > cutaway_floor + 1.0) return cutaway_dither(frag);
	return cutaway_view_discards(p, frag);
}
