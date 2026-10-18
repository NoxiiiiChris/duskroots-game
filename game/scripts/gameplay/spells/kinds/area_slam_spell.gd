class_name AreaSlamSpell
extends SlamSpell
## A slam on an area ahead (Erdstoß, spells.md §2): the ground ahead rises and
## falls back, every creature in its reach is struck, knocked and staggers,
## and the ground dents there (WorldImpacts' dent, as the world actor: never on
## a plot). Earth spikes break out over the area (package 3, user 2026-10-17):
## a cluster in the middle and a ring round it a beat later, a wave outward;
## the blow lands blow_delay_s after the contact frame, as the spikes rise.

## The spike clusters' library, who owns it, and its clips (in turn).
const SPIKES_ROOT := "res://assets/runtime/spells/erdstoss_spikes/v1/"
const SPIKES_ROLE := "spell_spikes"
const SPIKE_CLIPS: Array[String] = ["spike_a","spike_b"]
## The ring: its clusters, how far out as a share of the reach, and how much
## later than the middle it breaks out (one beat).
const RING_COUNT := 5
const RING_SHARE := 0.65
const RING_DELAY_S := 0.1
## How far above and below the slam's level a cluster looks for its ground (m).
const GROUND_ABOVE_M := 1.0
const GROUND_BELOW_M := 2.0

func prepare(magic: RiftToolMagic, _element: String) -> void:
	magic.own_library(SPIKES_ROLE,SPIKES_ROOT)

func release(magic: RiftToolMagic, _cast: Dictionary, release: Dictionary) -> void:
	var player: Node3D = magic.tool.app.player
	var heading: Vector3 = release.heading
	var ahead: Vector3 = player.global_position+heading*spec.value("ahead_m")
	var centre := Vector3(ahead.x,player.global_position.y,ahead.z)
	var extra := {}
	var steps := roundi(spec.value("dent_m")/TerrainEdits.STEP_METRES)
	if steps>0: extra["dent"] = {"radius":minf(spec.value("reach_m"),WorldImpacts.DENT_MAX_RADIUS),"steps":steps}
	_spikes(magic,centre,heading)
	var hit := slam.bind(magic,str(release.element),centre,spec.value("reach_m"),extra)
	if spec.value("blow_delay_s")>0.0: after(magic,spec.value("blow_delay_s"),hit)
	else: hit.call()

## The clusters over the area round `centre`: the middle now, the ring a
## beat later, each facing outward, each on the ground under it.
func _spikes(magic: RiftToolMagic, centre: Vector3, heading: Vector3) -> void:
	var sprites := magic.sprites()
	if sprites==null: return
	var spots := spike_spots(centre,heading,spec.value("reach_m"))
	for index in range(spots.size()):
		var spot: Vector3 = spots[index]
		var ground := sprites.ground_at(spot,GROUND_ABOVE_M,GROUND_BELOW_M)
		if is_nan(ground): continue
		var toward := spot-centre if index>0 else heading
		sprites.play(SPIKES_ROOT,SPIKE_CLIPS[index%SPIKE_CLIPS.size()],Vector3(spot.x,ground,spot.z),toward,SpellSprites.Depth.GROUNDED,true,
			0.0 if index==0 else RING_DELAY_S)

## Where the clusters stand round `centre` for a `reach`: the middle first,
## then the ring, the first of it along `heading`.
static func spike_spots(centre: Vector3, heading: Vector3, reach: float) -> Array[Vector3]:
	var spots: Array[Vector3] = [centre]
	var forward := Vector3(heading.x,0.0,heading.z).normalized() if Vector3(heading.x,0.0,heading.z).length_squared()>0.0 else Vector3.FORWARD
	for index in range(RING_COUNT):
		spots.append(centre+forward.rotated(Vector3.UP,TAU*index/RING_COUNT)*reach*RING_SHARE)
	return spots
