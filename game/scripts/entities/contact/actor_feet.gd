class_name ActorFeet
extends Node3D
## The feet of an actor whose foot positions are known pose by pose (the
## Blender pipeline's motion data: library.json feet_m; user 2026-10-01:
## real ground contact, nothing looks pasted on). Each foot is its own point
## of contact: a contact shadow that shrinks as the foot lifts, its own push
## in the standing cover (GroundCoverField slot) and, when it sets down, a
## footfall (Footfalls: the surface's sound, earth or a splash, the print, a
## tremor under a heavy foot). The owner places the feet every frame.

## A foot was set down at `at` (world).
signal landed(index: int, at: Vector3)

## A foot this close to its rest height stands on the ground (m).
const PLANTED_M := 0.03

## One foot: read by GroundCoverField like an actor (its contact shadow, its
## push radius; no depth window and no sink of its own).
class Foot extends Node3D:
	var contact_shadow: ContactShadow
	var planted := false

var radius := 0.4
var weight := 1.0
## Trim of the surface's step sound under this actor's own step sound (dB).
var surface_db := 0.0
var feet: Array[Foot] = []
var _placed := false

func configure(count: int, foot_radius: float, foot_weight: float, shadow_m: Vector2, surface_volume_db: float) -> void:
	name = "Feet"
	top_level = true
	radius = foot_radius
	weight = foot_weight
	surface_db = surface_volume_db
	for index in range(count):
		var foot := Foot.new()
		foot.name = "Foot%d" % index
		foot.contact_shadow = ContactShadow.create(shadow_m)
		foot.add_child(foot.contact_shadow)
		foot.set_meta(GroundCoverField.DEPTH_RADIUS_META,0.0)
		foot.set_meta(GroundCoverField.SINK_META,0.0)
		foot.set_meta(GroundCoverField.OWN_FOOTFALLS_META,true)
		foot.set_meta(GroundCoverField.PUSH_RADIUS_META,0.0)
		foot.visible = false
		foot.add_to_group(GroundCoverField.ACTOR_GROUP)
		add_child(foot)
		feet.append(foot)

## Places every foot: `spots` are their world positions on the ground plane
## (x, z) with the foot's height above the ground in y; `ground` gives the
## ground height there ((x, z) -> y). `standing` false hides them (the actor
## is hidden or not out of the ground yet). A foot that comes down reports
## its footfall along `heading`; `quiet` places without one (a spawn, a
## teleport).
func place(spots: Array[Vector3], ground: Callable, heading: Vector3, standing: bool, quiet: bool = false) -> void:
	for index in range(mini(spots.size(),feet.size())):
		var foot := feet[index]
		var spot := spots[index]
		var lift := maxf(spot.y,0.0)
		var floor_y: float = ground.call(spot.x,spot.z)
		var down := standing and absf(spot.y)<=PLANTED_M
		foot.global_position = Vector3(spot.x,floor_y+lift,spot.z)
		foot.contact_shadow.global_position = Vector3(spot.x,floor_y+ContactShadow.GROUND_LIFT,spot.z)
		foot.contact_shadow.follow(lift)
		foot.visible = standing
		foot.set_meta(GroundCoverField.PUSH_RADIUS_META,radius if down else 0.0)
		if down and not foot.planted and _placed and not quiet: _land(index,Vector3(spot.x,floor_y,spot.z),heading)
		foot.planted = down
	_placed = standing

func _land(index: int, at: Vector3, heading: Vector3) -> void:
	var falls := Footfalls.of(self)
	if falls!=null: falls.land(at,weight,radius,heading,surface_db)
	landed.emit(index,at)
