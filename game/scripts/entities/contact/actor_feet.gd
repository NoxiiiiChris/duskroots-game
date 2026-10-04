class_name ActorFeet
extends Node3D
## The feet of an actor whose foot positions are known pose by pose (the
## Blender pipeline's motion data: library.json feet_m; user 2026-10-01:
## real ground contact, nothing looks pasted on). Each foot is its own point
## of contact: when it sets down, a footfall (Footfalls: the surface's sound,
## earth or a splash, the print, a tremor under a heavy foot); for a big
## actor also a contact shadow that shrinks as the foot lifts and its own
## push in the standing cover (GroundCoverField slot). The owner places the
## feet every frame.

## A foot was set down at `at` (world); `sounded`: its step is heard.
signal landed(index: int, at: Vector3, sounded: bool)

## A foot this close to its rest height stands on the ground (m): the
## default for `planted_m`, and how far the owner's body may be lifted (a
## hop, a step eased) with its feet still down.
const PLANTED_M := 0.03

## One foot: read by GroundCoverField like an actor (its contact shadow, its
## push radius; no depth window and no sink of its own).
class Foot extends Node3D:
	var contact_shadow: ContactShadow
	var planted := false
	## Its push radius in the cover and its print (m), and how heavily it
	## sets down (Footfalls weights).
	var radius := 0.4
	var weight := 1.0

## Trim of the surface's step sound under this actor's own step sound (dB).
var surface_db := 0.0
## Ground metres between two footfalls that are heard (0: every one). The
## quick steps of a small creature would else become a carpet of sound; its
## prints, dust and splashes still fall with every foot.
var step_gap_m := 0.0
## How close to its rest height a foot of the motion data stands on the
## ground (m). Planned gaits (creature_gait.py) have a planted foot at
## exactly 0, so a creature with them sets a tight value and a low swing
## is no footfall.
var planted_m := PLANTED_M
var feet: Array[Foot] = []
## The feet push the standing cover themselves (their own slots in
## GroundCoverField); a small creature's body does it for them.
var cover_slots := true
var _placed := false
var _last_sound := Vector3.INF

## `shadow_m` zero: the feet cast no contact shadows of their own (the
## body's shadow covers them); `own_slots`: see cover_slots (off, the owner
## it was added to is marked to press its prints by these feet,
## GroundCoverField.OWN_PRINTS_META).
func configure(count: int, foot_radius: float, foot_weight: float, shadow_m: Vector2, surface_volume_db: float, own_slots: bool = true) -> void:
	name = "Feet"
	top_level = true
	surface_db = surface_volume_db
	cover_slots = own_slots
	if not cover_slots: get_parent().set_meta(GroundCoverField.OWN_PRINTS_META,true)
	for index in range(count):
		var foot := Foot.new()
		foot.name = "Foot%d" % index
		foot.radius = foot_radius
		foot.weight = foot_weight
		if shadow_m!=Vector2.ZERO:
			foot.contact_shadow = ContactShadow.create(shadow_m)
			foot.add_child(foot.contact_shadow)
		foot.visible = false
		if cover_slots:
			foot.set_meta(GroundCoverField.DEPTH_RADIUS_META,0.0)
			foot.set_meta(GroundCoverField.SINK_META,0.0)
			foot.set_meta(GroundCoverField.OWN_FOOTFALLS_META,true)
			foot.set_meta(GroundCoverField.PUSH_RADIUS_META,0.0)
			foot.add_to_group(GroundCoverField.ACTOR_GROUP)
		add_child(foot)
		feet.append(foot)

## One foot's own size and weight, for a figure whose limbs differ (the
## fists and feet of a knuckle-walker); `shadow_m` is its contact shadow.
func shape(index: int, foot_radius: float, foot_weight: float, shadow_m: Vector2) -> void:
	var foot := feet[index]
	foot.radius = foot_radius
	foot.weight = foot_weight
	if foot.contact_shadow!=null: foot.contact_shadow.base_size = shadow_m

## Places every foot: `spots` are their world positions on the ground plane
## (x, z) with the foot's height above the ground in y; `ground` gives the
## ground height there ((x, z) -> y). `standing` false hides them (the actor
## is hidden or not out of the ground yet). A foot that comes down reports
## its footfall along `heading`; `quiet` places without one (a spawn, a
## teleport); `body_lift` is how far the owner's body is off the ground (a
## hop, a fall): its feet are in the air with it.
func place(spots: Array[Vector3], ground: Callable, heading: Vector3, standing: bool, quiet: bool = false, body_lift: float = 0.0) -> void:
	for index in range(mini(spots.size(),feet.size())):
		var foot := feet[index]
		var spot := spots[index]
		var lift := maxf(spot.y,0.0)+body_lift
		var floor_y: float = ground.call(spot.x,spot.z)
		var down := standing and absf(spot.y)<=planted_m and body_lift<=PLANTED_M
		foot.global_position = Vector3(spot.x,floor_y+lift,spot.z)
		if foot.contact_shadow!=null:
			foot.contact_shadow.global_position = Vector3(spot.x,floor_y+ContactShadow.GROUND_LIFT,spot.z)
			foot.contact_shadow.follow(lift)
		foot.visible = standing
		if cover_slots: foot.set_meta(GroundCoverField.PUSH_RADIUS_META,foot.radius if down else 0.0)
		if down and not foot.planted and _placed and not quiet: _land(index,Vector3(spot.x,floor_y,spot.z),heading)
		foot.planted = down
	_placed = standing

func _land(index: int, at: Vector3, heading: Vector3) -> void:
	var sounded := step_gap_m<=0.0 or _last_sound==Vector3.INF or Vector2(at.x-_last_sound.x,at.z-_last_sound.z).length()>=step_gap_m
	if sounded: _last_sound = at
	var falls := Footfalls.of(self)
	if falls!=null: falls.land(at,feet[index].weight,feet[index].radius,heading,surface_db,1.0,null,not sounded)
	landed.emit(index,at,sounded)
