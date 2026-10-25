class_name SlamSpell
extends InstantSpell
## A slam to the ground (spells.md §2): the body's slam clip, and at its
## contact frame a blow on the ground that the world answers hard, with earth
## thrown up. Subclasses decide where it lands and what else it does:
## AreaSlamSpell (Erdstoß), RingSpell (Bruchwelle).

## How hard the world answers a slam (Footfalls weight), and what it throws up
## (PixelParticles preset, scale).
const WEIGHT := 1.6
const PARTICLES := "chunks"
const PARTICLE_SCALE := 3.0

## Strikes the ground at `centre` with this spell's blow over `reach` (plus
## `extra` fields) and throws earth up there; a hit holds the world a beat
## (hit_stop) as the blow shows: at once, or when `shown` comes.
func slam(magic: RiftToolMagic, element: String, centre: Vector3, reach: float, extra: Dictionary = {}, shown: Signal = Signal()) -> void:
	var fields := {"weight":WEIGHT,"ground":true}
	fields.merge(extra,true)
	hit_stop(magic,strike(magic,blow(magic,element,centre,reach,fields)),shown)
	burst(magic,centre,element,PARTICLES,PARTICLE_SCALE)
	shake(magic,centre)
