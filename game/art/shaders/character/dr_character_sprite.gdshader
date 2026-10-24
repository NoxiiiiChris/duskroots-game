// Duskroot player sprite (A4, sprite depth rule 2026-09-27): exactly the look of
// the SpriteBase3D default material the player had (unshaded, camera-facing
// billboard, nearest texels, alpha scissor 0.5, modulate from the vertex colour),
// plus the depth rule of dr_sprite_depth.gdshaderinc so the camera-tilted card
// never leans into walls, objects or blocks behind the figure. The frame arrives
// in `sprite_texture` (player.gd sets it on every frame change).
// Swimming (W0, user 2026-10-24): the swim clips bake the body under the water
// surface in (pixelpost.submerge: its colours mixed submerged_mix toward
// submerged_tint, character.json "submerged"), and the game's water does not
// cover the floating figure. While `afloat`, the first tinted row under the
// dry body foams and laps down by up to lap_texels rows in steps, as the
// water's own cut does on a wading figure (terrain_water_surface
// water_contact): the same clock, phase and passing rings.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, specular_disabled;

#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
#include "res://scripts/world/liquid_waves.gdshaderinc"

uniform sampler2D sprite_texture : source_color, filter_nearest;
// 0 whole, 1 gone: the share of sprite texels dropped in an ordered 4x4
// pattern (the death dissolve and the respawn, Player.set_figure_dissolve).
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
// The swim clips' baked underwater look (sRGB, as character.json's swim
// clips; a tinted texel un-tints to the Rifthollow's greys within
// submerged_tolerance), the foam (terrain_water_surface foam_color), how far
// the edge laps down (rows), its wave along the row (texels) and pace
// (rad/s), and the rows a passing ring lifts it per metre of its height.
uniform bool afloat = false;
uniform vec3 submerged_tint = vec3(0.254902, 0.576471, 0.643137);
uniform float submerged_mix = 0.5;
uniform float submerged_tolerance = 0.05;
uniform vec3 foam_color : source_color = vec3(0.886, 0.949, 0.918);
uniform int lap_texels = 2;
uniform float lap_columns = 9.0;
uniform float lap_pace = 2.5;
uniform float lap_rings = 60.0;

// The most rows the edge can lap down (lap_texels is clamped to it).
const int MAX_LAP = 4;

const mat4 DISSOLVE_ORDER = mat4(
	vec4(0.0, 8.0, 2.0, 10.0), vec4(12.0, 4.0, 14.0, 6.0),
	vec4(3.0, 11.0, 1.0, 9.0), vec4(15.0, 7.0, 13.0, 5.0));

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// A sprite texel's colour before the underwater tint. The Compatibility
// renderer samples a frame's stored sRGB values and reads ALBEDO as sRGB
// (docs/pipeline/README.md, "Frame colours in creature shaders"), so the
// tint is undone on the sampled value as the pipeline applied it.
vec3 swim_untinted(vec3 stored) {
	return (stored - submerged_tint * submerged_mix) / (1.0 - submerged_mix);
}

// Whether a sprite texel (sampled colour, alpha) shows the body under water.
bool swim_tinted(vec4 c) {
	vec3 u = swim_untinted(c.rgb);
	return c.a > 0.5 && all(greaterThan(u, vec3(-submerged_tolerance))) && all(lessThan(u, vec3(1.0 + submerged_tolerance)))
		&& max(max(u.r, u.g), u.b) - min(min(u.r, u.g), u.b) < submerged_tolerance;
}

// How many rows the edge laps down in texel column `column` now.
int swim_lap(int column, vec2 at) {
	float wave = 0.5 + 0.5 * sin(float(column) / lap_columns * 6.28318531 + liquid_waves_time() * lap_pace + liquid_body_phase(at));
	float rows = floor(wave * float(lap_texels + 1)) - liquid_wave_height(at) * lap_rings;
	return clamp(int(rows), 0, min(lap_texels, MAX_LAP));
}

// The floating figure's waterline at `texel` (its sampled colour `c`): a
// tinted texel within the lap below the dry body shows dry, the one at the
// lap foams.
vec3 swim_waterline(ivec2 texel, vec4 c, vec2 at) {
	if (!swim_tinted(c)) return c.rgb;
	int lap = swim_lap(texel.x, at);
	for (int j = 0; j <= MAX_LAP; j++) {
		if (j > lap) break;
		ivec2 row = texel - ivec2(0, j);
		if (row.y < 1 || (j > 0 && !swim_tinted(texelFetch(sprite_texture, row, 0)))) break;
		vec4 above = texelFetch(sprite_texture, row - ivec2(0, 1), 0);
		if (above.a > 0.5 && !swim_tinted(above)) return j == lap ? foam_color : clamp(swim_untinted(c.rgb), 0.0, 1.0);
	}
	return c.rgb;
}

// Camera-facing billboard (BILLBOARD_ENABLED), as the default material did it.
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 c = texture(sprite_texture, UV);
	ivec2 texel = ivec2(UV * vec2(textureSize(sprite_texture, 0)));
	if (afloat && c.a > 0.5) c.rgb = swim_waterline(texel, c, NODE_POSITION_WORLD.xz);
	// The sprite's modulate comes in as an sRGB vertex colour.
	ALBEDO = c.rgb * srgb_to_linear(COLOR.rgb);
	float order = (DISSOLVE_ORDER[texel.x & 3][texel.y & 3] + 0.5) / 16.0;
	ALPHA = c.a * COLOR.a * step(dissolve, order);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}
