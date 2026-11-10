shader_type spatial;
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://scripts/world/cover/ground_cover_actors.gdshaderinc"
#include "res://scripts/world/terrain_ash_cracks.gdshaderinc"
#include "res://scripts/world/terrain_edge_cues.gdshaderinc"
// A continuous ground layer: thick snow, desert sand (user 2026-09-29:
// natural snow, small hills, tracks that stay for a while and drift shut,
// feet sink in). The mesh (GroundCoverLayer) lifts the ground by the
// layer's depth (UV.x): a base plus fBm hills, tapering to nothing at its
// edges. Prints come from the trail's cells (GroundCoverTrail; user
// 2026-11-01: every ground pixel a real cell): a cell is a texel of the
// tops' screen-aligned grid and holds how far the layer stands over or
// under its rest there, so a print, its rim and what slid are drawn in the
// ground's own pixels, raised (user pick 2026-11-09): each texel shows the
// cell the view meets there, so a rim stands up and a print is looked
// into. The surface shows the set's own ground texels and is shaded in
// whole steps by its slope, cell by cell inside a print, so hills and
// prints read as hand-shaded pixel art. It stands in front of
// feet and prop bases like real snow or sand: whatever lies below its
// surface is hidden by the depth test.
// Everything a texel reads of its place is read where the view meets the
// cell it shows (`met`, a point on the view's ray through the mesh): its
// depth, the cuts and views, the frayed edge, the ash's cracks, the
// actors' shade and their feet's window, the foot shadow and a cave's
// memory. Only the ground's height under the layer stays the mesh's
// (ground_y).

uniform sampler2D ground_tile : source_color, filter_nearest, repeat_enable;
uniform float tile_metres = 8.0;
// The trail's cells (GroundCoverTrail): tiles of trail_tile cells, a layer
// a slot, trail_tiles x trail_tiles slots wrapping round the focus. The
// table names the tile a slot holds: its wrap along u (r low, g high) and
// along v (b, a), raised by trail_wrap_bias; a slot is a cell's only while
// that matches. A cell: r its height (trail_rest untouched, trail_units a
// metre), g its state (GroundCoverTrailCells: matter, grain above it).
uniform sampler2DArray trail_cells : filter_nearest, repeat_disable;
uniform sampler2D trail_table : filter_nearest, repeat_disable;
uniform float trail_tile = 64.0;
uniform float trail_tiles = 32.0;
uniform float trail_wrap_bias = 32768.0;
uniform float trail_rest = 128.0;
uniform float trail_units = 128.0;
// A state's grain from here on is pressed (GroundCoverTrailCells.Grain.PACKED
// above the matter's two bits), within a state's STATES values.
uniform float trail_pressed = 8.0;
uniform float trail_states = 16.0;
// The view is followed this many rows toward it (a rim that high hides
// what lies behind it) and away from it (a print that deep is looked
// into); a wall seen from the front is shaded by wall_shade.
uniform int cell_rows_up = 3;
uniform int cell_rows_down = 6;
uniform float wall_shade = 0.78;
// A wall is a cell's front from this many rows of height on, and a step of
// slope_rest units or less between a cell's neighbours shades nothing
// (snow's, whose prints are deep; the shallow prints of sand and ash are
// shaded from their first unit on).
uniform float wall_rows = 1.0;
uniform float slope_rest = 1.0;
uniform float view_yaw = 0.785398;
// Stepped slope shading: a fixed key light (world, toward the light), the
// thresholds relative to the flat layer's light (above each -> its step factor,
// below the last -> the last factor).
uniform vec3 key_dir = vec3(-0.5, 0.8, 0.3);
uniform vec3 light_thresholds = vec3(0.025, -0.025, -0.08);
uniform vec4 light_steps = vec4(1.05, 1.0, 0.93, 0.86);
// Defaults are snow's (its style overrides nothing); other layers override
// them through their style's "layer_shader".
// Pressed cells under the layer's rest are tinted (snow: a little bluer).
uniform vec3 dent_tint : source_color = vec3(0.86, 0.9, 1.0);
// The layer ends where it is thinner than this (m), frayed by noise.
uniform float edge_metres = 0.035;
uniform float edge_fray = 0.03;
uniform float edge_fray_metres = 0.6;
// A hollow round a sinking actor (actor_cap) keeps at least this much of
// the layer (m, above the frayed edge), so its floor never shows the ground.
uniform float cap_keep_metres = 0.08;
// The layer's own tint over its ground tile, the tile greyed first by
// `grey` (ash: the stone tile in grey, lighter than the rock under it).
uniform vec3 tint : source_color = vec3(1.0);
uniform float grey = 0.0;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);
// Ash (user 2026-10-01): the ground's glowing cracks stay cut out of the
// layer, crack_cut_widths crack widths wide, so they glow through the ash.
uniform bool crack_cut = false;
uniform float crack_cut_widths = 2.5;
// Test aid (tests/capture_cover_props.gd): the layer flat magenta.
uniform bool debug_flat = false;

varying vec3 world_pos;
varying float depth;
varying float baked;
// The layer's smooth slope (per-vertex normals from GroundCoverLayer, world).
varying vec3 slope;
// How far the layer is lowered round sinking actors (actor_cap, m).
varying float capped;
// The ground's height under the layer, taken before prints and sinking
// actors lower it (the edge cues read the ground, W3).
varying float ground_y;

// The layer of trail_cells that holds the cells of `tile`, -1 when the map
// holds none of them.
float trail_layer(vec2 tile) {
	vec2 slot = mod(tile, trail_tiles);
	vec4 tag = texelFetch(trail_table, ivec2(slot), 0);
	vec2 held = floor(tag.rb * 255.0 + 0.5) + floor(tag.ga * 255.0 + 0.5) * 256.0;
	vec2 wrap = floor(tile / trail_tiles) + trail_wrap_bias;
	return all(equal(held, wrap)) ? slot.y * trail_tiles + slot.x : -1.0;
}

// Cell c (a texel index of terrain_texel): x how far the layer stands over
// its rest there (m, under it: negative), y its state.
vec2 trail_cell(vec2 c) {
	float layer = trail_layer(floor(c / trail_tile));
	if (layer < 0.0) return vec2(0.0);
	vec4 t = texelFetch(trail_cells, ivec3(ivec2(mod(c, trail_tile)), int(layer)), 0);
	return vec2((floor(t.r * 255.0 + 0.5) - trail_rest) / trail_units, floor(t.g * 255.0 + 0.5));
}

// The slope the cells round c add to the layer's (x, y: world x, z per
// metre of height): a cell is 1 / TERRAIN_TEXELS m wide along the screen
// and 1 / (TERRAIN_TEXELS * TERRAIN_SQUASH) m deep toward the view. A step
// of slope_rest units or less between its neighbours is no slope (matter at
// rest lies a unit higher here and there). z: the rows the cell, `own` m
// high, stands over the one before it toward the view (its front).
vec3 trail_slope(vec2 c, float own) {
	float rest = (slope_rest + 0.5) / trail_units;
	float before = trail_cell(c + vec2(0.0, 1.0)).x;
	float across = trail_cell(c + vec2(1.0, 0.0)).x - trail_cell(c - vec2(1.0, 0.0)).x;
	float toward = before - trail_cell(c - vec2(0.0, 1.0)).x;
	across = abs(across) > rest ? across * 0.5 * TERRAIN_TEXELS : 0.0;
	toward = abs(toward) > rest ? toward * 0.5 * TERRAIN_TEXELS * TERRAIN_SQUASH : 0.0;
	return vec3((vec2(1.0, -1.0) * across + vec2(1.0, 1.0) * toward) * 0.70710678, (own - before) * TERRAIN_TEXELS);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	depth = UV.x;
	ground_y = world_pos.y - depth;
	baked = COLOR.r;
	slope = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	capped = clamp(world_pos.y - actor_cap(world_pos.xz, view_yaw), 0.0, max(depth - cap_keep_metres, 0.0));
	VERTEX.y -= capped;
	world_pos.y -= capped;
}

void fragment() {
	vec2 sp;
	vec2 ground;
	vec2 px = terrain_texel(world_pos.xz, sp, ground);
	vec3 n = normalize(slope);
	// The cell drawn at this texel: the one the view meets there. Only
	// where the map holds cells within the view's reach (two table reads
	// say so) is a cell read at all.
	vec2 seen = px;
	vec2 cell = vec2(0.0);
	float wall = 0.0;
	// Rows the seen cell lies toward the view from the mesh's texel.
	float nearer = 0.0;
	bool mapped = trail_layer(floor((px + vec2(0.0, float(cell_rows_up))) / trail_tile)) >= 0.0 || trail_layer(floor((px - vec2(0.0, float(cell_rows_down))) / trail_tile)) >= 0.0;
	if (mapped) {
		// A row toward the view the layer's own surface rises by this much
		// of a row on screen (its slope along the view).
		float rows = 1.0 + (n.x + n.z) / max(n.y, 0.2) * 0.70710678 / TERRAIN_SQUASH;
		rows = clamp(rows, 0.25, 4.0);
		for (int k = cell_rows_up; k >= -cell_rows_down; k--) {
			vec2 c = px + vec2(0.0, float(k));
			vec2 at = trail_cell(c);
			// Rows the cell's top stands over this texel's place on screen
			// (a cell is `rows` of them deep there): from 0 on it hides it,
			// past its own depth with its wall.
			float over = at.x * TERRAIN_TEXELS - (float(k) - 0.5) * rows;
			if (over >= 0.0 || k == -cell_rows_down) {
				seen = c;
				cell = at;
				wall = step(rows, over);
				nearer = float(k);
				break;
			}
		}
		vec3 lean = trail_slope(seen, cell.x);
		n = normalize(vec3(n.x - lean.x, n.y, n.z - lean.y));
		// A cell's front shows as a wall only where it stands that high
		// over the cell before it: a rim's front, a print's far side. A
		// gentle slope's steps are shaded by its slope alone.
		wall *= step(wall_rows, lean.z);
		ground = terrain_texel_ground(seen);
	}
	// Where the view meets the seen cell: `nearer` rows along the view's
	// ray from the mesh (a row is 1 / (TERRAIN_TEXELS * TERRAIN_SQUASH) m
	// of ground, the ray rises CUTAWAY_VIEW_RISE a metre of it).
	vec3 to_met = vec3(CUTAWAY_VIEW_TOWARD.x, CUTAWAY_VIEW_RISE, CUTAWAY_VIEW_TOWARD.y) * nearer / (TERRAIN_TEXELS * TERRAIN_SQUASH);
	vec3 met = world_pos + to_met;
	if (cutaway_discards(met, FRAGCOORD.xy)) discard;
	// A hollow round a sinking actor takes the layer no lower than
	// cap_keep_metres over a print's own floor (its floor never shows the
	// ground where the layer is deep).
	float left = depth + cell.x - min(capped, max(depth + cell.x - cap_keep_metres, 0.0));
	float fray = terrain_value_noise(met.xz / edge_fray_metres) * edge_fray;
	if (left < edge_metres + fray) discard;
	vec3 key = normalize(key_dir);
	float light = dot(n, key) - key.y;
	float step_shade = light > light_thresholds.x ? light_steps.x : (light > light_thresholds.y ? light_steps.y : (light > light_thresholds.z ? light_steps.z : light_steps.w));
	step_shade = mix(step_shade, wall_shade, wall);
	if (crack_cut && ash_crack(ground, 0.0) < crack_width_metres * crack_cut_widths) discard;
	// The seen cell's own ground texel.
	vec3 colour = texture(ground_tile, fract((seen + 0.5) / TERRAIN_TEXELS / tile_metres)).rgb;
	colour = mix(colour, vec3(dot(colour, LUMA)), grey);
	float pressed = cell.x < 0.0 && mod(cell.y, trail_states) >= trail_pressed ? 1.0 : 0.0;
	// The layer drawn in front of an actor's feet (bias below) lies against
	// its body, in the light: no contact shadow on it.
	float bias = actor_depth_bias(met, view_yaw);
	float shade = bias > 0.0 ? 1.0 : actor_shade(met.xz, view_yaw);
	ALBEDO = colour * tint * terrain_macro(ground) * step_shade * baked * shade * mix(vec3(1.0), dent_tint, pressed);
	// The foot shadow and height tint of the ground under the layer (W3).
	ALBEDO *= edge_cue_foot_shadow(ground, ground_y, FRAGCOORD.xy) * edge_cue_tint(ground_y, CAMERA_POSITION_WORLD.y);
	if (debug_flat) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(1.0, 0.0, 1.0);
	}
	// Seen ground keeps its cold memory grey in a cave (CaveMemory).
	else EMISSION = cave_memory_emission(ALBEDO, met.xz, FRAGCOORD.xy);
	// The texel lies as deep as the cell it shows: a rim stands in front
	// of what is behind it, a print's floor lets a foot in it show. And the
	// layer in front of an actor's feet (between them and its sprite plane)
	// is drawn nearer, so the feet sink into it (as the standing cover).
	if (bias > 0.0 || nearer != 0.0) {
		vec4 clip_position = PROJECTION_MATRIX * vec4(VERTEX + (VIEW_MATRIX * vec4(to_met, 0.0)).xyz + vec3(0.0, 0.0, bias), 1.0);
		float projected_depth = clip_position.z / clip_position.w;
		DEPTH = CLIP_SPACE_FAR < 0.0 ? projected_depth * 0.5 + 0.5 : projected_depth;
	} else {
		DEPTH = FRAGCOORD.z;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
