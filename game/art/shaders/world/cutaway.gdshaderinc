// A4 housing cutaway (alpha-plan §7.1), per floor since A4.5 (§7.2, 3A):
// while the player stands in a home, terrain and structures inside
// `cutaway_rect` (world x0, z0, x1, z1; empty when x1 <= x0: the room and
// its camera-side walls; for a cellar also the ground in front of it out to
// where the view ray from its floor meets the ground) are hidden above
// `cutaway_floor` + 1 m, and inside `cutaway_outer` (the room with all its
// walls) above `cutaway_ceiling`, so the far walls end at the ceiling and
// every floor above disappears. Set by StructureCutaway.set_room.
// The two corner columns where a far wall meets a camera-side wall are cut
// with the camera-side wall (user 2026-09-29): `cutaway_near_row` and
// `cutaway_near_col` are the camera-side wall strips reaching out to those
// corners (StructureCutaway._in_cut).
// No cut or view thins what hides the player on a pixel raster (user
// 2026-10-21): it is hidden with a hard edge. Only the Riss-Sog keeps its
// raster.
global uniform vec4 cutaway_rect;
global uniform float cutaway_floor;
global uniform vec4 cutaway_outer;
global uniform float cutaway_ceiling;
global uniform vec4 cutaway_near_row;
global uniform vec4 cutaway_near_col;
// A4.8 depth view (user 2026-10-01, 2026-10-08; hidden instead of dithered,
// 2026-10-21): while the player stands low in a gorge, crater, sinkhole or
// dug pit and the ground on the camera side hides them, what stands in front
// of them is hidden inside the band `cutaway_view_band` (the feet's world x,
// z, the band's half width across the view and its reach toward the camera,
// m; off when the reach is 0) where it stands more than 1 m over
// `cutaway_view_floor` and above the view ray from that floor (so open
// ground that hides nothing stays whole). Props, ground cover and liquids
// standing there go with it. Set by DepthCutaway.
global uniform vec4 cutaway_view_band;
global uniform float cutaway_view_floor;
// A4.8 tunnel view (user 2026-10-10: the cave view locally round a figure in
// a tunnel on the surface): the same two globals with a negative reach.
// `cutaway_view_band` is then the feet's world x, z, the radius of the
// opened view (m) and -1; what stands more than 1.5 m over
// `cutaway_view_floor` is hidden where the view line through it meets that
// height within the radius of the feet, so the opening is a round window on
// the screen with a hard edge and the land beside it stays whole. Set by
// DepthCutaway.
const float TUNNEL_CUT = 1.5;
// A4.8 cave view (user 2026-10-01: the void): in a cave everything that
// stands above `cave_cut` (world y: the player's floor plus the cut height;
// far above the world when off) is hidden, so the rock mass round the
// passages disappears and the dark behind it shows. Set by DepthCutaway.
global uniform float cave_cut;
// A4.8 boss rooms (user 2026-10-18: a higher cut inside the boss room, so its
// statues, columns and far walls show whole): while the player is in a boss
// hall, its anteroom or the neck between them, what stands up to the room's
// own cut is shown there (DepthCutaway). `cave_room` is the hall's centre
// (world x, z), its radius (m; off when 0) and its floor (world y);
// `cave_room_rim` its outline's lobes, phase and wobble (CaveLayout.rim_of)
// and the room's cut (world y). Inside the rim everything shows up to that
// cut; within CAVE_ROOM_WALL of the rim (its walls) only where the view ray
// past it meets no floor of the hall (user 2026-10-25, variant A): the far
// walls rise, the walls on the camera side stay at the cave's cut and never
// hide the room.
global uniform vec4 cave_room;
global uniform vec4 cave_room_rim;
const float CAVE_ROOM_WALL = 2.0;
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

// The boss hall's radius toward `offset` from its centre, with its wobble.
float cave_room_rim_at(vec2 offset) {
	return cave_room.z * (1.0 + cave_room_rim.z * sin(atan(offset.y, offset.x) * cave_room_rim.x + cave_room_rim.y));
}

// Whether the boss room's own cut shows `p` (DepthCutaway.room_shows).
bool cave_room_shows(vec3 p) {
	if (cave_room.z <= 0.0 || p.y > cave_room_rim.w) return false;
	vec2 offset = p.xz - cave_room.xy;
	float rim = cave_room_rim_at(offset);
	float dist = length(offset);
	if (dist > rim + CAVE_ROOM_WALL) return false;
	if (dist < rim - CAVE_ROOM_WALL) return true;
	vec2 behind = p.xz - CUTAWAY_VIEW_TOWARD * (p.y - cave_room.w) / CUTAWAY_VIEW_RISE - cave_room.xy;
	return length(behind) >= cave_room_rim_at(behind);
}

// Above the cave's cut and not shown by a boss room's own.
bool cave_cut_hides(vec3 p) {
	return p.y > cave_cut && !cave_room_shows(p);
}

bool cutaway_hides(vec3 p) {
	return cave_cut_hides(p) || (cutaway_in_cut(p) && p.y > cutaway_floor + 1.0) || (cutaway_in(cutaway_outer, p) && p.y > cutaway_ceiling);
}

// Inside the tunnel view's window (DepthCutaway; never while it is off).
bool tunnel_view_hides(vec3 p) {
	if (cutaway_view_band.w >= 0.0) return false;
	float cut = cutaway_view_floor + TUNNEL_CUT;
	if (p.y <= cut) return false;
	vec2 at_cut = p.xz - CUTAWAY_VIEW_TOWARD * (p.y - cut) / CUTAWAY_VIEW_RISE;
	return length(at_cut - cutaway_view_band.xy) < cutaway_view_band.z;
}

// Standing in the depth view's hidden ground (DepthCutaway).
bool depth_view_hides(vec3 p) {
	if (cutaway_view_band.w <= 0.0) return false;
	vec2 from_feet = p.xz - cutaway_view_band.xy;
	float along = dot(from_feet, CUTAWAY_VIEW_TOWARD);
	float across = dot(from_feet, vec2(CUTAWAY_VIEW_TOWARD.x, -CUTAWAY_VIEW_TOWARD.y));
	if (along < 0.0 || along > cutaway_view_band.w || abs(across) > cutaway_view_band.z) return false;
	return p.y > cutaway_view_floor + max(1.0, along * CUTAWAY_VIEW_RISE);
}

float sog_bayer2(vec2 a) {
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

// The ordered 4x4 raster of 2x2 pixel cells the Riss-Sog thins out on: a
// pixel's threshold, 0 .. 1.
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

// Hidden by the depth or the tunnel view, or on the discarded part of the
// Riss-Sog's raster: for things standing on the ground (props, tufts), `p` is
// their foot, so they go as a whole.
bool cutaway_view_discards(vec3 p, vec2 frag) {
	return depth_view_hides(p) || tunnel_view_hides(p) || sog_discards(p, frag);
}

// Hidden by a cut or a view, or on the discarded part of the Riss-Sog's
// raster.
bool cutaway_discards(vec3 p, vec2 frag) {
	return cutaway_hides(p) || cutaway_view_discards(p, frag);
}

// A4.8 (user 2026-10-16: everything drawn in the world goes with the views):
// a piece standing in the world (a remnant, a cave's find, a decal, a
// particle) goes with the ground under its `foot` as one piece: hidden by the
// cave's and the housing's cut and by the depth and tunnel views, thinned on
// the Riss-Sog's raster by its foot's place. A shadow pass has no screen
// pixels to thin out on (`shadow`): there a piece casts while its foot lies
// on the near half of the raster's band. A creature's cut is its root's
// (CutawayPieces: its sprite stands lifted off the ground), so its shaders
// take only the Riss-Sog (sog_discards at NODE_POSITION_WORLD: x, z alone).
bool piece_discards(vec3 foot, vec2 frag, bool shadow) {
	if (cutaway_hides(foot) || depth_view_hides(foot) || tunnel_view_hides(foot)) return true;
	return shadow ? sog_beyond(foot) >= 0.5 : sog_discards(foot, frag);
}
