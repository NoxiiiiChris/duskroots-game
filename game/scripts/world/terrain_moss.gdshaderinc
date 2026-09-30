// World moss field (user 2026-09-29: stone moss grown naturally, not the
// 8 m tile's repeating stripes). Fractal value noise over the tops' texel
// centres in world metres (terrain_texel), cut at a threshold with a
// per-texel dither, so moss patches have frayed pixel edges. TerrainMoss
// (GDScript) computes the very same field, so the ground cover grows its
// moss cushions exactly on the painted moss. Include it after
// terrain_texel.gdshaderinc (it uses terrain_hash and terrain_value_noise;
// no include of its own, which would define them twice).

// Largest patch scale (m), octaves and the share each keeps of the one before.
const float TERRAIN_MOSS_METRES = 5.0;
const int TERRAIN_MOSS_OCTAVES = 3;
const float TERRAIN_MOSS_PERSISTENCE = 0.5;
// Lattice offset per octave (decorrelates them and the macro patches).
const vec2 TERRAIN_MOSS_OFFSET = vec2(137.0, 59.0);
// Moss where the field is above the threshold; the dither frays the edge,
// and moss creeps a little further along the joints between flagstones.
const float TERRAIN_MOSS_THRESHOLD = 0.58;
const float TERRAIN_MOSS_DITHER = 0.08;
const float TERRAIN_MOSS_JOINT = 0.06;

// The moss field (0..1) at a texel's centre in world metres (`ground` of
// terrain_texel).
float terrain_moss(vec2 ground) {
	float total = 0.0;
	float weight = 1.0;
	float sum = 0.0;
	float scale = 1.0 / TERRAIN_MOSS_METRES;
	for (int octave = 0; octave < TERRAIN_MOSS_OCTAVES; octave++) {
		total += weight * terrain_value_noise(ground * scale + TERRAIN_MOSS_OFFSET * float(octave + 1));
		sum += weight;
		weight *= TERRAIN_MOSS_PERSISTENCE;
		scale *= 2.0;
	}
	return total / sum;
}

// True where a texel (index `px` and centre `ground` of terrain_texel) shows
// moss; `joint` for a texel in a joint between flagstones (moss creeps in).
// Painting (user 2026-09-29): joints in the darkest moss tone (2f4522),
// darker stone in 4d6b2c, lighter stone in 6b8a3a, so the flagstones stay
// readable under the moss.
bool terrain_moss_at(vec2 px, vec2 ground, bool joint) {
	float creep = joint ? TERRAIN_MOSS_JOINT : 0.0;
	return terrain_moss(ground) + (terrain_hash(px + TERRAIN_MOSS_OFFSET) - 0.5) * TERRAIN_MOSS_DITHER + creep > TERRAIN_MOSS_THRESHOLD;
}
