// Under water a creature is tinted like the swimming player (user 2026-10-25, movement package II):
// every fragment of its upright sprite under `water_line` (world y; far below while it does not swim) is
// mixed `water_mix` toward the water's colour (the player's: pixelpost.submerge, character.json
// "submerged"), and a glow under the surface dims by the same share. CreatureLook sets the line from the
// creature's contact (ActorWater.surface_line); the waterline's foam and rings are the world's
// (LiquidWake, W0). One include for every creature shader, no copy per kind.
//
// Usage: #include it, write DR_CREATURE_WATER_VERTEX in vertex() after the billboard, and in fragment()
// take dr_creature_under_water() (0 dry, water_mix under water) for ALBEDO and EMISSION.

uniform float water_line = -10000.0;
uniform vec3 water_tint : source_color = vec3(0.254902, 0.576471, 0.643137);
uniform float water_mix : hint_range(0.0, 1.0) = 0.5;

varying float dr_water_y;

// The fragment's world height on the upright sprite (its node's height plus the vertex's, scaled).
#define DR_CREATURE_WATER_VERTEX \
	dr_water_y = MODEL_MATRIX[3].y + VERTEX.y * length(MODEL_MATRIX[1].xyz);

// The share the fragment takes of the water's colour: water_mix under the line, else 0.
float dr_creature_under_water() {
	return dr_water_y < water_line ? water_mix : 0.0;
}
