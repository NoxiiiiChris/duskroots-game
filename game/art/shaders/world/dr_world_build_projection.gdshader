shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_test_disabled, depth_draw_never, shadows_disabled;
// The rift tool's cell projection (A4.8 part 8 package 8, user 2026-10-27: on every material it
// shows plainly which part is placed on or broken; on a cliff exactly as on a block, cleanly turned
// with the face, not broken up by drawn rock or contours): the aimed face's square on the face's
// own plane, in whole world texels (`texel`, 32 a metre), a dark outer line and a light line inside
// it, so the outline reads on light and dark materials alike, and a faint fill. A box over the cell
// (BuildProjection) is drawn from its inner faces; the view ray meets the plane there. The square
// goes behind what stands nearer the camera outside the face's own cells (`own_low`..`own_high`:
// the cell, the cell before it and drawn rock reaching into them, rebuilt from the depth texture,
// dr_depth_surface.gdshaderinc), and with the cave and home cuts, the depth and tunnel views and
// the Riss-Sog where it lies (cutaway.gdshaderinc).
#include "res://art/shaders/fx/dr_depth_surface.gdshaderinc"
#include "res://art/shaders/world/cutaway.gdshaderinc"

// The cell (world box), the axis its face looks along (0 x, 1 y, 2 z: the square lies in the other
// two), the face's plane (its coordinate on that axis) and the face's own cells.
uniform vec3 cell_low = vec3(0.0);
uniform vec3 cell_high = vec3(0.5);
uniform int face_axis = 1;
uniform float face_plane = 0.0;
uniform vec3 own_low = vec3(0.0);
uniform vec3 own_high = vec3(0.0);
uniform vec3 line_colour : source_color = vec3(0.35, 0.85, 0.78);
uniform vec3 edge_colour : source_color = vec3(0.10, 0.35, 0.44);
uniform float fill_alpha = 0.16;
uniform float texel = 0.03125;
// The outline: the dark outer line, then the light one (texels from the cell's edge).
const float EDGE_TEXELS = 1.0;
const float LINE_TEXELS = 2.0;
const float EDGE_ALPHA = 0.9;
// How much nearer (m, view depth) a surface must lie to count as in front of the square.
const float NEARER = 0.01;

// The world point on the screen ray through `uv` at normalised depth `ndc_z` (-1 near, 1 far).
vec3 on_ray(vec2 uv, float ndc_z, mat4 inv_projection, mat4 inv_view) {
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, ndc_z, 1.0);
	return (inv_view * vec4(view.xyz / view.w, 1.0)).xyz;
}

// How far (m) the centre of the world texel holding `point` lies inside the cell along the two
// axes the square lies in.
float inside_cell(vec3 point) {
	vec3 centre = (floor(point / texel) + 0.5) * texel;
	vec3 inside = min(centre - cell_low, cell_high - centre);
	return face_axis == 0 ? min(inside.y, inside.z) : (face_axis == 1 ? min(inside.x, inside.z) : min(inside.x, inside.y));
}

// The colour and alpha of a texel `texels` from the cell's edge: the dark line, the light line,
// the fill.
vec4 outline(float texels) {
	if (texels < EDGE_TEXELS) return vec4(edge_colour, EDGE_ALPHA);
	if (texels < LINE_TEXELS) return vec4(line_colour, 1.0);
	return vec4(line_colour, fill_alpha);
}

void fragment() {
	// Where the view ray meets the face's plane.
	vec3 near = on_ray(SCREEN_UV, -1.0, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	vec3 ray = on_ray(SCREEN_UV, 1.0, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX) - near;
	if (abs(ray[face_axis]) < 1e-6) discard;
	float along = (face_plane - near[face_axis]) / ray[face_axis];
	if (along < 0.0 || along > 1.0) discard;
	vec3 point = near + ray * along;
	float from_edge = inside_cell(point);
	if (from_edge < 0.0) discard;
	// Hidden by what stands nearer the camera outside the face's own cells.
	vec3 world = depth_surface_world(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
	bool own = all(greaterThanEqual(world, own_low)) && all(lessThanEqual(world, own_high));
	if (seen.z / seen.w > (VIEW_MATRIX * vec4(point, 1.0)).z + NEARER && !own) discard;
	if (cutaway_discards(point, FRAGCOORD.xy)) discard;
	vec4 look = outline(from_edge / texel);
	ALBEDO = look.rgb;
	ALPHA = look.a;
}
