class_name TerrainMoss
extends RefCounted
## World moss field (user 2026-09-29: stone moss grown naturally, not the
## 8 m tile's repeating stripes): the GDScript twin of
## terrain_moss.gdshaderinc (constants and math identical, on the
## TerrainTexel twins). The tops paint moss where terrain_moss_at holds; the
## ground cover grows its moss cushions where at() holds (off the joints).

const METRES := 5.0
const OCTAVES := 3
const PERSISTENCE := 0.5
const OFFSET := Vector2(137.0,59.0)
const THRESHOLD := 0.58
const DITHER := 0.08
const JOINT := 0.06

## True where the tops show moss on texel `px` (TerrainTexel.texel);
## `joint` for a texel in a joint between flagstones (moss creeps in).
static func at(px: Vector2, joint: bool = false) -> bool:
	var creep := JOINT if joint else 0.0
	return field(TerrainTexel.centre(px))+(TerrainTexel.lattice_hash(px+OFFSET)-0.5)*DITHER+creep>THRESHOLD

## The moss field (0..1) at a texel centre in world metres.
static func field(ground: Vector2) -> float:
	var total := 0.0
	var weight := 1.0
	var sum := 0.0
	var scale := 1.0/METRES
	for octave in range(OCTAVES):
		total += weight*TerrainTexel.value_noise(ground*scale+OFFSET*float(octave+1))
		sum += weight
		weight *= PERSISTENCE
		scale *= 2.0
	return total/sum
