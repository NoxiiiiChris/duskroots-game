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
// A4.8 tunnel view (user 2026-10-10: the cave view locally round a figure in
// a tunnel on the surface): the same two globals with a negative reach.
// `cutaway_view_band` is then the feet's world x, z, the radius of the
// opened view (m) and -(the width of its rim, m, plus 1); what stands more
// than 1.5 m over `cutaway_view_floor` is hidden where the view line through
// it meets that height within the radius of the feet, so the opening is a
// round window on the screen and the land beside it stays whole. Over the
// rim the window thins out on the Riss-Sog's raster. Set by DepthCutaway.
const float TUNNEL_CUT = 1.5;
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

// The ground's shaders cut through CUTAWAY_APPLIES && cutaway_discards(..)
// (2026-10-13): a discard in the program of the sun's shadow passes cost
// the ground half the frame, whether a fragment reached it or not. So the
// shader files leave the cutaway out of those passes, and each has a twin
// with CUT_IN_SHADOWS defined (TerrainCastShaders) that the ground's
// materials take while a cut, a view or the raster is on (CutawayGlobals),
// so that what is cut away casts nothing.
#ifdef CUT_IN_SHADOWS
#define CUTAWAY_APPLIES true
#else
#define CUTAWAY_APPLIES (!IN_SHADOW_PASS)
#endif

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

// How far `p` lies inside the tunnel view's window: below 0 hidden, 0 .. 1
// over its rim, 1 and more outside it (and while the view is off).
float tunnel_view_beyond(vec3 p) {
	if (cutaway_view_band.w >= 0.0) return 1.0;
	float cut = cutaway_view_floor + TUNNEL_CUT;
	if (p.y <= cut) return 1.0;
	vec2 at_cut = p.xz - CUTAWAY_VIEW_TOWARD * (p.y - cut) / CUTAWAY_VIEW_RISE;
	float rim = -cutaway_view_band.w - 1.0;
	float beyond = length(at_cut - cutaway_view_band.xy) - cutaway_view_band.z;
	return rim > 0.0 ? beyond / rim + 1.0 : (beyond < 0.0 ? -1.0 : 1.0);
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

// The ordered 4x4 raster of 2x2 pixel cells the Riss-Sog and the tunnel
// view thin out on: a pixel's threshold, 0 .. 1.
float sog_threshold(vec2 frag) {
	vec2 cell = floor(frag * 0.5);
	return sog_bayer2(floor(cell * 0.5)) * 0.25 + sog_bayer2(cell);
}

// How far `p` lies beyond the Riss-Sog's reach in widths of its band (0 .. 1
// over the band; below 0 inside the reach, and while it is off).
float sog_beyond(vec3 p) {
	return rift_sog.w > 0.0 ? (length(p.xz - rift_sog.xy) - rift_sog.z) / rift_sog.w : -1.0;
}

// Beyond the Riss-Sog's reach, or on the discarded part of its raster (an
// ordered 4x4 raster of 2x2 pixel cells that thins out over the band).
bool sog_discards(vec3 p, vec2 frag) {
	if (rift_sog.w <= 0.0) return false;
	float beyond = (length(p.xz - rift_sog.xy) - rift_sog.z) / rift_sog.w;
	if (beyond <= 0.0) return false;
	if (beyond >= 1.0) return true;
	return sog_threshold(frag) < beyond;
}

// On the discarded part of the depth view's raster: for things standing on
// the ground (props, tufts), `p` is their foot, so they dither as a whole.
bool cutaway_view_discards(vec3 p, vec2 frag) {
	if (sog_discards(p, frag) || (cutaway_view_fades(p) && cutaway_view_dither(frag))) return true;
	float beyond = tunnel_view_beyond(p);
	if (beyond >= 1.0) return false;
	if (beyond <= 0.0) return true;
	return sog_threshold(frag) >= beyond;
}

// Hidden, or on the discarded part of the cellar's, the depth view's or the
// Riss-Sog's raster. The cellar's half raster keeps the others on: a cellar's
// camera-side ground still goes with a Riss-Sog that closes on a rift beside it.
bool cutaway_discards(vec3 p, vec2 frag) {
	if (cutaway_hides(p)) return true;
	if (cutaway_in(cutaway_fade, p) && p.y > cutaway_floor + 1.0 && cutaway_dither(frag)) return true;
	return cutaway_view_discards(p, frag);
}

// A4.8 (user 2026-10-16: everything drawn in the world goes with the views):
// a piece standing in the world (a remnant, a cave's find, a decal, a
// particle) goes with the ground under its `foot` as one piece: hidden by the
// cave's and the housing's cut, thinned on the depth and tunnel views' and
// the Riss-Sog's raster by its foot's place. A shadow pass has no screen
// pixels to thin out on (`shadow`): there a piece casts while its foot lies
// on the near half of a raster's band. A creature's cut is its root's
// (CutawayPieces: its sprite stands lifted off the ground), so its shaders
// take only the Riss-Sog (sog_discards at NODE_POSITION_WORLD: x, z alone).
bool piece_discards(vec3 foot, vec2 frag, bool shadow) {
	if (cutaway_hides(foot)) return true;
	if (!shadow) return cutaway_view_discards(foot, frag);
	return sog_beyond(foot) >= 0.5 || tunnel_view_beyond(foot) <= 0.5;
}
