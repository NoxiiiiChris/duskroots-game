class_name AreaSlamSpellFx
extends RefCounted
## Erdstoß's spike clusters and the cracks on the ground under them.

## The spike clusters' library, who owns it, its spike clips (the middle
## takes the first, the ring the others in turn) and the cracks under each.
const SPIKES_ROOT := "res://assets/runtime/spells/erdstoss_spikes/v2/"
const SPIKES_ROLE := "spell_spikes"
const SPIKE_CLIPS: Array[String] = ["spike_a","spike_b","spike_c"]
const CRACKS_CLIP := "cracks"
## The ring: its clusters, how far out from the middle (m), and how much
## later than the middle it breaks out (one beat).
const RING_COUNT := 4
const RING_M := 0.6
const RING_DELAY_S := 0.1
## How far above and below the slam's level a cluster looks for its ground (m).
const GROUND_ABOVE_M := 1.0
const GROUND_BELOW_M := 2.0

## Its sound as the spikes break out.
const SLAM_SOUND := &"sfx_spl_thrust_slam"

## The clusters round `centre`: the middle now, the ring a beat later, each
## facing the caster's way, on the ground under it with its cracks below it.
func spikes(sprites: SpellSprites, centre: Vector3, heading: Vector3) -> void:
	if sprites==null: return
	var spots := spike_spots(centre,heading)
	for index in range(spots.size()):
		var spot: Vector3 = spots[index]
		var ground := sprites.ground_at(spot,GROUND_ABOVE_M,GROUND_BELOW_M)
		if is_nan(ground): continue
		var at := Vector3(spot.x,ground,spot.z)
		var delay := 0.0 if index==0 else RING_DELAY_S
		var clip := SPIKE_CLIPS[0] if index==0 else SPIKE_CLIPS[1+(index-1)%(SPIKE_CLIPS.size()-1)]
		sprites.play(SPIKES_ROOT,CRACKS_CLIP,at,heading,SpellSprites.Depth.FLAT,true,delay)
		sprites.play(SPIKES_ROOT,clip,at,heading,SpellSprites.Depth.GROUNDED,true,delay)

## Where the clusters stand round `centre`: the middle first, then the ring
## RING_M out, the first of it along `heading`.
static func spike_spots(centre: Vector3, heading: Vector3) -> Array[Vector3]:
	var spots: Array[Vector3] = [centre]
	var forward := Vector3(heading.x,0.0,heading.z).normalized() if Vector3(heading.x,0.0,heading.z).length_squared()>0.0 else Vector3.FORWARD
	for index in range(RING_COUNT):
		spots.append(centre+forward.rotated(Vector3.UP,TAU*index/RING_COUNT)*RING_M)
	return spots
