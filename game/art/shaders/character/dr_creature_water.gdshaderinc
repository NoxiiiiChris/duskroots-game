// Under water a creature is tinted like the swimming player (user 2026-10-25, movement package II):
// every fragment of its upright sprite under `water_line` (world y; far below while it does not swim) is
// mixed `water_mix` toward the water's colour (the player's: pixelpost.submerge, character.json
// "submerged"), and a glow under the surface dims by the same share. CreatureLook sets the line from the
// creature's contact (ActorWater.surface_line); the waterline's foam and rings are the world's
// (LiquidWake, W0). One include for every creature shader, no copy per kind.
//
// A fish deep in its water is not drawn below `depth_cut` (world y; far below for every other creature):
// a hard edge, no raster (fish F5, user 2026-10-24); the shaders a fish wears (crack glow and halo) discard
// on dr_creature_cut().
//
// Usage: #include it, write DR_CREATURE_WATER_VERTEX in vertex() after the billboard, and in fragment()
// take dr_creature_under_water() (0 dry, water_mix under water) for ALBEDO and EMISSION.

#ifdef DR_FLOCK
// A fish flock's instance (dr_fish_flock.gdshaderinc): set per instance in vertex().
varying flat float water_line;
uniform vec3 water_tint : source_color = vec3(0.254902, 0.576471, 0.643137);
varying flat float water_mix;
varying flat float depth_cut;
#else
uniform float water_line = -10000.0;
uniform vec3 water_tint : source_color = vec3(0.254902, 0.576471, 0.643137);
uniform float water_mix : hint_range(0.0, 1.0) = 0.5;
uniform float depth_cut = -10000.0;
#endif

varying float dr_water_y;

// The fragment's world height on the upright sprite (its node's height plus the vertex's, scaled).
#define DR_CREATURE_WATER_VERTEX \
	dr_water_y = MODEL_MATRIX[3].y + VERTEX.y * length(MODEL_MATRIX[1].xyz);

// Whether the fragment lies below the creature's depth cut (not drawn).
bool dr_creature_cut() {
	return dr_water_y < depth_cut;
}

// The share the fragment takes of the water's colour: water_mix under the line, else 0.
float dr_creature_under_water() {
	return dr_water_y < water_line ? water_mix : 0.0;
}
