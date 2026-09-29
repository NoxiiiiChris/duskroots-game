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

bool cutaway_in(vec4 rect, vec3 p) {
	return rect.z > rect.x && p.x >= rect.x && p.x < rect.z && p.z >= rect.y && p.z < rect.w;
}

// The room with its camera-side walls, the walls reaching the far corners.
bool cutaway_in_cut(vec3 p) {
	return cutaway_in(cutaway_rect, p) || cutaway_in(cutaway_near_row, p) || cutaway_in(cutaway_near_col, p);
}

bool cutaway_hides(vec3 p) {
	return (cutaway_in_cut(p) && p.y > cutaway_floor + 1.0) || (cutaway_in(cutaway_outer, p) && p.y > cutaway_ceiling);
}

// Hidden, or on the discarded half of the cellar dither (frag: FRAGCOORD.xy).
bool cutaway_discards(vec3 p, vec2 frag) {
	if (cutaway_hides(p)) return true;
	if (cutaway_in(cutaway_fade, p) && p.y > cutaway_floor + 1.0) {
		ivec2 cell = ivec2(floor(frag * 0.5));
		return (cell.x + cell.y) % 2 == 0;
	}
	return false;
}
