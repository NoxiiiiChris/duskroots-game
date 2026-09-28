// A4 housing cutaway (alpha-plan §7.1): while the player stands in a home,
// terrain and structures inside `cutaway_rect` (world x0, z0, x1, z1; empty
// when x1 <= x0) are hidden above `cutaway_floor` + 1 m, so the room and the
// player stay visible under the iso camera. The rect leaves out the walls on
// the far (camera-away) sides. Set by StructurePresenter.set_cutaway.
global uniform vec4 cutaway_rect;
global uniform float cutaway_floor;

bool cutaway_hides(vec3 p) {
	return cutaway_rect.z > cutaway_rect.x && p.x >= cutaway_rect.x && p.x < cutaway_rect.z
		&& p.z >= cutaway_rect.y && p.z < cutaway_rect.w && p.y > cutaway_floor + 1.0;
}
