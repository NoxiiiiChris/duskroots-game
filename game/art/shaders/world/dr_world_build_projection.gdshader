shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_test_disabled, depth_draw_never, shadows_disabled;
// The rift tool's cell projection (A4.8 part 8 package 8, user 2026-10-27: on every material it
// shows plainly which part is placed on or broken): the aimed cell's outline drawn on the world's
// own drawn surface, rebuilt from the depth texture (dr_depth_surface.gdshaderinc), so it lies on
// rock relief, contours and blocks exactly and whatever stands in front of it hides it. A box (a
// unit cube scaled over the cell, deepened along the face's axis by the drawn surface's reach) is
// drawn from its inner faces; a pixel is drawn only where the surface behind it lies in the box and
// faces the face's way. In whole world texels (`texel`, 32 a metre): a dark outer line and a light
// line inside it at the cell's edges along the face, so the outline reads on light and dark
// materials alike, and a faint fill. The surface goes with the cave and home cuts, the depth and
// tunnel views and the Riss-Sog where it lies (cutaway.gdshaderinc at the rebuilt point).
#include "res://art/shaders/fx/dr_depth_surface.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"

// The cell (world box), the axis its face looks along (0 x, 1 y, 2 z: the outline lies in the
// other two) and the face's normal, how much a surface must face that way to wear the outline.
uniform vec3 cell_low = vec3(0.0);
uniform vec3 cell_high = vec3(0.5);
uniform int face_axis = 1;
uniform vec3 face_normal = vec3(0.0, 1.0, 0.0);
uniform float facing_min = 0.6;
uniform vec3 line_colour : source_color = vec3(0.35, 0.85, 0.78);
uniform vec3 edge_colour : source_color = vec3(0.10, 0.35, 0.44);
uniform float fill_alpha = 0.16;
uniform float texel = 0.03125;
// The outline: the dark outer line, then the light one (texels from the cell's edge).
const float EDGE_TEXELS = 1.0;
const float LINE_TEXELS = 2.0;
const float EDGE_ALPHA = 0.9;

void fragment() {
	vec3 world = depth_surface_world(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec3 local = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	if (any(greaterThan(abs(local), vec3(0.5)))) discard;
	if (cutaway_discards(world, FRAGCOORD.xy)) discard;
	vec3 facing = normalize(cross(dFdy(world), dFdx(world)));
	if (abs(dot(facing, face_normal)) < facing_min) discard;
	// The surface's texel, and how far it lies inside the cell along the face's two axes.
	vec3 snapped = (floor(world / texel) + 0.5) * texel;
	vec3 inside = min(snapped - cell_low, cell_high - snapped);
	float from_edge = face_axis == 0 ? min(inside.y, inside.z) : (face_axis == 1 ? min(inside.x, inside.z) : min(inside.x, inside.y));
	if (from_edge < 0.0) discard;
	float texels = from_edge / texel;
	if (texels < EDGE_TEXELS) {
		ALBEDO = edge_colour;
		ALPHA = EDGE_ALPHA;
	} else if (texels < LINE_TEXELS) {
		ALBEDO = line_colour;
		ALPHA = 1.0;
	} else {
		ALBEDO = line_colour;
		ALPHA = fill_alpha;
	}
}
